extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func bounds_of(node: Node3D) -> AABB:
	var bounds := AABB()
	var started := false
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for item in meshes:
		var mesh := item as MeshInstance3D
		if mesh.mesh == null:
			continue
		var box: AABB = node.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()
		bounds = bounds.merge(box) if started else box
		started = true
	return bounds

func run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/asset_catalog.json"))
	var report: Dictionary = {}
	for key: String in catalog:
		if key.begins_with("downtown/") and key not in ["downtown/Street_2Lane_noSidewalk", "downtown/Street_4WayIntersection", "downtown/Sidewalk_Straight_3m", "downtown/Street_2Lane", "downtown/Building_Small_1"]:
			continue
		var packed := load(catalog[key]) as PackedScene
		if packed == null:
			push_error("Cannot load " + key)
			continue
		var model := packed.instantiate() as Node3D
		root.add_child(model)
		var box := bounds_of(model)
		var items: Array = []
		var materials: Dictionary = {}
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var mb: AABB = mesh.global_transform * mesh.mesh.get_aabb()
			items.append({"name": str(mesh.name), "path": str(model.get_path_to(mesh)), "min": [mb.position.x, mb.position.y, mb.position.z], "size": [mb.size.x, mb.size.y, mb.size.z]})
			for surface: int in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface) as StandardMaterial3D
				if material != null:
					materials[material.resource_name] = {"albedo": material.albedo_texture.resource_path if material.albedo_texture else "", "color": str(material.albedo_color)}
		report[key] = {"min": [box.position.x, box.position.y, box.position.z], "size": [box.size.x, box.size.y, box.size.z], "meshes": items, "materials": materials}
		print(key, " ", box, " mesh_count=", items.size())
		model.free()
	var output := FileAccess.open("res://huaiyin_v6/map/imported_inspection.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	quit()
