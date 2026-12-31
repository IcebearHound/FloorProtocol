extends SceneTree

## Render the actual menu and inspect the home via an isolated local player.
## Event changes and item custody below are fixtures, not a full story pass.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var output=OS.get_environment("ECHO_RUN")
var game
var failures=[]
var checks=0
func _initialize(): call_deferred("run")

func snap(key: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.save_jpg(output.path_join(key+".jpg"),.94)
	print("FRAME ",key," ",Time.get_ticks_msec())

func run():
	if output.is_empty() or OS.get_environment("APPDATA")!=output+"/profile" or OS.get_environment("LOCALAPPDATA")!=output+"/local" or not "--development" in OS.get_cmdline_user_args():
		push_error("Use an isolated ECHO_RUN profile.")
		quit(1); return
	root.unfocusable=true
	var startup=load("res://scenes/startup.tscn").instantiate()
	root.add_child(startup); current_scene=startup
	game=await startup.completed
	# Exercise menu navigation in an unfocusable render target. Never grab
	# the user's mouse to simulate focus during a screenshot run.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720)
	await create_timer(1.25).timeout
	await snap("menu")
	if not game.menu_stage.room_interactive(): push_error("menu was not interactive"); game.request_quit(); return
	game.menu_stage.buttons.new.pressed.emit()
	var probe=0
	var deadline=Time.get_ticks_msec()+420000
	while (not game.campaign or not game.campaign.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline:
		await process_frame
		if Time.get_ticks_msec()>probe:
			probe=Time.get_ticks_msec()+10000
			print("STAGE ",probe," ",game.phase," preload=",game.campaign_loading.preloading," busy=",game.campaign_loading.busy," ",game.campaign_loading.caption.text," ",game.campaign_loading.progress.value," ",game.hud.modal)
	var c=game.campaign
	if not c or not c.active: push_error("new game timed out"); game.request_quit(); return
	await create_timer(1.1).timeout
	await snap("entry")
	var p=game.local_player; var inv=c.campaign_inventory
	var home=c.map.get_node("Buildings/HouseA")
	var memory=c.home_lighting.memory
	game.pointer.focused=true; game.pointer.engaged=true
	game.ui_block=false; c.paused=false
	c.close_panel(); c.actions.finish(true)
	await snap("ready")
	check(c.furniture.hint(c.aim()).is_empty(),"facing the window does not offer another nap")
	check(c.prompt.text.is_empty(),"the charging pad does not steal an off-axis glance at the window")
	var at_window=p.camera.global_transform
	p.set_physics_process(false)
	p.camera.look_at(home.to_global(Vector3(-5.72,4.5,.94)))
	await process_frame
	check(c.furniture.hint(c.aim())=="[ E ] 小睡","the actual mattress offers a nap, not an overnight vote")
	var original=p.global_transform
	var charger=c.targets.charger_0
	p.global_position=home.to_global(Vector3(-5.63,3.83,-.887)); p.target_pos=p.position
	p.camera.look_at(charger.global_position)
	await snap("pad")
	print("AIM ",c.aim()," / ",c.prompt.text)
	check(c.aim()=="charger_0" and c.prompt.text=="[ E ] 放上手机充电","the pad offers a deposit without a percentage suffix")
	var outage=c.public.duplicate(true)
	outage.home_tasks={"isolated":true}
	check("停电" in c.phone_power.dock_refusal(outage,p.peer_id,"charger_0"),"no deposit on a dead pad")
	await keypress(KEY_E)
	await snap("charging")
	check(c.phone_power.docked() and c.prompt.text.contains("拿回手机"),"E docks the phone and shows the pickup action with live charge")
	check(c.phone_power.dock_refusal(outage,p.peer_id,"charger_0").is_empty(),"power loss cannot trap the owner's handset")
	check(c.handbook.quickbar.text.contains("Tab 取回手机"),"nearby Tab offers retrieval rather than remote use")
	var pad_pose=p.global_transform
	p.global_position=home.to_global(Vector3(-3.38,3.83,-.9)); p.target_pos=p.position
	await snap("left")
	check(c.phone_power.away_from_dock() and c.handbook.quickbar.text.contains("卧室 1 床头") and c.handbook.quickbar.text.contains("Tab 随身物品") and not c.handbook.quickbar.text.contains("取回手机"),"remote HUD offers the kit, not remote pickup")
	check(c.goal_text().contains("取回手机") and c.handbook.destination()=="charger_0","an unavailable phone task routes to the correct charger")
	await remote_kit(c,p)
	p.global_transform=pad_pose; p.target_pos=p.position; p.camera.look_at(charger.global_position)
	await process_frame
	await keypress(KEY_E)
	check(not c.phone_power.docked(),"second E returns the same phone")
	check(c.goal_text().begins_with("Tab") and c.handbook.destination()!="charger_0","pickup restores the network objective and removes the charger route")
	p.global_transform=original; p.target_pos=p.position
	p.camera.global_transform=at_window; p.set_physics_process(true)
	await create_timer(.3).timeout
	check(inv.buttons.size()==6 and inv.buttons[0].visible and inv.buttons[0].item=="phone","first slot keeps its binding and task badge")
	check(inv.buttons[0].task_marker.visible and not inv.buttons[0].quantity.visible,"unique phone shows its task, not a distracting stack of one")
	check(inv.buttons.filter(func(b): return b.visible).size()==1,"idle rail hides five unbound positions")
	check(c.handbook.quickbar.text.count("手机")==1,"phone opens once in footer hints")
	await keypress(KEY_6)
	check(inv.selected==5 and inv.buttons.all(func(b):return b.visible),"6 reveals the complete rail and selects empty hands")
	await snap("slots")
	await create_timer(1.5).timeout
	check(inv.buttons.filter(func(b):return b.visible).size()==1 and inv.quick[0]=="phone","retracting the empty cells never renumbers items")
	await keypress(KEY_F)
	check(not p.effective_flashlight() and p.inventory.equipped=="none","F cannot create a missing light")
	# Give the local token a single lamp, not a permanent shortcut binding.
	c.model.data.supplies.flashlight=1
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,p.peer_id)
	c.public=c.model.public_view()
	c.item_intro.pending.clear(); c.item_intro.current={}
	p.flashlight=false
	await create_timer(.55).timeout
	await snap("pocket")
	check(c.handbook.quickbar.text.contains("取出并打开手电"),"footer teaches the newly available shortcut")
	await keypress(KEY_F)
	await create_timer(.47).timeout
	check(p.inventory.equipped=="flashlight" and p.effective_flashlight() and p.lamp.visible,"actual F key draws and lights a bagged lamp")
	check(c.handbook.quickbar.text.contains("关手电"),"drawn lamp advertises the switch state")
	await snap("drawn")
	await keypress(KEY_F)
	await create_timer(.12).timeout
	check(not p.lamp.visible and p.inventory.equipped=="flashlight","second F darkens the world without putting the torch away")
	await keypress(KEY_3)
	await create_timer(.5).timeout
	check(p.inventory.equipped=="none" and not p.held_light.visible,"empty slot 3 returns the light to the bag")
	# Preserve surviving item numbers on a sparse rail.
	var index=inv.order.find("flashlight")
	if index>=0: inv.assign("quick",4,{"item":"flashlight","kind":"bag","index":index})
	await create_timer(1.45).timeout
	await snap("sparse")
	check(inv.quick[4]=="flashlight" and inv.buttons[4].visible and inv.buttons[4].key_number.text=="5","nonadjacent fifth binding is still shown as 5")
	await keypress(KEY_5); await create_timer(.5).timeout
	check(p.inventory.equipped=="flashlight" and not p.effective_flashlight(),"number 5 still equips without losing the light preference")
	p.set_physics_process(false); game.set_physics_process(false)
	var at=p.camera.global_transform
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	p.inventory.equipped="none"; p.arm_motion.conceal()
	for key in ["D1-05","D2-01","D3-01","D4-01","D5-01"]:
		Rules.enter(c.model,key); c.public=c.model.public_view(); c.update_stage()
		c.ui.hide(); game.hud.hide(); p.avatar.hide()
		check(int(memory.page.text)==int(c.public.day) and memory.clocks[0].text==preload("res://scripts/campaign/phone_clock.gd").text(c.public),"page and alarm follow "+key)
		if key=="D1-05":
			p.camera.global_transform=at
			await snap("evening")
			p.camera.global_position=home.to_global(Vector3(1.538,5.399,1.537))
			p.camera.look_at(home.to_global(Vector3(-.77,2.48,1.326)))
			await snap("stairs")
		p.camera.global_position=home.to_global(Vector3(-5.55,5.71,.85)); p.camera.look_at(memory.picture.global_position)
		await snap(key)
	var result={"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"scope":"real menu and key presses; supplied torch and staged home snapshots"}
	FileAccess.open(output.path_join("watch.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("WINDOW WATCH ",result)
	if not failures.is_empty():
		game.return_menu()
		await game.campaign_loading.drain_requests()
		await process_frame
		quit(1)
	else: game.request_quit()

func remote_kit(c,p):
	var phone=c.handbook.phone
	var held=p.inventory.equipped
	await keypress(KEY_TAB)
	await snap("pocket-before-map")
	var sheet=c.panel_body.find_child("Open_map",true,false)
	check(c.panel.visible and c.handbook.page=="pocket" and is_instance_valid(sheet) and sheet.disabled,"before the paper copy, Tab offers the bag but no electronic map")
	await click_entry(c,"Open_inventory")
	check(c.handbook.page=="inventory" and is_instance_valid(phone.inventory_view) and phone.inventory_view.is_visible_in_tree(),"Tab → bag works away from the charger")
	await click_entry(c,"PhoneBack")
	check(c.handbook.page=="pocket" and c.panel.visible,"back from the bag returns to the kit")
	await click_entry(c,"Open_inventory")
	await keypress(KEY_ESCAPE)
	check(c.panel.visible and c.handbook.page=="pocket" and not c.paused,"Esc returns from a nested bag to the kit")
	await keypress(KEY_TAB)
	check(not game.ui_block and not c.panel.visible,"second Tab puts the kit away")
	# Stage the same paper-copy flag awarded at the shop, not a powered handset.
	c.model.data.five_day.items.paper_map=true
	c.public=c.model.public_view()
	await keypress(KEY_TAB)
	await snap("pocket")
	await click_entry(c,"Open_map")
	await snap("pocket-map")
	check(c.handbook.page=="map" and c.panel.visible and c.panel_body.has_node("NeighborhoodMap") and not is_instance_valid(phone.wide_status),"the paper map stays open through charging ticks without phone controls")
	check(c.phone_power.state().source=="charger_0" and c.phone_power.mode=="standby" and c.social.local_pose.is_empty() and not phone.device.raised,"the map does not wake or equip the phone")
	await click_entry(c,"MapSwitchLayer")
	var layer=c.panel_body.find_child("MapDisplayedLayer",true,false)
	check(is_instance_valid(layer) and layer.text=="地下通道","paper map tools remain interactive")
	await click_entry(c,"PhoneBack")
	check(c.handbook.page=="pocket" and c.panel.visible,"back from the paper map returns to the kit")
	c.handbook.open("camera")
	check(c.handbook.page=="pocket" and not phone.camera_app.live,"no camera access from across the room")
	await keypress(KEY_ESCAPE)
	await keypress(KEY_B)
	check(c.handbook.page=="inventory" and c.panel.visible,"direct B still opens the bag")
	await keypress(KEY_ESCAPE)
	check(not game.ui_block and not c.panel.visible and not c.paused,"Esc from a direct B has no phantom parent")
	await keypress(KEY_B)
	await keypress(KEY_B)
	check(not game.ui_block and not c.panel.visible and p.inventory.equipped==held and not phone.device.raised and c.social.local_pose.is_empty(),"kit leaves the hands and input unchanged")
	check(c.phone_power.state().source=="charger_0" and c.phone_power.mode=="standby" and phone.pickup_page.is_empty(),"no phone pickup or screen mode while away")
	c.model.data.five_day.items.erase("paper_map")
	c.public=c.model.public_view()

func click_entry(c,id: String):
	for i in 4: await process_frame
	var entry=c.panel_body.find_child(id,true,false)
	var ready=is_instance_valid(entry) and entry.is_visible_in_tree() and not entry.disabled and c.panel_body.get_parent().get_global_rect().encloses(entry.get_global_rect())
	check(ready,"reachable control: "+id)
	if not ready: return
	var at=entry.get_global_transform_with_canvas()*(entry.size*.5)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new(); event.position=at; event.global_position=at; event.pressed=pressed; event.button_index=MOUSE_BUTTON_LEFT
		root.push_input(event,true)
		await process_frame
	await process_frame

func keypress(code: Key):
	for pressed in [true,false]:
		var key=InputEventKey.new(); key.physical_keycode=code; key.keycode=code; key.pressed=pressed
		root.push_input(key,true)
		await process_frame

func check(ok: bool,title: String):
	checks+=1
	print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
