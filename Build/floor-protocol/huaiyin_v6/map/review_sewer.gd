extends "res://huaiyin_v6/map/build_map.gd"
func run() -> void:
	root.size = Vector2i(1000,760)
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/asset_catalog.json"))
	sources.sewer = prepare_source("sewer")
	sources.sewer.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	root.add_child(sun)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("738899")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_energy = 0.5
	root.add_child(environment)
	var stage := node(root,"Stage")
	for title: String in ["Serwers","Serwers_001","Serwers_002","Serwers_013"]:
		var model := piece("sewer",title,stage,Vector3.ZERO)
		camera.position = Vector3(12,13,16)
		camera.look_at(Vector3(0,2,0))
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp("res://huaiyin_v6/qa/"+title+".webp")
		model.free()
	sources.sewer.free()
	quit()
