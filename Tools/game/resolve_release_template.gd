extends SceneTree

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1: reject("Pass exactly one Windows export preset."); return
	var config=ConfigFile.new()
	if config.load("res://export_presets.cfg")!=OK: reject("Could not read export presets."); return
	var chosen=""
	for section in config.get_sections():
		var parts=section.split(".")
		if parts.size()!=2 or parts[0]!="preset" or not parts[1].is_valid_int():
			continue
		if config.get_value(section,"name","")!=args[0]: continue
		if not chosen.is_empty(): reject("Duplicate export preset name."); return
		chosen=section
	if chosen.is_empty() or config.get_value(chosen,"platform","")!="Windows Desktop":
		reject("Expected the selected Windows Desktop export preset: "+args[0]); return
	var options=chosen+".options"
	var path=str(config.get_value(options,"custom_template/release","")).strip_edges()
	if path.is_empty():
		var architecture=str(config.get_value(options,"binary_format/architecture","x86_64"))
		if architecture not in ["x86_64","x86_32","arm64"]: reject("Unknown Windows template architecture."); return
		path=standard_windows_template(architecture)
	elif path.begins_with("res://") or path.begins_with("user://"):
		path=ProjectSettings.globalize_path(path)
	elif not path.is_absolute_path():
		path=ProjectSettings.globalize_path("res://").path_join(path)
	path=path.replace("\\","/").simplify_path()
	if path.is_empty() or not path.is_absolute_path() or not FileAccess.file_exists(path):
		reject("The selected Windows release template does not exist: "+path); return
	print("RELEASE_TEMPLATE_SELECTED ",path)
	quit()

func reject(message: String):
	push_error(message)
	quit(1)

func standard_windows_template(architecture: String) -> String:
	# Match Godot 4.5's Windows EditorPaths and GODOT_VERSION_FULL_CONFIG.
	var executable=OS.get_executable_path().get_base_dir()
	var directory=OS.get_environment("APPDATA")
	if FileAccess.file_exists(executable.path_join("._sc_")) or FileAccess.file_exists(executable.path_join("_sc_")):
		directory=executable.path_join("editor_data")
	elif not directory.is_empty():
		directory=directory.path_join("Godot")
	else:
		return ""
	var info=Engine.get_version_info()
	var version="%s.%s"%[info.major,info.minor]
	if int(info.patch)>0: version+="."+str(info.patch)
	version+="."+str(info.status)
	if OS.has_feature("mono"): version+=".mono"
	if OS.has_feature("double"): version+=".double"
	return directory.path_join("export_templates").path_join(version).path_join("windows_release_"+architecture+".exe")
