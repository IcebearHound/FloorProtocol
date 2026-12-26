extends SceneTree
## Render the shop cutouts from the exact same in-game meshes as the street.
## Run after bake_watch_round.gd with a graphics backend, -- --bake-icons.
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
func _initialize(): call_deferred("shoot")

func shoot():
	var original="--utility" in OS.get_cmdline_user_args()
	var kit=load(Vehicle.FLEET if original else Vehicle.kit_path()).instantiate()
	var view=SubViewport.new()
	view.own_world_3d=true; view.transparent_bg=true
	view.size=Vector2i(960,600)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(kit)
	var scene=WorldEnvironment.new(); var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f2f5ff"); env.ambient_light_energy=.76
	scene.environment=env; view.add_child(scene)
	for light in [[Vector3(3.,4.,-2.),1.7,Color("fff5df")],[Vector3(-2.,1.,2.),1.4,Color("d3e4ff")],[Vector3(.5,1.,2.),.53,Color("ffdeba")]]:
		var sun=DirectionalLight3D.new(); view.add_child(sun)
		sun.position=light[0]; sun.light_energy=light[1]; sun.light_color=light[2]; sun.look_at(Vector3.ZERO)
	var eye=Camera3D.new(); view.add_child(eye)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	for name in ["Board","Motorcycle"]:
		var bike=name=="Motorcycle"
		kit.get_node("Board").visible=not bike; kit.get_node("Motorcycle").visible=bike
		eye.size=1.68 if bike else .59
		var aim=Vector3(0,.685,0) if bike else Vector3(0,.148,0)
		eye.position=aim+(Vector3(3.4,1.09,-2.21) if bike else Vector3(-1.75,1.94,-3.9))
		eye.look_at(aim)
		await process_frame; await RenderingServer.frame_post_draw
		var photo=view.get_texture().get_image()
		print("WATCH_ICON ",name," corner ",photo.get_pixel(0,0))
		if not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty():
			photo.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(name+".png"))
		if "--bake-icons" in OS.get_cmdline_user_args():
			photo.resize(384,240,Image.INTERPOLATE_LANCZOS)
			photo.fix_alpha_edges(); photo.generate_mipmaps()
			var texture=PortableCompressedTexture2D.new()
			texture.keep_compressed_buffer=true
			texture.create_from_image(photo,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			var key="utility" if bike and original else name.to_lower()
			var path="res://assets/rides/"+key+".res"
			if ResourceSaver.save(texture,path)!=OK: quit(1); return
			var restored=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
			if restored.get_image().get_size()!=Vector2i(384,240): quit(1); return
	view.free()
	print("WATCH_PREVIEW_OK")
	quit()
