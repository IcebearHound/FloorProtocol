extends "res://dev/qa_registry_interface.gd"
## Exercise the curved screen through the same desk camera as the player.
var stage

func key(code: Key):
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.keycode=code; ev.physical_keycode=code; ev.pressed=down
		root.push_input(ev,true)
		await process_frame

func settle(seconds: float):
	var until=stage.time+seconds
	while stage.time<until: await process_frame

func tap_glass(control: Control):
	var gallery=stage.tv_gallery
	var pixel=control.get_global_rect().get_center()
	var at=pixel/Vector2(gallery.SCREEN_SIZE)*2-Vector2.ONE
	var point=Vector3(-.052+at.x*.216,.232-at.y*.163,.226+.022*(1-at.length_squared()*.5))
	var target=stage.camera.unproject_position(gallery.television.to_global(point))
	check(control.get_global_rect().has_point(gallery.screen_point(target)),str(control.name)+" under the pointer")
	for down in [true,false]:
		var click_event=InputEventMouseButton.new()
		click_event.button_index=MOUSE_BUTTON_LEFT; click_event.pressed=down
		click_event.position=target; click_event.global_position=target
		root.push_input(click_event,true)
		await process_frame

func idle_tube():
	var tv=stage.tv_gallery
	var screen=tv.screen
	var glass=tv.idle_material
	var atlas=glass.get_shader_parameter("surveillance_atlas")
	var imprint=glass.get_shader_parameter("impostor_overlay")
	check(screen.is_visible_in_tree() and screen.material_override==glass and glass.shader==preload("res://shaders/menu_crt.gdshader"),"idle shader on the visible TV")
	check(atlas==preload("res://assets/menu_registry/Television/cctv_atlas.png") and atlas.get_size()==Vector2(1536,864),"48 CCTV fields fit the curved tube")
	check(imprint==preload("res://assets/menu_registry/Television/impostor_overlay.png") and imprint.get_size()==Vector2(480,360),"second exposure belongs to the active tube")
	var streams=root.find_children("*","VideoStreamPlayer",true,false).size()
	var before=glass.get_shader_parameter("preview_time")
	for exposure in [["tube",.8],["ghost",11.4]]:
		glass.set_shader_parameter("preview_time",exposure[1])
		await shot(exposure[0])
	glass.set_shader_parameter("preview_time",before)
	check(root.find_children("*","VideoStreamPlayer",true,false).size()==streams,"idle picture does not start a separate decoder")

func archive_frame(panel):
	panel.seek_to(4.63)
	await settle(.17)
	await tap_glass(panel.pause_button)
	await frames(4)
	check(panel.current==0 and panel.paused and panel.clock>=4.5 and panel.clock<6.,"freeze the knock at the door before switching recordings")
	var frame=panel.video.get_video_texture()
	check(frame is Texture2D and frame.get_size()==Vector2(960,540) and panel.video.get_viewport()==stage.tv_gallery.viewport,"wide source plays inside the physical CRT")
	await shot("door")

func dial_at(index: int,fraction: float=-1.) -> Vector2:
	var frame=stage.office.receiver
	var center=frame.AXES[index]
	var depth=frame.CAP_Z
	if fraction>=0.:
		var angle=lerpf(-frame.ARC,frame.ARC,fraction)
		center+=Vector2(sin(angle),cos(angle))*(44. if index==0 else 40.)
		depth=frame.SCALE_Z
	return stage.camera.unproject_position(stage.tv_gallery.television.to_global(Vector3(center.x,center.y,depth)*.001))

func mouse_to(at: Vector2,held=false):
	var event=InputEventMouseMotion.new()
	event.position=at; event.global_position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)
	await process_frame

func press_at(at: Vector2,down: bool,index: MouseButton=MOUSE_BUTTON_LEFT):
	var event=InputEventMouseButton.new()
	event.position=at; event.global_position=at
	event.button_index=index; event.pressed=down
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if down and index==MOUSE_BUTTON_LEFT else 0
	root.push_input(event,true)
	await process_frame

func hit(at: Vector2,index: MouseButton=MOUSE_BUTTON_LEFT):
	await press_at(at,true,index)
	await press_at(at,false,index)

func glass_at(pixel: Vector2) -> Vector2:
	var tv=stage.tv_gallery
	var uv=pixel/Vector2(tv.SCREEN_SIZE)*2.-Vector2.ONE
	var vertex=Vector3(-.052+uv.x*.216,.232-uv.y*.163,.226+.022*(1.-uv.length_squared()*.5))
	return stage.camera.unproject_position(tv.television.to_global(vertex))

func check_framing():
	var tv=stage.tv_gallery
	var frame=stage.office.receiver
	var fits=true
	for axis in frame.AXES:
		for ray in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
			var p=axis+ray*55.
			var edge=stage.camera.unproject_position(tv.television.to_global(Vector3(p.x,p.y,frame.SCALE_Z)*.001))
			fits=fits and root.get_visible_rect().grow(-8.).has_point(edge)
	check(fits,"both dial scales fit "+str(root.size))
	for p in [Vector2(95,35),Vector2(576,418),Vector2(1080,816)]:
		var at=glass_at(p)
		check(root.get_visible_rect().has_point(at) and tv.screen_point(at).distance_to(p)<2.,"curved tube mapping at "+str(p))

func controls(panel):
	var frame=stage.office.receiver
	var tv=stage.tv_gallery
	await settle(.24)
	check_framing()
	check(absf(frame.rotors[0].rotation.z+frame.ARC*.5)<.01,"number key also turns the physical selector")
	var upper=dial_at(0)
	await mouse_to(upper)
	check(frame.material.get_shader_parameter("hover")==Vector2.RIGHT,"pointing at the paddle lights the channel markings")
	await shot("tune")
	await hit(upper,MOUSE_BUTTON_WHEEL_UP); await settle(.3)
	check(panel.current==4 and panel.rows[4].button_pressed and panel.clock>0.,"one wheel detent tunes the next film")
	await hit(upper); await settle(.29)
	check(panel.current==0 and absf(frame.rotors[0].rotation.z-frame.ARC)<.01,"pressing the paddle wraps to channel one")
	await key(KEY_SPACE)
	var wheel=dial_at(1)
	await mouse_to(wheel)
	var before=panel.clock
	var master=AudioServer.get_bus_volume_db(0)
	await hit(wheel,MOUSE_BUTTON_WHEEL_UP); await settle(.67)
	check(panel.paused and absf(panel.clock-before-1.)<.03 and panel.video.volume_db==0. and AudioServer.get_bus_volume_db(0)==master,"lower wheel seeks one second, retaining pause and both volume levels")
	await press_at(dial_at(1,.25),true)
	await mouse_to(dial_at(1,.75),true); await frames(3)
	check(panel.scrubbing and panel.video.paused and panel.status.text.begins_with("跳转至") and absf(panel.progress.value-9.)<.1 and absf(frame.rotors[1].rotation.z+frame.ARC*.5)<.03,"cue wheel previews nine seconds on the CRT and shaft")
	await shot("cue")
	# The decoder texture is GPU-only on Vulkan. Sample the CRT's actual
	# composited picture, away from the caption, time display and controls.
	var old_frame=tv.viewport.get_texture().get_image()
	await press_at(dial_at(1,.75),false); await settle(.64); await frames(3)
	check(not panel.scrubbing and panel.paused and panel.video.paused and absf(panel.video.stream_position-9.)<.05,"release seeks the paused decoder")
	await shot("landed")
	var new_frame=tv.viewport.get_texture().get_image()
	var change=0.
	for y in range(126,556,8):
		for x in range(180,974,8):
			change+=absf(new_frame.get_pixel(x,y).r-old_frame.get_pixel(x,y).r)
	check(change>28.,"paused seek replaces the displayed footage, not only the timer: "+str(change))
	await key(KEY_SPACE)
	await hit(dial_at(1,.25)); await settle(.16)
	check(not panel.paused and panel.video.speed_scale==1. and panel.video.volume_db==0. and panel.clock>=2.9 and panel.clock<4.,"clicking the cue graduation seeks while playing")
	await key(KEY_SPACE)
	var bar=panel.progress.get_global_rect()
	var start=glass_at(bar.position+bar.size*Vector2(.18,.5))
	var end=glass_at(bar.position+bar.size*Vector2(.68,.5))
	await press_at(start,true); await mouse_to(end,true); await press_at(end,false)
	check(panel.paused and not panel.scrubbing and absf(panel.clock-panel.duration*.68)<.3,"ordinary slider drag still works through the curved tube")
	await press_at(start,true); await mouse_to(upper,true); await press_at(upper,false)
	check(not panel.scrubbing and panel.paused and panel.current==0,"slider keeps its capture even across the channel dial")
	for size in [Vector2i(1280,720),Vector2i(900,900)]:
		root.size=size; await settle(.19)
		check_framing()
		var goal=1 if size.x==1280 else 3
		var stop=dial_at(0,goal*.25)
		var old=panel.current
		await press_at(dial_at(0),true); await mouse_to(stop,true); await frames(2)
		check(panel.current==old and tv.dials.preview==goal,"drag previews a detent without touching the decoder")
		await press_at(stop,false); await settle(.37)
		check(panel.current==goal and panel.players.values().all(func(v):return v==panel.video or v.paused),"only the latched channel is playing")
		await tap_glass(panel.pause_button)
		check(panel.paused,"curve click after resizing "+str(root.size))
		await shot("dial-"+str(size.x))
	root.size=Vector2i(1440,900); await settle(.16)
	await press_at(dial_at(1,.5),true)
	check(panel.scrubbing and tv.dials.hand==1,"closing fixture holds the cue wheel")

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or DisplayServer.get_name()=="headless": quit(2); return
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(1440,900)
	game=Session.new(); root.add_child(game)
	await frames(3)
	game.campaign.model.save_path="user://qa-registry-story.json"
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	stage=game.menu_stage
	await settle(.75)
	await key(KEY_V); await settle(.85)
	await idle_tube()
	await click(stage.buttons.tv)
	await settle(1.98)
	var panel=stage.tv_gallery.panel
	if not stage.tv_gallery.input_ready or not is_instance_valid(panel) or not is_instance_valid(panel.video):
		check(false,"television playback opened"); quit(1); return
	await shot("monitor")
	check(panel.source_tag.text==panel.CLIPS[0].tag and panel.source_tag.is_visible_in_tree(),"CCTV source is printed without hovering")
	check(panel.players.size()==1 and panel.current==0 and panel.clock>0.,"one running decoder")
	await archive_frame(panel)
	await tap_glass(panel.rows[2]); await settle(.62)
	check(panel.current==2 and panel.clock>0. and panel.players.size()==2,"switch to the wire")
	await tap_glass(panel.pause_button); await settle(.18)
	check(panel.paused and panel.video.paused,"pause the picture")
	await shot("wire")
	check(panel.source_tag.text==panel.CLIPS[2].tag,"the source follows a pointer change")
	await key(KEY_SPACE); await settle(.23)
	check(not panel.paused and not panel.video.paused,"resume by keyboard")
	await tap_glass(panel.viewer); await frames()
	check(panel.video.paused and panel.paused,"tap the footage to pause")
	await key(KEY_4); await settle(.65)
	check(panel.current==3 and panel.rows[3].button_pressed and panel.clock>0.,"number key plays the correction")
	await shot("correction")
	check(panel.source_tag.text==panel.CLIPS[3].tag and panel.get_rect().encloses(panel.source_tag.get_global_rect()),"the source follows a keyboard change inside the bezel")
	await key(KEY_R); await frames(3)
	check(panel.current==3 and panel.clock<.5,"rewind in place")
	await controls(panel)
	await key(KEY_ESCAPE); await settle(1.32)
	check(not panel.scrubbing and stage.tv_gallery.dials.hand==-1 and stage.tv_gallery.dials.hover==-1,"leaving releases the wheel and lighting")
	check(game.hud.modal=="" and not stage.tv_gallery.active and not panel.media_enabled,"return to a quiet desk")
	print("TV_ROOM failures=",failures.size())
	if not failures.is_empty(): quit(1); return
	game.request_quit()
