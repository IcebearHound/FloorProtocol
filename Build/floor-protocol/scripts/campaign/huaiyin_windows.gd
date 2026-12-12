extends RefCounted
static func apply(map: Node3D):
	preload("res://scripts/campaign/huaiyin_building_glass.gd").apply(map)
	if map.has_meta("transparent_house_windows"): return
	var glass=ShaderMaterial.new(); glass.shader=preload("res://shaders/house_window.gdshader")
	glass.resource_name="House clear weathered glass"
	var count=0
	for key in ["A02","A03"]:
		for mesh in map.get_node("Buildings/"+key).get_children():
			if not mesh is MeshInstance3D: continue
			var name=str(mesh.name)
			if name!="Glass" and not name.begins_with("Glass_00") and not name.begins_with("garden_gate"): continue
			for i in mesh.mesh.get_surface_count():
				var source=mesh.get_active_material(i)
				if source and source.resource_name=="Glass":
					mesh.set_surface_override_material(i,glass); count+=1
	map.set_meta("transparent_house_windows",count)
