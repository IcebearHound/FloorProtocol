extends "res://huaiyin_v6/map/validate_map.gd"
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var preview := (load("res://huaiyin_v6/preview/preview.tscn") as PackedScene).instantiate()
	root.add_child(preview)
	await physics_frame
	await physics_frame
	for entry: Node3D in preview.access_points:
		preview.walking = true
		preview.walker.position = entry.get_meta("surface_position")
		preview.use_entrance()
		if preview.climbing:
			var start: Vector3 = preview.walker.position
			for i: int in 12: await physics_frame
			check(preview.walker.position.is_equal_approx(start),str(entry.name)+" waits for hatch to open before climbing")
			preview.use_entrance()
			check(preview.climb_phase=="opening",str(entry.name)+" ignores repeated interaction while opening")
		for frame: int in 1800:
			if not preview.climbing: break
			await physics_frame
		check(not preview.climbing,str(entry.name)+" descent finishes within timeout")
		if preview.walker.position.y > -4:
			issues.append(str(entry.name)+" descent failed")
		for i: int in 35:
			await physics_frame
		if not preview.walker.is_on_floor():
			print("LANDING ",entry.name," ",preview.walker.position," velocity ",preview.walker.velocity)
			issues.append(str(entry.name)+" underground landing failed")
		preview.use_entrance()
		for frame: int in 1800:
			if not preview.climbing: break
			await physics_frame
		check(not preview.climbing,str(entry.name)+" ascent finishes within timeout")
		if entry.get_meta("access_type","")=="ladder":
			var cover: Node3D = preview.world.get_node(entry.get_meta("cover_path"))
			check(absf(cover.rotation.z)<0.001,str(entry.name)+" cover closed after round trip")
			for body: StaticBody3D in cover.find_children("*","StaticBody3D",true,false):
				check(body.collision_layer==1,str(entry.name)+" closed hatch collision restored")
		if preview.walker.position.y < -4:
			issues.append(str(entry.name)+" ascent failed")
		for i: int in 35:
			await physics_frame
		if not preview.walker.is_on_floor():
			issues.append(str(entry.name)+" surface landing failed")
	preview.set_inspection_layer(true)
	check(not preview.world.get_node("Vegetation").visible and not preview.world.get_node("Backdrop").visible,"Underground inspection hides scenery")
	preview.overview()
	if not preview.world.get_node("Ground").visible or preview.walking:
		issues.append("Home did not restore the surface overview")
	check(preview.world.get_node("Vegetation").visible and preview.world.get_node("Backdrop").visible,"Overview restores scenery")
	preview.set_night(true)
	var env: Environment = preview.world.get_node("Atmosphere/WorldEnvironment").environment
	check(env.sky.sky_material is PanoramaSkyMaterial,"Night uses original asset panorama")
	check(is_equal_approx(preview.sun.light_energy,0.05),"Night lighting")
	for material: ShaderMaterial in preview.world.get_node("Backdrop").get_meta("distance_materials",[]):
		check(is_zero_approx(float(material.get_shader_parameter("daylight"))),"All background distance materials follow night")
	preview.set_night(false)
	check(env.sky.sky_material==preview.day_sky,"Day sky restored")
	check(is_equal_approx(preview.sun.light_energy,preview.world.get_meta("day_sun_energy")),"Day toggle restores authored atmosphere")
	for material: ShaderMaterial in preview.world.get_node("Backdrop").get_meta("distance_materials",[]):
		check(is_equal_approx(float(material.get_shader_parameter("daylight")),1.0),"All background distance materials restore day")
	write_report("res://huaiyin_v6/qa/preview_validation.json",{"issues":issues,"round_trip_entrances":preview.access_points.size()})
	print("PREVIEW_VALIDATED ",JSON.stringify(issues))
	preview.free()
	quit(0 if issues.is_empty() else 1)
