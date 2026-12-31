extends SceneTree
## The same joins on the source scene (--layout-only) and on a playable
## campaign. Check actual physics; a covering decal cannot pass these probes.
const Prep=preload("res://scripts/campaign/neighborhood_preparation.gd")
const Grades=preload("res://scripts/campaign/huaiyin_street_grades.gd")
const Shop=preload("res://scripts/campaign/huaiyin_shop_finish.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

var game
var map: Node3D
var player: CharacterBody3D
var space: PhysicsDirectSpaceState3D
var checks=0
var failures=[]
var samples=0
var report_name="STREET_GRADES"

func _initialize(): run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label)
	print("PASS " if ok else "FAIL ",label)

func run():
	root.unfocusable=true
	if "--layout-only" in OS.get_cmdline_user_args():
		map=load("res://scenes/neighborhood/huaiyin_v6.scn").instantiate()
		map.position=Vector3(3000,0,0); root.add_child(map)
		Prep.apply_layout(map)
	else:
		game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
		root.add_child(game); await process_frame; await process_frame
		game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
		var c=game.campaign; c.model.save_path="user://qa-street-grades.json"
		c.model.begin_five_day(26141001); c.model.save_game()
		await game.campaign_loading.begin(true)
		if not c.active or not is_instance_valid(game.local_player):
			push_error("Street failed to load"); quit(1); return
		map=c.map; player=game.local_player
		for body in game.find_children("*","CollisionObject3D",true,false):
			body.disable_mode=CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		game.process_mode=Node.PROCESS_MODE_DISABLED
	await physics_frame; await physics_frame
	space=map.get_world_3d().direct_space_state
	inspect_grades()
	if game: await travel()
	print(report_name," checks=",checks," samples=",samples," failures=",failures)
	if game and failures.is_empty(): game.request_quit()
	else:
		if game: game.free()
		else: map.free()
		await process_frame; quit(0 if failures.is_empty() else 1)

func support(at: Vector3) -> float:
	samples+=1
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(map.to_global(at+Vector3.UP*.18),map.to_global(at-Vector3.UP*.65),1))
	return INF if hit.is_empty() else map.to_local(hit.position).y

func line(label: String,a: Vector3,b: Vector3,steps: int=80):
	var worst=-1.; var where=Vector3.ZERO
	for i in steps+1:
		var at=a.lerp(b,float(i)/steps)
		var delta=absf(support(at)-at.y)
		if delta>worst: worst=delta; where=at
	check(worst<.008,label+" max error %.4f m at "%worst+str(where))

func opening(label: String,panel: MeshInstance3D,at: Vector3):
	# Test below the removable cover, independently of whether it's open.
	var mesh=TriangleMesh.new()
	mesh.create_from_faces(Frame.relative(map,panel)*panel.mesh.get_faces())
	var clear=mesh.intersect_segment(at+Vector3.UP,at-Vector3.UP).is_empty()
	var shapes=panel.find_children("*","CollisionShape3D",true,false)
	for shape in shapes:
		var solid=TriangleMesh.new()
		solid.create_from_faces(Frame.relative(map,shape)*shape.shape.get_faces())
		if not solid.intersect_segment(at+Vector3.UP,at-Vector3.UP).is_empty(): clear=false
	check(clear and not shapes.is_empty(),label+" open in both mesh and collision")

func shop_passage():
	var shop=map.get_node("Buildings/B05")
	var wall=shop.get_node("Wall")
	var bounds=Frame.relative(map,wall)*wall.get_aabb()
	check(bounds.end.z<=-78.24 and bounds.position.z< -95 and bounds.end.x>30 and not shop.has_node("guard_rails"),"B05 divider and rail gone, rear service wall retained")
	for z in [-65.,-68.,-71.8]:
		var start=Vector3(-3.5,-.15,z)
		var end=Vector3(Shop.WEST,Shop.height_at(z),z)
		line("Station to B05",start,end,128)
		line("Former rail to parking",end,Vector3(2,end.y,z))
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(map.to_global(Vector3(-4,1.2,z)),map.to_global(Vector3(2,1.2,z)),1))
		check(hit.is_empty(),"B05 has no invisible wall at z="+str(z))
	var rear=space.intersect_ray(PhysicsRayQueryParameters3D.create(map.to_global(Vector3(25,1.2,-94)),map.to_global(Vector3(25,1.2,-96)),1))
	check(not rear.is_empty() and wall.is_ancestor_of(rear.collider),"B05 fuse-box alley still enclosed")
	line("B05 outside mat",Vector3(11.8,Shop.height_at(-72.1),-72.1),Vector3(11.8,Shop.FLOOR_Y,-73.65334))
	line("B05 inside mat",Vector3(11.8,Shop.FLOOR_Y,-74.1),Vector3(11.8,Shop.FLOOR_Y,-75.5))
	for key in ["Rug_002","Rug_003","Rug_004"]:
		check(shop.get_node(key).find_children("*","StaticBody3D",true,false).is_empty(),key+" is not another step")

func shop_thresholds():
	for row in [[Vector3(-112.8,0,16.8591),Vector3.FORWARD],[Vector3(-107.2788,0,2.429),Vector3.LEFT],[Vector3(-99.44222,0,9.344),Vector3.RIGHT]]:
		var axis: Vector3=row[1]
		for width in [-.45,0.,.45]:
			var toe=row[0]+axis.cross(Vector3.UP)*width
			line("B02 lip",toe-axis*.32,toe,20)
			line("B02 doorway",toe,toe+axis*1.02+Vector3.UP*.12453,60)
	var fuel=map.get_node("Buildings/B02")
	check(not fuel.has_node("Carpet/AssetCollision") and fuel.has_node("Carpet_001/AssetCollision"),"door mat is thin and the rear room keeps its floor")
	for x in [-92.72,-92.2,-91.65]:
		var height=support(Vector3(x,0,-70.9)); var smooth=absf(height+.0033)<.008
		for i in range(1,161):
			var y=support(Vector3(x,.12,-70.9-i*.025))
			if not is_finite(y) or absf(y-height)>.014: smooth=false
			height=y
		check(smooth and absf(height-.186)<.008,"B03 curved return to the front door at "+str(x))

func crossing_grades():
	var paint=map.get_node("Ground/Crosswalks").get_children()
	var roads=map.get_node("Ground/Roads")
	var asphalt=map.get_node("Ground/StreetGrades/CornerGutters").material_override
	var modules=roads.find_children("*","MeshInstance3D",true,false)
	var seamless=asphalt is ShaderMaterial and asphalt.shader==preload("res://shaders/district_asphalt.gdshader")
	for mesh in modules:
		var surface=mesh.get_active_material(0)
		if not surface is ShaderMaterial or surface.shader!=asphalt.shader or surface.get_shader_parameter("axes")!=asphalt.get_shader_parameter("axes"): seamless=false
	check(seamless and modules.size()==162,"lanes, junctions and gutters have one continuous asphalt finish")
	check(roads.find_children("*","StaticBody3D",true,false).size()==1,"only asphalt, never painted lines, carries vehicles")
	check(paint.size()==20,"four gates and all sixteen junction crossings retained")
	for stripe in paint:
		var pose=Frame.relative(map,stripe)
		var centre=pose.origin; centre.y=0
		var axis=pose.basis.z.normalized()
		var step=pose.basis.x.normalized()
		var nameplate="Crossing "+str(centre)
		check(stripe.find_children("*","StaticBody3D",true,false).is_empty(),nameplate+" paint does not block wheels")
		line(nameplate+" asphalt",centre-axis*3,centre+axis*3,120)
		for side in [axis,-axis]:
			var lip=centre+side*3
			var top=lip+side*1.65+Vector3.UP*.15
			line(nameplate+" ramp "+str(side),lip,top)
			line(nameplate+" stair-free width",lip-step*.88,lip+step*.88,48)
			line(nameplate+" level bypass",top-step*1.52,top+step*1.52,60)
			for edge in [-1.,1.]:
				line(nameplate+" flare",lip+step*.92*edge,lip+step*1.32*edge+Vector3.UP*.15,24)
	# Sample longitudinally on the old gate lines as well as on the paint.
	line("North gate incline",Vector3(-30,0,-50.03),Vector3(-30,.15,-48.38))
	line("North gate walk",Vector3(-30,.15,-48.38),Vector3(-30,.155,-47.55))
	line("South gate walk",Vector3(0,.155,51.35),Vector3(0,.15,52.18))
	line("South gate incline",Vector3(0,.15,52.18),Vector3(0,0,53.83))

func outer_joins():
	line("T01–03 lane to diner",Vector3(-96,0,-104.9),Vector3(-96,-.0033,-102.2185))
	line("Diner rear shelf",Vector3(-96,-.0033,-102.2185),Vector3(-96,-.0033,-101.88))
	line("Hospital west return",Vector3(-94.2484,-.16,-34),Vector3(-92.6484,0,-34))
	line("B02 north footpath end",Vector3(-134.4652,-.16,-6.75),Vector3(-131.98,.15,-6.75))
	line("B02 north shoulder",Vector3(-131.5,-.16,-4),Vector3(-131.5,.15,-5.55))
	for x in [-132.,-88.]: line("B02 rear shoulder",Vector3(x,-.16,48.934),Vector3(x,.15,51.4))
	line("B07 loading bay",Vector3(-30.3,.15,63.5),Vector3(-30.3,-.16,65.5))
	line("B07 mailbox return",Vector3(-46,.15,64.76),Vector3(-46,-.16,66.76))
	for x in [-5.25,14.75]: line("Bus stop to service alley",Vector3(x,.15,64.76),Vector3(x,-.16,67.26))
	line("Former southeast entrance",Vector3(78,.15,62.26),Vector3(78,0,64.76))
	line("T04 entrance recess",Vector3(78,0,64.76),Vector3(78,0,73.6))
	line("4S west entrance",Vector3(46.06,.15,73.415),Vector3(48.56,0,73.415))
	line("4S collection",Vector3(52.25,0,79.85),Vector3(52.25,0,93.26))
	line("Plaza through T12/T13",Vector3(73.5,0,64.76),Vector3(73.5,0,121.76),285)
	line("T12 rear garden",Vector3(73.5,0,121.76),Vector3(73.5,-.16,123.36))
	check(not map.has_node("Underground/MetroLayoutStudy/OldEntranceInfill"),"old subway entrance is part of one plaza surface")
	line("B08 west approach",Vector3(46.06,.15,40),Vector3(48.56,0,40))
	line("B08 play area",Vector3(48.56,0,40),Vector3(60.6,0,40))
	line("B08 turn",Vector3(60.6,0,40),Vector3(60.6,0,50.0142))
	line("B08 south approach",Vector3(60.6,0,50.0142),Vector3(60.6,.15,51.4))
	line("Camp tree wells",Vector3(79.9,0,30.65),Vector3(133.2,0,30.65),320)
	line("Camp east lane",Vector3(131.8,0,-10),Vector3(131.8,0,30.65),240)
	for x in [68.65,90.15]:
		var first=support(Vector3(x+.13,.104,13.18))
		var foot=support(Vector3(x-.13,0,13.18))
		check(absf(foot)<.005 and absf(first-.104)<.006,"camp stair foot and first tread at "+str(x))
	for x in [-60.63,40.63]:
		line("North road end",Vector3(x,0,-96.53),Vector3(x,-.16,-99))
		line("South road end",Vector3(x,0,105.19),Vector3(x,-.16,107.66))
	for z in [-53.03,56.83]:
		line("West road end",Vector3(-133.56,0,z),Vector3(-136.03,-.16,z))
		line("East road end",Vector3(151.36,0,z),Vector3(153.83,-.16,z))

func courtyard_joins():
	line("A04 stone nose to garden",Vector3(23.794,.51,35.903),Vector3(23.794,.155,41.1),160)
	line("A04 western flare",Vector3(22.54,.15,38.2),Vector3(23.184,.3531,38.2))
	line("A04 eastern flare",Vector3(24.404,.3531,38.2),Vector3(25.048,.15,38.2))
	line("A07 to the switchyard",Vector3(-49,.155,37.4),Vector3(-49,.155,36.72))
	var power=map.get_node("Buildings/A07")
	for i in 3:
		var y=.158+.214*i
		var x=2.3096-.12321*i
		for at in [Vector3(x,y,2.695),Vector3(-x,y,2.695),Vector3(-2.395,y,-2.46458+.12321*i)]:
			var tread=map.to_local(power.to_global(at))
			check(absf(support(tread)-tread.y)<.002,"A07 support at rung "+str(at))
	for at in [Vector3(-1.79,.805,2.695),Vector3(1.79,.805,2.695),Vector3(-2.395,.805,-1.89)]:
		var top=map.to_local(power.to_global(at))
		check(absf(support(top)-top.y)<.002,"A07 support on landing "+str(at))
	line("A08 west apron",Vector3(-53,.155,44),Vector3(-51.68,0,44))
	line("A08 east apron",Vector3(-46.32,0,44),Vector3(-45,.155,44))
	line("A09 north return",Vector3(-16,.155,43.4),Vector3(-16,.1434,44.6))
	var booth=map.get_node("Buildings/SecurityBooth")
	check(booth.has_node("OfficeFloor") and not booth.has_node("EntryLanding") and not booth.has_node("SideEntryLanding") and not booth.has_node("DoorThreshold"),"guard room and side door no longer have overlapping box tops")
	for path in ["ApartmentSouthForecourt","A01_Foundation_LevelCourt","A04_WorkingApron_LevelCourt"]:
		var mesh=map.get_node(Grades.CourtJoins.ROUTES+path)
		var cut=Grades.Garden.OLD_HOUSE if path.begins_with("A04") else Grades.Garden.APARTMENT
		var box=mesh.get_aabb()
		check(cut.grow(.001).encloses(Rect2(box.position.x,box.position.z,box.size.x,box.size.z)),path+" stops inside the garden cut")

func room_finishes():
	const Rooms=preload("res://scripts/campaign/huaiyin_floor_finish.gd")
	for path in Rooms.FLOORS:
		var node=map.get_node("Buildings/"+path)
		var expected=Rooms.FLOORS[path]
		var floor_slot=0
		for i in node.mesh.get_surface_count():
			var mat=node.get_active_material(i)
			if not mat is ShaderMaterial or mat.shader!=Rooms.ROOM: continue
			if mat.resource_name!=expected[0] or mat.get_shader_parameter("map_origin")!=map.global_position: continue
			if mat.get_shader_parameter("source_texture")==null or not mat.get_shader_parameter("sill").is_equal_approx(expected[1]): continue
			floor_slot+=1
		check(floor_slot==1,path+" has one sealed floor registered to the doorway")
	check(map.get_node("Buildings/B04/TilesPlain").get_active_material(1).resource_name=="Metal","laundry threshold retains its metal edge")
	var door=map.get_node("Buildings/B04/frame_door")
	var jamb=Frame.relative(map,door)*door.get_aabb()
	var anchor=map.get_node("Buildings/B04/TilesPlain").get_active_material(0).get_shader_parameter("sill")
	check(absf(anchor.x-jamb.get_center().x)<.002 and absf(anchor.y+68.91146)<.002,"B04 tile joint meets the rotated front door and the exterior landing")

func inspect_grades():
	if game: room_finishes()
	shop_passage()
	shop_thresholds()
	courtyard_joins()
	crossing_grades()
	outer_joins()
	for x in [3.,21.8,24.]:
		line("B05 forecourt",Vector3(x,.15,-60.9),Vector3(x,.697071,-73.65334),260)
	line("B05 lot to entrance",Vector3(.53,.59799,-71.34364),Vector3(24.93,.59799,-71.34364),400)
	line("B05 corner return",Vector3(24,.697071,-73.65334),Vector3(24,.15,-78.25))
	line("B05 alley",Vector3(26,.15,-78.3),Vector3(26,.15,-90.5))
	line("B05 tree path",Vector3(32,.15,-60.9),Vector3(32,.15,-93))
	line("B02 east entry",Vector3(-92.56,0,-1.34),Vector3(-91.31,.15,-1.34))
	line("B02 east turn",Vector3(-92.56,0,1.5),Vector3(-91.31,.15,1.5))
	line("B02 north entry",Vector3(-102,.15,-5.55),Vector3(-102,0,-4))
	line("B02 south entry",Vector3(-102,0,48.934),Vector3(-102,.15,51.4))
	line("B02 west verge",Vector3(-131.2,-.16,15),Vector3(-129.5,0,15))
	line("B02 east passage",Vector3(-92.56,0,15),Vector3(-89.6,0,15))
	line("B02 east verge",Vector3(-92.56,0,39),Vector3(-90.29,-.16,39))
	line("B02 tree strip",Vector3(-88,.15,2.43),Vector3(-88,0,4))
	line("B02 north bank",Vector3(-88,-.16,-4.53),Vector3(-88,.15,-2.43))
	var sill=map.get_node("Buildings/B01").position+Vector3.FORWARD*10.
	line("B01 hospital lobby",Vector3(sill.x,.15,-47.6),sill)
	for x in [-1.51,.17,1.51]:
		line("B01 open sill",sill+Vector3(x,0,-.003),sill+Vector3(x,0,.003),30)
	var ward_frame=Frame.relative(map,map.get_node("Buildings/B01"))
	# Sweep the actual centreline and both sides of the new flights.
	# Only the half landing connects them; neither gallery runs through air.
	for h in [0.,3.2]:
		for x in [.64,1.,1.36]:
			var path=[Vector3(-x,h,.44),Vector3(-x,h,-1.5),Vector3(-x,h+1.6,-4.7),
				Vector3(-x,h+1.6,-5.72),Vector3(x,h+1.6,-5.72),Vector3(x,h+1.6,-4.7),
				Vector3(x,h+3.2,-1.5),Vector3(x,h+3.2,.44)]
			for i in range(1,path.size()):
				line("B01 turnback %.2f lane %.2f leg %d"%[h,x,i],ward_frame*path[i-1],ward_frame*path[i],64)
		line("B01 rear infill",ward_frame*Vector3(.43,h+3.2,-8.92),ward_frame*Vector3(.43,h+3.2,-6.91))
	line("B03 diner",Vector3(-93,-.0033,-61.2),Vector3(-93,.15,-58.46))
	line("B04 laundry",Vector3(-47.25,.1344,-67),Vector3(-47.25,.15,-60.9))
	line("B04 door sill",Vector3(-47.25,.1344,-68.93),Vector3(-47.25,.1344,-68.89),40)
	line("B06 pizza sill",Vector3(60,.02765,-61.83),Vector3(60,.02765,-61.64),20)
	line("B06 pizza",Vector3(60,.02765,-61.64),Vector3(60,.15,-58.46))
	line("B06 walk joint",Vector3(56.8,.15,-58.46),Vector3(68.3,.15,-58.46),188)
	line("T04 south frontage",Vector3(85.5,.15,62.26),Vector3(85.5,.0012,64.74))
	line("4S front walk",Vector3(59.65,.15,62.26),Vector3(59.65,.0012,64.74))
	line("T05-06 brick walk",Vector3(72,.15,-58.46),Vector3(72,-.16,-61.64))
	line("T16 west frontage",Vector3(-68.54,.0012,17.5),Vector3(-66.06,.15,17.5))
	line("T16 north frontage",Vector3(-76,.15,2.43),Vector3(-76,.0019,3.98))
	line("T16 lane",Vector3(-90.29,0,4),Vector3(-90.29,0,31.75),310)
	line("Station grove",Vector3(-29,.04,-67),Vector3(-29,.15,-60.9))
	line("B07 parcel entrance",Vector3(-38.8,.15,64.76),Vector3(-38.8,-.16,66.76))
	line("Metro top tread",Vector3(-11.1,-.16,-61.55),Vector3(-11.1,-.16,-60.802))
	line("Metro approach",Vector3(-11.1,-.16,-60.802),Vector3(-11.1,.15,-58.46),180)
	# Sample along, not just across, each previously open 4–5 cm seam.
	line("North sidewalk",Vector3(-54,.15,-58.48),Vector3(34,.15,-58.48),440)
	line("South sidewalk",Vector3(-53,.15,62.285),Vector3(33,.15,62.285),430)
	line("Northwest lane",Vector3(-66.085,.15,-96),Vector3(-66.085,.15,-60),180)
	line("Park sidewalk",Vector3(46.085,.15,2.5),Vector3(46.085,.15,46.8),222)
	line("West gate walk",Vector3(-67,.15,-1.34),Vector3(-64,.15,-1.34))
	line("East gate walk",Vector3(44,.15,-1.34),Vector3(46.06,.15,-1.34))
	line("East gate to camp",Vector3(46.06,.15,-1.34),Vector3(48.56,0,-1.34))
	for x in [-57.63,37.63]:
		var at=Vector3(x,.075,-1.34); var side=Vector3.RIGHT*signf(x)*.3
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(map.to_global(at+side),map.to_global(at-side),1))
		check(not hit.is_empty() and absf(map.to_local(hit.position).x-x)<.002,"gate curb closed facing the road at "+str(x))
	var paths=map.get_node("Ground/Walkways")
	opening("North manhole",paths.get_node("PATH_2/ContinuousPaving"),Vector3(0,0,-59.7))
	var garden=map.get_node("Ground/GardenLandscape/LevelPaving")
	if not garden.is_visible_in_tree() and game: garden=game.campaign.five_day.root.get_node("ServiceMaintenanceWell/LevelPaving")
	opening("Central manhole",garden,Vector3(0,0,-.54))
	check(not paths.has_node("PATH_11") and not paths.has_node("PATH_1"),"garden owns the central cross and north gate without stacked paving")
	line("North gate to garden",Vector3(-30.24,.155,-47.5),Vector3(-30.24,.155,-46.1))
	line("A04 paving return",Vector3(0,.15,40.5),Vector3(0,.155,41.2))
	opening("B02 manhole",paths.get_node("PATH_7/ContinuousPaving"),Vector3(-130.695,0,-6.75))
	var ramp=map.get_node("Underground/MetroLayoutStudy/StreetToStairRamp")
	opening("Stairwell",ramp,Vector3(-11,0,-62))
	var panels=map.get_node("Ground/StreetGrades").get_children()+map.get_node("Ground/ShopForecourt").get_children()
	panels.append(map.get_node("Ground/PizzaLayout/ShopWalkRamp"))
	panels.append(map.get_node("Ground/PizzaLayout/ShopSurround"))
	panels.append(map.get_node("Buildings/B05/Parking_lot"))
	for path in [Grades.CourtJoins.PORCH,Grades.CourtJoins.LANDING,"Buildings/SecurityBooth/OfficeFloor","Ground/CommunityLandscape/ServiceYard"]:
		panels.append(map.get_node(path))
	panels.append(ramp)
	for key in ["PATH_2","PATH_6","PATH_8","PATH_9","PATH_10","PARK_PATH_1","PARK_PATH_2"]:
		panels.append(paths.get_node(key+"/ContinuousPaving"))
	for key in ["MetroEntrancePlaza","CompactOuterFrontages/StationRearLane","CompactOuterFrontages/NorthwestRearLane"]:
		panels.append(map.get_node("Ground/"+key+"/ContinuousPaving"))
	var runs=map.get_node("Ground/Sidewalks")
	var strips=map.get_node("Ground/PerimeterSidewalk").get_children()
	for row in Grades.CORNERS:
		for i in [1,2]:
			var strip=runs.get_node("SIDEWALK_%d/ContinuousPaving"%row[i])
			if not strip in strips: strips.append(strip)
	check(strips.size()==24 and strips.all(func(strip): return strip.material_override.get_shader_parameter("crossing_strip")),"all 24 straight walks carry the matched curb treatment")
	panels.append_array(strips)
	for row in Grades.CORNERS:
		panels.append(runs.get_node("SIDEWALK_%d/ContinuousPaving"%row[0]))
		var h=runs.get_node("SIDEWALK_%d/ContinuousPaving"%row[1]).get_aabb()
		var v=runs.get_node("SIDEWALK_%d/ContinuousPaving"%row[2]).get_aabb()
		var x=h.end.x if h.get_center().x<v.get_center().x else h.position.x
		var z=v.end.z if v.get_center().z<h.get_center().z else v.position.z
		line("Bend %d x"%row[0],Vector3(x-.65,.15,h.get_center().z),Vector3(x+.65,.15,h.get_center().z),32)
		line("Bend %d z"%row[0],Vector3(v.get_center().x,.15,z-.65),Vector3(v.get_center().x,.15,z+.65),32)
	for panel in panels:
		var vertices=Frame.relative(map,panel)*panel.mesh.get_faces(); var upward=0; var sides=0
		for i in range(0,vertices.size(),3):
			var a=vertices[i]; var b=vertices[i+1]; var c=vertices[i+2]
			var n=(c-a).cross(b-a).normalized()
			if absf(n.y)<.01:
				if not n.is_zero_approx(): sides+=1
				continue
			if n.y<.9: upward=-1; break
			upward+=1
		if panel in strips: check(sides>0 and upward>0,str(map.get_path_to(panel))+" walkable ramps and closed curbs")
		elif panel.name=="BlockFootings": check(sides>0 and upward==0,"facade footings have no raised floor")
		else: check(upward>0,str(map.get_path_to(panel))+" has visible, walkable top faces")
	var shop=map.get_node("Buildings/B05")
	for row in [["Grass",25.12,28.1,.33],["Plants",-.896,.361,.65]]:
		var plant=shop.get_node(row[0]); var planted=true; var low=INF
		for at in Frame.relative(map,plant)*plant.mesh.get_faces():
			var gap=at.y-support(at)
			low=minf(low,gap)
			if at.x<row[1] or at.x>row[2] or gap<-.015 or gap>row[3]: planted=false
		check(planted and low<.004 and plant.find_children("*","StaticBody3D",true,false).is_empty(),row[0]+" rooted outside the bays without colliders")
	for child in shop.get_children():
		if str(child.name).begins_with("Dry_leaves"):
			check(child.find_children("*","StaticBody3D",true,false).is_empty(),str(child.name)+" is not a second floor")
	var nav=map.get_node("Navigation").navigation_mesh; var grounded=0; var bad=0
	for v in nav.vertices:
		if v.y<-.25 or v.y>.95: continue
		if v.x>23.5 and v.x<24.75 and v.z>-73.6 and v.z<-61:
			grounded+=1
			if absf(v.y-Shop.height_at(v.z)-.04)>.006: bad+=1
		if v.x>24 and v.x<27.6 and v.z>-94 and v.z<-79:
			grounded+=1
			if absf(v.y-.19)>.006: bad+=1
	check(grounded>0 and bad==0,"parking and alley route heights: %d/%d"%[grounded-bad,grounded])
	var count=map.get_node("Ground").get_child_count()
	Shop.apply(map); Grades.apply(map); Shop.prepare_navigation(map)
	check(count==map.get_node("Ground").get_child_count() and nav==map.get_node("Navigation").navigation_mesh,"re-entry preserves geometry and route mesh")

func travel():
	var doors=map.get_node("Buildings/SixTwelve/AutomaticDoors")
	doors.get_node("Left").position.x=-1.14; doors.get_node("Right").position.x=1.14
	await physics_frame
	if DisplayServer.get_name()=="headless":
		Engine.physics_ticks_per_second=240; Engine.time_scale=4
	for route in [
		[Vector3(23.794,.155,41.44),Vector3(23.794,.51,35.34)],
		[Vector3(-53.24,.155,44),Vector3(-51.25,0,44)],
		[Vector3(78,.15,61),Vector3(78,0,72.75)],
		[Vector3(73.5,.15,61),Vector3(73.5,0,76)],
		[Vector3(73.5,0,91),Vector3(73.5,0,103)],
		[Vector3(60.6,.15,52),Vector3(60.6,0,40)],
		[Vector3(83,0,30.65),Vector3(93,0,30.65)],
		[Vector3(131.8,0,30.65),Vector3(131.8,0,21)],
		[Vector3(-5.25,.15,62),Vector3(-5.25,-.16,68)],
		[Vector3(-65.7,.15,0),Vector3(-55.56,.15,0)],
		[Vector3(35.56,.15,0),Vector3(45.7,.15,0)],
		[Vector3(-30.24,.15,-58.1),Vector3(-30.24,.15,-47.96)],
		[Vector3(0,.15,51.76),Vector3(0,.15,61.9)],
		[Vector3(-70.11,.15,-58.1),Vector3(-70.11,.15,-47.96)],
		[Vector3(35.56,.15,-62.78),Vector3(45.7,.15,-62.78)],
		[Vector3(-65.7,.15,66.58),Vector3(-55.56,.15,66.58)],
		[Vector3(50.11,.15,51.76),Vector3(50.11,.15,61.9)],
		[Vector3(-5.1,-.15,-68),Vector3(3,Shop.height_at(-68),-68)],
		[Vector3(11.8,.15,-57),Vector3(11.8,.697,-76)],
		[Vector3(24,.15,-57),Vector3(24,.15,-79)],
		[Vector3(-88,.15,-1.34),Vector3(-101,0,-1.34)],
		[Vector3(-102,.15,-7),Vector3(-102,0,1)],
		[Vector3(-102,0,47),Vector3(-102,.15,53)],
		[Vector3(-112.8,0,18.8),Vector3(-112.8,.088,16.14)],
		[Vector3(-105.4,0,2.429),Vector3(-108,.088,2.429)],
		[Vector3(-101,0,9.344),Vector3(-98.73,.088,9.344)],
		[Vector3(-92.2,0,-69.3),Vector3(-92.2,.186,-75.4)],
		[Vector3(-80.65,.15,-48.7),Vector3(-80.65,0,-44.5)],
		[Vector3(-93,.15,-57),Vector3(-93,0,-65)],
		[Vector3(-47.25,.15,-58),Vector3(-47.25,.134,-68)],
		[Vector3(60,.15,-57),Vector3(60,.043,-61.24)],
		[Vector3(-38.8,.15,61),Vector3(-38.8,-.16,67.2)],
		[Vector3(-11.1,-.16,-61.36),Vector3(-11.1,.15,-57)],
	]:
		await walk(route[0],route[1]); await walk(route[1],route[0])
	var road=preload("res://scripts/campaign/ride_space.gd").new()
	road.setup(game.campaign)
	for motor in [false,true]:
		var at=map.to_global(Vector3(-87,.154,-1.34)); var ok=true
		for i in 140:
			var next=road.candidate(motor,at+Vector3.LEFT*.1,PI*.5,road.except(null),at)
			if not next.origin.is_finite(): ok=false; break
			at=next.origin
		check(ok,("motorcycle" if motor else "board")+" crosses the station entrance to "+str(map.to_local(at)))
	var nav=preload("res://scripts/campaign/residential_navigation.gd").new()
	var c=game.campaign
	var crossing=NavigationServer3D.map_get_path(map.get_node("Navigation").neighborhood_map,map.to_global(Vector3(-5,-.11,-68)),map.to_global(Vector3(3,.495,-68)),true)
	var direct=not crossing.is_empty() and map.to_local(crossing[-1]).x>2.6
	for at in crossing:
		if absf(map.to_local(at).z+68)>2.: direct=false
	check(direct,"station route uses the open shop passage instead of doubling back via the street")
	nav.waypoint(c,"shop",c.Layout.home_point(c,"Visitor")-c.ORIGIN,map.get_node("Buildings/SixTwelve/Shopkeeper").global_position-c.ORIGIN)
	check(nav.native_reachable,"house-to-shop route remains connected")
	var trail=shop_footprints()
	trail.free()

func shop_footprints():
	var trail=preload("res://scripts/campaign/rain_street.gd").new()
	map.add_child(trail)
	player.global_position=map.to_global(Vector3(24,.15,-60)); player.velocity=Vector3.ZERO
	player.yaw=0; player.pitch=-.33
	player.camera.global_transform=Transform3D(Basis(Vector3.RIGHT,player.pitch),player.global_position+Vector3.UP*1.64)
	var rng=preload("res://scripts/campaign/rain_rules.gd").random_stream(4703,5)
	var seated=trail.offer(game.campaign,player,"soles",rng,false)
	var inclined=0
	for mark in trail.steps:
		var at=map.to_local(mark.global_position)
		if at.z> -61.3 or at.x>24.5: continue
		inclined+=1
		for end in [-.33,.33]:
			var edge=map.to_local(mark.to_global(Vector3(0,end,0)))
			if absf(edge.y-support(edge)-.013)>.002: seated=false
	check(seated and inclined>=5,"wet footprints follow the parking slope to both ends of each ripple")
	return trail

func walk(start: Vector3,goal: Vector3):
	player.global_position=map.to_global(start+Vector3.UP*.03); player.velocity=Vector3.ZERO
	var reached=false; var biggest_step=0.
	for i in 430:
		var offset=map.to_global(goal)-player.global_position; offset.y=0
		if offset.length()<.15: reached=true; break
		var y=player.global_position.y
		player.velocity=offset.normalized()*4+Vector3.DOWN*2
		player.move_and_slide(); await physics_frame
		biggest_step=maxf(biggest_step,absf(y-player.global_position.y))
	check(reached and biggest_step<.09,"walk "+str(start)+" to "+str(goal)+" ended at "+str(map.to_local(player.global_position))+" max step %.3f m"%biggest_step)
