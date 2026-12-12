extends "res://huaiyin_v6/map/inspect_assets.gd"

func run() -> void:
	var model := (load("res://huaiyin_v6/assets/house/House.fbx") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var items: Array = []
	var materials: Dictionary = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		var names: Array = []
		for i: int in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as StandardMaterial3D
			if mat:
				names.append(mat.resource_name)
				materials[mat.resource_name] = mat.albedo_texture.resource_path if mat.albedo_texture else ""
		items.append({"name":str(mesh.name),"min":[box.position.x,box.position.y,box.position.z],"size":[box.size.x,box.size.y,box.size.z],"materials":names})
	var f := FileAccess.open("res://huaiyin_v6/map/house_inspection.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"meshes":items,"materials":materials},"\t"))
	model.free()
	quit()
