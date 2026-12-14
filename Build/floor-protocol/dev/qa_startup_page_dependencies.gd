extends SceneTree
func _initialize(): call_deferred("run")
func sharing_checks(failures: Array):
	var writer=preload("res://dev/startup_page_writer.gd").new()
	var shell=BoxShape3D.new()
	var repeated=SphereShape3D.new()
	var local=BoxShape3D.new()
	var mesh=ArrayMesh.new()
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	var vertices=PackedVector3Array(); vertices.resize(writer.SENSOR_MESH_VERTICES)
	for i in vertices.size(): vertices[i]=Vector3(i,0,0)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS,arrays)
	var material=StandardMaterial3D.new()
	mesh.surface_set_material(0,material)
	writer.collect(shell,-1)
	writer.collect([shell,local,repeated,mesh],0)
	writer.collect(repeated,1)
	writer.share_sensor_meshes()
	for resource in [shell,repeated,mesh,material]:
		if not writer.shared.has(resource): failures.append("Lost shared dependency: "+resource.get_class())
	if writer.shared.has(local): failures.append("Page-local shape escaped to a separate file")

func run():
	var failures=[]; var count=0
	sharing_checks(failures)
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
