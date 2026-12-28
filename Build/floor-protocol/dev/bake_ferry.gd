extends SceneTree
func _initialize():
	for key in ["packet","paddle","passage"]:
		var ship=preload("res://dev/clockwork_ferry.gd").new()
		var mesh=ship.build(key)
		var path="res://assets/after_hours/berth_"+key+".res"
		print("TOY ",key," faces=",mesh.get_faces().size()/3," ",mesh.get_aabb())
		if mesh.get_surface_count()<1 or ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit()
