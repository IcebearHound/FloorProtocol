extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var failures=[]; var count=0
	for renderer in ["forward_plus","gl_compatibility"]:
		var path="res://assets/prepared/startup_"+renderer+".res"
		var package=load(path)
		var directory=str(package.pages[0]).get_base_dir()
		var paths=[path]
		for file in DirAccess.get_files_at(directory):
			if file.ends_with(".res"): paths.append(directory+"/"+file)
		for file in paths:
			count+=1
			for dependency in ResourceLoader.get_dependencies(file):
				if "/diagnostics/" in dependency or ("_pages_" in dependency and not directory+"/" in dependency): failures.append([file,dependency])
	print("STARTUP_PAGE_DEPENDENCIES ",JSON.stringify({"files":count,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
