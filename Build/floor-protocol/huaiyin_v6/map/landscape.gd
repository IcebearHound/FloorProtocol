extends RefCounted
## Materials and scenery drawn from the indexed library; source images stay intact.
var builder: SceneTree
var lots: Array[Dictionary] = []
var materials: Dictionary = {}
var sidewalk_material: ShaderMaterial
var zones: Array[Dictionary] = []
var edge_obstacles: Array[Rect2] = []

func _init(author: SceneTree) -> void:
	builder = author
	sidewalk_material = ShaderMaterial.new()
	sidewalk_material.resource_name = "DowntownOriginalConcreteTiles"
	sidewalk_material.shader = load("res://huaiyin_v6/map/downtown_paving.gdshader")
	var sidewalk: MeshInstance3D = builder.sources["downtown/Sidewalk_NoCurb_3m"].find_children("*","MeshInstance3D",true,false)[0]
	sidewalk_material.set_shader_parameter("source_texture",sidewalk.get_active_material(0).albedo_texture)
	var choices := {
		"Lawn":["res://huaiyin_v6/assets/house/Grass.jpg",4.0],
		"ResidentialBrick":["res://huaiyin_v6/assets/landscape/中式人行地砖.jpg",1.5],
		"CivicStone":["res://huaiyin_v6/assets/landscape/大理石瓷砖.jpg",2.4],
		"ServiceConcrete":["res://huaiyin_v6/assets/landscape/水泥贴图.JPG",2.0],
		"CommercialAsphalt":["res://huaiyin_v6/assets/store/Asphalt.jpg",4.0],
		"CampGrass":["res://huaiyin_v6/assets/trailer/Grass.jpg",4.0]}
	for key: String in choices:
		var mat := ShaderMaterial.new()
		mat.resource_name = key
		mat.shader = load("res://huaiyin_v6/map/ground_surface.gdshader")
		mat.set_shader_parameter("source_texture",load(choices[key][0]))
		mat.set_shader_parameter("meters_per_repeat",choices[key][1])
		if key in ["Lawn","CampGrass"]:
			mat.set_shader_parameter("variation",0.075)
			mat.set_shader_parameter("saturation",0.48)
			mat.set_shader_parameter("tint",Color(0.94,0.96,0.88))
		elif key=="CivicStone": mat.set_shader_parameter("tint",Color(0.74,0.76,0.74))
		elif key=="ResidentialBrick": mat.set_shader_parameter("tint",Color(0.80,0.80,0.75))
		materials[key] = mat
	# Exact same resource and world-coordinate tile grid as the four entrances.
	materials["CompoundPaving"] = sidewalk_material
	for building: Node3D in builder.poi.get_children():
		var box: AABB = building.global_transform*builder.bounds_of(building)
		var id := str(building.get_meta("building_id",""))
		var surface := "ResidentialBrick"
		if id in ["A05","B08"]: surface = "Lawn"
		elif id in ["A02","A03","B09"]: surface = "CampGrass"
		elif id in ["A04","A07","A08","B07"]: surface = "ServiceConcrete"
		elif id in ["B01","B03","B04","B06"]: surface = "CivicStone"
		elif id in ["B02","B05"]: surface = "CommercialAsphalt"
		var rect := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
		lots.append({"rect":rect.grow(2.0),"surface":surface})
	configure_zones()
	harmonize_asset_surfaces()

func zone(title: String, rect: Rect2, surface: String) -> void:
	zones.append({"name":title,"rect":rect,"surface":surface})

func footprint(id: String) -> Rect2:
	var n: Node3D = builder.poi.get_node(id)
	var box: AABB = n.global_transform*builder.bounds_of(n)
	return Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))

func configure_zones() -> void:
	# Paving follows occupied plots and their actual street frontages. The
	# unoccupied part of a block remains a shared garden, not a paved rectangle.
	for id: String in ["T01","T02","T03","T04","T05","T06","T07","T08","T09","T10","T11","T12","T13","T14","T15","T16","T17","T18","A01"]:
		zone(id+"_Foundation",footprint(id).grow(0.65),"ResidentialBrick")
	for id: String in ["A04","A07","A08","B04","B05","B07"]:
		zone(id+"_WorkingApron",footprint(id).grow(0.8),"ServiceConcrete")
	for id: String in ["B02","B03"]:
		zone(id+"_OriginalVehicleCourt",footprint(id).grow(0.35),"CommercialAsphalt")
	for id: String in ["B01","B06","A09"]:
		zone(id+"_EntranceCourt",footprint(id).grow(0.8),"CivicStone")
	# Shared frontages have a definite destination; existing raised paths stay.
	for id: String in ["B03","B04","B05","T04","T05","T06"]:
		var f := footprint(id)
		zone(id+"_StreetFront",Rect2(f.position.x-0.65,f.end.y,f.size.x+1.3,-58.46-f.end.y),"CommercialAsphalt" if id=="B03" else "ResidentialBrick")
	for id: String in ["T07","B07","T08","T09","T10","B06","T11"]:
		var f := footprint(id)
		zone(id+"_StreetFront",Rect2(f.position.x-0.65,62.26,f.size.x+1.3,f.position.y-62.26),"ResidentialBrick")
	for id: String in ["B01","T18","T16","T17"]:
		var f := footprint(id)
		zone(id+"_StreetFront",Rect2(f.end.x,f.position.y-0.65,-66.06-f.end.x,f.size.y+1.3),"ResidentialBrick")
	# The gas court opens to the southern street, with the source pump islands.
	var gas := footprint("B02")
	zone("GasDriveway",Rect2(gas.position.x,gas.end.y,gas.size.x,53.83-gas.end.y),"CommercialAsphalt")
	zone("StationArrival",builder.revision.outer_blocks.plaza,"CivicStone")
	zone("TrailerCamp",footprint("B09"),"CampGrass")
	# Garden walks connect existing rear lanes through formerly empty blocks.
	zone("NorthGardenWalk",Rect2(-55.2,-108,90.4,2.4),"ResidentialBrick")
	zone("NorthGardenLink",Rect2(-19.4,-108,2.4,49.54),"ResidentialBrick")
	zone("NortheastGardenWalk",Rect2(69.86,-110,2.4,51.54),"ResidentialBrick")
	zone("SouthGardenWalk",Rect2(-54,104,88,2.4),"ResidentialBrick")
	zone("SouthGardenLink",Rect2(-30.4,62.26,2.4,44.14),"ResidentialBrick")
	zone("WestGardenWalk",Rect2(-108,-48.8,2.4,42),"ResidentialBrick")
	zone("HospitalGardenLink",Rect2(-108,-27.5,40,2.4),"ResidentialBrick")
	var unified: Array[Dictionary] = []
	var compound: Rect2 = builder.revision.compound
	for finish: Dictionary in zones:
		if finish.surface in ["Lawn","CampGrass"] or not finish.rect.intersects(compound):
			unified.append(finish)
			continue
		unified.append({"name":finish.name,"rect":finish.rect.intersection(compound),"surface":"CompoundPaving"})
		for remainder: Rect2 in builder.subtract_rect(finish.rect,compound):
			unified.append({"name":finish.name+"_Outside","rect":remainder,"surface":finish.surface})
	zones = unified

func publish_zones() -> void:
	builder.world.set_meta("ground_finish_zones",zones)
	builder.audit["ground_finish_zones"] = zones

func harmonize_asset_surfaces() -> void:
	# Explicit outdoor surfaces only. Retain every source mesh, collision and UV.
	var rules := {
		"A02":{"grass_soil":{"Grass":"Lawn","ConcreteBare":"CompoundPaving"},"ConcreteBare":{"ConcreteBare":"CompoundPaving","ConcreteBare_01":"CompoundPaving"}},
		"A03":{"grass_soil":{"Grass":"Lawn","ConcreteBare":"CompoundPaving"},"ConcreteBare":{"ConcreteBare":"CompoundPaving","ConcreteBare_01":"CompoundPaving"}},
		"A09":{"Game_Obj3d66-790846-19-582":{"Material #27":"CompoundPaving"}},
		"B02":{"AsphaltDamaged":{"AsphaltDamaged":"CommercialAsphalt"},"Asphalt_01":{"Asphalt":"CommercialAsphalt"},"Sidewalk":{"Asphalt":"Sidewalk"},"Sidewalk_01":{"Asphalt":"Sidewalk"}},
		"B03":{"Asphalt_01":{"Asphalt_01":"CommercialAsphalt"}}}
	var count := 0
	for id: String in rules:
		var building: Node3D = builder.poi.get_node(id)
		building.scene_file_path = ""
		# This unused authoring marker was not saved by the former prefab instance.
		# Material serialization must not introduce it into the gameplay hierarchy.
		var marker := building.get_node_or_null("Viewpoint")
		if marker: marker.free()
		for title: String in rules[id]:
			var mesh := building.find_child(title,true,false) as MeshInstance3D
			assert(mesh!=null,"Missing indexed exterior surface "+id+"/"+title)
			for i: int in mesh.mesh.get_surface_count():
				var original := mesh.get_active_material(i)
				if not original or not rules[id][title].has(original.resource_name): continue
				var key: String = rules[id][title][original.resource_name]
				mesh.set_surface_override_material(i,sidewalk_material if key=="Sidewalk" else materials[key])
				count += 1
	builder.audit["harmonized_outdoor_surfaces"] = count

func surface_at(p: Vector2) -> String:
	for finish: Dictionary in zones:
		if finish.rect.has_point(p): return finish.surface
	return "Lawn"

func finish_ground(parent: Node3D) -> void:
	# Resolve planting before tessellation so beds replace paving rather than
	# adding coplanar patches over it. All shaft openings use the same cutters.
	for tree: Node3D in builder.world.get_node("Vegetation").get_children():
		if not tree.has_meta("planting_position"): continue
		var p: Vector3 = tree.get_meta("planting_position")
		if surface_at(Vector2(p.x,p.z)) not in ["Lawn","CampGrass"]:
			zones.push_front({"name":"TreeBed_"+str(tree.name),"rect":Rect2(p.x-1.6,p.z-1.6,3.2,3.2),"surface":"Lawn"})
	# Retain complete decorative grass clumps, but move any that the newly
	# authored garden walks now pass through into adjacent planting space.
	var relocated := 0
	for grass: Node3D in builder.world.get_node("Vegetation").get_children():
		if not grass.has_meta("landscape_grass_position"): continue
		var old: Vector3 = grass.get_meta("landscape_grass_position")
		if grass_clear(old): continue
		var moved := false
		for radius: float in [4.0,8.0,12.0,18.0,26.0]:
			if moved: break
			for direction: int in 12:
				var at := old+Vector3(cos(direction*TAU/12)*radius,0,sin(direction*TAU/12)*radius)
				if not grass_clear(at): continue
				grass.set_meta("prior_ground_detail_transform",grass.transform)
				grass.position += at-old
				grass.set_meta("landscape_grass_position",at)
				moved = true
				relocated += 1
				break
		assert(moved,"No clear garden placement for decorative grass")
	publish_zones()
	var detail: Node3D = builder.node(parent,"SiteLandscape")
	build_base(parent)
	for building: Node3D in builder.poi.get_children(): edge_obstacles.append(footprint(str(building.name)).grow(0.1))
	for group: String in ["Walkways","CompactOuterFrontages"]:
		var paths := parent.get_node_or_null(group)
		if not paths: continue
		for path: MeshInstance3D in paths.find_children("*","MeshInstance3D",true,false):
			var box: AABB = path.global_transform*path.mesh.get_aabb()
			edge_obstacles.append(Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(0.1))
	var edge_transforms: Array[Transform3D] = []
	for finish: Dictionary in zones:
		var r: Rect2 = finish.rect
		for horizontal: bool in [true,false]:
			for side: int in [-1,1]:
				var length := r.size.x if horizontal else r.size.y
				var count := maxi(1,ceili(length))
				for i: int in count:
					var p := r.position+Vector2((i+0.5)*length/count,0 if side<0 else r.size.y) if horizontal else r.position+Vector2(0 if side<0 else r.size.x,(i+0.5)*length/count)
					var d := Vector2(0,0.12) if horizontal else Vector2(0.12,0)
					var a := surface_at(p-d)
					var z := surface_at(p+d)
					if (a in ["Lawn","CampGrass"]) == (z in ["Lawn","CampGrass"]): continue
					var at := Vector3(p.x,-0.10,p.y)
					if not edging_clear(at): continue
					var size := Vector3(length/count,0.12,0.16) if horizontal else Vector3(0.16,0.12,length/count)
					edge_transforms.append(Transform3D(Basis.from_scale(size),at))
	var edging := MultiMeshInstance3D.new()
	edging.name = "GardenEdging"
	edging.multimesh = MultiMesh.new()
	edging.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	edging.multimesh.mesh = mesh
	edging.material_override = materials.ServiceConcrete
	edging.multimesh.instance_count = edge_transforms.size()
	detail.add_child(edging)
	for i: int in edge_transforms.size(): edging.multimesh.set_instance_transform(i,edge_transforms[i])
	# Irregular groves occupy the larger shared gardens. Source tree and grass
	# meshes remain intact, with trunks collidable and clear of existing routes.
	var planted: Array[Vector3] = []
	for row: int in range(-126,123,9):
		for col: int in range(-137,154,11):
			if posmod(col*7+row*11,9)>3: continue
			var at := Vector3(col+sin(float(row))*2.1,0,row+cos(float(col))*1.8)
			if surface_at(Vector2(at.x,at.z))!="Lawn" or not planting_clear(at,5.5): continue
			var clear := true
			for finish: Dictionary in zones:
				if finish.surface not in ["Lawn","CampGrass"] and finish.rect.grow(5.6).has_point(Vector2(at.x,at.z)): clear = false
			for old: Node3D in builder.world.get_node("Vegetation").get_children():
				if old.has_meta("planting_position") and old.get_meta("planting_position").distance_to(at)<6: clear = false
			if not clear: continue
			var tree: Node3D = builder.piece("store","Tree_0"+str(planted.size()%3+1),detail,at-Vector3(0,0.16,0),float(planted.size())*2.4,1,false)
			tree.set_meta("site_planting_position",at)
			var trunk := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = 0.2
			cylinder.height = 2.8
			shape.shape = cylinder
			trunk.position = at+Vector3(0,1.24,0)
			trunk.add_child(shape)
			detail.add_child(trunk)
			builder.piece("store","Grass_03",detail,at-Vector3(0,0.16,0),0,1,false)
			planted.append(at)
	detail.set_meta("planted_positions",planted)
	builder.audit["site_landscape"] = {"trees":planted.size(),"edging_segments":edge_transforms.size(),"relocated_complete_grass_clumps":relocated}

func grass_clear(at: Vector3) -> bool:
	if not planting_clear(at,5.5): return false
	for finish: Dictionary in zones:
		if finish.surface not in ["Lawn","CampGrass"] and finish.rect.grow(5.6).has_point(Vector2(at.x,at.z)): return false
	return true

func edging_clear(at: Vector3) -> bool:
	if builder.on_road(at,3.0): return false
	for opening: Rect2 in builder.world.get_meta("surface_openings"):
		if opening.grow(0.3).has_point(Vector2(at.x,at.z)): return false
	# Do not outline a surface through native assets or across raised paths.
	for rect: Rect2 in edge_obstacles:
		if rect.has_point(Vector2(at.x,at.z)): return false
	return true

func build_base(parent: Node3D) -> void:
	var template := (builder.prefabs["downtown/Sidewalk_NoCurb_3m"] as PackedScene).instantiate() as Node3D
	parent.add_child(template)
	var counts: Dictionary = {}
	for original: MeshInstance3D in template.find_children("*","MeshInstance3D",true,false):
		var batches: Dictionary = {}
		for key: String in materials: batches[key] = []
		for x: int in 140:
			for z: int in 100:
				var cell := Rect2(Vector2((x-70)*3,(z-50)*3),Vector2(3,3))
				for fragment: Rect2 in builder.revision.fragments(cell):
					var pieces: Array[Rect2] = [fragment]
					for lot: Dictionary in zones:
						var remaining: Array[Rect2] = []
						for r: Rect2 in pieces:
							if r.intersects(lot.rect):
								var f: Rect2 = r.intersection(lot.rect)
								batches[lot.surface].append(Transform3D(Basis.IDENTITY.scaled(Vector3(f.size.x/3,1,f.size.y/3)),Vector3(f.get_center().x,-0.31,f.get_center().y))*original.transform)
							remaining.append_array(builder.subtract_rect(r,lot.rect))
						pieces = remaining
					for f: Rect2 in pieces:
						var key := surface_at(f.get_center())
						batches[key].append(Transform3D(Basis.IDENTITY.scaled(Vector3(f.size.x/3,1,f.size.y/3)),Vector3(f.get_center().x,-0.31,f.get_center().y))*original.transform)
		for key: String in batches:
			var terrain := MultiMeshInstance3D.new()
			terrain.name = "Ground_"+key
			terrain.multimesh = MultiMesh.new()
			terrain.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			terrain.multimesh.mesh = original.mesh
			terrain.material_override = materials[key]
			terrain.multimesh.instance_count = batches[key].size()
			terrain.custom_aabb = AABB(Vector3(-210,-0.4,-150),Vector3(420,0.4,300))
			if key=="CompoundPaving": parent.get_node("SiteLandscape").add_child(terrain)
			else: parent.add_child(terrain)
			for i: int in batches[key].size(): terrain.multimesh.set_instance_transform(i,batches[key][i])
			counts[key] = batches[key].size()
	template.free()
	builder.audit["ground_material_instances"] = counts

func planting_clear(p: Vector3, radius: float) -> bool:
	if builder.on_road(p,radius+3.0): return false
	if builder.metro_hole.grow(radius+3).has_point(Vector2(p.x,p.z)): return false
	for lot: Dictionary in lots:
		if lot.rect.grow(radius).has_point(Vector2(p.x,p.z)): return false
	for path: Dictionary in builder.source_map.ground.walkways+builder.source_map.ground.park_paths:
		var route: Array = builder.revision.outer_blocks.points(path)
		for i: int in route.size()-1:
			var a: Vector3 = route[i]
			var b: Vector3 = route[i+1]
			if Geometry3D.get_closest_point_to_segment(p,a,b).distance_to(p)<radius+3: return false
	for gate: Node3D in builder.world.get_node("CompoundGates").get_children():
		if gate.position.distance_to(p)<radius+12: return false
	for entry: Node3D in builder.world.get_node("Entrances").get_children():
		if entry.has_meta("surface_position"):
			var at: Vector3 = entry.get_meta("surface_position")
			if Vector2(at.x,at.z).distance_to(Vector2(p.x,p.z))<radius+5: return false
	for item: Node3D in builder.world.get_node("Decoration").get_children():
		if item.position.distance_to(p)<radius+4: return false
	return true

func add_scenery() -> void:
	var vegetation: Node3D = builder.node(builder.world,"Vegetation")
	var selected: Array[Vector3] = []
	for z: int in range(-125,127,18):
		for x: int in range(-190,191,21):
			# Fixed sparse selection, with natural spacing and reproducible output.
			if posmod(x*13+z*7,5)>1: continue
			var at := Vector3(x+sin(float(z))*2,0,z+cos(float(x))*2)
			if not planting_clear(at,5.5): continue
			if selected.size()>=52: break
			var names: Array[String] = ["Tree_01","Tree_02","Tree_03"]
			var tree: Node3D = builder.piece("store",names[selected.size()%3],vegetation,at-Vector3(0,0.16,0),float(selected.size())*2.4,1,false)
			tree.name = "LandscapeTree_%02d"%selected.size()
			tree.set_meta("planting_radius",5.5)
			tree.set_meta("planting_position",at)
			# Trunks block walking, leaf cards do not form invisible walls.
			var trunk := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = 0.2
			cylinder.height = 2.8
			shape.shape = cylinder
			trunk.position = at+Vector3(0,1.24,0)
			trunk.add_child(shape)
			vegetation.add_child(trunk)
			selected.append(at)
			if selected.size()%3==0:
				var grass: Node3D = builder.piece("store","Grass_03",vegetation,at-Vector3(0,0.16,0),0,1,false)
				grass.set_meta("landscape_grass_position",at)
	builder.audit["added_landscape_trees"] = selected.size()
	var backdrop: Node3D = builder.node(builder.world,"Backdrop")
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://huaiyin_v6/map/godot_sky.gdshader")
	for binding: Array in [["cloud_tex_01","01"],["cloud_tex_02","03"],["night_noise_01","05"],["night_noise_02","06"]]:
		sky_mat.set_shader_parameter(binding[0],load("res://huaiyin_v6/assets/godot_skies/textures/clouds/clouds_"+binding[1]+".tres"))
	sky_mat.set_shader_parameter("cloud_density",0.32)
	sky_mat.set_shader_parameter("wind_speed",Vector2(0.018,0.01))
	sky_mat.set_shader_parameter("sun_strength",3.0)
	sky_mat.set_shader_parameter("moon_strength",1.5)
	sky_mat.set_shader_parameter("sky_day",Color(0.19,0.38,0.60))
	sky_mat.set_shader_parameter("horizon_day",Color(0.60,0.71,0.79))
	# Keep a clear blue daytime sky even with a lower, longer-shadow sun.
	sky_mat.set_shader_parameter("horizon_sunset",Color(0.43,0.52,0.63))
	sky_mat.set_shader_parameter("sky_sunset",Color(0.13,0.24,0.40))
	var atmosphere: Node3D = builder.node(builder.world,"Atmosphere")
	var environment := WorldEnvironment.new()
	environment.name = "WorldEnvironment"
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_SKY
	environment.environment.sky = Sky.new()
	environment.environment.sky.sky_material = sky_mat
	environment.environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("aabbd0")
	environment.environment.ambient_light_energy = 0.18
	environment.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	atmosphere.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-32,-28,0)
	sun.light_color = Color("ffe5c7")
	sun.light_energy = 0.46
	builder.world.set_meta("day_sun_energy",sun.light_energy)
	builder.world.set_meta("day_sun_elevation",sun.rotation_degrees.x)
	builder.world.set_meta("day_ambient_energy",environment.environment.ambient_light_energy)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220
	atmosphere.add_child(sun)
	var skyline := MeshInstance3D.new()
	skyline.name = "DistantCity"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Preserve the new 3:1 banner proportions. Alternating mirrored sections
	# join identical image edges and avoid a hard seam in the transparent skyline.
	var section_height := TAU*1100.0/24.0/3.0
	for i: int in 288:
		var a := TAU*float(i)/288
		var b := TAU*float(i+1)/288
		var lower_a := Vector3(cos(a)*1100,-18,sin(a)*500)
		var lower_b := Vector3(cos(b)*1100,-18,sin(b)*500)
		var u0 := float(i%12)/12
		var u1 := float(i%12+1)/12
		if int(i/12)%2==1:
			u0 = 1.0-u0
			u1 = 1.0-u1
		var points := [lower_a,lower_b,lower_a+Vector3(0,section_height,0),lower_b,lower_b+Vector3(0,section_height,0),lower_a+Vector3(0,section_height,0)]
		var uvs := [Vector2(u0,1),Vector2(u1,1),Vector2(u0,0),Vector2(u1,1),Vector2(u1,0),Vector2(u0,0)]
		for j: int in 6:
			st.set_uv(uvs[j])
			st.add_vertex(points[j])
	st.generate_normals()
	skyline.mesh = st.commit()
	var banner := ShaderMaterial.new()
	banner.render_priority = 2
	banner.shader = load("res://huaiyin_v6/map/skyline.gdshader")
	banner.set_shader_parameter("skyline_texture",load("res://huaiyin_v6/assets/landscape/huaiyin-distant-backdrop-v1.png"))
	skyline.material_override = banner
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.add_child(skyline)
	load("res://huaiyin_v6/map/seamless_backdrop.gd").new(builder).build(backdrop)
