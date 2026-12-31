extends "res://dev/qa_story_persistence.gd"
## D1-05 scene fixture; marks originate exclusively from native phone-map GUI.
var phone_map
func visible_map():
	for node in c.panel_body.find_children("*","Control",true,false):
		if node.has_method("screen_point") and node.has_method("map_point") and node.is_visible_in_tree(): return node
	return null

func check_paper_map():
	# The power node must actually run, including in a hidden QA window.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	var battery=c.phone_power.ensure(1)
	var ui=c.handbook.phone
	battery.level=0.
	await process_frame; await process_frame
	check(c.handbook.page=="home" and visible_map()==null,"running out of power closes the map before the paper copy is acquired")
	c.close_panel()
	var f=c.model.data.five_day
	f.items.paper_map=true; f.done.paper_map=true; publish()
	c.handbook.open()
	var unfold: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text=="展开纸质街区简图": unfold=button; break
	check(is_instance_valid(unfold) and unfold.is_visible_in_tree(),"flat battery offers the acquired paper map without unlocking")
	if not is_instance_valid(unfold): return
	unfold.pressed.emit()
	var sheet=visible_map()
	for i in 3:
		await process_frame
		ui.tick()
	check(c.handbook.page=="map" and is_instance_valid(sheet) and visible_map()==sheet and battery.level==0.,"paper map stays open across power and UI updates")
	var guide=c.panel_body.find_child("MapControlsHelp",true,false)
	guide.button_pressed=true
	check(ui.back_in_page() and not guide.button_pressed and visible_map()==sheet,"the offline guide closes without folding the paper map")
	ui.open("camera",false)
	check(c.handbook.page=="home" and not ui.camera_app.live,"the paper map does not power other apps")
	battery.level=60.; ui.lock.unlocked=true; ui.open("map",false)
	check(c.handbook.page=="map" and is_instance_valid(ui.wide_status),"charged phone opens the digital map")
	battery.level=0.; ui.tick()
	await process_frame; await process_frame
	check(c.handbook.page=="map" and visible_map()!=null and not is_instance_valid(ui.wide_status),"depletion with a paper copy switches the open map to paper")

func snap(tag: String):
	await frames(8)
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(output.path_join("street-"+tag+".webp"),true,.95)

func pin_edge(pixel: Vector2,button: int,pressed: bool):
	var event=InputEventMouseButton.new()
	event.button_index=button; event.pressed=pressed; event.position=pixel
	phone_map._gui_input(event)

func check_pin_flow(pixel: Vector2):
	var book=c.handbook
	if not c.map_pins.has("1"): return
	check(book.map_route_mode=="pin","confirmed local click selects its route")
	var packet=c.map_pins.duplicate(true)
	packet["21"]={"x":5.,"z":7.,"name":"小林"}
	book.map_route_mode="task"; book.pending_pins=1
	c._map_pin_view(packet)
	check(book.map_route_mode=="task" and book.pending_pins==1,"a peer's update does not confirm my pending click")
	packet["1"].serial+=1
	c._map_pin_view(packet)
	check(book.map_route_mode=="pin" and book.pending_pins==0,"reselecting the same coordinates is a distinct confirmation")
	book.pending_pins=1; book.map_route_mode="task"
	packet["1"].serial+=1
	c._map_pin_view(packet)
	check(book.map_route_mode=="task","late approval cannot override a newer task choice")
	# Placement A, task selection, placement B. Both approvals and
	# rejections must retire A, never a newer gesture.
	book.pending_pins=1; book.map_route_mode="task"; book.pending_pins+=1
	packet["1"].serial+=1; c._map_pin_view(packet)
	check(book.map_route_mode=="task" and book.pending_pins==1,"an old approval cannot confirm a second click")
	book.resolve_map_pin(false)
	check(book.map_route_mode=="task" and book.pending_pins==0,"a rejected replacement preserves the manual task")
	book.pending_pins=1; book.map_route_mode="task"; book.pending_pins+=1
	book.resolve_map_pin(false)
	check(book.pending_pins==1,"a late rejection does not discard the next placement")
	packet["1"].serial+=1; c._map_pin_view(packet)
	check(book.map_route_mode=="pin" and book.pending_pins==0,"the newer approved mark owns the route")
	book.pending_pins=2
	packet["1"].serial+=1; c._map_pin_view(packet)
	check(book.map_route_mode=="pin" and book.pending_pins==1,"one change confirms only one queued placement")
	book.resolve_map_pin(false)
	check(book.map_route_mode=="pin" and book.pending_pins==0,"rate-limited click keeps the last accepted pin")
	pin_edge(pixel,MOUSE_BUTTON_LEFT,true)
	pin_edge(pixel,MOUSE_BUTTON_RIGHT,true)
	pin_edge(pixel,MOUSE_BUTTON_RIGHT,false)
	check(not phone_map.dragging,"the withdrawal cancels an outstanding left press before release")
	pin_edge(pixel,MOUSE_BUTTON_LEFT,false)
	check(not c.map_pins.has("1") and c.map_pins.has("21") and book.map_route_mode=="task" and not phone_map.dragging,"immediate withdrawal restores the task and cancels the held left button, not a peer's mark")
	c.pin_times[21]=Time.get_ticks_msec()
	c.forget_map_peer(21)
	check(c.map_pins.is_empty() and not c.pin_times.has(21),"last peer departure removes its marker and cooldown without a new broadcast")
	book.tracked_place="shop"; book.tracked_event="D1-05"; book.map_route_mode="pin"
	book.map_frame_request=true; book.map_focus_request=Vector3.ZERO; book.pending_pins=1
	c.reset_map_pins()
	check(c.map_pins.is_empty() and book.map_route_mode=="task" and book.tracked_place.is_empty() and book.tracked_event.is_empty() and not book.map_frame_request and not book.map_focus_request.is_finite() and not book.pending_pins,"new session inherits neither an old place nor a pending confirmation")
	book.pending_pins=1; book.resolve_map_pin(true)
	check(book.map_route_mode=="pin","a fresh session does not wait for a retired click from the last one")
	book.map_route_mode="task"

func click_mark(at: Vector2,icon: Vector2=Vector2.INF,withdraw: bool=false):
	# Respect the actual host pin cooldown instead of editing its timestamp.
	var until=Time.get_ticks_msec()+230
	while Time.get_ticks_msec()<until: await create_timer(.03).timeout
	var pixel=icon if icon.is_finite() else phone_map.screen_point(at)
	check(Rect2(Vector2.ZERO,phone_map.size).has_point(pixel) and pixel.y>phone_map.HEADER,"native map click lies inside drawable map")
	pin_edge(pixel,MOUSE_BUTTON_LEFT,true)
	pin_edge(pixel,MOUSE_BUTTON_LEFT,false)
	var pin=c.map_pins.get("1",{})
	check(not pin.is_empty() and Vector2(pin.get("x",999),pin.get("z",999)).distance_to(at)<.02,"native GUI commits selected coordinate to host marker")
	if withdraw: check_pin_flow(pixel)
	await frames(2)
	c.five_day.interaction.tick(.11); publish(); await frames(2)
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	DirAccess.make_dir_recursive_absolute(output)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-story-map-marks-settings.cfg"; root.add_child(game); await frames(2)
	c=game.campaign; c.model.save_path="user://qa-story-map-marks.json"
	c.model.begin_five_day(26141003); c.model.save_game(); await game.campaign_loading.begin(true)
	game.set_process(false); game.set_physics_process(false); c.set_process(false); c.social.set_process(false)
	p=game.local_player; p.set_physics_process(false); root.gui_disable_input=true
	await fixture("D1-05")
	var f=c.model.data.five_day; var w=c.five_day
	f.history=["D1-01"]; f.branches.network_repaired=true; c.phone_power.peers.clear(); var phone=c.phone_power.ensure(1)
	phone.level=60; phone.cellular_seconds=0; c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	check(not f.done.has("map") and f.world.get("map_places",[]).is_empty(),"fixture begins without map evidence or completed map objective")
	c.request("five_phone","D1-05/map","phone_map"); w.interaction.tick(.11)
	check(not f.done.has("map"),"empty generic phone task cannot claim map objective")
	c.request("five_act","D1-05/map","phone_map"); w.interaction.tick(.11)
	check(not f.done.has("map"),"empty interact task cannot claim map objective")
	c.handbook.phone.open("map",false); await frames(8)
	phone_map=visible_map()
	check(c.handbook.page=="map" and is_instance_valid(phone_map) and phone_map.is_visible_in_tree(),"real phone map page contains visible native map control")
	if not is_instance_valid(phone_map): await finish(); return
	await snap("pair")
	var card=phone_map.errand
	check(is_instance_valid(card) and not card.shop and not card.home and phone_map.stop_points.size()==2,"two physical stops start unstamped")
	if not is_instance_valid(card): await finish(); return
	var pending=phone_map.stop_points
	for key in pending:
		var pixel=phone_map.screen_point(pending[key])
		check(Rect2(0,phone_map.HEADER,phone_map.size.x,phone_map.size.y-phone_map.HEADER).grow(-18).has_point(pixel),"both stamps in the opening frame: "+key)
	phone_map.reset_view(); await frames(4)
	var shaft=phone_map.atlas.accesses.filter(func(row):return row.id=="A02_Bathroom")
	var candidate_below=Vector2(shaft[0].tunnel[0],shaft[0].tunnel[1])
	var lower=Vector2.INF
	for i in range(-3,4):
		for j in range(-3,4):
			var pos=candidate_below+Vector2(i,j)
			if not c.Layout.contains_home(c,c.map.to_global(Vector3(pos.x,.6,pos.y))): continue
			if c.map_pin_landing(pos,1).is_finite(): lower=pos; break
		if lower.is_finite(): break
	check(lower.is_finite(),"surveyed underground passage really runs under the house")
	if lower.is_finite():
		var valid=c.place_map_pin(1,lower,false,1)
		check(valid and c.map_pins["1"].layer==1 and f.world.get("map_places",[]).is_empty(),"a valid underground team pin cannot complete a street objective")
	card.pressed.emit()
	await snap("fit")
	phone_map.reset_view(); await frames(4)
	var home=c.map.to_local(c.Layout.spawn(c,1)); var shop=c.map.to_local(c.targets.shop.global_position)
	var home_at=Vector2(home.x,home.z); var shop_at=Vector2(shop.x,shop.z); var empty=Vector2(INF,INF)
	var area=c.residential_space.bounds(c)
	for x in range(1,10):
		for z in range(1,10):
			var candidate=Vector2(area.position.x+area.size.x*x/10.0,area.position.z+area.size.z*z/10.0)
			if not c.Layout.contains_home(c,c.map.to_global(Vector3(candidate.x,.6,candidate.y))) and candidate.distance_to(shop_at)>20:
				empty=candidate; break
		if empty.is_finite(): break
	check(empty.is_finite(),"fixture identifies genuine non-home non-shop map ground")
	await click_mark(empty,Vector2.INF,true)
	check(f.world.get("map_places",[]).is_empty() and not f.done.has("map"),"arbitrary ground marker records no destination evidence")
	check(c.Layout.contains_home(c,c.map.to_global(Vector3(home_at.x,.6,home_at.y))),"home GUI coordinate lies inside actual House footprint")
	await click_mark(home_at)
	await snap("home")
	check(card.home and not card.shop,"first stamp follows the accepted home pin")
	check(f.world.get("map_places",[])==["home"] and not f.done.has("map"),"actual House GUI mark records home and still requires convenience store")
	c.request("five_phone","D1-05/map","phone_map"); w.interaction.tick(.11)
	check(not f.done.has("map"),"generic phone task cannot skip the missing second destination")
	check(c.model.save_game(),"one real destination marker writes to disk")
	var partial=c.State.new(); check(partial.load_game(c.model.save_path) and partial.data.five_day.world.map_places==["home"] and not partial.data.five_day.done.has("map"),"disk preserves partial home mark without completing objective")
	var on_screen=phone_map.stop_marks.filter(func(mark):return mark.stop=="shop")
	if DisplayServer.get_name()!="headless": check(on_screen.size()==1,"shop stamp remains targetable in district view")
	if not on_screen.is_empty():
		var symbol=on_screen[0]
		check(phone_map.pin_location(symbol.point+Vector2(8,0)).is_equal_approx(shop_at),"displaced shop stamp snaps to the counter")
		var nameplate=symbol.get("label_rect",Rect2())
		check(nameplate.has_area() and phone_map.pin_location(nameplate.get_center()).is_equal_approx(shop_at),"shop caption is the same destination")
		await click_mark(shop_at,nameplate.get_center() if nameplate.has_area() else symbol.point)
	else: await click_mark(shop_at)
	await snap("both")
	check(card.home and card.shop,"second stamp is backed by the confirmed shop pin")
	check(["home","shop"].all(func(place):return place in f.world.get("map_places",[])) and f.world.map_places.size()==2,"actual convenience-store GUI mark records both required locations")
	check(f.done.has("map"),"host automatic completes map objective only after both real markers")
	phone_map.refresh_readback()
	check(c.panel_body.find_child("MapCurrentTask",true,false).is_visible_in_tree(),"the task shortcut returns on stamp completion without moving, changing route or reopening the map")
	await click_mark(home_at)
	check(f.world.map_places.size()==2,"repeated real map click does not duplicate completed destination evidence")
	c.remember_members(); check(c.model.valid(c.model.data),"actual map evidence is save-valid")
	check(c.model.save_game(),"completed actual destination evidence writes to disk")
	var saved=c.State.new(); check(saved.load_game(c.model.save_path) and saved.data.five_day.done.has("map") and saved.data.five_day.world.map_places.size()==2 and ["home","shop"].all(func(place):return place in saved.data.five_day.world.map_places),"map_places and automatic map completion survive real disk restore")
	await check_paper_map()
	await finish()
func finish():
	FileAccess.open(output.path_join("persistence-map-marks.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"D1-05 fixture; native phone_map._gui_input clicks, host marker validation, automatic task completion, disk roundtrip and paper map after battery depletion; not full campaign","checks":checks,"failures":failures},"\t"))
	print("STORY_MAP_MARKS checks=",checks.size()," failures=",failures.size())
	# Retire the open paper map and the city's render assets through the
	# normal shutdown fence before releasing shared material resources.
	if failures.is_empty():
		game.request_quit()
		return
	game.return_menu()
	await game.campaign_loading.drain_requests()
	await frames(2)
	quit(1)
