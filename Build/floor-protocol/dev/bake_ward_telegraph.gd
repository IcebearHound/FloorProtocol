extends SceneTree

func _initialize():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): quit(2); return
	for key in ["relay","directory"]:
		var tooling=preload("res://dev/ward_telegraph.gd").new()
		var model=tooling.call(key)
		var path=out.path_join(key+".res")
		print("WARD_TELEGRAPH ",key," ",model.get_surface_count()," passes, bounds ",model.get_aabb())
		var result=ResourceSaver.save(model,path,ResourceSaver.FLAG_COMPRESS)
		if result!=OK: quit(result); return
	quit()
