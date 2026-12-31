extends Node
## Standalone scene so the same test runs with an editor or a native template.
## Use the real embedded TV and its decoder, without requiring the menu camera.
var game={"pointer":self}
var panel=preload("res://scripts/menu_cg_panel.gd").new()
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=0

func owns_focus() -> bool: return true
func close_modal(): panel.stop_playback()

func check(valid: bool,label: String) -> bool:
	print("TV_CHECK ",valid," ",label)
	if not valid: failures+=1
	return valid

func play(index: int) -> bool:
	panel.play_clip(index)
	var deadline=Time.get_ticks_msec()+8000
	while not panel.error and (panel.waiting or panel.clock<.35) and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
	var clip=panel.CLIPS[index].kind
	if not check(not panel.error and not panel.waiting and panel.clock>=.35,clip+" decoding"): return false
	await RenderingServer.frame_post_draw
	# Sample the presented picture, not a GPU-only decoder texture. Leave
	# out the letterbox and controls so text cannot pass the contrast check.
	var viewport=get_viewport()
	var image=viewport.get_texture().get_image()
	var picture=viewport.get_final_transform()*panel.video.get_global_rect()
	var region=picture.grow(-minf(picture.size.x,picture.size.y)*.08)
	if not check(region.size.x>64 and Rect2(Vector2.ZERO,image.get_size()).encloses(region),clip+" visible frame"): return false
	var pixels=image.get_region(Rect2i(region))
	pixels.resize(64,48)
	var lo=1.; var hi=0.
	for x in 64:
		for y in 48:
			var value=pixels.get_pixel(x,y).get_luminance()
			lo=minf(lo,value); hi=maxf(hi,value)
	if not output.is_empty():
		image.save_png(output.path_join(clip+".png"))
	return check(hi-lo>.04,clip+" visible contrast")

func drag():
	var slider=panel.progress
	var a=slider.get_global_rect()
	var start=a.position+a.size*Vector2(.15,.5)
	var end=a.position+a.size*Vector2(.54,.5)
	var down=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT; down.pressed=true
	down.position=start; down.button_mask=MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(down,true)
	await get_tree().process_frame
	check(panel.scrubbing and panel.video.paused,"drag pauses playback")
	var motion=InputEventMouseMotion.new()
	motion.position=end; motion.relative=end-start; motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion,true)
	await get_tree().process_frame
	var preview=slider.value
	check(absf(preview/panel.duration-.54)<.03 and panel.status.text.begins_with("跳转至"),"preview on slider")
	var up=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT; up.position=end
	get_viewport().push_input(up,true)
	await get_tree().create_timer(.35).timeout
	check(not panel.scrubbing and not panel.video.paused and absf(panel.video.stream_position-preview)<.9,"release seeks and resumes")

func space(down: bool):
	var event=InputEventKey.new()
	event.physical_keycode=KEY_SPACE
	event.pressed=down
	get_viewport().push_input(event,true)

func check_skip():
	space(true); space(false)
	check(panel.video.paused and not panel.ended,"short Space pauses the archive")
	space(true)
	await get_tree().create_timer(1.1,true,false,true).timeout
	check(panel.ended and panel.clock==panel.duration,"hold ends the paused recording")
	space(false)
	check(panel.ended and panel.current==0,"release neither restarts nor changes channel")

func _ready():
	if check(ClassDB.class_exists("FFmpegVideoStream"),"FFmpeg class registered"):
		add_child(panel); panel.build(self,true)
		panel.start_playback()
		for i in panel.CLIPS.size():
			if not await play(i): break
			if i==0:
				await drag()
				await check_skip()
		panel.suspend_playback()
		check(panel.video==null or panel.video.paused,"leaving television pauses playback")
		panel.stop_playback(); panel.queue_free()
	else: panel.free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("TV_END renderer=",RenderingServer.get_current_rendering_method()," release=",OS.has_feature("template_release")," failures=",failures)
	get_tree().quit(1 if failures else 0)
