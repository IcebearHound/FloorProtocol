extends SceneTree

func _initialize():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): quit(2); return
	var assembly=preload("res://dev/ward_desk.gd").new()
	var model=assembly.whole()
	var path=out.path_join("registration.res")
	print("WARD_DESK ",model.get_surface_count()," passes, bounds ",model.get_aabb())
	quit(ResourceSaver.save(model,path,ResourceSaver.FLAG_COMPRESS))
