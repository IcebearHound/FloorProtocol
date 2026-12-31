extends RefCounted
## Relocate the intact station between the laundry and convenience store and join its concourse to the sewer.
## Mesh cuts and ground batches are authored offline with a real renderer.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Shape=preload("res://scripts/campaign/huaiyin_landscape.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Grades=preload("res://scripts/campaign/huaiyin_underground_grades.gd")
const Fittings=preload("res://scripts/campaign/residential_mesh.gd")
const GEOMETRY_PATH="res://assets/huaiyin-v6-metro-geometry.res"
var geometry: Resource
const NAVIGATION="res://assets/huaiyin-v6-navigation-metro.res"
const BANK=-9.305532
const HALL=-5.88637
const HALL_SOFFIT=-1.42428
const PLATFORM_SOFFIT=-5.36828
# Surveyed inside face of St_03 at the cached service cut. The floor
# seam (Stairs) is 44 mm farther in; the route marker is out in the hall.
const HALL_WALL_X=-13.5976
const PORTAL_SIGN=Vector3(HALL_WALL_X-.105,HALL+2.45,-74.)
const DESTINATION=Vector3(-11,-.16,-60.9)
const REVISION=2
const SEWER_PORT=Vector3(-2,BANK,-55.5)
static func contains(world: Node3D,position: Vector3) -> bool:
	if world.get_meta("metro_layout_revision",0)!=REVISION: return false
	var at=world.to_local(position)
	return AABB(Vector3(-20,-11,-85),Vector3(105,15,28)).has_point(at) or AABB(Vector3(-32,-10,-77),Vector3(32,7,24)).has_point(at)
var map: Node3D
var addition: Node3D
var tile: Material
var concrete: Material
var metal: Material
var changes=[]
var applied_cuts={}
func box(name: String,at: Vector3,size: Vector3,mat: Material,solid=true,parent: Node3D=null):
	var mesh=MeshInstance3D.new(); mesh.name=name; mesh.position=at; var cube=BoxMesh.new(); cube.size=size; cube.material=mat; mesh.mesh=cube; (parent if parent else addition).add_child(mesh)
	if solid:
		var body=StaticBody3D.new(); body.name="Solid"; mesh.add_child(body); var shape=CollisionShape3D.new(); var block=BoxShape3D.new(); block.size=size; shape.shape=block; body.add_child(shape)
	return mesh
func label(name: String,value: String,at: Vector3,size=30,angle=0.0):
	var text=Label3D.new(); text.name=name; text.text=value; text.position=at; text.rotation.y=angle; text.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); text.font_size=size; text.pixel_size=.009; text.outline_size=2; text.double_sided=false; addition.add_child(text)
	return text
func light(name: String,at: Vector3,radius: float=8,ceiling=INF,slope=0.):
	var bulb=OmniLight3D.new(); bulb.name=name; bulb.position=at; bulb.omni_range=radius; bulb.light_energy=.65; bulb.light_color=Color("ced9c4"); bulb.shadow_enabled=false; bulb.distance_fade_enabled=true; bulb.distance_fade_begin=30; bulb.distance_fade_length=12; addition.add_child(bulb)
	var center=at+Vector3.UP*.2
	if ceiling!=INF and ceiling-center.y<.06: center.y=ceiling-.033
	var fixture=box(name+"Fixture",center,Vector3(.8,.07,.18),metal,false)
	if ceiling==INF or ceiling-center.y<.06: return
	for x in [-.29,.29]:
		var rise=ceiling+slope*x-center.y
		box("Drop",Vector3(x,rise*.5,0),Vector3(.026,rise+.004,.026),metal,false,fixture)
func overhead_sign(name: String,value: String,at: Vector3):
	# Mount the wayfinding above standing head height and suspend it from
	# the 3.1 m corridor ceiling. The text faces the approaching visitor.
	box(name+"Panel",at+Vector3(.05,2.45,0),Vector3(.08,.5,2.65),metal,false)
	for side in [-1,1]: box(name+"Hanger",at+Vector3(.05,2.9,side*.9),Vector3(.035,.4,.035),metal,false)
	label(name,value,at+Vector3(0,2.45,0),28,-PI/2)
func cut(mesh: MeshInstance3D,bounds: AABB):
	var key=str(map.get_path_to(mesh))+"|"+str(bounds)
	var cuts=geometry.get_meta("cuts")
	if not cuts.has(key): return
	var record=cuts[key]; applied_cuts[key]=true
	if record.removed: mesh.free(); return
	for child in mesh.get_children():
		if child is StaticBody3D: child.free()
	mesh.mesh=record.mesh
	for i in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(i,null)
	mesh.set_meta("functional_opening",true)
	var body=StaticBody3D.new(); body.name="Solid"; mesh.add_child(body)
	body.transform=record.body_transform
	var shape=CollisionShape3D.new(); shape.shape=record.shape; body.add_child(shape)
func rectangle(box_: AABB) -> Rect2: return Rect2(box_.position.x,box_.position.z,box_.size.x,box_.size.z)
static func subtract(a: Rect2,b: Rect2) -> Array:
	var hit=a.intersection(b)
	if not hit.has_area(): return [a]
	return [Rect2(a.position,Vector2(a.size.x,hit.position.y-a.position.y)),Rect2(Vector2(a.position.x,hit.end.y),Vector2(a.size.x,a.end.y-hit.end.y)),Rect2(Vector2(a.position.x,hit.position.y),Vector2(hit.position.x-a.position.x,hit.size.y)),Rect2(Vector2(hit.end.x,hit.position.y),Vector2(a.end.x-hit.end.x,hit.size.y))].filter(func(r):return r.size.x>.00001 and r.size.y>.00001)
func ground_hole(hole: Rect2):
	var batches=geometry.get_meta("ground_batches")
	for path in batches:
		var node=map.get_node(path); node.multimesh=batches[path]
		if node.has_meta("source_instance_indices"): node.remove_meta("source_instance_indices")
	for mesh in map.get_node("Ground").find_children("*","MeshInstance3D",true,false):
		cut(mesh,AABB(Vector3(hole.position.x,-.65,hole.position.y),Vector3(hole.size.x,1.3,hole.size.y)))
	var body=map.get_node("Ground/PavingCollision")
	for child in body.get_children(): child.free()
	for row in geometry.get_meta("paving"):
		var shape=CollisionShape3D.new(); shape.shape=row.shape; shape.transform=row.transform; body.add_child(shape)
func tube(name: String,a: Vector3,b: Vector3,width=2.8,height=3.1,end_wall=false,floor_inset=0.,roof_inset=0.):
	var group=Node3D.new(); group.name=name; addition.add_child(group); group.position=(a+b)*.5; group.rotation.y=atan2(-(b-a).z,(b-a).x)
	var length=a.distance_to(b)
	# Keep the walls long enough to enclose each turn. Only one leg owns
	# the pavement in the intersection, including the public hall landing.
	box("Floor",Vector3(-floor_inset*.5,-.10,0),Vector3(length-floor_inset,.20,width),concrete,true,group)
	box("Roof",Vector3(-roof_inset*.5,height+.1,0),Vector3(length-roof_inset,.2,width+.3),concrete,true,group)
	for side in [-1,1]: box("Wall"+str(side),Vector3(0,height*.5,side*(width*.5+.075)),Vector3(length,height,.15),tile,true,group)
	if end_wall:
		box("End1",Vector3(length*.5+.075,height*.5,0),Vector3(.15,height,width),tile,true,group)
func service_connection():
	# The relocated station crosses the old northern sewer tail. Trim that
	# dead end and join the WEST bank to the concourse through an enclosed elbow.
	var sewer=map.get_node("Underground/SewerRefinement")
	sewer.get_node("NorthTunnelCap").position.z=Grades.NORTH_CAP
	var north_cut=AABB(Vector3(-4,-12,-150),Vector3(8,9,90.25))
	var portal_cut=AABB(Vector3(-5,BANK+.015,-57.1),Vector3(2.5,3.135,3.2))
	# Generated names contain process-global counters; cached cuts need stable keys
	# in both the standalone baker and the streamed production scene.
	for mesh in map.get_node("Underground").find_children("*","MeshInstance3D",true,false):
		if str(mesh.name).begins_with("@"): mesh.name="AuthoredCutPart"+str(mesh.get_index())
	for mesh in map.get_node("Underground").find_children("*","MeshInstance3D",true,false):
		var path=str(map.get_path_to(mesh))
		if path.contains("B10") or path.contains("Metro") or path.contains("DistantTrack") or str(mesh.name)=="NorthTunnelCap": continue
		cut(mesh,north_cut)
		if is_instance_valid(mesh): cut(mesh,portal_cut)
	# Remove both rendered pipe instances and their independent collision boxes
	# beyond the new cap; never leave an orphaned pipe across the station hall.
	var visual=sewer.get_node("ConnectedWallPipe"); var source=visual.multimesh; var poses=[]
	const FIRST_PIPE=-57.
	for i in source.instance_count:
		var pose=source.get_instance_transform(i)
		if (pose*source.mesh.get_aabb()).get_center().z>=FIRST_PIPE-.01: poses.append(pose)
	var multi=MultiMesh.new(); multi.transform_format=MultiMesh.TRANSFORM_3D; multi.mesh=source.mesh; multi.instance_count=poses.size()
	for i in poses.size(): multi.set_instance_transform(i,poses[i])
	visual.multimesh=multi
	for node in sewer.get_children():
		if node.has_meta("pipe_station") and node.get_meta("pipe_station")<FIRST_PIPE: node.free()
	# Cap both runs and seat the valve hubs on the pipe. Do this after
	# resolving the authored cut keys, which depend on kit child indices.
	var ends=Fittings.new()
	var steel=Color("514b48")
	for z in [FIRST_PIPE-1.,-32.,-22.,-16.]:
		var p=Vector3(2.78,BANK+1.45,z)
		ends.rod(p+Vector3.FORWARD*.014,p+Vector3.BACK*.014,.194,steel,Fittings.METAL,20)
	for z in [FIRST_PIPE,-39.]:
		var p=Vector3(2.51,BANK+1.45,z)
		ends.rod(p,p+Vector3.RIGHT*.23,.049,steel)
	ends.mount(sewer,"PipeClosures",1,0.)
	box("SouthSewerEnd",Vector3(0,-6.87639,59.9),Vector3(6.7,6.5,.25),tile)
	# The approach owns the corner roof and west wall; the gallery's
	# uncut wall closes the south end. Do not line the bend twice.
	tube("ServiceGallery",Vector3(-3.1,BANK,-55.5),Vector3(-31.4,BANK,-55.5),2.8,3.1,false,2.8,2.95)
	var curb=preload("res://scripts/campaign/huaiyin_sewer_layout.gd").OUTER
	box("SewerPortalThreshold",Vector3(-(3.1+curb)*.5,BANK-.1,-55.5),Vector3(3.1-curb,.2,2.8),concrete)
	# Bed the returns past X=-3.301 at the spring line and lap the
	# entire 3.20 m cut. An 8 mm reveal clears the gallery tile faces.
	for side in [-1,1]: box("SewerPortalJamb",Vector3(-2.91,BANK+1.50,-55.5+side*1.506),Vector3(.92,3.,.228),tile)
	box("SewerPortalLintel",Vector3(-2.91,BANK+3.1,-55.5),Vector3(.92,.2,3.24),concrete)
	tube("StairApproach",Vector3(-30,BANK,-54.1),Vector3(-30,BANK,-75.4),2.8,3.1,true)
	for node in addition.get_node("ServiceGallery").find_children("*","MeshInstance3D",true,false):
		if str(node.name).begins_with("Wall"): cut(node,AABB(Vector3(-31.4,BANK+.015,-57.2),Vector3(2.8,2.85,.6)))
	for node in addition.get_node("StairApproach").find_children("*","MeshInstance3D",true,false):
		if not str(node.name).begins_with("Wall"): continue
		cut(node,AABB(Vector3(-28.9,BANK+.015,-56.9),Vector3(.6,2.85,2.8)))
		if is_instance_valid(node): cut(node,AABB(Vector3(-28.9,BANK+.015,-75.4),Vector3(.6,2.85,2.8)))
	var run=12.0; var count=24; var start=-28.6; var rise=HALL-BANK
	for i in count:
		var top=BANK+rise*(i+1)/count; var x=start+run*(i+.5)/count
		box("ServiceStep"+str(i),Vector3(x,(BANK-.2+top)*.5,-74),Vector3(run/count,top-BANK+.2,2.8),tile)
		box("ServiceStairRoof"+str(i),Vector3(x,top+3.2,-74),Vector3(run/count,.2,3.1),concrete)
	for side in [-1,1]: box("ServiceStairWall"+str(side),Vector3(start+run*.5,(BANK+HALL+3.2)*.5,-74+side*1.475),Vector3(run,HALL+3.2-BANK,.15),concrete)
	for side in [-1,1]:
		var rail=box("StairHandrail"+str(side),Vector3(start+run*.5,(BANK+HALL)*.5+.95,-74+side*1.34),Vector3(sqrt(run*run+rise*rise),.065,.065),metal); rail.rotation.z=atan2(rise,run)
		for i in [0,6,12,18,24]:
			# Anchor in the flat tread, not halfway through the next riser.
			var x=start+run*i/count+(.075 if i==0 else -.075)
			var y=BANK+rise*maxi(i,1)/count
			var h=BANK+.95+(x-start)*rise/run-y
			box("RailPost",Vector3(x,y+h*.5,-74+side*1.34),Vector3(.045,h,.045),metal)
	var stairs=map.get_node("Underground/B10/Stairs")
	var hall_edge=(Frame.relative(map,stairs)*stairs.get_aabb()).position.x
	tube("ServiceLanding",Vector3(-16.6,HALL,-74),Vector3(HALL_WALL_X,HALL,-74),2.8,3.1,false,HALL_WALL_X-hall_edge)
	seat_landing(addition)
	var portal=AABB(Vector3(-14.3,HALL+.015,-75.4),Vector3(2.6,2.85,2.8))
	for station_root in [map.get_node("Underground/B10"),map.get_node("Underground/MetroEnclosure")]:
		for mesh in station_root.find_children("*","MeshInstance3D",true,false): cut(mesh,portal)
	for x in [-7,-17,-27]: light("ServiceLight"+str(x),Vector3(x,BANK+2.85,-55.5),10,BANK+3.1)
	light("ApproachLight",Vector3(-30,BANK+2.85,-66),10,BANK+3.1)
	# Center on the joint; the two rods land on consecutive coffers.
	light("StairLight",Vector3(-22.1,HALL+1.2,-74),9,BANK+rise*13.5/count+3.1,rise/count/.58)
	overhead_sign("ServiceSign","↑  地铁检修通道",Vector3(-4.1,BANK,-55.5))
	addition.get_node("ServiceSign").rotation.y=PI/2
	addition.get_node("ServiceSign").position.x+=.12
	var panel=box("ConcourseSignPanel",PORTAL_SIGN,Vector3(.08,.5,2.65),metal,false)
	for side in [-1,1]:
		box("Hanger"+str(side),Vector3(0,.45,side*.9),Vector3(.035,.4,.035),metal,false,panel)
	concourse_prints(panel)
	map.set_meta("metro_connector_path",PackedVector3Array([SEWER_PORT,Vector3(-4,BANK,-55.5),Vector3(-30,BANK,-55.5),Vector3(-30,BANK,-74),Vector3(-28.6,BANK,-74),Vector3(-16.6,HALL,-74),Vector3(-12.5,HALL,-74)]))
	map.set_meta("metro_maintenance_route",PackedVector3Array([Vector3(-12.5,HALL,-74),Vector3(-6,HALL,-74)]))

# The landing is straight along +X. Only its inner faces meet the opening:
# a closed box would lay its end cap over the imported tile and lintel.
# Older prepared maps have longer boxes; leave their floor and start fixed.
static func seat_landing(study: Node3D):
	var landing=study.get_node("ServiceLanding")
	var end_x=HALL_WALL_X-landing.position.x
	for key in ["Wall-1","Wall1","Roof"]:
		var part: MeshInstance3D=landing.get_node(key)
		var block=part.mesh as BoxMesh
		if not block: continue
		var size=block.size
		var start_x=part.position.x-size.x*.5
		size.x=end_x-start_x
		part.position.x=(start_x+end_x)*.5
		var skin=PlaneMesh.new()
		skin.material=block.material
		if key=="Roof":
			skin.size=Vector2(size.x,size.z)
			skin.center_offset=Vector3.DOWN*size.y*.5
			skin.flip_faces=true
		else:
			skin.orientation=PlaneMesh.FACE_Z
			skin.size=Vector2(size.x,size.y)
			skin.center_offset=Vector3.FORWARD*signf(part.position.z)*size.z*.5
			skin.flip_faces=part.position.z>0.
		part.mesh=skin
		if not is_equal_approx(size.x,block.size.x):
			var solid=BoxShape3D.new()
			solid.size=size
			part.get_node("Solid").get_child(0).shape=solid

static func concourse_prints(panel: MeshInstance3D):
	const Signs=preload("res://scripts/campaign/station_signs.gd")
	const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
	if not panel.material_override:
		panel.material_override=Wayfinding.finish(Wayfinding.INK)
		Wayfinding.enamel(panel,Vector3(0,-.2195,0),Vector3(.083,.0425,2.653),Wayfinding.GOLD)
	Signs.fit(panel,Signs.ACCESS,Vector3.RIGHT*.046,Vector2(2.5,.44),PI*.5).visibility_range_end=75.
	Signs.fit(panel,Signs.CONCOURSE,Vector3.LEFT*.046,Vector2(1.545,.446),-PI*.5).visibility_range_end=75.

func prepare_geometry():
	geometry=load(GEOMETRY_PATH)
func finish_geometry():
	assert(applied_cuts.size()==geometry.get_meta("cuts").size(),"All authored metro geometry patches must match the source scene")
	map.set_meta("metro_geometry_patches_applied",applied_cuts.size())
func build(world: Node3D):
	var started=Time.get_ticks_usec()
	map=world
	if map.has_meta("metro_layout_candidate"): return
	prepare_geometry()
	preload("res://scripts/campaign/huaiyin_laundry_layout.gd").apply(map)
	var station=map.get_node("Underground/B10"); var old_exit: Vector3=map.get_meta("metro_exit"); var old_hole: Rect2=map.get_meta("metro_entrance_hole")
	var retired_portal: Vector3=map.get_meta("metro_connector_path")[-2]
	var rotation=Basis(Vector3.UP,PI); var relocation=Transform3D(rotation,DESTINATION-rotation*old_exit)
	# Keep original asset materials; construction additions share these surfaces.
	var source=station.get_node("St")
	for i in source.mesh.get_surface_count():
		var mat=source.get_active_material(i)
		if mat.resource_name=="tile_tile": tile=mat.duplicate()
		if mat.resource_name=="ConcreteBare": concrete=mat.duplicate()
	for mat in [tile,concrete]:
		if mat is StandardMaterial3D: mat.uv1_triplanar=true; mat.uv1_world_triplanar=true; mat.uv1_scale=Vector3.ONE*.5
	metal=StandardMaterial3D.new(); metal.albedo_color=Color("596866"); metal.roughness=.68
	for path in ["Underground/B10","Underground/MetroEnclosure","Underground/DistantTrackTunnels"]:
		var node=map.get_node(path); node.transform=relocation*node.transform
		changes.append({"moved":path,"transform":str(node.transform)})
	for node in map.get_node("Underground").get_children():
		if str(node.name).begins_with("MetroPortal") or str(node.name)=="SewerMetroConnection": node.free()
	map.get_node("Ground/MetroEntranceLanding").free()
	addition=Node3D.new(); addition.name="MetroLayoutStudy"; map.get_node("Underground").add_child(addition)
	var closed_port=relocation*(retired_portal+Vector3(0,2.08,.38))
	box("RetiredTrackSidePortalInfill",closed_port,Vector3(3.15,4.4,.24),concrete)
	map.set_meta("metro_retired_track_portal",closed_port)
	if map.has_meta("metro_connection_outline"): map.remove_meta("metro_connection_outline")
	var hole_box=relocation*AABB(Vector3(old_hole.position.x,0,old_hole.position.y),Vector3(old_hole.size.x,1,old_hole.size.y)); var hole=rectangle(hole_box)
	ground_hole(hole)
	var paving=map.get_node("Ground/Sidewalks/SIDEWALK_3/ContinuousPaving").get_active_material(0)
	Shape.slab(addition,"OldEntranceInfill",old_hole.grow(.02),map.get_node("Ground/MetroEntrancePlaza/ContinuousPaving").get_active_material(0),-.15)
	# Keep the station yard below the approach and the public stairs open.
	for r in subtract(Rect2(-19.5,-74,16,15.54),hole): Shape.slab(addition,"StationForecourt",r,paving,-.15)
	entry_ramp(paving,hole)
	box("StationSignPanel",Vector3(-11,3.25,-60.3),Vector3(5.9,.65,.18),metal,false)
	label("StationName","槐荫里站  ·  北街入口",Vector3(-11,3.25,-60.195),34)
	for side in [-1,1]: box("EntryColumn"+str(side),Vector3(-11+side*2.8,1.45,-60.3),Vector3(.13,3.1,.13),metal)
	var glass=StandardMaterial3D.new(); glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; glass.albedo_color=Color(.57,.71,.70,.23); glass.roughness=.28; glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	box("EntranceGlassCanopy",Vector3(-11,3.6,-63.2),Vector3(6.2,.07,6),glass,false)
	for side in [-1,1]:
		box("CanopyBeam",Vector3(-11+side*3,3.6,-63.2),Vector3(.09,.12,6),metal,false)
		box("CanopyRearPost",Vector3(-11+side*2.8,1.65,-65.9),Vector3(.13,3.6,.13),metal)
	for z in [-60.3,-63.2,-66.1]: box("CanopyCrossbeam",Vector3(-11,3.6,z),Vector3(6.2,.1,.09),metal,false)
	light("EntranceLamp",Vector3(-11,2.8,-62),7)
	for key in ["metro_exit","metro_platform_port","metro_tunnel_port"]: map.set_meta(key,relocation*map.get_meta(key))
	var entry=map.get_node("Entrances/M")
	var old_lamp=entry.position+Vector3.UP*.6
	for node in map.get_node("Underground").get_children():
		if node is OmniLight3D and node.position.distance_to(old_lamp)<.01: node.position=Vector3(11,HALL-1.7,-74)
	entry.position=Vector3(-6,HALL+1.8,-74)
	entry.set_meta("surface_position",DESTINATION+Vector3(0,.2,1.2))
	entry.set_meta("tunnel_position",Vector3(-6,HALL+.08,-74))
	map.set_meta("metro_entrance_hole",hole)
	var holes=map.get_meta("surface_openings").duplicate(); holes.erase(old_hole); holes.append(hole); map.set_meta("surface_openings",holes)
	# Tunnel darkness is authored in world X. Reflection requires the matching endpoint.
	var tunnel_meshes={}; var tunnel_materials={}
	for mesh in map.get_node("Underground/DistantTrackTunnels").find_children("*","MeshInstance3D",true,false):
		var tunnel_source=mesh.mesh
		if tunnel_meshes.has(tunnel_source): mesh.mesh=tunnel_meshes[tunnel_source]; continue
		var revised: Mesh
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if mat is ShaderMaterial and mat.shader.resource_path.ends_with("tunnel_fade.gdshader"):
				if not revised: revised=tunnel_source.duplicate()
				if not tunnel_materials.has(mat):
					var clone=mat.duplicate(); clone.set_shader_parameter("entry_world_x",relocation.origin.x-float(mat.get_shader_parameter("entry_world_x"))); tunnel_materials[mat]=clone
				if revised is PrimitiveMesh: revised.material=tunnel_materials[mat]
				else: revised.surface_set_material(i,tunnel_materials[mat])
		if revised: tunnel_meshes[tunnel_source]=revised; mesh.mesh=revised
	service_connection()
	close_track_return()
	# St_03 and the outer roof otherwise share a face within 0.12 mm.
	map.get_node("Underground/MetroEnclosure/ConcourseRoof").position.y-=.014
	light("ConcourseLamp",Vector3(-6,HALL+3,-74),10,HALL_SOFFIT)
	var slope=(PLATFORM_SOFFIT+1.41028)/3.534
	light("PublicStairLamp",Vector3(5.65,-5.5,-74),9,PLATFORM_SOFFIT+slope*(5.65-6.369),slope)
	for x in [28,44,60]: light("PlatformLamp"+str(x),Vector3(x,-5.6,-74.2),12,PLATFORM_SOFFIT)
	map.set_meta("metro_connection_kind","enclosed_staff_concourse_access")
	finish_geometry()
	Grades.apply(map)
	# The four skins are paper thin. Recess a non-walkable bed inside the
	# platform lip. Sample the same world-aligned finish through subpixel
	# cracks between independently transformed panels at the 3 km origin.
	box("PlatformBed",Vector3(41.1,Grades.FLOOR-.105,-74.5),Vector3(59.2,.18,8.6),source.get_active_material(0),false)
	map.set_meta("metro_layout_revision",REVISION)
	map.set_meta("metro_layout_build_ms",(Time.get_ticks_usec()-started)/1000.0)
	map.set_meta("metro_layout_candidate",{"relocation":relocation,"hole":hole,"changes":changes})
func close_track_return():
	# The former access cut through two perpendicular walls. After relocation
	# the lintel opened onto the underside of the city. Infill behind it,
	# outside both the 1.20 m service ramp and the rail envelope.
	var end=map.get_node("Underground/MetroEnclosure/WestAccessLintel") as MeshInstance3D
	var cap: AABB=(map.global_transform.affine_inverse()*end.global_transform)*end.get_aabb()
	var lip=cap.end.x
	var z=cap.end.z-.94
	var floor_y=-10.08
	var height=cap.position.y-floor_y
	box("ServiceReturn",Vector3(lip+.09,-8.6,z),Vector3(.22,6.16,2.07),concrete)
	# The narrow vertical cut in the first tunnel section also shows sky
	# from a carriage window. Back it on the outside of the original wall.
	box("ServiceLiner",Vector3(lip+8.32,-8.26,-78.0),Vector3(16.83,6.91,.18),concrete)
	# Looking back up the grade used to reveal the sky under the landing.
	box("Apron",Vector3(lip-.18,-11.02,-77.35),Vector3(.46,1.58,2.40),concrete,false)
	var frame=metal.duplicate()
	frame.roughness=.53; frame.albedo_color=Color("67736c")
	frame.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
	frame.uv1_triplanar=true; frame.uv1_scale=Vector3.ONE*2
	var center=Vector3(lip-.047,floor_y+height*.47,z)
	box("ExtractorRim",center,Vector3(.09,height*.90,1.57),frame,false)
	var plate=MeshInstance3D.new()
	plate.name="ServiceAirIntake"
	var face=QuadMesh.new(); face.size=Vector2(1.51,height*.865)
	var grille=StandardMaterial3D.new()
	grille.albedo_texture=preload("res://assets/fieldwork/extractor.png")
	grille.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	grille.roughness=.69; grille.metallic=.18
	face.material=grille; plate.mesh=face
	addition.add_child(plate)
	plate.position=center+Vector3.LEFT*.048; plate.rotation.y=-PI*.5
	var hood=Vector3(lip-.19,cap.position.y+.085,z)
	var glass=StandardMaterial3D.new()
	glass.albedo_color=Color("c6b795"); glass.emission_enabled=true
	glass.emission=Color("ffdea1"); glass.emission_energy_multiplier=2.2
	box("ExtractorShade",hood,Vector3(.32,.12,.67),frame,false)
	box("ExtractorLamp",hood+Vector3.DOWN*.072,Vector3(.207,.038,.54),glass,false)
	var bulb=OmniLight3D.new(); bulb.name="ExtractorLight"
	bulb.position=hood+Vector3(-.29,-.46,0); bulb.omni_range=3.75
	bulb.light_color=Color("ffdfac"); bulb.light_energy=1.45
	bulb.distance_fade_enabled=true; bulb.distance_fade_begin=24; bulb.distance_fade_length=12
	addition.add_child(bulb)
	# Reflectors at the edge of the service ledge give the black bore depth.
	var strip=glass.duplicate()
	strip.emission=Color("ce8741"); strip.emission_energy_multiplier=.57
	for i in 4:
		var foot=Vector3(lip+1.4+i*4.08,-9.42,-78.28)
		box("ShaftBracket"+str(i),foot,Vector3(.24,.13,.09),frame,false)
		box("ShaftMarker"+str(i),foot+Vector3.FORWARD*.05,Vector3(.16,.052,.018),strip,false)

func entry_ramp(material: Material,hole: Rect2):
	# The cut includes a 15 cm margin beyond the last tread. Start on that
	# tread, not on the cut, and replace the strip that used to bury the ramp.
	const WALK=Paving.WALK
	const STREET=-58.46
	var x0=hole.position.x; var x1=hole.end.x; var start=hole.end.y-.15
	var ramp=Paving.new()
	ramp.along_z(x0,x1,start,STREET,Paving.BASE,WALK)
	var yard=lerpf(start,STREET,inverse_lerp(Paving.BASE,WALK,-.15))
	var left=Vector3(x0,-.15,yard); var right=Vector3(x1,-.15,yard)
	var west=Vector3(-19.5,WALK,-60.9); var east=Vector3(-3.5,WALK,-60.9)
	ramp.quad(west,left,Vector3(x0,WALK,STREET),Vector3(west.x,WALK,STREET))
	ramp.quad(east,Vector3(east.x,WALK,STREET),Vector3(x1,WALK,STREET),right)
	ramp.triangle(Vector3(west.x,-.15,-63.4),left,west)
	ramp.triangle(right,Vector3(east.x,-.15,-63.4),east)
	ramp.build(addition,"StreetToStairRamp",material)

	var path=map.get_node("Ground/Walkways/PATH_2")
	var original=path.get_node("ContinuousPaving")
	var bounds=Frame.relative(map,original)*original.get_aabb()
	original.free()
	var runs=subtract(Rect2(bounds.position.x,west.z,bounds.size.x,STREET-west.z),Rect2(west.x,west.z,east.x-west.x,STREET-west.z))
	# The north manhole is part of this same walk. Preserve the opening in
	# both the visible surface and its collision even with the cover removed.
	for opening in map.get_meta("surface_openings"):
		var pieces=[]
		for run in runs: pieces.append_array(subtract(run,opening))
		runs=pieces
	var walk=Paving.new()
	for run in runs: walk.along_z(run.position.x,run.end.x,run.position.y,run.end.y,WALK,WALK)
	walk.build(path,"ContinuousPaving",material)
static func apply(world: Node3D):
	if world.get_meta("layout_revision","")!="huaiyin-v6": return
	new().build(world)
static func prepare_navigation(world: Node3D):
	if world.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=world.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
