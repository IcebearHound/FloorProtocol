extends "res://dev/qa_evmeshpro.gd"
class TestPointer extends "res://dev/pointer_benchmark_input.gd":
	func owns_focus() -> bool: return focused

func press(key: int,echo: bool=false):
	var event=InputEventKey.new(); event.physical_keycode=key; event.keycode=key; event.pressed=true; event.echo=echo
	Input.parse_input_event(event); await process_frame; await process_frame
	event=InputEventKey.new(); event.physical_keycode=key; event.keycode=key; Input.parse_input_event(event)
	await process_frame

func point(menu,index: int) -> Vector2:
	return menu.buttons[index].get_global_transform_with_canvas()*(menu.buttons[index].size*.5)

func hover(at: Vector2):
	var event=InputEventMouseMotion.new(); event.position=at; event.global_position=at
	Input.parse_input_event(event); await process_frame; await process_frame

func click(at: Vector2):
	var event=InputEventMouseButton.new(); event.position=at; event.global_position=at; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=InputEventMouseButton.new(); event.position=at; event.global_position=at; event.button_index=MOUSE_BUTTON_LEFT
	Input.parse_input_event(event); await process_frame

func shot(label: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): await super.shot(label); return
	if DisplayServer.get_name()=="headless": return
	if c.active:
		c.refresh_loaded_hud(); c.refresh_story_notice({})
		c.crosshair.visible=c.actions.talking.is_empty()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),true,.94)

func run():
	root.size=Vector2i(1440,900)
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame; await process_frame
	game.pointer=TestPointer.new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-galgame.json"; game.start_campaign(false)
	game.set_physics_process(false); p=game.local_player; p.set_physics_process(false)
	c.set_process(false); c.residential_life.set_process(false); c.household_view.update()
	game.pointer.focused=true; game.pointer.engaged=true
	# Stage a legacy resident explicitly. Five-day visitors disable that
	# exact area (both its visual and collision) so they can use the doorway.
	var actor=c.targets.neighbor_0.get_parent(); actor.show()
	c.targets.neighbor_0.collision_layer=4
	p.global_position=actor.global_position+Vector3(0,0,-1.2)
	await physics_frame; await physics_frame
	check(c.Reach.accessible(p,c.targets.neighbor_0),"neighbor physically reachable")
	var before=c.public.get("dialogue_log",[]).size()
	c.actions.begin("neighbor_0"); await process_frame; await process_frame
	var menu=c.actions.textbox.choices
	check(menu.visible and menu.rows.size()>1 and menu.selected==0,"conversation displays first highlighted choice")
	check(c.public.get("dialogue_log",[]).size()==before,"opening conversation does not auto-execute an option")
	await press(KEY_DOWN); check(menu.selected==1,"Down selects next choice through game input")
	await press(KEY_UP); check(menu.selected==0,"Up selects previous choice through game input")
	await press(KEY_UP); check(menu.selected==menu.rows.size()-1,"Up wraps to final choice")
	await press(KEY_DOWN); check(menu.selected==0,"Down wraps back to first choice")
	await press(KEY_ENTER)
	check(c.public.get("dialogue_log",[]).size()==before+1,"Enter submits exactly one selected narrative action")
	before=c.public.get("dialogue_log",[]).size(); await press(KEY_ENTER,true)
	check(c.public.get("dialogue_log",[]).size()==before,"held Enter does not repeat transactions")
	await hover(point(menu,menu.rows.size()-1)); check(menu.selected==menu.rows.size()-1,"mouse hover updates keyboard selection")
	await press(KEY_ENTER); check(c.actions.talking.is_empty() and not menu.visible and p.camera.current,"Enter confirms hovered exit and restores camera")
	c.actions.begin("neighbor_0"); await process_frame; await process_frame
	await click(point(menu,menu.rows.size()-1)); check(c.actions.talking.is_empty(),"mouse click confirms once and closes conversation")
	c.actions.begin("neighbor_0"); await process_frame
	var text=c.actions.textbox.source_text; await press(KEY_SPACE)
	check(not c.actions.textbox.reveal and c.actions.textbox.source_text==text,"Space only reveals text")
	await press(KEY_ESCAPE); check(not menu.visible and not game.ui_block,"Escape hides choices and releases UI lock")
	# Exercise identity preservation and scrolling independently of quest state.
	var demo=load("res://scripts/dialogue/ev_textbox.gd").new(); c.actions.textbox.get_parent().add_child(demo); demo.enable_choices()
	var list=demo.choices; var values=[]; var accepted=[]
	list.confirmed.connect(func(id): accepted.append(id))
	for i in 12: values.append({"id":str(i),"text":"选项 %s"%i,"disabled":i==1})
	list.set_options(values); await process_frame; await process_frame
	list.move_selection(1); check(list.selected==2,"keyboard skips disabled choices")
	list.select(8); values.push_front({"id":"inserted","text":"新增选项"}); list.set_options(values)
	check(list.rows[list.selected].id=="8","state refresh preserves selection by action identity")
	await process_frame; list.move_selection(1); await process_frame; await process_frame
	check(list.scroll.scroll_vertical>0,"keyboard selection scrolls long lists into view")
	list.scroll.scroll_vertical=0
	var wheel=InputEventMouseButton.new(); wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed=true; list.input(wheel)
	check(list.scroll.scroll_vertical>0,"mouse wheel scrolls long choices")
	var bar=list.scroll.get_v_scroll_bar(); var drag=InputEventMouseButton.new(); drag.button_index=MOUSE_BUTTON_LEFT; drag.pressed=true
	drag.position=bar.get_global_transform_with_canvas()*Vector2(bar.size.x*.5,bar.size.y*.9); list.input(drag)
	check(list.dragging_scroll and list.scroll.scroll_vertical>100,"scrollbar click moves to chosen position")
	drag.pressed=false; list.input(drag); check(not list.dragging_scroll,"mouse release ends scrollbar drag")
	list.scroll.scroll_vertical=0; await process_frame; await process_frame
	var mouse=InputEventMouseButton.new(); mouse.position=point(list,2); mouse.button_index=MOUSE_BUTTON_LEFT; mouse.pressed=true
	list.input(mouse); check(accepted.is_empty(),"disabled mouse choice cannot confirm previous selection")
	var number=InputEventKey.new(); number.pressed=true; number.physical_keycode=KEY_3
	list.input(number); check(accepted.is_empty(),"disabled number cannot confirm previous selection")
	number.physical_keycode=KEY_2; list.input(number); number.echo=true; list.input(number)
	check(accepted==["0"],"printed number selects by current identity without repeats")
	list.set_options([]); check(not list.visible and list.selected==-1,"empty list clears selection")
	demo.queue_free(); await process_frame; await process_frame
	actor=c.actions.DialogueActor.for_station(c,"hospital_reception"); p.global_position=actor.global_position+Vector3(.7,0,-1.9)
	var inbox=c.services.notifications
	inbox.show_toast("张阿姨","留条消息。","messages","张阿姨")
	c.actions.begin("hospital_reception"); c.actions.textbox.complete()
	inbox.push("test:focus","新消息","等你说完。","messages","张阿姨")
	inbox.advance_pending()
	check(not is_instance_valid(inbox.toast) and inbox.seen.has("test:focus") and not inbox.pending.is_empty(),"quiet conversation keeps new mail for later")
	await shot("galgame-hospital"); c.actions.finish()
	inbox.next_toast_at=0; inbox.advance_pending()
	check(is_instance_valid(inbox.toast),"messages resume outside conversation")
	c.model.data.stage="facility"; c.public=c.model.public_view(); c.enter_facility(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]; game.state.reception_done=false
	# First exercise standalone night shift (six fixed positions), then
	# restore campaign mode and exercise its progressive verification.
	var campaign_mode=game.state.campaign_mode
	game.state.campaign_mode=false
	p=game.local_player; p.set_physics_process(false); p.position=Vector3(-9.,0.,12.54); game.pointer.focused=true; game.pointer.engaged=true; game.hud.rules_visible=false
	await physics_frame; await physics_frame
	var r=game.reception; r.begin(); await process_frame; await process_frame; menu=r.textbox.choices
	check(r.talking and menu.rows.size()==6,"reception exposes six Galgame choices")
	check(not is_instance_valid(inbox.toast),"visitor checks take priority over notification shortcuts")
	check(menu.buttons[3].disabled and menu.buttons[4].disabled,"admission and rejection locked until both checks")
	await press(KEY_DOWN); await press(KEY_ENTER)
	check(game.state.visitor_checked and menu.buttons[1].disabled,"Enter performs ultraviolet check and disables completed choice")
	await press(KEY_DOWN); check(menu.rows[menu.selected].id=="record","navigation skips completed check")
	await hover(point(menu,2)); await click(point(menu,2))
	check(game.state.visitor_crosschecked and not menu.buttons[3].disabled and not menu.buttons[4].disabled,"mouse appointment check unlocks decisions")
	var batch=game.state.visitor_serial; r.textbox.complete(); await shot("galgame-reception")
	menu.select(3 if game.director.visitor_valid() else 4); await press(KEY_ENTER)
	check(game.state.visitor_serial==batch+1 and not r.talking and not menu.visible,"selected decision advances one visitor and clears choices")
	await press(KEY_ENTER,true); check(game.state.visitor_serial==batch+1,"held confirmation cannot affect next visitor")
	game.state.campaign_mode=campaign_mode
	r.begin(); await process_frame
	check(r.facility_verification_active() and menu.rows.size()==4,"campaign keeps both decisions off screen until both checks")
	await press(KEY_1); check(game.state.visitor_checked and not game.state.visitor_crosschecked,"1 submits the visible UV control only")
	await press(KEY_1); check(game.state.visitor_crosschecked and menu.rows[menu.selected].id=="talk","second visible control queries appointment, never admits")
	r.textbox.complete(); await shot("galgame-verification")
	game.pointer.focused=false; await process_frame; await process_frame
	check(not r.talking and not menu.visible,"focus loss dismisses dialogue choices")
	game.pointer.focused=true; game.return_menu(); await process_frame
	check(not menu.visible and not c.actions.textbox.choices.visible,"main menu clears both choice lists")
	FileAccess.open(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("galgame-report.json") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "res://qa/galgame-report.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	game.free(); await process_frame; quit(0 if failures.is_empty() else 1)
