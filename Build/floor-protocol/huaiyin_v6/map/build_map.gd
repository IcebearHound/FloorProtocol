extends SceneTree
## Offline authoring from indexed assets; functional openings are derived non-destructively.
const OUTPUT := "res://huaiyin_v6/map/huaiyin_map.tscn"
const BLOCK_SCALE := 0.27
const ROAD_WIDTH := 6.0
const METRO_BASE := -0.16 - 11.31328
const BELOW := METRO_BASE + 1.39689
var source_map: Dictionary
var catalog: Dictionary
var sources: Dictionary = {}
var prefabs: Dictionary = {}
var audit: Dictionary = {"excluded_environment": {}, "preserved_meshes": {}, "buildings": [], "colliders": 0}
var world: Node3D
var ground: Node3D
var compound_access: RefCounted
var landscape: RefCounted
var underground: Node3D
var poi: Node3D
var shapes: Dictionary = {}
var metro_hole := Rect2()
var metro_root: Node3D
var metro_port := Vector3.ZERO
var metro_exit := Vector3.ZERO
var subway_offsets: Array[float] = []
var revision: RefCounted

func bounds_of(current: Node3D) -> AABB:
	var result := AABB()
	var started := false
	for mesh: MeshInstance3D in current.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = current.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()
		result = result.merge(box) if started else box
		started = true
	return result

func _initialize() -> void:
	call_deferred("run")

func node(parent: Node, title: String) -> Node3D:
	var result := Node3D.new()
	result.name = title.validate_node_name()
	parent.add_child(result)
	return result

func axis(value: float, cuts: Array) -> float:
	var result := value * BLOCK_SCALE
	for cut: Vector2 in cuts:
		result -= clampf(value - cut.x, 0.0, cut.y - cut.x) * (BLOCK_SCALE - ROAD_WIDTH / (cut.y - cut.x))
	return result

func point(x: float, y: float, elevation: float = 0.0) -> Vector3:
	return Vector3(axis(x, [Vector2(416, 494), Vector2(1041, 1119)]) - axis(825, [Vector2(416, 494), Vector2(1041, 1119)]), elevation, axis(y, [Vector2(317, 393), Vector2(842, 918)]) - axis(615, [Vector2(317, 393), Vector2(842, 918)]))

func street_axis(value: float, low: float, high: float, start: float, finish: float) -> float:
	if value<=low: return value+start-low
	if value>=high: return value+finish-high
	return remap(value,low,high,start,finish)

func street_point(x: float, y: float, elevation: float = 0.0) -> Vector3:
	# Move the streets to the fence, preserving carriageway and sidewalk widths.
	var p := point(x,y,elevation)
	var rect: Rect2 = revision.compound
	p.x = street_axis(p.x,-86.94,55.89,rect.position.x,rect.end.x)
	p.z = street_axis(p.z,-57.51,58.86,rect.position.y,rect.end.y)
	if revision.outer_blocks and revision.outer_blocks.district_extent.size!=Vector2.ZERO:
		var limits: Rect2 = revision.outer_blocks.district_extent.grow(4.0)
		p.x = clampf(p.x,limits.position.x,limits.end.x)
		p.z = clampf(p.z,limits.position.y,limits.end.y)
	return p

func own_tree(current: Node, owner: Node) -> void:
	if current != owner and not current.scene_file_path.is_empty():
		current.owner = owner
		return
	for child: Node in current.get_children():
		child.owner = owner
		own_tree(child, owner)

func save_scene(current: Node3D, path: String) -> void:
	own_tree(current, current)
	var packed := PackedScene.new()
	assert(packed.pack(current) == OK)
	var staging := path.get_base_dir()+"/pending_"+str(Time.get_ticks_usec())+"."+path.get_extension()
	var error := ResourceSaver.save(packed, staging, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		for attempt: int in 8:
			error = DirAccess.rename_absolute(staging,path)
			if error == OK: break
			OS.delay_msec(150)
	if error != OK:
		push_error("Scene save failed: "+path+" ("+str(error)+")")
		quit(1)
		return

func collision_for(mesh: MeshInstance3D) -> void:
	if not mesh.mesh or not mesh.visible:
		return
	var body := StaticBody3D.new()
	body.name = "AssetCollision"
	var shape := CollisionShape3D.new()
	var id := mesh.mesh.get_instance_id()
	if not mesh.transform.basis.get_scale().is_equal_approx(Vector3.ONE) or mesh.transform.basis.determinant()<0:
		# Godot kinematic sweeps do not support mirrored concave-body scales.
		# Bake the identical triangles into the parent frame and fix winding.
		var faces := mesh.mesh.get_faces()
		for i: int in faces.size(): faces[i] = mesh.transform*faces[i]
		if mesh.transform.basis.determinant()<0:
			for i: int in range(0,faces.size(),3):
				var swap := faces[i+1]
				faces[i+1] = faces[i+2]
				faces[i+2] = swap
		var baked := ConcavePolygonShape3D.new()
		baked.set_faces(faces)
		baked.backface_collision = true
		shape.shape = baked
		body.transform = mesh.transform.affine_inverse()
	else:
		if not shapes.has(id): shapes[id] = mesh.mesh.create_trimesh_shape()
		shape.shape = shapes[id]
		if shape.shape is ConcavePolygonShape3D: shape.shape.backface_collision = true
	body.add_child(shape)
	mesh.add_child(body)
	audit.colliders += 1

func prepare_source(key: String) -> Node3D:
	var result := (load(catalog[key]) as PackedScene).instantiate() as Node3D
	root.add_child(result)
	# Repair only known stale source bindings, using original package textures.
	var bindings: Dictionary = {}
	var gate_materials: Dictionary = {}
	if key == "store":
		bindings = {"Food_shelf_04": "Food_shelf_04.png", "Parking_lot": "Parking_lot.png", "icecream_popsicles": "ice_cream_popsicles.png"}
	elif key == "diner":
		bindings = {"Fryer": "Fryer.png"}
	elif key == "house":
		bindings = {"Gadgets": "Gadgets.png.png", "Ladder_01":"Ladder_01.png", "Wood_15":"WoodFine_02.jpg"}
	for mesh: MeshInstance3D in result.find_children("*", "MeshInstance3D", true, false):
		for i: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i) as StandardMaterial3D
			if material and key.begins_with("downtown/"):
				var pbr := material.duplicate() as StandardMaterial3D
				# Downtown vertex colors are masks, not literal red paint.
				pbr.vertex_color_use_as_albedo = false
				mesh.set_surface_override_material(i,pbr)
			if material and bindings.has(material.resource_name):
				var fixed := material.duplicate() as StandardMaterial3D
				fixed.albedo_texture = load("res://huaiyin_v6/assets/" + key + "/" + bindings[material.resource_name])
				mesh.set_surface_override_material(i, fixed)
			if key == "house":
				var fixed := (mesh.get_active_material(i).duplicate() if mesh.get_active_material(i) else StandardMaterial3D.new()) as StandardMaterial3D
				var title := str(mesh.name)
				fixed.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				if title == "bathtub" or (material and material.resource_name=="White"):
					fixed.resource_name = "RestoredPorcelain"
					fixed.albedo_texture = load("res://huaiyin_v6/assets/house/Plastic_06.jpg")
					fixed.albedo_color = Color("ebe9df")
					fixed.metallic = 0.0
					fixed.roughness = 0.22
					fixed.vertex_color_use_as_albedo = false
				elif title.begins_with("Manija_Washbasin"):
					fixed.resource_name = "RestoredTapMetal"
					fixed.albedo_texture = load("res://huaiyin_v6/assets/house/Metal_01.jpg")
					fixed.metallic = 0.8
					fixed.roughness = 0.24
				elif material and material.resource_name in ["Hygiene","Flower_Table","Flowers","Wood_15","Plastic_06"]:
					fixed.vertex_color_use_as_albedo = false
					fixed.albedo_color = Color.WHITE
					fixed.metallic = 0.0
					fixed.roughness = 0.36 if material.resource_name=="Plastic_06" else 0.72
				mesh.set_surface_override_material(i,fixed)
			if material and key == "gatehouse":
				if gate_materials.has(material.resource_name):
					mesh.set_surface_override_material(i,gate_materials[material.resource_name])
					continue
				var restored := load("res://huaiyin_v6/map/gate_materials.gd").restore(material) as StandardMaterial3D
				var native_textures := {"Material #28":"3d66Model-790846-files-6.JPG","Material #27":"3d66Model-790846-files-7.jpg"}
				if native_textures.has(material.resource_name):
					var original_uv := ShaderMaterial.new()
					original_uv.resource_name = material.resource_name
					original_uv.shader = load("res://huaiyin_v6/map/gatehouse_original_uv.gdshader")
					original_uv.set_shader_parameter("source_texture",load("res://huaiyin_v6/assets/gatehouse/"+native_textures[material.resource_name]))
					original_uv.set_shader_parameter("uv_tiling",Vector2(1,2) if material.resource_name=="Material #28" else Vector2(0.4,0.4))
					original_uv.set_shader_parameter("max_w_angle",90.0 if material.resource_name=="Material #28" else 0.0)
					gate_materials[material.resource_name] = original_uv
					mesh.set_surface_override_material(i,original_uv)
					continue
				if material.resource_name == "Mat3d66-790846-9-9748":
					restored.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					restored.albedo_color.a = 0.55
					restored.roughness = 0.78
				mesh.set_surface_override_material(i,restored)
				gate_materials[material.resource_name] = restored
	return result

func mesh_copy(original: MeshInstance3D, parent: Node, transform: Transform3D, solid: bool = true) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = str(original.name).validate_node_name()
	result.mesh = original.mesh
	result.material_override = original.material_override
	for i: int in original.mesh.get_surface_count():
		result.set_surface_override_material(i, original.get_surface_override_material(i))
	result.transform = transform
	result.set_meta("source_node", str(original.name))
	if (transform*original.mesh.get_aabb()).size.length() < 0.35:
		result.visibility_range_end = 85.0
	parent.add_child(result)
	if solid:
		collision_for(result)
	return result

func piece(key: String, name_hint: String, parent: Node3D, at: Vector3, angle: float = 0.0, factor: float = 1.0, solid: bool = true) -> Node3D:
	var source: Node3D = sources[key]
	var original := source.find_child(name_hint, true, false) as MeshInstance3D
	assert(original != null, "Missing original asset node: " + key + "/" + name_hint)
	var bounds: AABB = original.global_transform * original.mesh.get_aabb()
	var offset := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var transform := Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * factor), at) * Transform3D(Basis.IDENTITY, -offset) * original.global_transform
	return mesh_copy(original, parent, transform, solid)

func keep_mesh(key: String, mesh: MeshInstance3D) -> String:
	var name_lower := str(mesh.name).to_lower()
	var bounds: AABB = mesh.global_transform * mesh.mesh.get_aabb()
	var center := bounds.get_center()
	if key == "house":
		# The author's furnished home and its complete garden occupy this lot.
		# Other houses, roads and the neighborhood backdrop are separate scenery.
		if center.x < -7.7 or center.x > 12.95 or center.z < -28 or center.z > 14.5:
			return "neighbourhood_outside_furnished_house_lot"
		if bounds.size.x > 45 or bounds.size.z > 45:
			return "demo_neighbourhood_ground"
	if key=="trailer":
		if name_lower.begins_with("terrain") or name_lower.begins_with("background"):
			return "demo_terrain_and_background"
		if name_lower.begins_with("cable") and bounds.size.length()>20:
			return "offsite_utility_cables"
		if center.x < -17 or center.x > 58 or center.z < -15 or center.z > 53:
			return "distant_roadside_environment"
	if name_lower.contains("collision"):
		return "source_collision_helper_replaced_with_exact_mesh_collision"
	if key == "power" and name_lower == "plane":
		return "demo_ground"
	if key == "gatehouse" and str(mesh.name) in ["Game_Obj3d66-790846-23-278", "Game_Obj3d66-790846-25-332", "Game_Obj3d66-790846-24-932"]:
		return "demo_road_and_ground"
	if key == "abandoned":
		if bounds.size.x > 70 or bounds.size.z > 65 or center.x < -66 or center.x > -12 or center.z < -153 or center.z > -103:
			return "distant_neighbourhood_and_demo_road"
		if name_lower.begins_with("carretera") or name_lower.begins_with("fondo"):
			return "demo_road_or_background"
	if key == "gas":
		for prefix: String in ["background", "ground", "road", "trees", "bushs"]:
			if name_lower.begins_with(prefix):
				return "demo_landscape"
	if key == "diner":
		for prefix: String in ["background", "grass", "trees", "bush", "fence", "asphalt_02"]:
			if name_lower.begins_with(prefix):
				return "demo_landscape"
	if key == "laundry":
		for prefix: String in ["background", "terrain", "sidewalk", "trees", "grove", "building", "lines"]:
			if name_lower.begins_with(prefix):
				return "demo_neighbourhood"
		if center.x < -16 or center.x > 16 or center.z < -40 or center.z > 6:
			return "distant_streetscape"
	if key == "store":
		if str(mesh.name) in ["Crosswalk","Post_light_03"]:
			return "demo_street_crossing_and_remote_lights"
		for prefix: String in ["background", "grass_", "trees", "asphalt"]:
			if name_lower.begins_with(prefix):
				return "demo_landscape"
		if bounds.size.x > 45 or bounds.size.z > 45:
			return "distant_street_lights"
	if key == "pizza":
		# The authored pizza interior belongs to building_01_001; other blocks are backdrop.
		if str(mesh.name) == "building_01_001":
			return ""
		if name_lower.begins_with("building") or name_lower.begins_with("road"):
			return "neighbouring_background_buildings_and_roads"
		if center.x < -39 or center.x > -10 or center.z < -30 or center.z > -11:
			return "distant_streetscape"
	return ""

func make_prefab(key: String, floor_height: float = 0.0, uniform_scale: float = 1.0) -> void:
	var source: Node3D = sources[key]
	var result := node(root, key.replace("/", "_"))
	var included: Array[MeshInstance3D] = []
	var excluded: Array = []
	var bounds := AABB()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var reason := keep_mesh(key, mesh)
		if not reason.is_empty():
			excluded.append({"node": str(mesh.name), "reason": reason})
			continue
		var box: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		bounds = box if included.is_empty() else bounds.merge(box)
		included.append(mesh)
	var offset := Vector3(bounds.get_center().x, floor_height, bounds.get_center().z)
	var transform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * uniform_scale), -offset * uniform_scale)
	for mesh in included:
		mesh_copy(mesh, result, transform * mesh.global_transform)
	if key == "house": revision.house_prefab(result,offset)
	result.set_meta("asset_key", key)
	result.set_meta("source_scene", catalog[key])
	result.set_meta("kept_mesh_count", included.size())
	result.set_meta("original_materials", true)
	result.set_meta("source_floor", floor_height)
	audit.excluded_environment[key] = excluded
	audit.preserved_meshes[key] = included.size()
	var path := "res://huaiyin_v6/map/prefabs/" + key.replace("/", "_") + ".scn"
	save_scene(result, path)
	prefabs[key] = load(path)
	result.free()

func place(key: String, parent: Node3D, title: String, at: Vector3, angle: float = 0.0) -> Node3D:
	var result := (prefabs[key] as PackedScene).instantiate() as Node3D
	result.name = title.validate_node_name()
	parent.add_child(result)
	result.position = at
	result.rotation.y = angle
	return result

func asset(key: String, parent: Node3D, at: Vector3, size: Vector3 = Vector3.ONE, angle: float = 0.0) -> Node3D:
	var result := (prefabs[key] as PackedScene).instantiate() as Node3D
	parent.add_child(result)
	result.position = at
	result.rotation.y = angle
	result.scale = size
	return result

func strip(parent: Node3D, a: Vector3, b: Vector3, width: float, key: String = "downtown/Sidewalk_NoCurb_3m", module_size: float = 3.0) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var count := ceili(length / module_size)
	var direction := b - a
	var angle := -atan2(direction.z, direction.x)
	for i: int in count:
		var center := a.lerp(b, (i + 0.5) / count)
		asset(key, parent, center, Vector3(length / count / module_size, 1.0, width / module_size), angle)

func on_road(p: Vector3, margin: float = 0.0) -> bool:
	for road: Dictionary in source_map.ground.roads:
		var box: Dictionary = road.carriageway
		var a := street_point(box.x, box.y)
		var b := street_point(box.x + box.width, box.y + box.height)
		if p.x > a.x - margin and p.x < b.x + margin and p.z > a.z - margin and p.z < b.z + margin:
			return true
	return false

func build_ground() -> void:
	ground = node(world, "Ground")
	var road_bounds: Array[Rect2] = []
	for road: Dictionary in source_map.ground.roads:
		var box: Dictionary = road.carriageway
		var a := street_point(box.x,box.y)
		var z := street_point(box.x+box.width,box.y+box.height)
		road_bounds.append(Rect2(Vector2(a.x,a.z),Vector2(z.x-a.x,z.z-a.z)))
	world.set_meta("road_bounds",road_bounds)
	var roads := node(ground, "Roads")
	for road: Dictionary in source_map.ground.roads:
		var row := node(roads, str(road.id).replace("-", "_"))
		row.set_meta("source_id", road.id)
		var centerline: Array = road.centerline
		var a := street_point(centerline[0][0], centerline[0][1])
		var b := street_point(centerline[1][0], centerline[1][1])
		var cuts: Array[float] = [0.0, a.distance_to(b)]
		for intersection: Dictionary in source_map.ground.intersections:
			if road.id in intersection.road_ids:
				var c := street_point(intersection.center[0], intersection.center[1])
				var distance := a.distance_to(c)
				cuts.append(distance - ROAD_WIDTH * 0.5)
				cuts.append(distance + ROAD_WIDTH * 0.5)
		cuts.sort()
		for i: int in range(0, cuts.size() - 1, 2):
			strip(row, a + (b-a).normalized()*cuts[i], a + (b-a).normalized()*cuts[i+1], ROAD_WIDTH, "downtown/Street_2Lane_noSidewalk", 6.0)
	for intersection: Dictionary in source_map.ground.intersections:
		var n := asset("downtown/Street_Asphalt_6x6", roads, street_point(intersection.center[0], intersection.center[1]))
		n.name = intersection.id
	var sidewalks := node(ground, "Sidewalks")
	for path: Dictionary in source_map.ground.sidewalks:
		var parent := node(sidewalks, str(path.id).replace("-", "_"))
		var points: Array = []
		for p: Array in path.centerline: points.append(street_point(p[0],p[1]))
		revision.ribbon(parent,points,float(path.width)*BLOCK_SCALE)
		var outer: Rect2 = revision.compound.grow(2.43)
		revision.Clip.cut(self,parent.get_child(0),AABB(Vector3(outer.position.x,-0.5,outer.position.y),Vector3(outer.size.x,1.0,outer.size.y)))
	var paths := node(ground, "Walkways")
	for path: Dictionary in source_map.ground.walkways + source_map.ground.park_paths:
		var parent := node(paths, str(path.id).replace("-", "_"))
		if str(path.id) in ["PATH-12","PATH-13","PATH-14","PATH-15","PATH-16","PATH-17"]: continue
		var route: Array = revision.outer_blocks.points(path)
		var width: float = 2.4 if revision.outer_blocks.paths.has(str(path.id)) and str(path.id) not in ["PATH-1","PATH-6","PATH-9"] else float(path.width)*BLOCK_SCALE
		if revision.outer_blocks.paths.has(str(path.id)):
			revision.ribbon(parent,route,width)
			continue
		for i: int in route.size() - 1:
			var a: Vector3 = route[i]
			var b: Vector3 = route[i+1]
			var count := maxi(1, ceili(a.distance_to(b) / 2.0))
			for j: int in count:
				var p := a.lerp(b, float(j)/count)
				var q := a.lerp(b, float(j+1)/count)
				if not on_road((p+q)*0.5, 0.1):
					revision.ribbon(parent, [p,q], width)
	var crossings := node(ground, "Crosswalks")
	# Trim walkway ends precisely at the moved curbs; sampling segment centers alone
	# can leave raised paving protruding into a carriageway.
	for m: MeshInstance3D in paths.find_children("*","MeshInstance3D",true,false):
		for road: Rect2 in road_bounds:
			if not is_instance_valid(m): break
			revision.Clip.cut(self,m,AABB(Vector3(road.position.x,-0.5,road.position.y),Vector3(road.size.x,1,road.size.y)))
	for crossing: Dictionary in source_map.ground.crosswalks:
		var position := street_point(crossing.center[0], crossing.center[1], 0.004)
		if crossing.id=="north-gate": position.x = point(713,452).x
		elif crossing.id=="south-gate": position.x = 0.0
		elif crossing.id in ["west-gate","east-gate"]: position.z = 0.0
		asset("downtown/Decal_Crosswalk", crossings, position, Vector3(0.66, 1, 1.12), 0.0 if crossing.road_axis == "H" else PI*0.5)
	revision.perimeter(ground)
	var base_body := StaticBody3D.new()
	base_body.name = "PavingCollision"
	for fragment: Rect2 in revision.fragments(Rect2(-210,-150,420,300)):
		var base_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(fragment.size.x,0.1,fragment.size.y)
		base_shape.shape = box
		base_shape.position = Vector3(fragment.get_center().x,-0.21,fragment.get_center().y)
		base_body.add_child(base_shape)
	ground.add_child(base_body)
	# Complete planted lawn patches from the convenience-store asset, with all tufts.
	var lawns := node(ground,"OriginalLawnPatches")
	for x: int in range(114,143,11):
		for z: int in range(18,36,11):
			piece("store","Grass_01",lawns,Vector3(x,-0.15,z),0,1,false)
	for x: int in range(-64,-30,11):
		for z: int in range(8,44,11):
			piece("store","Grass_01",lawns,Vector3(x,-0.15,z),0,1,false)

func hospital() -> void:
	var h := node(root, "Hospital")
	for x: int in range(-11,12,2):
		for z: int in range(-9,10,2):
			piece("hospital", "Floor_tile_2" if x>2 else "Floor_tile_1", h, Vector3(x,-0.1,z))
			piece("hospital", "Ceiling_Tile", h, Vector3(x,2.5,z))
		for z: int in [-10,10]:
			piece("hospital", "Tile_Wall_Doorway_1" if z == 10 and abs(x) == 1 else "Tile_Wall_Window", h, Vector3(x,0,z), 0 if z==10 else PI)
	for z: int in range(-9,10,2):
		for x: int in [-12,12]:
			piece("hospital", "Tile_Wall", h, Vector3(x,0,z), PI/2)
		if z < 5:
			for x: int in [-2,2]:
				piece("hospital", "Tile_Wall_Doorway_1" if z in [-5,1] else "Tile_Wall", h, Vector3(x,0,z), PI/2)
	var furnished := {"Floor_tile_1": true, "Floor_tile_2": true, "Ceiling_Tile": true, "Tile_Wall_Doorway_1": true, "Tile_Wall_Window": true, "Tile_Wall": true}
	var objects: Array[String] = ["Bed", "Iv_bag_holder", "IV_bag", "Cabinet_1", "Cabinet_2", "Cabinet_3", "Table", "Chair", "Wheel_chair", "Bench", "Landline_phone", "Magazine", "Plant_leaves", "Exit_sign", "Door_1", "Door_swing"]
	var positions: Array[Vector3] = [Vector3(-7,0,-6),Vector3(-5.4,0,-6),Vector3(-5.4,1.2,-6),Vector3(-9,0,-6),Vector3(6,0,-7),Vector3(9,0,-7),Vector3(6,0,4),Vector3(6,0,2.5),Vector3(-7,0,6),Vector3(-7,0,2),Vector3(6,1.05,4),Vector3(6.5,1.05,4),Vector3(10,0,7),Vector3(0,2.2,9.8),Vector3(-2,0,1),Vector3(2,0,1)]
	for i: int in objects.size():
		if objects[i] not in ["Door_1","Door_swing"]:
			piece("hospital", objects[i], h, positions[i])
		furnished[objects[i]] = true
	for at: Vector3 in [Vector3(-7,2.42,-6),Vector3(7,2.42,-6),Vector3(-7,2.42,5),Vector3(7,2.42,5),Vector3(0,2.42,0)]:
		piece("hospital", "Ceiling_Light", h, at, 0, 1, false)
		var light := OmniLight3D.new()
		light.position = at-Vector3(0,0.3,0)
		light.omni_range = 11
		light.light_energy = 1.0
		h.add_child(light)
	furnished["Ceiling_Light"] = true
	# Preserve the authored door/handle/lock assembly with its relative transforms.
	var door := (sources.hospital as Node3D).find_child("Door_1",true,false) as MeshInstance3D
	var door_box: AABB = door.global_transform*door.mesh.get_aabb()
	var door_origin := Vector3(door_box.get_center().x,door_box.position.y,door_box.get_center().z)
	var door_transform := Transform3D(Basis(Vector3.UP,PI/2),Vector3(-2,0,1))*Transform3D(Basis.IDENTITY,-door_origin)
	for original: MeshInstance3D in (sources.hospital as Node3D).find_children("*", "MeshInstance3D", true, false):
		if str(original.name)=="Door_1" or str(original.name).begins_with("Handle_") or str(original.name).begins_with("Lock_"):
			mesh_copy(original,h,door_transform*original.global_transform)
	piece("hospital","Door_swing",h,Vector3(2,0,1),PI/2)
	piece("hospital","Tile_Wall_half",h,Vector3(7,0,0))
	piece("hospital","Tile_Wall_Doorway_2",h,Vector3(8,0,-3))
	piece("hospital","Tile_Corner",h,Vector3(10,0,-2))
	piece("hospital","Tile_corner",h,Vector3(10,0,1))
	for at: Vector3 in [Vector3(-11.7,0,-9.7),Vector3(11.7,0,-9.7)]:
		piece("hospital","Pillar",h,at)
	h.set_meta("uses_all_original_hospital_objects", true)
	save_scene(h,"res://huaiyin_v6/map/prefabs/hospital.scn")
	prefabs.hospital = load("res://huaiyin_v6/map/prefabs/hospital.scn")
	h.free()

func build_buildings() -> void:
	poi = node(world,"Buildings")
	var mapping := {"A01":"urban/flat_Lshape_large_alt","A02":"house","A03":"house","A04":"abandoned","A05":"park","A07":"power","A08":"water","A09":"gatehouse_booth","A10":"manhole1","B01":"hospital","B02":"gas","B03":"diner","B04":"laundry","B05":"store","B06":"pizza","B07":"urban/Hangar1","B08":"park","B09":"trailer","B10":"metro","B11":"manhole1"}
	var compact_positions := {"A04":Vector2(14,28),"A08":Vector2(-25,43),"A09":Vector2(-14,47),"A10":Vector2(0,0),"B01":Vector2(-137,-25),"B02":Vector2(-137,29),"B03":Vector2(-64,-90),"B04":Vector2(-23,-88),"B05":Vector2(31,-87),"B08":Vector2(121,28),"B09":Vector2(124,-27),"T16":Vector2(-174,23),"T17":Vector2(-174,-12),"T18":Vector2(-111,-12)}
	var tower_keys: Array[String] = ["urban/flat_square_brick","urban/flat_square_concrete","urban/flat_Lshape","urban/flat_Lshape_vertical_stripes"]
	var tower_index := 0
	for building: Dictionary in source_map.buildings:
		var key: String = mapping.get(building.id, "")
		if building.kind == "tower":
			key = tower_keys[tower_index % tower_keys.size()]
			tower_index += 1
		var at := point(building.x+building.w*0.5,building.y+building.h*0.5)
		if compact_positions.has(building.id):
			var xy: Vector2 = compact_positions[building.id]
			at = Vector3(xy.x,0,xy.y)
		if building.id=="A10": at.z = point(825,613).z
		var n: Node3D
		if building.id == "B10":
			n = metro_root
		else:
			n = place(key,poi,building.id,at)
			if building.id in ["T10","T11","T12","T13"]:
				n.position.z += 6
			keep_road_clear(n)
		n.set_meta("building_id", building.id)
		n.set_meta("display_name", building.name)
		n.set_meta("source_map_position", Vector2(building.x+building.w*0.5,building.y+building.h*0.5))
		if building.id == "B07":
			n.scene_file_path = "" # Save the complete mail props added to the hangar instance.
			mail_props(n)
		if building.id == "B09":
			place("camp_kit",poi,"OriginalSurvivalCamp",n.position+Vector3(49,0,30))
		var marker := Marker3D.new()
		marker.name = "Viewpoint"
		marker.position = Vector3(0,2,18)
		n.add_child(marker)
		var box := bounds_of(n)
		audit.buildings.append({"id":building.id,"name":building.name,"asset":key,"position":[n.position.x,n.position.y,n.position.z],"bounds_size":[box.size.x,box.size.y,box.size.z]})

func keep_road_clear(building: Node3D) -> void:
	for road: Dictionary in source_map.ground.roads:
		var b: Dictionary = road.carriageway
		var low := point(b.x,b.y)-Vector3(3.25,0,3.25)
		var high := point(b.x+b.width,b.y+b.height)+Vector3(3.25,0,3.25)
		var bounds: AABB = building.global_transform*bounds_of(building)
		if bounds.end.x <= low.x or bounds.position.x >= high.x or bounds.end.z <= low.z or bounds.position.z >= high.z:
			continue
		if road.axis == "H":
			building.position.z += low.z-bounds.end.z if bounds.get_center().z < (low.z+high.z)*0.5 else high.z-bounds.position.z
		else:
			building.position.x += low.x-bounds.end.x if bounds.get_center().x < (low.x+high.x)*0.5 else high.x-bounds.position.x

func make_tree() -> void:
	var tree := node(root,"OriginalParkTree")
	var selected: Array[MeshInstance3D] = []
	var bounds := AABB()
	for mesh: MeshInstance3D in (sources.park as Node3D).find_children("*","MeshInstance3D",true,false):
		var box: AABB = mesh.global_transform*mesh.mesh.get_aabb()
		if box.get_center().z > 0.00115 and box.get_center().x > -0.0022:
			bounds = box if selected.is_empty() else bounds.merge(box)
			selected.append(mesh)
	assert(not selected.is_empty())
	var scale_factor := 6.2/bounds.size.y
	var transform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale_factor),-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_factor)
	var surfaces: Dictionary = {}
	var materials: Dictionary = {}
	for mesh in selected:
		for i: int in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as StandardMaterial3D
			var signature := str(mat.albedo_color)+str(mat.transparency)+str(mat.cull_mode)+str(mat.roughness)+str(mat.metallic)
			if mat.albedo_texture:
				signature += str(hash(mat.albedo_texture.get_image().get_data()))
			if not surfaces.has(signature):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				surfaces[signature] = st
				materials[signature] = mat
			(surfaces[signature] as SurfaceTool).append_from(mesh.mesh,i,transform*mesh.global_transform)
	for signature: String in surfaces:
		var mesh := MeshInstance3D.new()
		mesh.mesh = (surfaces[signature] as SurfaceTool).commit()
		mesh.material_override = materials[signature]
		tree.add_child(mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.height = 3
	trunk.radius = 0.23
	shape.shape = trunk
	shape.position.y = 1.5
	body.add_child(shape)
	tree.add_child(body)
	tree.set_meta("source_meshes_preserved",selected.size())
	tree.set_meta("render_batch_count",surfaces.size())
	save_scene(tree,"res://huaiyin_v6/map/prefabs/tree.scn")
	prefabs.tree = load("res://huaiyin_v6/map/prefabs/tree.scn")
	tree.free()

func decorate() -> void:
	var decoration := node(world,"Decoration")
	for feature: Dictionary in source_map.ground.decorative_features:
		var key: String = "tree" if feature.kind == "tree" else "car"
		var item := place(key,decoration,feature.id,point(feature.x,feature.y),deg_to_rad(float(feature.get("rotation_deg",0))))
		revision.preserve(item,"Decoration/"+str(feature.id))
		revision.outer_blocks.relocate_decoration(item)
		revision.clear_street_decoration(item,0.8 if key=="tree" else 2.0)
	# Fill the larger park using the complete source park arrangement, including
	# its benches, lamps and trees, rather than replacing it with primitives.
	for xy: Vector2 in []:
		place("park",decoration,"ParkFurniture",point(xy.x,xy.y))

func mail_props(parent: Node3D) -> void:
	var index := 0
	for pack: String in ["mailBox","mailTruck","packages","woodPackage"]:
		var directory := "res://huaiyin_v6/assets/mail/"+pack
		for file: String in DirAccess.get_files_at(directory):
			if not file.ends_with(".obj"):
				continue
			var mesh := MeshInstance3D.new()
			mesh.name = file.get_basename()
			mesh.mesh = load(directory+"/"+file)
			parent.add_child(mesh)
			var box := mesh.mesh.get_aabb()
			mesh.position = Vector3((index%5)*3.5-7,0,9+(index/5)*3) - Vector3(box.get_center().x,box.position.y,box.get_center().z)
			collision_for(mesh)
			index += 1

func build_tunnels() -> void:
	var junction := point(825,590,BELOW)
	for edge: Dictionary in source_map.underground.edges:
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for entry: Dictionary in source_map.underground.nodes:
			if entry.id == edge.from:
				a = point(entry.x,entry.y,BELOW)
			if entry.id == edge.to:
				b = point(entry.x,entry.y,BELOW)
		if edge.to=="u:M":
			b.z = 60.0
		var distance := a.distance_to(b)
		var count := maxi(1,ceili(distance/6.77))
		var angle := -atan2((b-a).z,(b-a).x)+PI/2
		var row := node(underground,edge.id)
		row.set_meta("from",edge.from)
		row.set_meta("to",edge.to)
		for i: int in count:
			var p := a.lerp(b,(i+0.5)/count)
			if p.distance_to(junction)<3.6:
				continue
			if edge.id=="ue0" and absf(p.x+55)<4:
				continue
			for side: int in [-1,1]:
				var offset := Basis(Vector3.UP,angle)*Vector3(side*1.65,0,0)
				piece("sewer","Serwers_009",row,p+offset,angle+(PI if side==1 else 0))
	for row: Node3D in underground.get_children():
		if str(row.name)=="ue2" and row.get_child_count()==0: row.set_meta("uses_shared_junction",true)
	# Original T-shaped module at the logical junction; no east branch is authored.
	# Serwers_001 is the three-way junction. Its missing east arm makes its
	# bounding-box center 0.5415 m west of the actual channel center.
	piece("sewer","Serwers_001",underground,junction+Vector3(-0.5415,0,0))
	for offset_z: float in [-6.0,6.0]:
		for side: int in [-1,1]:
			piece("sewer","Serwers_008",underground,junction+Vector3(side*1.65,0.005,offset_z),PI if side==1 else 0)
	for side: int in [-1,1]:
		piece("sewer","Serwers_008",underground,junction+Vector3(-6.0,0.005,-side*1.65),PI/2+(PI if side==1 else 0))
	build_mine_workshop(junction)

	var props := node(underground,"SewerProps")
	var index := 0
	var pipe_nodes: Array[MeshInstance3D] = []
	var pipe_bounds := AABB()
	for original: MeshInstance3D in (sources.sewer as Node3D).find_children("*","MeshInstance3D",true,false):
		var title := str(original.name)
		if title.begins_with("Serwers") or title == "Cylinder":
			continue
		if title.begins_with("Pipe"):
			var b: AABB = original.global_transform*original.mesh.get_aabb()
			pipe_bounds = b if pipe_nodes.is_empty() else pipe_bounds.merge(b)
			pipe_nodes.append(original)
			continue
		piece("sewer",title,props,point(825,300+index*9,BELOW)+Vector3(2.45,0,0),0,1)
		index += 1
	var pipe_origin := Vector3(pipe_bounds.get_center().x,pipe_bounds.position.y,pipe_bounds.get_center().z)
	var pipe_offset := Transform3D(Basis(Vector3.UP,PI/2),Vector3(2.0,BELOW,-70))*Transform3D(Basis.IDENTITY,-pipe_origin)
	for original: MeshInstance3D in pipe_nodes:
		mesh_copy(original,props,pipe_offset*original.global_transform)
	var entries := node(world,"Entrances")
	for entry: Dictionary in source_map.underground.nodes:
		var marker := Marker3D.new()
		marker.name = str(entry.source_id)
		marker.position = point(entry.x,entry.y,BELOW+1.8)
		if entry.source_id=="M":
			marker.position.z -= 6
		marker.set_meta("underground_role",entry.role)
		entries.add_child(marker)
		if entry.role == "access":
			marker.set_meta("surface_position",point(entry.x,entry.y,0.3))
			marker.set_meta("tunnel_position",point(entry.x,entry.y,BELOW+0.1))
			if entry.source_id=="M":
				marker.set_meta("surface_position",metro_exit+Vector3(0,0.2,-1.2))
				marker.position = metro_port+Vector3(0,1.8,0)
				marker.set_meta("tunnel_position",metro_port+Vector3(0,0.08,0))
			var light := OmniLight3D.new()
			light.position = marker.position+Vector3(0,0.6,0)
			light.light_color = Color("ffe0b0")
			light.light_energy = 1.1
			light.omni_range = 14
			underground.add_child(light)
	for z: float in range(-80,112,14):
		var light := OmniLight3D.new()
		light.position = Vector3(0,BELOW+3,z)
		light.omni_range = 12
		light.light_energy = 0.4
		underground.add_child(light)

func add_street_lights() -> void:
	var lights := node(world,"StreetLights")
	for road: Dictionary in source_map.ground.roads:
		var a := street_point(road.centerline[0][0],road.centerline[0][1])
		var b := street_point(road.centerline[1][0],road.centerline[1][1])
		var side := (b-a).normalized().cross(Vector3.UP)
		var count := maxi(1,floori(a.distance_to(b)/24))
		for i: int in count:
			for sign_: int in [-1,1]:
				var p := a.lerp(b,(i+0.5)/count)+side*sign_*5.5
				if on_road(p):
					continue
				piece("store","Post_light",lights,p,PI if sign_==1 else 0)
				var lamp := OmniLight3D.new()
				lamp.position = p+Vector3(0,6.6,0)
				lamp.omni_range = 14
				lamp.light_energy = 0.6
				lamp.light_color = Color("ffdfa4")
				lights.add_child(lamp)

func build_mine_workshop(junction: Vector3) -> void:
	var branch := Vector3(-55,BELOW,junction.z)
	piece("sewer","Serwers_001",underground,branch+Vector3(0,0,0.5415),PI/2)
	for dx: float in [-6,6]:
		for side: int in [-1,1]:
			piece("sewer","Serwers_008",underground,branch+Vector3(dx,0,-side*1.65),PI/2+(PI if side==1 else 0))
	var workshop := node(underground,"MineWorkshop")
	var at := branch+Vector3(0,0,14)
	# Keep the complete Mines props arrangement in an underground service bay.
	place("mine",workshop,"CompleteMineAssets",at+Vector3(1.1,0,0))
	for z: int in range(-6,9,3):
		strip(workshop,at+Vector3(-13,-0.15,z),at+Vector3(13,-0.15,z),3,"downtown/Sidewalk_NoCurb_3m")
	for side: int in [-1,1]:
		piece("sewer","Serwers_009",workshop,branch+Vector3(side*1.65,0,6),PI if side==1 else 0)
	var light := OmniLight3D.new()
	light.position = at+Vector3(0,3,0)
	light.light_energy = 1.5
	light.omni_range = 18
	workshop.add_child(light)
	world.set_meta("mine_source_meshes",58)

func subtract_rect(outer: Rect2, hole: Rect2) -> Array[Rect2]:
	if not outer.intersects(hole):
		return [outer]
	var cut := outer.intersection(hole)
	var result: Array[Rect2] = []
	for r: Rect2 in [Rect2(outer.position,Vector2(cut.position.x-outer.position.x,outer.size.y)),Rect2(Vector2(cut.end.x,outer.position.y),Vector2(outer.end.x-cut.end.x,outer.size.y)),Rect2(Vector2(cut.position.x,outer.position.y),Vector2(cut.size.x,cut.position.y-outer.position.y)),Rect2(Vector2(cut.position.x,cut.end.y),Vector2(cut.size.x,outer.end.y-cut.end.y))]:
		if r.size.x>0.001 and r.size.y>0.001:
			result.append(r)
	return result

func make_gate_prefabs() -> void:
	for spec: Array in [["gatehouse_booth",1,22],["gate_right",27,65],["gate_left",66,104]]:
		var group := node(root,spec[0])
		var selected: Array[MeshInstance3D] = []
		var bounds := AABB()
		for m: MeshInstance3D in (sources.gatehouse as Node3D).find_children("*","MeshInstance3D",true,false):
			var id := int(str(m.name).split("-")[2])
			if id < spec[1] or id > spec[2]:
				continue
			var box: AABB = m.global_transform*m.mesh.get_aabb()
			bounds = box if selected.is_empty() else bounds.merge(box)
			selected.append(m)
		var offset := Transform3D(Basis.IDENTITY,-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z))
		for m: MeshInstance3D in selected:
			mesh_copy(m,group,offset*m.global_transform)
		group.set_meta("kept_mesh_count",selected.size())
		group.set_meta("asset_key","gatehouse")
		var path: String = "res://huaiyin_v6/map/prefabs/"+spec[0]+".scn"
		save_scene(group,path)
		prefabs[spec[0]] = load(path)
		group.free()

func build_gates() -> void:
	var gates := node(world,"CompoundGates")
	for spec: Dictionary in source_map.ground.compound.gates:
		var g := node(gates,spec.id)
		g.position = point(spec.center[0],spec.center[1])
		g.rotation.y = PI/2 if spec.id in ["G-W","G-E"] else 0
		var width := float(spec.width)*BLOCK_SCALE
		place("gate_left",g,"LeftRetractableGate",Vector3(-width/2+1.9,0,0))
		place("gate_right",g,"RightRetractableGate",Vector3(width/2-1.9,0,0))
		g.set_meta("clear_opening_m",width-7.6)
		g.set_meta("guard_building_id",spec.get("guard_building_id",""))

func make_metro_prefab() -> void:
	var station := node(root,"MetroAssembled")
	var metro_revision: RefCounted = load("res://huaiyin_v6/map/metro_revision.gd").new(self)
	var segments: Array[AABB] = []
	for title: String in ["St","St_01","St_02","St_03"]:
		var m := (sources.metro as Node3D).find_child(title,true,false) as MeshInstance3D
		segments.append(m.global_transform*m.mesh.get_aabb())
	subway_offsets = [0.0]
	for i: int in range(1,4):
		subway_offsets.append(subway_offsets[i-1]+segments[i-1].end.z-segments[i].position.z-0.02)
	for m: MeshInstance3D in (sources.metro as Node3D).find_children("*","MeshInstance3D",true,false):
		if metro_revision.furniture(m,station): continue
		if str(m.name) in ["Estruc","Frame_01","Glass","Door_A"]:
			mesh_copy(m,station,metro_revision.kiosk_transform(m))
			continue
		var box: AABB = m.global_transform*m.mesh.get_aabb()
		var section := 0
		for i: int in range(1,4):
			if box.get_center().z>(segments[i-1].end.z+segments[i].position.z)*0.5:
				section = i
		var offset := Vector3(-12,0,subway_offsets[section])
		# The full train and all its fittings were displayed beside the track.
		if box.get_center().x<0:
			offset = Vector3(14.3-12,0,-8.5)
		# Keep the original ticket booth assembly beside the street entrance.
		mesh_copy(m,station,Transform3D(Basis.IDENTITY,offset)*m.global_transform)
	station.set_meta("kept_mesh_count",79)
	station.set_meta("assembled_segment_offsets",subway_offsets)
	save_scene(station,"res://huaiyin_v6/map/prefabs/metro_connected.scn")
	prefabs.metro = load("res://huaiyin_v6/map/prefabs/metro_connected.scn")
	station.free()

func position_metro() -> void:
	var z := point(825,998).z-12.0
	metro_root = place("metro",underground,"B10",Vector3(6+21.873428-10,METRO_BASE,z+3),PI/2)
	metro_port = metro_root.global_transform*Vector3(10.05-12,0.12,-30.0)
	world.set_meta("metro_translation",Vector3(-10,0,-12))
	var stairs := metro_root.find_child("Stairs_01",true,false) as MeshInstance3D
	var box: AABB = stairs.global_transform*stairs.mesh.get_aabb()
	metro_hole = Rect2(Vector2(box.position.x-0.15,box.position.z-0.15),Vector2(box.size.x+0.3,box.size.z+0.3))
	metro_exit = metro_root.global_transform*Vector3(28.18-12,11.31328,76+subway_offsets[3])
	# Preserve the complete four-piece ticket booth as an entrance kiosk.
	# Its original display position sealed the platform end needed by the sewer.
	world.set_meta("metro_ticket_booth_relocated",true)
	world.set_meta("metro_entrance_hole",metro_hole)
	world.set_meta("metro_exit",metro_exit)
	world.set_meta("metro_tunnel_port",metro_port)
	world.set_meta("metro_platform_port",metro_root.global_transform*Vector3(15-12,1.39689,-20.5))
	world.set_meta("walk_spawn",point(825,830,0.5))

func run() -> void:
	assert(DisplayServer.get_name() != "headless", "Build with the graphics renderer: headless Godot cannot serialize MultiMesh instance buffers.")
	DirAccess.make_dir_recursive_absolute("res://huaiyin_v6/map/prefabs")
	revision = load("res://huaiyin_v6/map/access_revision.gd").new(self)
	source_map = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/source_map.json"))
	# Move the access cover with its tunnel node into the clear central walkway.
	for entry: Dictionary in source_map.underground.nodes:
		if entry.source_id=="P": entry.y = 613
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/asset_catalog.json"))
	var used: Array[String] = ["house","abandoned","gas","diner","laundry","store","pizza","water","gatehouse","park","metro","manhole1","hospital","power","sewer","camp_kit","fence","car","mine","mine_modules","trailer","urban/Hangar1","urban/flat_Lshape_large_alt","urban/flat_square_brick","urban/flat_square_concrete","urban/flat_Lshape","urban/flat_Lshape_vertical_stripes","downtown/Street_2Lane_noSidewalk","downtown/Street_Asphalt_6x6","downtown/Sidewalk_NoCurb_3m","downtown/Decal_Crosswalk","downtown/Prop_ManholeCover","downtown/Roof_4x4"]
	used.append_array(["downtown/Building_Large_2","downtown/Building_Medium_2_001","downtown/Building_Small_1"])
	for key: String in used:
		sources[key] = prepare_source(key)
		if key.begins_with("downtown/"):
			for mesh: MeshInstance3D in (sources[key] as Node3D).find_children("*","MeshInstance3D",true,false):
				if not key.ends_with("Crosswalk"):
					collision_for(mesh)
	var floors := {"abandoned":-0.7,"gas":0.0,"diner":-0.28,"laundry":-0.13,"store":-0.576,"pizza":20.6,"house":-0.07,"park":-0.00181,"power":0.0,"camp_kit":0.0,"trailer":-0.8,"mine":0.0}
	for key: String in used:
		if key in ["hospital","sewer","metro","mine_modules"]:
			continue
		var floor_height: float = floors.get(key,bounds_of(sources[key]).position.y)
		make_prefab(key,floor_height,1500.0 if key=="park" else 1.0)
	hospital()
	make_tree()
	make_gate_prefabs()
	make_metro_prefab()
	world = node(root,"HuaiyinMap")
	world.set_meta("source_layout_version",6)
	world.set_meta("block_meters_per_map_unit",BLOCK_SCALE)
	world.set_meta("road_width_m",ROAD_WIDTH)
	world.set_meta("underground_depth_m",BELOW)
	underground = node(world,"Underground")
	position_metro()
	build_buildings()
	revision.configure()
	landscape = load("res://huaiyin_v6/map/landscape.gd").new(self)
	compound_access = load("res://huaiyin_v6/map/compound_access.gd").new(self)
	compound_access.configure()
	build_ground()
	build_tunnels()
	revision.build_access()
	load("res://huaiyin_v6/map/metro_revision.gd").new(self).extend_tracks()
	load("res://huaiyin_v6/map/metro_connection.gd").new(self).build()
	add_street_lights()
	revision.preserve_lights()
	decorate()
	landscape.add_scenery()
	landscape.finish_ground(ground)
	compound_access.build()
	save_scene(world,OUTPUT)
	var report := FileAccess.open("res://huaiyin_v6/map/build_report.pending.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(audit,"\t"))
	report.close()
	if DirAccess.rename_absolute("res://huaiyin_v6/map/build_report.pending.json","res://huaiyin_v6/map/build_report.json") != OK:
		push_error("Could not replace build report")
		quit(1)
		return
	print("MAP_BUILT buildings=",audit.buildings.size()," colliders=",audit.colliders)
	# Keep the saved world owned by SceneTree until shutdown: Compatibility's
	# dynamic sky textures must be released with the viewport, not mid-frame.
	for model: Node3D in sources.values():
		model.free()
	landscape = null
	sources.clear()
	prefabs.clear()
	# Let procedural sky texture uploads and renderer deletions finish before exit.
	for i: int in 8:
		await process_frame
	quit()
