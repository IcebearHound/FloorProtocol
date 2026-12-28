extends SceneTree
const Tailor=preload("res://dev/sculpt_last_shift.gd")
const PIECES=["clinch","blister","ragged_socket","rack","tongue","struts"]
const DEST="res://assets/inhale/unsealed.res"

func _initialize():
	var library=MeshLibrary.new()
	for i in PIECES.size():
		var part=Tailor.new().sculpt(PIECES[i])
		if not part or not part.get_aabb().has_volume():
			quit(1)
			return
		library.create_item(i)
		library.set_item_name(i,PIECES[i])
		library.set_item_mesh(i,part)
		print("SHIFT_PART ",PIECES[i]," ",part.get_aabb())
	if ResourceSaver.save(library,DEST,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	print("BREATH_OK stitches")
	quit()
