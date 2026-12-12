extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1000, 760)
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/asset_catalog.json"))
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("8a9daa")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.8
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.0
	world.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 2000
	world.add_child(camera)
	camera.current = true
	DirAccess.make_dir_recursive_absolute("res://huaiyin_v6/qa")
	for spec: Array in [["pizza", Vector3(-30, 24, -20), 65.0], ["abandoned", Vector3(-40, 2, -125), 75.0], ["gas", Vector3(10, 2, -7), 70.0], ["laundry", Vector3(0, 2, -22), 50.0]]:
		var asset := (load(catalog[spec[0]]) as PackedScene).instantiate() as Node3D
		world.add_child(asset)
		camera.size = spec[2]
		camera.position = spec[1] + Vector3(35, 70, 55)
		camera.look_at(spec[1])
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp("res://huaiyin_v6/qa/source_" + spec[0] + ".webp")
		asset.free()
	quit()
