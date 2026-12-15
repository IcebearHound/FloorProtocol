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
	await click(stage.buttons.tv)
	await settle(1.98)
	var panel=stage.tv_gallery.panel
	if not stage.tv_gallery.input_ready or not is_instance_valid(panel) or not is_instance_valid(panel.video):
		check(false,"television playback opened"); quit(1); return
	await shot("monitor")
	check(panel.source_tag.text==panel.CLIPS[0].tag and panel.source_tag.is_visible_in_tree(),"CCTV source is printed without hovering")
	check(panel.players.size()==1 and panel.current==0 and panel.clock>0.,"one running decoder")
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
	await key(KEY_ESCAPE); await settle(1.32)
	check(game.hud.modal=="" and not stage.tv_gallery.active and not panel.media_enabled,"return to a quiet desk")
	print("TV_ROOM failures=",failures.size())
	if not failures.is_empty(): quit(1); return
	game.request_quit()
