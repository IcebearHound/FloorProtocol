extends Node
## Native input propagation in the loaded real world; no direct input handlers.
var q
var receipts=[]
func stats(values: Array) -> Dictionary:
	var sorted=values.duplicate(); sorted.sort()
	if sorted.is_empty(): return {}
	return {"samples":sorted.size(),"median":sorted[sorted.size()/2],"p95":sorted[mini(sorted.size()-1,int(sorted.size()*.95))],"p99":sorted[mini(sorted.size()-1,int(sorted.size()*.99))],"max":sorted[-1]}
func dispatch(code: int,pressed: bool):
	var event=InputEventKey.new(); event.keycode=code; event.physical_keycode=code; event.pressed=pressed
	Input.parse_input_event(event); Input.flush_buffered_events()
func key_receipt(code: int,label: String,condition: Callable):
	var at=Time.get_ticks_usec(); var physics=Engine.get_physics_frames(); var process=Engine.get_process_frames()
	dispatch(code,true); dispatch(code,false)
	while not condition.call() and Time.get_ticks_usec()-at<2000000: await get_tree().process_frame
	var elapsed=(Time.get_ticks_usec()-at)/1000.0; var accepted=bool(condition.call())
	q.check(accepted,"real input propagation reaches expected UI state: "+label)
	q.check(accepted and elapsed<100,"application feedback arrives within 100 ms: "+label)
	receipts.append({"action":label,"application_feedback_ms":elapsed,"accepted":accepted,"physics_frames":Engine.get_physics_frames()-physics,"process_frames":Engine.get_process_frames()-process,"page":q.c.handbook.page,"modal":q.c.modal_key})
func run(owner) -> Dictionary:
	q=owner
	var game=q.game; var c=q.c; var p=q.p
	var game_input=game.is_processing_input(); var player_input=p.is_processing_input()
	game.set_process_input(true); p.set_process_input(true)
	# The checkpoint just used the pause menu. Let its normal active tick
	# return camera ownership before measuring steady free-look calculation.
	await get_tree().physics_frame; await get_tree().process_frame
	q.check(preload("res://scripts/campaign/phone_ui.gd").backpack_preview_scene!=null and preload("res://scripts/story_document_model.gd").textures.size()==4,"actual loading prepared the original backpack and document surfaces before input")
	var old_yaw=p.yaw; var old_camera=p.camera.global_rotation.y; var physics=Engine.get_physics_frames(); var started=Time.get_ticks_usec()
	var motion=InputEventMouseMotion.new(); motion.relative=Vector2(12,-3); motion.screen_relative=motion.relative
	motion.position=get_viewport().get_visible_rect().get_center(); motion.global_position=motion.position
	Input.parse_input_event(motion); Input.flush_buffered_events()
	var captured=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	if not captured:
		q.check(is_equal_approx(p.yaw,old_yaw),"uncaptured desktop mouse events correctly leave the actual player camera unchanged")
		# The isolated route never captures the user's desktop cursor. Exercise
		# the real loaded player's free-look API separately and label that scope.
		started=Time.get_ticks_usec(); p.apply_mouse_look(motion.screen_relative)
	var look_ms=(Time.get_ticks_usec()-started)/1000.0
	q.check(not is_equal_approx(p.yaw,old_yaw) and not is_equal_approx(p.camera.global_rotation.y,old_camera) and Engine.get_physics_frames()==physics,"actual free-look calculation presents camera change before the next physics tick")
	receipts.append({"action":"mouse_look" if captured else "loaded_player_look_api","application_feedback_ms":look_ms,"native_mouse_captured":captured,"same_physics_tick":Engine.get_physics_frames()==physics,"yaw_delta":p.yaw-old_yaw,"camera_yaw_delta":p.camera.global_rotation.y-old_camera})
	var position=p.global_position; started=Time.get_ticks_usec(); physics=Engine.get_physics_frames()
	dispatch(KEY_W,true)
	while p.global_position.distance_to(position)<.005 and Time.get_ticks_usec()-started<1000000: await get_tree().physics_frame
	var movement_ms=(Time.get_ticks_usec()-started)/1000.0
	dispatch(KEY_W,false)
	q.check(p.global_position.distance_to(position)>=.005 and movement_ms<100,"actual W input begins collision-controlled movement within 100 ms")
	receipts.append({"action":"move_forward","application_feedback_ms":movement_ms,"distance":p.global_position.distance_to(position),"physics_frames":Engine.get_physics_frames()-physics})
	var inventory_input_at=Time.get_ticks_usec()
	await key_receipt(KEY_B,"open_inventory",func(): return c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="inventory")
	receipts[-1]["sections_ms"]=c.handbook.phone.response_profile.duplicate()
	# Separate the synchronous state acknowledgement from the first viewport
	# draw boundary. This still does not measure presentation or hardware input.
	await RenderingServer.frame_post_draw
	receipts[-1]["viewport_draw_boundary_ms"]=(Time.get_ticks_usec()-inventory_input_at)/1000.0
	q.check(c.handbook.phone.inventory_view.is_visible_in_tree(),"first native viewport draw includes the actual inventory content")
	var inventory_view=c.handbook.phone.inventory_view; var inv=c.campaign_inventory
	var handlers=inv.bag_buttons.map(func(slot): return slot.pressed.get_connections().size())
	q.check(is_instance_valid(inventory_view) and inv.bag_buttons.size()==60 and inv.quick_buttons.size()==6,"prepared inventory keeps all sixty bag and six quick slots")
	var stock=inv.contents().duplicate(true)
	for slot in inv.bag_buttons+inv.quick_buttons:
		var items=inv.order if slot.kind=="bag" else inv.quick
		var expected=items[slot.slot_index] if slot.slot_index<items.size() else ""
		q.check(slot.item==expected,"reused inventory slot reflects the actual owner ledger: "+slot.kind+str(slot.slot_index))
	if c.panel.visible: await key_receipt(KEY_ESCAPE,"close_inventory",func(): return not c.panel.visible and not game.ui_block)
	var phone_input_at=Time.get_ticks_usec()
	await key_receipt(KEY_TAB,"open_phone",func(): return c.panel.visible and c.modal_key=="handbook")
	receipts[-1]["sections_ms"]=c.handbook.phone.response_profile.duplicate()
	await RenderingServer.frame_post_draw
	receipts[-1]["viewport_draw_boundary_ms"]=(Time.get_ticks_usec()-phone_input_at)/1000.0
	if c.handbook.page=="home" and c.phone_power.level()>0:
		# Quick links have a second line and a child TextureRect. Pinned
		# debug mode turns those same links into ordinary home tiles.
		var phone=c.handbook.phone
		for app in phone.APPS:
			var matches=c.panel_body.find_children("Open_"+app[0],"Button",true,false)
			if not q.check(matches.size()==1,"one launcher: "+app[0]): continue
			var tile=matches.front()
			var art=tile.get_node_or_null("LauncherArt")
			var icon_ok=art!=null and art.texture==phone.app_icons[app[0]] and art.size.x>=36
			if tile.theme_type_variation==&"HandsetApp":
				icon_ok=tile.icon==phone.app_icons[app[0]] and tile.get_theme_constant("icon_max_width")==58
			q.check(tile.is_visible_in_tree() and not tile.disabled and tile.size.y>=72 and tile.text==phone.app_title(app[0]) and icon_ok and phone.app_icons[app[0]]!=null,"home caption, artwork and touch target: "+app[0])
	if c.panel.visible: await key_receipt(KEY_ESCAPE,"close_phone",func(): return not c.panel.visible and not game.ui_block)
	await key_receipt(KEY_B,"reopen_inventory",func(): return c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="inventory")
	receipts[-1]["sections_ms"]=c.handbook.phone.response_profile.duplicate()
	q.check(c.handbook.phone.inventory_view==inventory_view and inv.contents()==stock,"switching to phone and back retains the same inventory view and actual stock")
	q.check(inv.bag_buttons.map(func(slot): return slot.pressed.get_connections().size())==handlers and inv.bag_buttons.all(func(slot): return slot.material==null),"reused bag slots keep the same action/audio handlers and original inventory artwork after phone switching")
	q.check(c.panel_body.get_child(c.panel_body.get_child_count()-1)==inventory_view,"reused inventory content follows the title and close controls")
	var owned=stock.keys()
	if not owned.is_empty():
		q.check(inv.quick_buttons[0]._can_drop_data(Vector2.ZERO,{"item":owned[0],"kind":"bag","index":inv.order.find(owned[0])}),"reused quick slot still accepts drag data for an actually owned stack")
	q.check(not inv.quick_buttons[0]._can_drop_data(Vector2.ZERO,{"item":"qa_not_owned"}),"reused quick slot rejects drag data for unowned items")
	await RenderingServer.frame_post_draw
	var screenshot=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()+"-response-inventory.webp"
	get_viewport().get_texture().get_image().save_webp(screenshot,true,.85)
	if c.panel.visible: await key_receipt(KEY_ESCAPE,"close_reopened_inventory",func(): return not c.panel.visible and not game.ui_block)
	var gaps=[]; var last=Time.get_ticks_usec()
	for frame in 120:
		await get_tree().process_frame
		var now=Time.get_ticks_usec(); gaps.append((now-last)/1000.0); last=now
	game.set_process_input(game_input); p.set_process_input(player_input)
	var result={"receipts":receipts,"offscreen_frame_gaps_ms":stats(gaps),"stage":str(c.public.stage),"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"scope":"Real native key propagation to actual collision movement and production inventory/phone. Uncaptured mouse events test the normal guard, followed by the real loaded player's look API; no captured hardware-mouse claim. Application state feedback only, not hardware-to-photon latency. Offscreen frame gaps are diagnostics, not foreground FPS certification. Low-frequency aggregate CPU monitors are deliberately not treated as per-frame measurements."}
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()+"-response.json"
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("ACTUAL_INPUT_RESPONSE ",JSON.stringify(result)); q=null; return result
