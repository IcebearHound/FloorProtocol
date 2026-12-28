extends SceneTree
## FP6 headless. The versioned meshes are also used by prepared maps.
const Mold=preload("res://dev/winch_cast.gd")
const OUT="res://assets/after_hours/winch/"
func _initialize():
	if DirAccess.make_dir_recursive_absolute(OUT)!=OK: quit(1); return
	for label in ["upright","crossbar","housing","crank","deputy","latch_tower","slide","beacon","cage","carriage"]:
		var shape=Mold.new()
		var result=shape.call(label)
		var mesh=result if result is ArrayMesh else shape.bake()
		var count=0
		for i in mesh.get_surface_count(): count+=mesh.surface_get_array_index_len(i)/3
		if not count or ResourceSaver.save(mesh,OUT+label+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Bad winch pressing: "+label); quit(1); return
		print("PRESS ",label," surfaces=",mesh.get_surface_count()," faces=",count)
	quit()
