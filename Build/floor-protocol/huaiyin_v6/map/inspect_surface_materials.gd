extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var report: Dictionary = {"outdoor_surfaces":[],"gate_materials":{}}
	for building: Node3D in scene.get_node("Buildings").get_children():
		for m: MeshInstance3D in building.find_children("*","MeshInstance3D",true,false):
			var box: AABB = m.global_transform*m.mesh.get_aabb()
			if box.end.y>0.85 or box.position.y< -2 or box.size.y>0.65 or minf(box.size.x,box.size.z)<2: continue
			var mats: Array = []
			for i: int in m.mesh.get_surface_count():
				var mat := m.get_active_material(i)
				mats.append({"name":mat.resource_name if mat else "none","texture":mat.albedo_texture.resource_path if mat is BaseMaterial3D and mat.albedo_texture else ""})
			report.outdoor_surfaces.append({"building":str(building.name),"node":str(m.name),"bounds":str(box),"materials":mats})
	var gate := (load("res://huaiyin_v6/map/prefabs/gate_right.scn") as PackedScene).instantiate()
	root.add_child(gate)
	for m: MeshInstance3D in gate.find_children("*","MeshInstance3D",true,false):
		for i: int in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			var key := mat.resource_name
			var arrays := m.mesh.surface_get_arrays(i)
			var box := AABB()
			var first := true
			for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				var p := m.global_transform*v
				box = AABB(p,Vector3.ZERO) if first else box.expand(p)
				first = false
			if not report.gate_materials.has(key): report.gate_materials[key] = []
			report.gate_materials[key].append({"node":str(m.name),"surface":i,"bounds":str(box),"vertices":arrays[Mesh.ARRAY_VERTEX].size(),"uv":arrays[Mesh.ARRAY_TEX_UV].size() if arrays[Mesh.ARRAY_TEX_UV]!=null else 0})
	var file := FileAccess.open("res://huaiyin_v6/qa/surface_material_inspection.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report))
	gate.free()
	scene.free()
	quit()
