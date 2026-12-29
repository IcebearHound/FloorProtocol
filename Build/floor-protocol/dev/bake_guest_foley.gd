extends SceneTree
## Rebuild against the explicit list so a broken or truncated clip cannot ship.
const Guest=preload("res://scripts/campaign/guest_foley.gd")

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--foley="): continue
		var folder=arg.trim_prefix("--foley=")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Guest.DIR))
		for key in Guest.CUES:
			var sample=AudioStreamWAV.load_from_file(folder.path_join(key+".wav"))
			if not sample or sample.stereo or sample.mix_rate!=32000 or sample.get_length()<.32 or sample.get_length()>6.:
				quit(1)
				return
			var path=Guest.DIR+key+".res"
			if FileAccess.file_exists(path):
				var previous=load(path)
				if previous is AudioStreamWAV and previous.data==sample.data and previous.mix_rate==sample.mix_rate and previous.format==sample.format and not previous.stereo: continue
			if ResourceSaver.save(sample,path)!=OK:
				quit(1)
				return
		print("PLUS_OK foley ",Guest.CUES.size())
		quit()
		return
	push_error("Provide --foley=<absolute_folder> after --")
	quit(1)
