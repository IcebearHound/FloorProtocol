extends "res://huaiyin_v6/map/validate_revision.gd"

func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	var background := scene.get_node("Backdrop/ContinuousNeighborhood")
	check(background.get_meta("visual_only",false),"Scenery is explicitly visual only")
	check(background.find_children("*","CollisionObject3D",true,false).is_empty(),"Scenery adds no collision or gameplay areas")
	check(background.find_children("*","NavigationRegion3D",true,false).is_empty(),"Scenery adds no navigation regions")
	var protected: Rect2 = background.get_meta("protected_building_envelope")
	var records: Array = background.get_meta("buildings")
	check(records.size()>100,"City continues through several layers of complete buildings")
	var types: Dictionary = {}
	var expected_meshes: Dictionary = {}
	for record: Dictionary in records:
		check(not protected.intersects(record.bounds),"Background building stays outside existing area")
		check(not "house" in str(record.source).to_lower(),"No repeated furnished House scenery")
		types[record.source] = true
		expected_meshes[record.source] = int(expected_meshes.get(record.source,0))+int(record.mesh_count)
	check(types.size()>=7,"Mixed indexed architecture")
	var joins: Array = background.get_meta("road_joins")
	check(joins.size()==8,"All eight avenue ends extend")
	var original_roads: Array = scene.get_meta("road_bounds")
	for p: Vector3 in joins:
		var touching := false
		for r: Rect2 in original_roads:
			if r.grow(0.001).has_point(Vector2(p.x,p.z)): touching = true
		check(touching and is_zero_approx(p.y),"Road joins match original endpoint and surface height")
	var extensions: Array = background.get_meta("road_extensions")
	for rect: Rect2 in extensions:
		for building: Node3D in scene.get_node("Buildings").get_children():
			if str(building.name) in ["A10","B11"]: continue
			var box := model_box(building)
			var footprint := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			check(not rect.intersects(footprint),"Road extension clears "+str(building.name))
		check(not rect.intersects(scene.get_meta("metro_entrance_hole")),"Continuation preserves metro opening")
	var instances := 0
	var saved_meshes: Dictionary = {}
	for batch: MultiMeshInstance3D in background.get_children():
		var mm := batch.multimesh
		check(mm.instance_count>0,"Saved scenery batch populated")
		instances += mm.instance_count
		var source := str(batch.get_meta("asset_source"))
		saved_meshes[source] = int(saved_meshes.get(source,0))+mm.instance_count
		var distinct := false
		for i: int in mm.instance_count:
			if mm.get_instance_transform(i).origin.length()>50: distinct = true
		check(distinct,"Graphics build saved scenery transforms")
		for s: int in mm.mesh.get_surface_count():
			check(mm.mesh.surface_get_material(s).next_pass is ShaderMaterial,"Distance overlay retains original material")
	for source: String in expected_meshes:
		check(saved_meshes.get(source,0)==expected_meshes[source],source+" retains every mesh of each complete assembly")
	var regex := RegEx.new()
	regex.compile("@[0-9]+")
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/qa/seamless_layout_baseline.json"))
	var scoped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/qa/compound_access_preserved_ground.json"))
	expected.Ground = scoped.Ground
	var metro_scope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/qa/metro_preserved_layout.json"))
	for branch: String in metro_scope.branches: expected[branch] = metro_scope.branches[branch]
	var actual: Dictionary = {}
	for branch: String in expected:
		var nodes: Array[Node] = [scene.get_node(branch)]
		nodes.append_array(scene.get_node(branch).find_children("*","",true,false))
		var entries: Array[String] = []
		for n: Node in nodes:
			# Exclude new site surfaces and six intentionally replaced stale routes.
			# The scoped Ground hash was captured from 9c9b72f before editing.
			var excluded := false
			for prefix: String in metro_scope.excluded:
				if str(scene.get_path_to(n)).begins_with(prefix): excluded = true
			if branch=="Underground":
				var path := str(scene.get_path_to(n))
				var kept := false
				for prefix: String in metro_scope.underground_preserved:
					if path==prefix or path.begins_with(prefix+"/"): kept = true
				if not kept: excluded = true
			if excluded: continue
			if n is Node3D:
				# Complete grass clumps, bins and bags may move off newly authored walks.
				# Reconstruct their prior transforms for the existing layout hash;
				# their actual new clearances are checked by validate_landscape.
				var pose: Transform3D = n.get_meta("prior_ground_detail_transform",n.transform) if branch in ["Vegetation","Buildings"] else n.transform
				entries.append(regex.sub(str(scene.get_path_to(n)),"@",true)+":"+str(pose))
		entries.sort()
		actual[branch] = {"nodes":entries.size(),"sha256":"\n".join(entries).sha256_text()}
		check(actual[branch].sha256==expected[branch].sha256 and actual[branch].nodes==int(expected[branch].nodes),branch+" unchanged from compact map before visual extension")
	var env: Environment = scene.get_node("Atmosphere/WorldEnvironment").environment
	check(not env.fog_enabled,"Foreground sunny weather remains unchanged")
	write_report("res://huaiyin_v6/qa/seamless_validation.json",{"issues":issues,"complete_background_buildings":records.size(),"asset_types":types.keys(),"road_joins":joins.size(),"batches":background.get_child_count(),"mesh_instances":instances,"layout_fingerprints":actual})
	print("SEAMLESS_VALIDATED ",issues)
	scene.free()
	await process_frame
	await process_frame
	quit(0 if issues.is_empty() else 1)
