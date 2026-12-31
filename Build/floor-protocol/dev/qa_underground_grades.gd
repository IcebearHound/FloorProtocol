extends "res://dev/qa_street_grades.gd"
## Run with --layout-only for the source kit, without it for the five-day
## bathroom ladder, gates, platform swap and the player's real swept stair controller.
const FLOOR=-10.07639
const BANK=-9.305532
const HALL=-5.88637
const BRANCH=-27.93884
var skins=[]

func collect(root_node: Node3D):
	var meshes=[root_node] if root_node is MeshInstance3D else root_node.find_children("*","MeshInstance3D",true,false)
	for node in meshes:
		if not node.mesh or not node.is_visible_in_tree() or node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var pose=map.global_transform.affine_inverse()*node.global_transform
		var box=pose*node.get_aabb()
		if box.position.y>-.13 or box.size.x*box.size.z<.04: continue
		var triangles=TriangleMesh.new()
		if triangles.create_from_faces(pose*node.mesh.get_faces()):
			skins.append([box.grow(.003),triangles,node])

# Count surfaces, not just the highest hit. Coplanar slabs can flicker even
# when every physics ray reports the requested elevation.
func strip(label: String,a: Vector3,b: Vector3,count: int=47):
	var route=AABB(a,Vector3.ZERO).expand(b).grow(.004)
	var nearby=skins.filter(func(row): return row[0].intersects(route))
	var bad=0; var detail=""
	for i in count:
		var at=a.lerp(b,(i+.371)/count)
		var actual=support(at); var names=[]
		for row in nearby:
			if not row[0].has_point(at) or not row[2].is_visible_in_tree(): continue
			var hit=row[1].intersect_segment(at+Vector3.UP*.003,at-Vector3.UP*.003)
			if not hit.is_empty(): names.append(row[2].name)
		if names.size()!=1 or absf(actual-at.y)>.004:
			bad+=1
			if detail=="": detail=" at "+str(at)+" physics="+str(actual)+" meshes="+str(names)
	check(bad==0,label+" bad="+str(bad)+"/"+str(count)+detail)

# A ray straight up the trunk missed the daylight visible from the house.
# Sight along each arm, from standing height, at both sides of every ridge.
# Use an intact course for the height, not a wall, gate or city slab above it.
func inspect_crossing():
	var brick=PackedVector3Array()
	var solid=PackedVector3Array()
	var region=AABB(Vector3(-6,-9.,BRANCH-6),Vector3(12,6,12))
	for row in skins:
		var part=row[2]
		if not row[0].intersects(region) or part.get_parent().name not in ["ue1","HouseBathroomBranches"]: continue
		brick.append_array(Frame.relative(map,part)*part.mesh.get_faces())
		for body in part.find_children("*","CollisionShape3D",true,false):
			if not body.disabled and body.shape is ConcavePolygonShape3D:
				solid.append_array(Frame.relative(map,body)*body.shape.get_faces())
	var visible_shell=TriangleMesh.new()
	var physical_shell=TriangleMesh.new()
	if not visible_shell.create_from_faces(brick) or not physical_shell.create_from_faces(solid):
		check(false,"gate crossing missing tunnel mesh or solid")
		return
	var bad=[]
	for radius in [.02,.56,1.39,1.64,2.47,2.73,3.14]:
		var ref=Vector3(radius,-7.,BRANCH+5.1)
		var course=visible_shell.intersect_segment(ref,ref+Vector3.UP*4.)
		if course.is_empty():
			check(false,"missing reference course at "+str(ref))
			continue
		for along in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var eye=Vector3(0,FLOOR+1.64,BRANCH)+along*5.8
			for side in [-1,1]:
				for depth in [radius+.012,maxf(radius+.06,2.79),3.47,4.33]:
					var at=Vector3(0,course.position.y,BRANCH)+along*depth+along.cross(Vector3.UP)*side*radius
					for shell in [visible_shell,physical_shell]:
						var hit=shell.intersect_segment(eye,at+eye.direction_to(at)*.08)
						if hit.is_empty() or hit.position.distance_to(at)>.006:
							bad.append([eye,at,"brick" if shell==visible_shell else "solid"])
	check(bad.is_empty(),"gate vault from all four approaches; misses="+str(bad.size())+" "+str(bad.slice(0,1)))
	if not game: return
	var evac=game.campaign.five_day.evacuation
	var rail=evac.props.get_node_or_null("GateCameraRail")
	var beam=TriangleMesh.new()
	if not rail or not beam.create_from_faces(rail.mesh.get_faces()):
		check(false,"missing gate camera rail")
		return
	for key in ["municipal","metro"]:
		var rig=evac.observation.rigs[key]
		var disk=rail.to_local(rig.model.global_position)
		var seat=beam.intersect_segment(disk+Vector3.RIGHT*.02,disk-Vector3.RIGHT*.02)
		check(not seat.is_empty() and seat.position.distance_to(disk)<.002,key+" camera seated on rail")
		var lens=rail.to_local(evac.observation.Mount.lens_position(rig.model))
		var target=rail.to_local(evac.props.to_global(rig.goal))
		check(beam.intersect_segment(lens,target).is_empty(),key+" view clears rail")

# Trace only the built enclosure. City paving, closed hatches, props and
# gates must not be able to conceal a missing piece of the lining.
func inspect_enclosure(underground: Node3D):
	var faces=PackedVector3Array()
	var shafts=[]
	for shaft in map.get_node("AccessShafts").get_children():
		var ladder=shaft.get_node_or_null("AlignedLadder")
		if not ladder: continue
		var foot=Frame.relative(map,ladder).origin
		shafts.append(Vector2(foot.x,foot.z))
		var mount=shaft.get_node_or_null("LadderAnchors")
		check(mount!=null and absf((Frame.relative(map,mount)*mount.get_aabb()).position.y-FLOOR)<.004,"ladder feet on invert "+str(shaft.name))
		for i in 4:
			var curb=shaft.get_node("ShaftLining_"+str(i))
			var pose=Frame.relative(map,curb)
			var toe=(pose*curb.get_aabb()).position.y
			check(toe>=-4. and toe<=-3.94 and curb.get_node("AssetCollision").get_child(0).shape.size==curb.mesh.size,"seated shaft lining "+str(shaft.name)+"/"+str(i))
			faces.append_array(pose*curb.mesh.get_faces())
	var study=underground.get_node("MetroLayoutStudy")
	var long_range=true
	for part in underground.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.is_visible_in_tree(): continue
		var key=str(part.name)
		var bore=str(part.get_meta("source_node","")).begins_with("Serwers_")
		if game and (bore or key=="WestTunnelCap") and part.visibility_range_end>0. and part.visibility_range_end-part.visibility_range_end_margin<141.: long_range=false
		if not (bore or key.begins_with("ServiceEndWall_") or
				key in ["WestTunnelCap","NorthTunnelCap","SouthSewerEnd","WorkshopRoof","WorkshopEntranceHeader",
					"ConcourseRoof","StairTransitionCeiling","PlatformCeiling"] or
				key.begins_with("ServiceStairRoof") or key.begins_with("SewerPortal") or
				(key=="Roof" and study.is_ancestor_of(part))): continue
		faces.append_array(Frame.relative(map,part)*part.mesh.get_faces())
	if game: check(long_range,"west end and segmented lining survive the full sightline")
	var shell=TriangleMesh.new()
	if not shell.create_from_faces(faces):
		check(false,"missing underground enclosure")
		return
	var gaps=[]
	for run in [[Vector3(0,-7.2,-60.19),Vector3(0,-7.2,59.72),2.57,-3.46],
			[Vector3(-137.47,-7.2,-6.75),Vector3(0,-7.2,-6.75),2.57,-3.46],
			[Vector3(-15.65,-7.2,BRANCH),Vector3(23.06,-7.2,BRANCH),2.57,-3.46],
			[Vector3(-55,-7.2,-6.75),Vector3(-55,-7.2,-.21),2.57,-3.46],
			[Vector3(-67.81,-7.2,7.25),Vector3(-42.2,-7.2,7.25),7.29,-5.51],
			[Vector3(-31.34,-7.6,-55.5),Vector3(-2.55,-7.6,-55.5),1.37,-5.81],
			[Vector3(-30,-7.6,-75.34),Vector3(-30,-7.6,-54.16),1.37,-5.81],
			[Vector3(-28.58,BANK+1.6,-74),Vector3(-16.62,HALL+1.6,-74),1.37,-2.46],
			[Vector3(-16.59,-4.2,-74),Vector3(-13.61,-4.2,-74),1.37,-2.46],
			[Vector3(-13.57,-4.2,-74),Vector3(2.82,-4.2,-74),1.32,-1.12],
			[Vector3(2.83,-4.2,-74),Vector3(6.38,-7.1,-74),1.32,-1.12],
			[Vector3(6.39,-7.1,-74),Vector3(70.71,-7.1,-74),1.32,-5.11]]:
		var across=run[0].direction_to(run[1]).cross(Vector3.UP).normalized()
		var count=ceili(run[0].distance_to(run[1])/.12)
		for i in count:
			var eye=run[0].lerp(run[1],(i+.37)/count)
			for fraction in [-1.,-.57,-.22,0.,.22,.57,1.]:
				var start=eye+across*run[2]*fraction
				var end=Vector3(start.x,run[3],start.z)
				samples+=1
				if not shell.intersect_segment(start,end).is_empty(): continue
				if not shafts.any(func(at): return absf(at.x-start.x)<=.55 and absf(at.y-start.z)<=.55): gaps.append(start)
	check(gaps.is_empty(),"full overhead sweep, misses="+str(gaps.size())+" "+str(gaps.slice(0,4)))
	for side in [-1.,1.]:
		for x in [-15.76,23.18]:
			var at=Vector3(x,-7.2,BRANCH+side*3.3004)
			check(not shell.intersect_segment(at-Vector3.RIGHT*signf(x)*.42,at).is_empty(),"bathroom cap edge "+str(at))
		for height in [1.48,2.65,3.145]:
			var at=Vector3(-3.31,BANK+height,-55.5+side*1.59)
			check(not shell.intersect_segment(at+Vector3.RIGHT*1.12,at).is_empty(),"outer corner of sewer portal "+str(at))
	var sewer=underground.get_node("SewerRefinement")
	var pipes=sewer.get_node("ConnectedWallPipe").multimesh
	var brackets=sewer.get_children().filter(func(n): return n is MeshInstance3D and n.has_meta("pipe_station"))
	check(brackets.size()==pipes.instance_count and brackets.all(func(n): return (Frame.relative(map,n)*n.get_aabb()).end.x>=3.301),"one wall bearing per retained pipe")
	for key in ["ServiceLight-7","ServiceLight-17","ServiceLight-27","ApproachLight","StairLight","ConcourseLamp","PublicStairLamp"]:
		var fixture=study.get_node(key+"Fixture")
		var drops=fixture.get_children()
		if drops.is_empty(): drops.append(fixture)
		for hanger in drops:
			var box=Frame.relative(map,hanger)*hanger.get_aabb()
			var seat=Vector3(box.get_center().x,box.end.y,box.get_center().z)
			var hit=shell.intersect_segment(seat+Vector3.DOWN*.01,seat+Vector3.UP*.01)
			check(not hit.is_empty() and hit.position.y<=seat.y+.001,"fixture seated "+key+" "+str(seat))
	if not game: return
	var u=game.campaign.five_day.underground
	var gate=u.gates.metro
	var moving=gate.get_node("EnamelCrossbars")
	var travel_box=moving.transform*moving.get_aabb()
	var drive=u.repair.guide.position.z-gate.position.z
	var collision=gate.find_children("*","CollisionShape3D",false,false)[0]
	check(travel_box.end.z<drive and collision.position.z+collision.shape.size.z*.5>=travel_box.end.z and collision.position.z-collision.shape.size.z*.5<=travel_box.position.z,"lift stroke clears rack and stays inside the gate collider")
	check(gate.position.z+.343<BRANCH-3.301,"both lintels seated beyond branch mouth")

func inspect_grades():
	report_name="UNDERGROUND_GRADES"
	var underground=map.get_node("Underground")
	collect(underground)
	inspect_crossing()
	inspect_enclosure(underground)
	if game:
		collect(game.campaign.five_day.false_platform.portal)
	var cuts=load("res://assets/huaiyin-v6-metro-geometry.res").get_meta("cuts")
	check(map.get_meta("metro_geometry_patches_applied",-1)==cuts.size(),"all authored wall and shaft cuts applied")
	var entrances=["H","P","N","A02_Bathroom","M"]
	if not game: entrances.append("A03_Bathroom")
	for key in entrances:
		var entrance=map.get_node("Entrances/"+key)
		var at=entrance.get_meta("tunnel_position")
		check(absf(support(at)-at.y+.08)<.003,"ladder or hall landing: "+key)
	var shaft=map.get_node("Entrances/N").get_meta("shaft_center")
	var down=Vector3(shaft.x,FLOOR+.5,shaft.z)
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(map.to_global(down),map.to_global(Vector3(shaft.x,-.1,shaft.z)),1))
	check(hit.is_empty() and absf(support(Vector3(0,FLOOR,-60.12))-FLOOR)<.003,"north wall behind ladder; shaft open to drain")
	for dx in [-.673,.056,.752]:
		strip("main channel",Vector3(dx,FLOOR,-60.16),Vector3(dx,FLOOR,59.71),939)
		strip("west channel",Vector3(-137.31,FLOOR,-6.75+dx),Vector3(.07,FLOOR,-6.75+dx),1057)
		strip("bathroom passage",Vector3(-15.6,FLOOR,BRANCH+dx),Vector3(22.95,FLOOR,BRANCH+dx),457)
		strip("workshop threshold",Vector3(-55+dx,FLOOR,-6.78),Vector3(-55+dx,FLOOR,8.4),239)
	for side in [-1,1]:
		var x=side*1.95
		strip("north bank",Vector3(x,BANK,-60.1),Vector3(x,BANK,-29.72),303)
		strip("central bank",Vector3(x,BANK,-26.14),Vector3(x,BANK,-7.97),203)
		strip("south bank",Vector3(x,BANK,-5.49),Vector3(x,BANK,59.62),647)
		strip("workshop pier",Vector3(-55+x,BANK,-4.74),Vector3(-55+x,BANK,2.63))
		for step in 2:
			var y=FLOOR+(BANK-FLOOR)*(2-step)/3.
			var z=2.63693+step*.4
			strip("workshop stair",Vector3(-55+x,y,z+.005),Vector3(-55+x,y,z+.395),13)
		for end in [-1,1]:
			for step in 2:
				var y=FLOOR+(BANK-FLOOR)*(step+1)/3.
				var z=BRANCH+end*(.97846+.375*(step+.5))
				strip("bank stair",Vector3(side*.986,y,z),Vector3(side*2.794,y,z),41)
			var z=BRANCH+end*.932
			strip("open branch toe",Vector3(.88*side,FLOOR,z),Vector3(3.52*side,FLOOR,z))
			strip("bank return",Vector3(2.58*side,BANK,BRANCH+end*1.81),Vector3(2.92*side,BANK,BRANCH+end*1.81),19)
	strip("dry west bank",Vector3(-137.21,BANK,-8.58),Vector3(-1.21,BANK,-8.58),1239)
	for z in [-56.73,-55.87,-54.5]:
		strip("service elbow to portal",Vector3(-31.26,BANK,z),Vector3(-1.53,BANK,z),373)
	strip("service approach",Vector3(-29.16,BANK,-54.4),Vector3(-29.16,BANK,-75.14),213)
	for i in 24:
		var y=BANK+(HALL-BANK)*(i+1)/24.
		var x=-28.6+.5*i
		strip("service tread "+str(i),Vector3(x+.01,y,-73.82),Vector3(x+.49,y,-73.82),9)
	strip("station hall",Vector3(-16.59,HALL,-73.3),Vector3(3.06,HALL,-73.3),303)
	flight(Vector3(-11,-.16,-60.88),Vector3(-11,HALL,-71.41),41)
	flight(Vector3(2.99,HALL,-73.52),Vector3(10.25,FLOOR,-73.52),30)
	strip("stair arrival",Vector3(9.968,FLOOR,-73.53),Vector3(16.75,FLOOR,-73.53),231)
	for z in [-77.988,-76.21,-75.34,-73.43,-72.23]:
		strip("platform "+str(z),Vector3(11.77,FLOOR,z),Vector3(70.71,FLOOR,z),789)
	strip("track landing",Vector3(70.06,FLOOR,-79.2),Vector3(70.06,FLOOR,-77.11))
	strip("service grade",Vector3(70.78607,FLOOR,-78.72),Vector3(75.91264,-11.35328,-78.72))
	strip("service ledge",Vector3(75.91264,-11.35328,-78.61),Vector3(80.37,-11.35328,-78.61))
	# Random samples along a run can miss an exact body-to-body boundary.
	for x in [23.98725,41.6056,54.10754,69.68607,70.78607]:
		check(absf(support(Vector3(x,FLOOR,-78.32))-FLOOR)<.003,"platform joint "+str(x))
	var retired=map.to_global(Vector3(19.678,-5.62,BRANCH+.06))
	var vault=space.intersect_ray(PhysicsRayQueryParameters3D.create(retired,retired+Vector3.UP*3.,1))
	check(vault.is_empty()==(not game),"A03 bore follows the active shaft")
	var aligned=0; var missed=0
	for at in map.get_node("Navigation").navigation_mesh.vertices:
		if at.y<FLOOR or at.y>BANK+.1 or absf(at.x)>3.3 or absf(at.z-BRANCH)>1.72846: continue
		if absf(at.y-support(at)-.06)>.004: missed+=1
		else: aligned+=1
	check(aligned>25 and missed==0,"junction navigation seated="+str(aligned)+" missed="+str(missed))
	if game:
		var at=map.to_global(Vector3(-11.91,-5.62,BRANCH+.06))
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.UP*3.,1)).is_empty(),"bathroom ladder remains open")

func flight(a: Vector3,b: Vector3,steps: int):
	var last=a.y; var drops=0; var ok=true
	for i in 481:
		var at=a.lerp(b,i/480.); at.y=last
		var y=support(at)
		if not is_finite(y) or y>last+.005 or y<last-.155: ok=false; break
		if y<last-.09: drops+=1
		last=y
	check(ok and drops==steps and absf(last-b.y)<.004,"public stairs: "+str(drops)+" risers to "+str(last))

func travel():
	Engine.physics_ticks_per_second=240; Engine.time_scale=4
	var c=game.campaign; var platform=c.five_day.false_platform
	var previous=c.public.five_day.event
	var from=map.to_global(Vector3(28,FLOOR+1,-74))
	var to=map.to_global(Vector3(30,FLOOR+1,-74))
	check(platform.architecture.shutter.visible and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).is_empty(),"platform closed before evacuation")
	c.public.five_day.event="E-01"; platform.visuals()
	await physics_frame
	check(space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).is_empty(),"evacuation opens the original cap")
	station_shell(platform)
	strip("open platform passage",Vector3(28.5,FLOOR,-74),Vector3(30.07,FLOOR,-74),87)
	check(absf(support(Vector3(29.1037,FLOOR,-74))-FLOOR)<.003,"support at open door joint")
	for route in [
		[Vector3(-11,-.16,-60.85),Vector3(-11,HALL,-73.1)],
		[Vector3(-11,HALL,-73.2),Vector3(17,FLOOR,-73.2)],
		[Vector3(17,FLOOR,-73.52),Vector3(63,FLOOR,-73.52)],
		[Vector3(-30,BANK,-74),Vector3(-10.5,HALL,-74)],
		[Vector3(-30,BANK,-74),Vector3(-30,BANK,-55.5)],
		[Vector3(-30,BANK,-55.5),Vector3(-1.92,BANK,-55.5)],
		[Vector3(-1.9,BANK,-58.76),Vector3(-1.9,BANK,-32.3)],
		[Vector3(-10.8,FLOOR,BRANCH),Vector3(18.3,FLOOR,BRANCH)],
		[Vector3(-55,FLOOR,-6.75),Vector3(-55,FLOOR,6)],
		[Vector3(-59,FLOOR,-6.75),Vector3(0,FLOOR,-6.75)]
	]:
		await both(route[0],route[1])
	for side in [-1,1]:
		# Both dry banks under the camera rail, from the retained bathroom
		# branch end rather than the retired service-well extension.
		await both(Vector3(-15.,BANK,BRANCH+side*1.83),Vector3(-3.65,BANK,BRANCH+side*1.83))
		var x=side*1.81
		await both(Vector3(x,BANK,-30.45),Vector3(x,BANK,-25.1))
		for end in [-1,1]:
			var z=BRANCH+end*2.07
			await both(Vector3(x,BANK,z),Vector3(side*5.6,BANK,z))
		await both(Vector3(-55+x,BANK,-3.88),Vector3(-55+x,FLOOR,5.03))
	c.public.five_day.event=previous; platform.visuals()
	await physics_frame
	check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).is_empty(),"leaving evacuation restores the cap")

# Probe the actual rendered skin, not just the invisible support slab or
# collision backs. A white frame can be a missing return OR a closure that
# exists in the world but lies beyond the player's near underground lens.
func station_shell(platform):
	var station=map.get_node("Underground/B10")
	var layout=platform.architecture
	var evac=game.campaign.five_day.evacuation
	check(not layout.shutter.visible and platform.portal.visible,"in service: full-height bay without a suspended wall")
	var glazing=layout.get_node("PlatformScreens")
	check(layout.get_node_or_null("PlatformRail")==null and absf(glazing.position.x-evac.entry.x)<.003,"the glazed line replaces both railings on the measured doorway axis")
	var unguarded=[]
	for height in [.21,1.46,2.08,2.74]:
		for i in 315:
			var x=lerpf(layout.Screens.EAST+.015,layout.Screens.WEST-.015,i/314.)
			var at=map.to_global(Vector3(x,FLOOR+height,layout.Screens.EDGE+.34))
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.FORWARD*.64,1))
			if hit.is_empty() or not glazing.is_ancestor_of(hit.collider): unguarded.append(at)
	check(unguarded.is_empty(),"sealed station edge from abutment to maintenance walk; uncovered samples: "+str(unguarded.size()))
	var deck=layout.deck
	var same=true
	for slab in [station.get_node("St_03"),platform.portal,station.get_node("St_01"),station.get_node("St")]:
		same=same and slab.get_active_material(0)==deck and slab.get_active_material(1)==deck
	check(same and map.get_node("Underground/MetroEnclosure/UnusedBayFloor").get_active_material(0)==deck,"one world-space finish covers all five platform bays")
	var study=map.get_node("Underground/MetroLayoutStudy")
	var enclosure=map.get_node("Underground/MetroEnclosure")
	var stairs=[station.get_node("Stairs"),station.get_node("Stairs_01"),study.get_node("SewerPortalThreshold"),
		study.get_node("ServiceGallery/Floor"),study.get_node("StairApproach/Floor"),study.get_node("ServiceLanding/Floor")]
	for i in 24: stairs.append(study.get_node("ServiceStep"+str(i)))
	check(stairs.all(func(step):return step.get_active_material(0)==deck) and deck.get_shader_parameter("stone")!=null,"same terrazzo, origin and coursing over both stairs and all service transitions")
	var walls_at=[study.get_node("StairApproach/Wall-1"),study.get_node("ServiceStairWall1"),study.get_node("ServiceLanding/Wall-1"),
		station.get_node("Column"),enclosure.get_node("UnusedBaySideWall"),enclosure.get_node("WestPlatformEnd")]
	check(walls_at.all(func(wall):return wall.get_active_material(0)==layout.lining) and layout.lining.get_shader_parameter("porcelain")!=null,"glazed ceramic returns at service corners, landings, pillar and end wall")
	check(evac.counter.basis.z.dot(Vector3.FORWARD)>.99 and evac.counter.position.z> -72.1,"service window faces the rail and keeps the aisle open")
	var a_wall=map.to_global(Vector3(36.64,FLOOR+2.36,-70.479))
	var b_wall=a_wall+Vector3.BACK*.64
	for segment in [[a_wall,b_wall],[b_wall,a_wall]]:
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(segment[0],segment[1],1))
		check(not hit.is_empty() and platform.portal.is_ancestor_of(hit.collider),"the fitted wall keeps its solid face in both directions")
	var ledge=map.to_global(Vector3(76.38,-9.84328,-78.61))
	var passage=space.intersect_ray(PhysicsRayQueryParameters3D.create(ledge,ledge+Vector3.RIGHT*3.75,1))
	var across=ledge+Vector3.RIGHT*2.51
	var closure=space.intersect_ray(PhysicsRayQueryParameters3D.create(across,across+Vector3.BACK*.61,1))
	check(passage.is_empty() and not closure.is_empty() and closure.position.z-across.z>.33,"old connector is sealed at the wall, not across the middle of the service walk")
	var patch=evac.Station.clear_window(Vector3(20.,FLOOR,-71.95))
	check(patch.z< -72.6 and evac.Station.clear_window(patch)==patch,"recover a legacy aisle save exactly once")
	# The return used to be one triangle sheet parallel to the tracks.
	var open_bay=true
	for h in [.32,1.6,2.83,3.87]:
		var a=map.to_global(Vector3(25.42,FLOOR+h,-76.6))
		var b=map.to_global(Vector3(29.67,FLOOR+h,-74.0))
		for pair in [[a,a+Vector3.FORWARD*.92],[b,b+Vector3.LEFT*1.17]]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0],pair[1],1)).is_empty(): open_bay=false
	check(open_bay,"no invisible fin or hanging end cap across the former stair bay")
	var faces=PackedVector3Array()
	var parts=[station.get_node("St_03"),platform.portal,station.get_node("St_01"),station.get_node("St"),station.get_node("Stairs")]
	parts.append(map.get_node("B10Concourse/PlatformHardware"))
	for host in [map.get_node("Underground/MetroEnclosure"),map.get_node("Underground/MetroLayoutStudy"),layout]:
		for item in host.find_children("*","MeshInstance3D",true,false):
			if item.is_visible_in_tree(): parts.append(item)
	for part in parts:
		var pose=map.global_transform.affine_inverse()*part.global_transform
		faces.append_array(pose*part.mesh.get_faces())
	var walls=TriangleMesh.new()
	if not walls.create_from_faces(faces):
		check(false,"renderable station triangle set")
		return
	inspect_service_entrance(walls,study)
	inspect_headings(walls,glazing,layout.screens)
	var track=Vector3(9.21,FLOOR+1.56,-79.29)
	check(walls.intersect_segment(track,track+Vector3.FORWARD*.651).is_empty(),"upper stair skirt does not cross the east track")
	# The last collar must not become visible through the coach roof or
	# sides during braking. Sweep the actual car profile past its final stop.
	var car=evac.train_source
	var gauge: AABB=map.global_transform.affine_inverse()*car.global_transform*car.mesh.get_aabb()
	var run=preload("res://scripts/campaign/five_day_train_departure.gd").DISTANCE
	var intruder={}
	for iy in 23:
		for iz in 17:
			# Exclude only the wheel/rail contact plane.
			var point=Vector3(gauge.end.x,lerpf(gauge.position.y+.006,gauge.end.y,iy/22.),lerpf(gauge.position.z,gauge.end.z,iz/16.))
			intruder=walls.intersect_segment(point,point+Vector3.RIGHT*(run+.5))
			if not intruder.is_empty(): break
		if not intruder.is_empty(): break
	check(intruder.is_empty(),"lining and iron rings clear the coach through braking and 50 cm beyond: "+str(intruder))
	var missed=0; var sample=""; var rays=0
	var sight=preload("res://scripts/campaign/campaign_space.gd").B10_SIGHT
	for origin in [Vector3(8.82,-8.48,-78.1),Vector3(12.,-8.48,-74.03),Vector3(20.,-8.95,-74.61),Vector3(29.91,-8.45,-77.35),
			Vector3(47.07,-8.46,-75.8),Vector3(66.,-8.5,-77.9),Vector3(51.,-8.5,-81.28),
			Vector3(70.29,-8.46,-78.21),Vector3(73.,-8.5,-81.28),Vector3(75.16,-8.65,-81.08),Vector3(99.,-8.5,-81.28)]:
		for i in 180:
			var forward=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/180.)
			for pitch in [-.91,-.67,-.33,-.085,0.,.071,.32,.87]:
				var ray=(forward+Vector3.UP*pitch).normalized()
				var depth=(sight.get_support(ray)-origin).dot(ray)
				rays+=1
				if walls.intersect_segment(origin,origin+ray*depth).is_empty():
					missed+=1
					if sample.is_empty(): sample=str(origin)+" → "+str(ray)
	check(missed==0,"enclosed sightlines from stairs, platform and carriage: %d/%d"%[rays-missed,rays]+(" first leak "+sample if missed else ""))

func inspect_service_entrance(walls: TriangleMesh,study: Node3D):
	# Look down at the real tiled floor over the approach, including one
	# cast rib. A physics-only probe misses the unlit tunnel shell.
	for x in [-13.1,-10.63,-9.25]:
		for z in [-77.88,-78.381,-79.28]:
			var floor_at=Vector3(x,HALL,z)
			var hit=walls.intersect_segment(floor_at+Vector3.UP*1.5,floor_at+Vector3.DOWN*.1)
			check(not hit.is_empty() and absf(hit.position.y-HALL)<.004,"clear landing over track "+str(floor_at))
	# The hall stays clear right up to the cut, but the returns must
	# already enclose the passage 22 mm behind it.
	for h in [.3,1.5,2.46,2.91,3.18]:
		var a=Vector3(-13.56,HALL+h,-71.9)
		var b=Vector3(-13.56,HALL+h,-76.1)
		var ray=PhysicsRayQueryParameters3D.create(map.to_global(a),map.to_global(b),1)
		check(walls.intersect_segment(a,b).is_empty() and space.intersect_ray(ray).is_empty(),"flush service portal at "+str(h))
	var inside=Vector3(-13.62,HALL+1.5,-74.)
	for side in [-1.,1.]:
		var hit=walls.intersect_segment(inside,inside+Vector3.BACK*side*1.6)
		check(not hit.is_empty() and absf(hit.position.z-inside.z-side*1.4)<.002,"continuous 2.8 m service opening "+str(side))
	var panel=study.get_node("ConcourseSignPanel")
	var prints=panel.get_children().filter(func(p): return p.has_meta("station_print") and p.is_visible_in_tree())
	check(prints.size()==2 and prints.all(func(p): return Frame.relative(map,p).origin.x< -13.5976),"both printed faces inside the tiled opening")

func inspect_headings(walls: TriangleMesh,glazing: Node3D,panels):
	const Screens=preload("res://scripts/campaign/station_screens.gd")
	const Ink=Screens.Waybar
	var header=glazing.get_node("LineDiagrams")
	var mesh=header.mesh
	var chart_count=0
	var redirects={}
	var display=panels.displays
	for i in mesh.get_surface_count():
		var skin=header.get_active_material(i)
		if skin==display.to_right or skin==display.to_left:
			for vertex in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				redirects[7+roundi(vertex.x/Screens.PITCH)]=skin
		if skin.albedo_texture!=Ink.LINE or skin==display.destination: continue
		var uv0=Ink.DIAGRAM.position/Vector2(Ink.LINE.get_size())
		for uv in mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]:
			if uv.distance_to(uv0)<.001: chart_count+=1
	check(chart_count==9 and header.is_visible_in_tree(),"one complete printed route per measured door pair")
	check(display.service==Ink.LOCAL and display.destination.albedo_texture==Ink.LINE and not panels.spill.visible,"normal westbound direction before the special train")
	var inward=redirects.size()==8 and not redirects.has(7)
	for number in [1,2,3,4,5,6,8,9]:
		inward=inward and redirects.get(number)==(display.to_right if number<7 else display.to_left)
	check(inward,"passenger arrows on both sides lead to 07, not the departure direction")
	# Cast from the public side against the full rendered assembly. A
	# misplaced rib/socket must not obscure the end stops or transfer marks.
	var blocked=[]
	for number in range(1,10):
		var base=glazing.position+Vector3.RIGHT*((number-7)*Screens.PITCH)
		# 01 sits in the short return alongside the service stair.
		var eye=base+Vector3(0,1.59,1.24 if number==1 else 3.39)
		for x in [-1.59,-.696,.07,.82,1.59]:
			for y in [-.173,.162]:
				var point=base+Vector3(0,Ink.HEIGHT,Ink.FACE_Z)+Ink.TILT*Vector3(x,y,.017)
				var hit=walls.intersect_segment(eye,point+(point-eye).normalized()*.04)
				if hit.is_empty() or hit.position.distance_to(point)>.006:
					blocked.append([number,x,y])
	check(blocked.is_empty(),"clear route and interchange lettering from every passenger bay: "+str(blocked))

func both(a: Vector3,b: Vector3):
	await walk(a,b)
	await walk(b,a)

func walk(start: Vector3,goal: Vector3):
	player.global_position=map.to_global(start+Vector3.UP*.025)
	player.velocity=Vector3.ZERO; player.step_supported=false
	var reached=false; var max_jump=0.
	for i in int(start.distance_to(goal)*25)+100:
		var offset=map.to_global(goal)-player.global_position
		offset.y=0
		if offset.length()<.115: reached=true; break
		var y=player.global_position.y
		player.velocity=offset.normalized()*2.85+Vector3.DOWN*2
		player.move_with_steps(1./60.)
		await physics_frame
		max_jump=maxf(max_jump,absf(y-player.global_position.y))
		if player.global_position.y<FLOOR-.4: break
	check(reached and max_jump<.30 and absf(player.global_position.y-goal.y)<.08,"walk "+str(start)+" to "+str(goal)+" ended at "+str(map.to_local(player.global_position))+" max step %.3f m"%max_jump)
