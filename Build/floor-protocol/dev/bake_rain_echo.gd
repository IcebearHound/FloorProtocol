extends SceneTree
## Bake the actual coat and ribs, not a painted double, into the two
## shadows on the road. Run after bake_watchman, 512x512, Compatibility.
const Coat=preload("res://scripts/campaign/rain_keeper.gd")
const DEST="res://assets/fieldwork/rain_echo.res"

func _initialize():
	make.call_deferred()

func make():
	var shot=SubViewport.new()
	shot.size=Vector2i(512,512)
	shot.transparent_bg=true; shot.own_world_3d=true
	shot.msaa_3d=Viewport.MSAA_4X
	shot.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(shot)
	var cam=Camera3D.new()
	shot.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.64; cam.position=Vector3(0,1.239,4.)
	var sheet=Image.create_empty(1024,512,false,Image.FORMAT_R8)
	for i in 2:
		var coat=Coat.new()
		shot.add_child(coat)
		coat.dress(i==1)
		coat.rotation.y=-.13 if i==0 else .33
		coat.animate(2.6,"waiting" if i==0 else "listen",.4)
		await process_frame
		await RenderingServer.frame_post_draw
		var mask=shot.get_texture().get_image()
		mask.convert(Image.FORMAT_RGBA8)
		var raw=mask.get_data()
		var alpha=PackedByteArray(); alpha.resize(512*512)
		for k in alpha.size(): alpha[k]=raw[k*4+3]
		var shape=Image.create_from_data(512,512,false,Image.FORMAT_R8,alpha)
		sheet.blit_rect(shape,Rect2i(0,0,512,512),Vector2i(i*512,0))
		coat.free()
	shot.queue_free()
	if not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty():
		sheet.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("shapes.png"))
	sheet.generate_mipmaps()
	var result=ResourceSaver.save(ImageTexture.create_from_image(sheet),DEST,ResourceSaver.FLAG_COMPRESS)
	print("RAIN outlines: ",error_string(result))
	await process_frame
	quit(0 if result==OK else 1)
