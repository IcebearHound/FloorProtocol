extends SceneTree
const Press=preload("res://dev/sublevel_press.gd")
const PARTS=["leaf","frame","pump","well","rack","chain","tag","ward"]
func _initialize():
	var kit=MeshLibrary.new()
	for i in PARTS.size():
		var mesh=Press.new().cast_piece(PARTS[i])
		assert(mesh.get_surface_count()>0)
		kit.create_item(i)
		kit.set_item_name(i,PARTS[i])
		kit.set_item_mesh(i,mesh)
		print("SUBLEVEL ",PARTS[i]," ",mesh.get_aabb())
	var error=ResourceSaver.save(kit,"res://assets/inhale/sublevel.res",ResourceSaver.FLAG_COMPRESS)
	if error==OK: print("BREATH_OK drained")
	quit(error)
