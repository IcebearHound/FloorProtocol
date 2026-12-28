extends SceneTree
## Keep the original volume (including the covered return behind the frame).
func _initialize():
	var rooms=load("res://huaiyin_v6/map/prefabs/house.tscn").instantiate()
	var seat=rooms.get_node("Home_018")
	var old=seat.transform*seat.mesh.get_aabb()
	var mesh=preload("res://dev/sill_settee.gd").new().fitted(seat)
	var fitted=seat.transform*mesh.get_aabb()
	print("SETTEE ",old," -> ",fitted," faces=",mesh.get_faces().size()/3)
	rooms.free()
	if mesh.get_surface_count()!=5 or old.position.distance_to(fitted.position)+old.end.distance_to(fitted.end)>.0001:
		quit(1)
		return
	var result=ResourceSaver.save(mesh,"res://assets/after_hours/baize.res",ResourceSaver.FLAG_COMPRESS)
	quit(0 if result==OK else 1)
