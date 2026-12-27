extends RefCounted
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const ROOMS=[Vector3(-4.6,3.86,.85),Vector3(2.5,3.86,-3.6),Vector3(.9,3.86,3.85)]
const SPAWNS=[Vector3(-4.6,3.86,.85),Vector3(1.7,3.86,-3.6),Vector3(.9,3.86,3.85),Vector3(-3.8,3.86,.85),Vector3(2.5,3.86,-3.6),Vector3(1.7,3.86,3.85),Vector3(-4.6,3.86,1.65),Vector3(1.7,3.86,-2.8)]
const REFUGE=[Vector3(-1.3,.57,-2.75),Vector3(-1.3,.57,-3.25),Vector3(-.55,.57,-2.75),Vector3(-.55,.57,-3.25),Vector3(-.55,.57,-3.8),Vector3(-.55,.57,-4.35),Vector3(-.55,.57,-4.9),Vector3(-1.05,.57,-5.0)]
static func prepare(map: Node3D):
	if map.has_meta("shared_home_prepared"): return
	prepare_anchors(map)
	var plan=geometry_inputs(map); var result={}
	geometry_job(plan,result)
	commit_geometry(map,result.surfaces)

static func prepare_async(map: Node3D,loading,ticket: int) -> bool:
	if map.has_meta("shared_home_prepared"): return true
	prepare_anchors(map)
	var result={}
	var task=WorkerThreadPool.add_task(geometry_job.bind(geometry_inputs(map),result),false,"Home geometry preparation")
	while not WorkerThreadPool.is_task_completed(task): await loading.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if ticket!=loading.generation or not is_instance_valid(map): return false
	commit_geometry(map,result.surfaces)
	return true

static func prepare_anchors(map: Node3D):
	map.set_meta("shared_home_prepared",true)
	var home=map.get_node("Buildings/HouseA")
	var spawns=home.get_node("Spawns"); var bath=home.get_node("Gameplay/BathroomSpawns")
	for room in [1,2]:
		var bed=map.get_node("Buildings/A02/bed_0"+str(room+1)) as MeshInstance3D
		var area=home.get_node("Gameplay/Interact_bed").duplicate() as Area3D
		area.name="Interact_bed_room_"+str(room); home.get_node("Gameplay").add_child(area)
		var box=bed.global_transform*bed.mesh.get_aabb()
		area.global_position=box.get_center(); area.set_meta("campaign_target","bed_room_"+str(room)); area.set_meta("title","卧室 %s · 休息"%(room+1)); area.set_meta("approach",SPAWNS[room])
	for i in 8:
		var spawn=spawns.get_node_or_null("Slot"+str(i))
		if not spawn: spawn=Marker3D.new(); spawn.name="Slot"+str(i); spawns.add_child(spawn)
		spawn.position=SPAWNS[i]
		var safe=bath.get_node_or_null("Slot"+str(i))
		if not safe: safe=Marker3D.new(); safe.name="Slot"+str(i); bath.add_child(safe)
		safe.position=REFUGE[i]
static func geometry_inputs(map: Node3D) -> Array:
	var result=[]
	var rail=map.get_node("Buildings/A02/railing_ladders_01")
	var floor_y=(Frame.relative(map,rail)*rail.mesh.get_aabb()).position.y
	for key in ["railing_ladders_01","Home_010"]:
		var node=map.get_node("Buildings/A02/"+key)
		var pose=Frame.relative(map,node); var bounds=pose*node.mesh.get_aabb(); var surfaces=[]
		for s in node.mesh.get_surface_count(): surfaces.append(node.mesh.surface_get_arrays(s))
		result.append({"pose":pose,"floor":floor_y,"height":bounds.size.y if key=="railing_ladders_01" else bounds.end.y-floor_y,"surfaces":surfaces,"all":key=="railing_ladders_01"})
	return result

static func geometry_job(inputs: Array,result: Dictionary):
	var planned=[]
	for row in inputs:
		var inverse: Transform3D=row.pose.affine_inverse()
		var surfaces=[]
		for arrays in row.surfaces:
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
			for i in vertices.size():
				var at: Vector3=row.pose*vertices[i]
				if row.all or at.y>row.floor: at.y=row.floor+(at.y-row.floor)*(.65/row.height)
				vertices[i]=inverse*at
			var transformed=arrays.duplicate()
			transformed[Mesh.ARRAY_VERTEX]=vertices; surfaces.append(transformed)
		planned.append(surfaces)
	result.surfaces=planned

static func commit_geometry(map: Node3D,surfaces: Array):
	var keys=["railing_ladders_01","Home_010"]
	for i in keys.size():
		var node=map.get_node("Buildings/A02/"+keys[i]); var repaired=ArrayMesh.new()
		for s in surfaces[i].size():
			var source=ArrayMesh.new(); source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces[i][s])
			var tool=SurfaceTool.new(); tool.create_from(source,0); tool.generate_normals(); tool.set_material(node.get_active_material(s)); tool.commit(repaired)
		node.mesh=repaired
		for body in node.find_children("*","StaticBody3D",true,false): body.free()
		node.create_trimesh_collision()
		if i==0: node.set_meta("jumpable_height",.65)
static func decorate_second_home(map: Node3D):
	if map.has_meta("single_house"): return
	map.set_meta("single_house",true)
	map.set_meta("decorative_house_revision",1)
	# Retain the ground and pond, which are separate landscape assets in the source House.
	var source=map.get_node("Buildings/A03")
	var garden=Node3D.new(); garden.name="SharedCourtyard"; map.get_node("Ground").add_child(garden)
	for key in ["grass_soil","Rocks","Water"]:
		var landscape=source.get_node_or_null(key)
		if landscape: landscape.reparent(garden,true)
	var old=map.get_node("Buildings/HouseB")
	# The migration moved original door leaves and fridge panels into HouseB.
	# Return only source meshes, leaving added gameplay props and anchors behind.
	var parts=Node3D.new(); parts.name="RestoredSourceParts"; source.add_child(parts)
	for mesh in old.find_children("*","MeshInstance3D",true,false):
		if mesh.has_meta("source_node"): mesh.reparent(parts,true)
	# Keep the original floorboard over the retired shaft as a fixed, solid floor.
	var cover=map.get_node("AccessShafts/A03_Bathroom/CoverHinge")
	cover.reparent(source,true)
	make_decoration(source)
	source.set_meta("decorative_only",true)
	var bounds: AABB=old.get_meta("home_bounds")
	var a=map.to_local(old.to_global(bounds.position)); var b=map.to_local(old.to_global(bounds.end))
	var region=map.get_node("Navigation"); var nav=region.navigation_mesh.duplicate(); var vertices=nav.vertices; var polygons=[]
	var footprint=Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z))
	for i in nav.get_polygon_count():
		var polygon=nav.get_polygon(i); var center=Vector3.ZERO
		for index in polygon: center+=vertices[index]/polygon.size()
		# NPC routes must not use the closed decorative interior on either floor.
		if footprint.has_point(Vector2(center.x,center.z)) and center.y>=0: continue
		polygons.append(polygon)
	nav.clear_polygons()
	for polygon in polygons:
		var area=Vector3.ZERO
		for i in range(1,polygon.size()-1): area+=(vertices[polygon[i]]-vertices[polygon[0]]).cross(vertices[polygon[i+1]]-vertices[polygon[0]])
		if area.length()>.001: nav.add_polygon(polygon)
	region.navigation_mesh=nav
	old.free()
	for link in map.find_children("*","NavigationLink3D",true,false):
		if "HouseB" in str(link.name) or "A03" in str(link.name): link.enabled=false
	for path in ["Entrances/A03_Bathroom","AccessShafts/A03_Bathroom"]:
		var node=map.get_node_or_null(path)
		if node: node.free()
	if map.has_meta("metro_layout_revision"):
		preload("res://scripts/campaign/huaiyin_underground_grades.gd").close_house_b_shaft(map)
static func make_decoration(node: Node):
	for child in node.get_children():
		if child is Area3D or child is Marker3D or child is AnimationPlayer or child is NavigationLink3D or child is NavigationRegion3D:
			child.free()
		else: make_decoration(child)
	node.set_script(null)
	for group in node.get_groups(): node.remove_from_group(group)
	for key in node.get_meta_list():
		if key not in [&"source_node",&"source_asset"]: node.remove_meta(key)
	if node is CollisionObject3D:
		node.input_ray_pickable=false
		node.collision_layer=1; node.collision_mask=2
static func migrate(data: Dictionary):
	if data.get("shared_home_revision",0)==1: return
	data.shared_home_revision=1
	for line in data.get("dialogue_log",[]):
		if not line.has("id"):
			data["dialogue_serial"]=int(data.get("dialogue_serial",0))+1; line.id=data.dialogue_serial
		else: data.dialogue_serial=maxi(int(data.get("dialogue_serial",0)),int(line.id))
	for order in data.get("phone_orders",[]): order.house="HouseA"
	var flags=data.get("house_flags",{}).get("HouseB",{})
	var stocks=[preload("res://scripts/campaign/fridge_storage.gd").contents(flags),preload("res://scripts/campaign/emergency_storage.gd").contents(flags)]
	for key in data.flags.get("cabinets",{}).keys():
		if str(key).begins_with("HouseB:"):
			if not str(key).ends_with("bath_storage"): stocks.append(preload("res://scripts/campaign/emergency_storage.gd").contents(data.flags.cabinets[key]))
			data.flags.cabinets.erase(key)
	for stock in stocks:
		for item in stock: data.supplies[item]=int(data.supplies.get(item,0))+int(stock[item])
	if data.has("house_flags"): data.house_flags.erase("HouseB")
	for key in data.get("cameras",{}).keys():
		if str(key).begins_with("b_"): data.cameras.erase(key); data.supplies.camera=int(data.supplies.get("camera",0))+1
	if data.get("spiderbot",{}).get("house","")=="HouseB": data.spiderbot.house="HouseA"; data.spiderbot.packed=true
