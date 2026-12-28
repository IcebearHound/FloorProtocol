extends SceneTree
## FP6, headless. Wall runs in House A coordinates. The rolled paint
## lives on the original walls; this is just the two physical profiles.
func _initialize():
	var cutter=preload("res://dev/bedroom_joinery.gd").new()
	for part in ["west","north","south","passage"]: cutter.call(part)
	var mesh=cutter.bake()
	if mesh.get_surface_count()!=1 or ResourceSaver.save(mesh,"res://assets/after_hours/wainscot.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1);return
	print("BEDROOM MOULDING ",mesh.get_aabb()," faces=",mesh.surface_get_array_index_len(0)/3)
	quit()
