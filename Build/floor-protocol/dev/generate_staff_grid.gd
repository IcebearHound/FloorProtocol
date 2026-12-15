extends SceneTree
func _initialize(): call_deferred("run")
func run():
	if DisplayServer.get_name()=="headless": push_error("Staff portraits need a renderer"); quit(1); return
	root.unfocusable=true; root.position=Vector2i(-32000,-32000)
	var view=SubViewport.new()
	view.size=Vector2i(216,216)
	view.msaa_3d=Viewport.MSAA_4X
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var stage=Node3D.new(); view.add_child(stage)
	var env=WorldEnvironment.new()
	var settings=Environment.new()
	settings.background_mode=Environment.BG_COLOR; settings.background_color=Color("1a2520")
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color=Color.WHITE; settings.ambient_light_energy=.7
	env.environment=settings; stage.add_child(env)
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-20,-25,0); stage.add_child(light)
	var camera=Camera3D.new(); stage.add_child(camera)
	# Leave the top 10 px clear for the registry and phone sub-rectangles.
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=.79
	camera.position=Vector3(0,1.53,3); camera.current=true
	var atlas=Image.create_empty(972,972,false,Image.FORMAT_RGBA8)
	var entries=load("res://scripts/cast.gd").employees()
	for i in range(entries.size()):
		var body=load("res://scripts/staff_avatar.gd").new(); stage.add_child(body)
		body.build(false,3,entries[i].key)
		body.animation.play("motion/idle"); body.animation.seek(.15,true); body.animation.pause()
		body.set_process(false)
		await process_frame
		await RenderingServer.frame_post_draw
		var img=view.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
		img.resize(108,108,Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(img,Rect2i(0,0,108,108),Vector2i((i%9)*108,int(i/9)*108))
		body.free()
	if atlas.save_png("res://assets/textures/staff-grid.png")!=OK: quit(1); return
	print("STAFF_GRID_RENDERED ",entries.size())
	quit()
