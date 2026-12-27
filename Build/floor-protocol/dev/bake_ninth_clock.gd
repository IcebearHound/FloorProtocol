extends SceneTree

func _initialize():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): quit(2); return
	for key in ["case","press"]:
		var die=preload("res://dev/ninth_die.gd").new()
		var model=die.call(key)
		var path=out.path_join("ninth_"+key+".res")
		print("CLOCK ",key," ",model.get_surface_count()," passes, bounds ",model.get_aabb())
		var result=ResourceSaver.save(model,path,ResourceSaver.FLAG_COMPRESS)
		if result!=OK: quit(result); return
	quit()
