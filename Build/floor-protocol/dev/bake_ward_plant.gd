extends SceneTree
## Rebuild from the staged project. Output only an explicit set of masters.
func _initialize():
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var assembly=preload("res://dev/ward_plant.gd")
	var lineup=["pump_room","power_house","backbone","crossover","east","east_drain","west","west_drain"]
	var ok=not output.is_empty()
	for title in lineup:
		if not ok: break
		var section=assembly.new()
		section.call(title)
		var model=section.bake()
		var file=output.path_join(title+".res")
		var tris=0
		for s in model.get_surface_count(): tris+=model.surface_get_array_index_len(s)/3
		print("NIGHT_PLANT ",title," ",tris," triangles, ",model.get_surface_count()," batches, bounds ",model.get_aabb())
		ok=tris>0 and ResourceSaver.save(model,file,ResourceSaver.FLAG_COMPRESS)==OK
	quit(0 if ok else 1)
