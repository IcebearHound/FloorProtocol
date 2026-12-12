extends RefCounted

static func plan(default_path: String,args: PackedStringArray,trial_id: String) -> Dictionary:
	var value=""
	for arg in args:
		if not arg.begins_with("--thermal-output="): continue
		if not value.is_empty(): return {"error":"Use exactly one --thermal-output"}
		value=arg.trim_prefix("--thermal-output=")
		if value.is_empty(): return {"error":"--thermal-output needs a new absolute .res path"}
	if value.is_empty():
		var target=ProjectSettings.globalize_path(default_path)
		var recovery=ProjectSettings.globalize_path("res://qa/offline-preparation/recovery/"+trial_id)
		var basename=target.get_file().get_basename()
		return {"error":"","target":target,"pending":recovery.path_join(basename+".pending.res"),"previous":recovery.path_join(target.get_file()),"override":false}
	var project=ProjectSettings.globalize_path("res://").replace("\\","/").simplify_path().trim_suffix("/").to_lower()
	var absolute=ProjectSettings.globalize_path(value).replace("\\","/").simplify_path()
	if value.begins_with("res://") or value.begins_with("user://") or not value.is_absolute_path() or not absolute.ends_with(".res") or absolute.to_lower().begins_with(project+"/"):
		return {"error":"--thermal-output needs a new absolute .res path outside the project"}
	return {"error":"","target":absolute,"pending":absolute.get_basename()+".pending.res","previous":"","override":true}

static func reserve(output: Dictionary) -> String:
	if occupied(output.pending) or (output.override and occupied(output.target)) or (not output.override and occupied(output.previous)):
		return "Preserve the existing thermal output or pending/recovery file."
	if not output.override and DirAccess.make_dir_recursive_absolute(output.pending.get_base_dir())!=OK:
		return "Could not create thermal recovery directory: "+output.pending.get_base_dir()
	return ""

static func occupied(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)

static func promote(output: Dictionary) -> String:
	if not FileAccess.file_exists(output.pending): return "Missing validated pending output: "+output.pending
	if output.override and occupied(output.target): return "Refusing to overwrite candidate output: "+output.target
	var held=false
	if not output.override and occupied(output.target):
		if occupied(output.previous) or not FileAccess.file_exists(output.target) or DirAccess.rename_absolute(output.target,output.previous)!=OK:
			return "Could not reserve previous thermal output: "+output.target
		held=true
	# Godot 4.5.1 removes an existing destination before trying the Windows
	# rename. Never call it with the live predecessor still at that destination.
	if not occupied(output.target) and DirAccess.rename_absolute(output.pending,output.target)==OK:
		if held: print(output.get("label","THERMAL_PREPARATION"),"_RECOVERY previous=",output.previous," target=",output.target)
		return ""
	if held:
		if occupied(output.target) or DirAccess.rename_absolute(output.previous,output.target)!=OK:
			return "Thermal promotion failed; restore retained predecessor "+output.previous+" to "+output.target
		return "Thermal promotion failed; previous product restored at "+output.target
	return "Thermal promotion failed; pending output retained at "+output.pending
