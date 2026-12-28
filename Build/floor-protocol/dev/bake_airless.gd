extends SceneTree
const Carver=preload("res://dev/sculpt_airless.gd")
const PIECES=["cranium","jaw","tissue","pupil","shroud","sleeve","wrist","claw","token"]
const DIR="res://assets/inhale/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var library=MeshLibrary.new()
	for i in PIECES.size():
		var mesh=Carver.new().sculpt(PIECES[i])
		library.create_item(i)
		library.set_item_name(i,PIECES[i])
		library.set_item_mesh(i,mesh)
		print("AIRLESS_PART ",PIECES[i]," ",mesh.get_aabb())
	if ResourceSaver.save(library,DIR+"tenant.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--foley="): continue
		var folder=arg.trim_prefix("--foley=")
		for key in ["throat","teeth","wash","shutter","drag","squall","tangle","draw","spit","drip"]:
			var clip=AudioStreamWAV.load_from_file(folder.path_join(key+".wav"))
			if not clip or ResourceSaver.save(clip,DIR+key+".res")!=OK:
				quit(1)
				return
	print("BREATH_OK sculpt")
	quit()
