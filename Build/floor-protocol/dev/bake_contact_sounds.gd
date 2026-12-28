extends SceneTree
## See Tools/game/Breathe-Foley.py. Only install the contact cues; never
## re-encode the source library or change sounds already used in the world.
const Sources=preload("res://scripts/campaign/strike_foley.gd")
const DIR="res://assets/inhale/"

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--foley="): continue
		var folder=arg.trim_prefix("--foley=")
		for key in Sources.SOURCES:
			var clip=AudioStreamWAV.load_from_file(folder.path_join(key+".wav"))
			if not clip or clip.mix_rate!=32000 or clip.get_length()<=.5 or clip.get_length()>=1.5:
				quit(1)
				return
			if ResourceSaver.save(clip,DIR+key+".res")!=OK:
				quit(1)
				return
		print("BREATH_OK contact sounds ",Sources.SOURCES.size())
		quit()
		return
	push_error("Provide --foley=<absolute_folder> after --")
	quit(1)
