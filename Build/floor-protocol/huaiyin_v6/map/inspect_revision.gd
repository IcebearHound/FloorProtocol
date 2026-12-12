extends "res://huaiyin_v6/map/build_map.gd"
func run() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/asset_catalog.json"))
	var report: Dictionary = {}
	for key: String in ["gatehouse","metro","trailer","mine"]:
		var model := prepare_source(key)
		var items: Array = []
		for m: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			var mats: Array = []
			for i: int in m.mesh.get_surface_count():
				var mat := m.get_active_material(i) as StandardMaterial3D
				if mat:
					mats.append({"name":mat.resource_name,"albedo":mat.albedo_texture.resource_path if mat.albedo_texture else "","color":str(mat.albedo_color),"transparency":mat.transparency})
			items.append({"node":str(m.name),"materials":mats})
			if key=="metro":
				collision_for(m)
		report[key] = {"bindings":items}
		if key=="metro":
			await physics_frame
			await physics_frame
			var samples: Array = []
			var space := model.get_world_3d().direct_space_state
			for z: float in [-10,5,22,48,56,62,70,76]:
				var row: Array = []
				for x: float in [4,6,8,10,12,14,16,18,20,24,28]:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,13,z),Vector3(x,-1,z)))
					row.append([x,hit.get("position",Vector3(0,-999,0)).y])
				samples.append({"z":z,"heights":row})
			report[key].roof_samples = samples
		model.free()
	var f := FileAccess.open("res://huaiyin_v6/map/revision_inspection.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	quit()
