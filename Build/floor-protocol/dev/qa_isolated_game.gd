extends "res://scripts/game.gd"
## Same procedural main scene, with preferences isolated from real players.
var qa_settings_path="user://qa-five-day-preferences.cfg"
func _init():
	if "--diagnostic-main-thread-load" in OS.get_cmdline_user_args():
		campaign_loading.free()
		campaign_loading=preload("res://dev/diagnostic_main_thread_loader.gd").new()
func _load_settings(_path: String="user://preferences.cfg"):
	super._load_settings(qa_settings_path)
func save_settings(_path: String="user://preferences.cfg"):
	return super.save_settings(qa_settings_path)
