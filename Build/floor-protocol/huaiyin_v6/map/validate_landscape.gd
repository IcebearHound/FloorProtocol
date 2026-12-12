extends "res://huaiyin_v6/map/validate_revision.gd"

func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	var original := (load("res://huaiyin_v6/assets/house/House.fbx") as PackedScene).instantiate() as Node3D
	root.add_child(original)
	var roof_count := 0
	for id: String in ["A02","A03"]:
		var house := scene.get_node("Buildings/"+id) as Node3D
		check(house.get_meta("source_scene","")=="res://huaiyin_v6/assets/house/House.fbx",id+" uses the linked original House")
		check(house.get_meta("kept_mesh_count",0)==453,id+" retains all 453 furnished-home and garden meshes")
		check(house.scale.is_equal_approx(Vector3.ONE),id+" original scale")
		for title: String in ["Home_001","Home_002","Home_003","Home_005","Home","Ceiling","Ceiling_01","Floor","Fence_003","Rocks","Water"]:
			var actual := house.find_child(title,true,false) as MeshInstance3D
			var source := original.find_child(title,true,false) as MeshInstance3D
			check(actual!=null and source!=null,id+" preserves "+title)
			if actual==null or source==null: continue
			check(actual.mesh.get_surface_count()==source.mesh.get_surface_count(),title+" original surface count")
			for i: int in actual.mesh.get_surface_count():
				var av := actual.mesh.surface_get_arrays(i)
				var sv := source.mesh.surface_get_arrays(i)
				check(av[Mesh.ARRAY_VERTEX]==sv[Mesh.ARRAY_VERTEX],title+" original vertices")
				check(av[Mesh.ARRAY_TEX_UV]==sv[Mesh.ARRAY_TEX_UV],title+" original UVs")
				var mat := actual.get_active_material(i) as StandardMaterial3D
				if mat and mat.resource_name=="RooftilesSlate":
					roof_count += 1
					check(mat.albedo_texture!=null,title+" original roof texture bound")
		check(house.find_child("Floor_01",true,false).get_meta("functional_opening",false),id+" bathroom floor is cut for its shaft")
		check(house.find_child("grass_soil",true,false).get_meta("functional_opening",false),id+" underlying garden ground also leaves the shaft clear")
		check(house.has_node("BathroomDoor"),id+" ground floor bathroom door present")
	check(roof_count>=10,"Both houses have all five tiled roof assemblies")
	var hole: Rect2 = scene.get_meta("metro_entrance_hole")
	var surfaces: Array[String] = []
	for batch: Node in scene.get_node("Ground").get_children():
		if not batch is MultiMeshInstance3D: continue
		var mat := batch.material_override as ShaderMaterial
		check(mat!=null,"Ground material assigned")
		if not mat: continue
		var tex: Texture2D = mat.get_shader_parameter("source_texture")
		check(tex!=null,"Ground texture bound")
		surfaces.append(mat.resource_name)
		check(batch.multimesh.instance_count>0,"Ground batch populated")
		for i: int in batch.multimesh.instance_count:
			var box: AABB = batch.multimesh.get_instance_transform(i)*batch.multimesh.mesh.get_aabb()
			var rect := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			check(not rect.intersects(hole.grow(-0.01)),"Visible ground leaves metro stairs open")
	check(surfaces.size()==6,"Six distinct ground treatments")
	var compound: Rect2 = scene.get_meta("compound_bounds")
	var paving := scene.get_node("Ground/SiteLandscape/Ground_CompoundPaving") as MultiMeshInstance3D
	var entrance_material: Material = scene.get_node("Ground/Walkways").find_children("*","MeshInstance3D",true,false)[0].material_override
	check(paving.material_override==entrance_material,"Compound floor shares the entrance tile resource and world-coordinate grid")
	for i: int in paving.multimesh.instance_count:
		var box: AABB = paving.multimesh.get_instance_transform(i)*paving.multimesh.mesh.get_aabb()
		var rect := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		check(compound.grow(0.001).encloses(rect),"Unified compound paving stays inside the fence")
		for opening: Rect2 in scene.get_meta("surface_openings"):
			check(not rect.intersects(opening.grow(-0.001)),"Unified floor keeps shaft openings clear")
	for key: String in ["ResidentialBrick","CivicStone","ServiceConcrete","CommercialAsphalt"]:
		var batch := scene.get_node("Ground/Ground_"+key) as MultiMeshInstance3D
		for i: int in batch.multimesh.instance_count:
			var box: AABB = batch.multimesh.get_instance_transform(i)*batch.multimesh.mesh.get_aabb()
			check(not Rect2(box.position.x,box.position.z,box.size.x,box.size.z).intersects(compound.grow(-0.001)),"No mismatched hardscape batch remains inside compound")
	for id: String in ["A02","A03"]:
		var drive := scene.get_node("Buildings/"+id).find_child("ConcreteBare",true,false) as MeshInstance3D
		for i: int in drive.mesh.get_surface_count():
			check(drive.get_active_material(i)==entrance_material,"House exterior driveway uses the entrance tile grid")
	for id: String in ["A02","A03"]:
		var lawn := scene.get_node("Buildings/"+id).find_child("grass_soil",true,false) as MeshInstance3D
		var grass_material := lawn.get_active_material(0) as ShaderMaterial
		check(grass_material!=null,"House garden finish survives scene serialization")
		if grass_material:
			check(grass_material.get_shader_parameter("source_texture")==scene.get_node("Ground/Ground_Lawn").material_override.get_shader_parameter("source_texture"),id+" garden and neighborhood use the same lawn image")
	var tree_count := 0
	for tree: Node3D in scene.get_node("Vegetation").get_children():
		if not tree.has_meta("planting_position"): continue
		tree_count += 1
		var at: Vector3 = tree.get_meta("planting_position")
		check(not hole.grow(8).has_point(Vector2(at.x,at.z)),"Tree clears station entry")
		for building: Node3D in scene.get_node("Buildings").get_children():
			var box := model_box(building)
			var rect := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			check(not rect.grow(5.5).has_point(Vector2(at.x,at.z)),"Tree clears building "+str(building.name))
	check(tree_count>10 and tree_count<=52,"Moderate additional planting")
	var site := scene.get_node("Ground/SiteLandscape")
	var zones: Array = scene.get_meta("ground_finish_zones")
	var extra_trees: Array = site.get_meta("planted_positions")
	check(extra_trees.size()>0,"Shared gardens contain planted native assets")
	var all_trees: Array = extra_trees.duplicate()
	for tree: Node3D in scene.get_node("Vegetation").get_children():
		if tree.has_meta("planting_position"): all_trees.append(tree.get_meta("planting_position"))
	for p: Vector3 in all_trees:
		var finish := "Lawn"
		for zone: Dictionary in zones:
			if zone.rect.has_point(Vector2(p.x,p.z)):
				finish = zone.surface
				break
		check(finish in ["Lawn","CampGrass"],"Every landscape tree is rooted in a garden or tree bed")
	for p: Vector3 in extra_trees:
		for zone: Dictionary in zones:
			if zone.surface in ["Lawn","CampGrass"]: continue
			check(not zone.rect.grow(5.5).has_point(Vector2(p.x,p.z)),"New grass clusters clear paving and source plots")
	for grass: Node3D in scene.get_node("Vegetation").get_children():
		if not grass.has_meta("landscape_grass_position"): continue
		var p: Vector3 = grass.get_meta("landscape_grass_position")
		for zone: Dictionary in zones:
			if zone.surface in ["Lawn","CampGrass"]: continue
			check(not zone.rect.grow(5.5).has_point(Vector2(p.x,p.z)),"Complete decorative grass clumps clear new garden walks")
	var edging: MultiMesh = site.get_node("GardenEdging").multimesh
	for i: int in edging.instance_count:
		var box: AABB = edging.get_instance_transform(i)*edging.mesh.get_aabb()
		var rect := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		for opening: Rect2 in scene.get_meta("surface_openings"):
			check(not rect.intersects(opening),"Garden edging leaves all access shafts open")
	var env: Environment = scene.get_node("Atmosphere/WorldEnvironment").environment
	check(env.background_mode==Environment.BG_SKY,"Asset sky saved in main map")
	var sky := env.sky.sky_material as ShaderMaterial
	for binding: String in ["cloud_tex_01","cloud_tex_02","night_noise_01","night_noise_02"]:
		check(sky.get_shader_parameter(binding)!=null,"Sky resource "+binding)
	check(scene.has_node("Backdrop/DistantCity"),"Indexed skyline present")
	var city: ShaderMaterial = scene.get_node("Backdrop/DistantCity").material_override
	var backdrop_texture: Texture2D = city.get_shader_parameter("skyline_texture")
	check(backdrop_texture.resource_path.ends_with("huaiyin-distant-backdrop-v1.png"),"Generated neighborhood skyline connected")
	for mesh: MultiMeshInstance3D in scene.get_node("Backdrop").find_children("*","MultiMeshInstance3D",true,false):
		check(not "house" in str(mesh.get_meta("asset_source","")).to_lower(),"Backdrop contains no repeated House meshes")
	write_report("res://huaiyin_v6/qa/landscape_validation.json",{"issues":issues,"house_meshes_each":453,"roof_surfaces":roof_count,"ground_materials":surfaces,"new_trees":tree_count})
	print("LANDSCAPE_VALIDATED ",issues)
	original.free()
	scene.free()
	await process_frame
	await process_frame
	quit(0 if issues.is_empty() else 1)
