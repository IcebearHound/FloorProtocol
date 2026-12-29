extends SceneTree
const Hand=preload("res://dev/sculpt_guest_hand.gd")
const DIR="res://assets/plus_one/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var mesh=Hand.new().sculpt()
	if ResourceSaver.save(mesh,DIR+"wrist.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	print("PLUS_OK hand ",mesh.get_faces().size()/3," triangles")
	quit()
