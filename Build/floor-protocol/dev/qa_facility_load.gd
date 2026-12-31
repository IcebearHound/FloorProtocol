extends SceneTree
## A standalone worker load exposes dependencies masked by the menu's warm
## font cache. Run with --verbose and check stderr through ObjectDB cleanup.
const FLOOR="res://scenes/floor_07.tscn"

func _initialize():
	run.call_deferred()

func section_stream(scene: PackedScene) -> bool:
	# Exercise partial, resumed binding before the live controllers move
	# the locker leaves. The standalone import/release test needs no saves.
	var world=load("res://scripts/world.gd").new()
	world.hide()
	root.add_child(world)
	var level=scene.instantiate()
	world.add_child(level)
	var total=0
	var pieces=0
	var fits={}
	var steps=0
	var worst=0
	var ok=true
	for sheet in level.get_node("Areas").get_children():
		var original=[]
		for parent in [sheet.get_node("Fabric"),sheet.get_node("Details")]:
			for item in parent.get_children():
				if item is InstancePlaceholder:
					original.append([parent,item.get_index(),item.name,item.get_instance_path(),item.get_stored_values(),item.get_meta("reach",0.)])
		total+=original.size()
		if original.is_empty() or sheet.finished: ok=false
		# A single work unit, then resume after a frame boundary.
		if sheet.finish_step(1,fits) or sheet.pending.is_empty(): ok=false
		await process_frame
		while not sheet.finished:
			var before=Time.get_ticks_usec()
			sheet.finish_step(before+6000,fits)
			worst=maxi(worst,Time.get_ticks_usec()-before)
			steps+=1
			await process_frame
		for row in original:
			var part=row[0].get_child(row[1])
			if not part is Node3D or part.name!=row[2] or part.scene_file_path!=row[3]: continue
			var props: Dictionary=row[4]
			if not part.position.is_equal_approx(props.get("position",Vector3.ZERO)): continue
			if not part.rotation.is_equal_approx(props.get("rotation",Vector3.ZERO)): continue
			if not part.scale.is_equal_approx(props.get("scale",Vector3.ONE)): continue
			if not is_equal_approx(float(part.get_meta("reach",0.)),float(props.get("metadata/reach",row[5]))): continue
			var mesh=part.find_child("LS_*",true,false) as MeshInstance3D
			if not mesh or not mesh.material_override is ShaderMaterial: continue
			pieces+=1
	print("SECTION_STREAM dressed=",pieces," deferred=",total," sources=",fits.size()," slices=",steps," peak_us=",worst)
	fits.clear()
	world.queue_free()
	await process_frame
	return ok and pieces==total and total>0

func run():
	for i in 2:
		if ResourceLoader.has_cached(FLOOR) or ResourceLoader.load_threaded_request(FLOOR,"PackedScene")!=OK:
			push_error("Expected a fresh threaded facility load"); quit(1); return
		while ResourceLoader.load_threaded_get_status(FLOOR)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		var scene=ResourceLoader.load_threaded_get(FLOOR) as PackedScene
		if not scene or not scene.can_instantiate():
			push_error("Facility scene did not load"); quit(1); return
		if i==0 and "--section-stream" in OS.get_cmdline_user_args():
			if not await section_stream(scene):
				push_error("Delayed floor fittings differ from the editable sheets"); quit(1); return
		scene=null
		await process_frame
		await process_frame
		if ResourceLoader.has_cached(FLOOR):
			push_error("Facility scene retained after release"); quit(1); return
		print("FACILITY_RELEASED ",i+1)
	quit()
