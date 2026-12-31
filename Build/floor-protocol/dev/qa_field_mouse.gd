extends "res://dev/qa_field_belt.gd"
## Full scene. Only desktop focus/capture is virtual. Both thumb buttons
## travel through Input, the same modal policy and physical key polling.
const PhonePointer=preload("res://dev/pointer_phone_input.gd")

func button(button_index: int,pressed: bool,from_pad=false):
	var e=InputEventMouseButton.new()
	e.button_index=button_index; e.pressed=pressed
	if from_pad: e.set_meta(&"field_pad",true)
	e.position=root.get_visible_rect().size*.5
	e.global_position=e.position
	Input.parse_input_event(e)
	for i in 3: await process_frame

func find(name: String): return c.panel_body.find_child(name,true,false)
func print_view(tag):
	if DisplayServer.get_name()!="headless": await capture(tag)

func drill():
	await create_timer(.74).timeout
	var driver=game.field_mouse
	var rear=MOUSE_BUTTON_XBUTTON1; var nose=MOUSE_BUTTON_XBUTTON2
	game.pointer=PhonePointer.new()
	game.pointer.setup(game)
	await button(rear,true)
	check(driver.active.is_empty() and not Input.is_action_pressed("interact"),"a free cursor cannot operate the door")
	await button(rear,false)
	await button(MOUSE_BUTTON_LEFT,true)
	check(game.pointer.engaged and not Input.is_action_pressed("interact"),"capture click has no world action")
	await button(MOUSE_BUTTON_LEFT,false)
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	if not check(c.aim()=="home_door" and not game.pointer.blocked(),"real door at crosshair"): return
	var latch=c.door_pivot("home_door").get_node("Latch")
	check(driver.keys==driver.DEFAULTS,"stable default thumb keys")
	await print_view("door")
	await button(MOUSE_BUTTON_MIDDLE,true)
	await create_timer(.29).timeout
	check(p.study.held and p.camera.fov<42. and not p.shoulder.applied and not Input.is_action_pressed("interact"),"middle magnifies the aimed door without looking back")
	await button(MOUSE_BUTTON_MIDDLE,false)
	await create_timer(.24).timeout
	check(not p.study.held and is_equal_approx(p.camera.fov,game.walking_fov),"release restores field of view")
	await button(MOUSE_BUTTON_LEFT,true)
	check(not latch.short_press and not Input.is_physical_key_pressed(KEY_E) and not Input.is_action_pressed("interact"),"left click never presses the latch")
	await button(MOUSE_BUTTON_LEFT,false)
	if not check(c.actions.talking=="visitor" and c.actions.camera.current,"only the peephole opens"): return
	await tap(KEY_ESCAPE)
	check(c.actions.talking.is_empty() and not c.panel.visible,"one Esc leaves the lens without opening pause")
	await create_timer(.4).timeout
	await button(rear,true)
	check(latch.short_press and Input.is_physical_key_pressed(KEY_E) and Input.is_action_pressed("interact"),"the same bolt and held action as E")
	await button(rear,false)
	check(not Input.is_physical_key_pressed(KEY_E) and not Input.is_action_pressed("interact"),"a normal lift releases the input map")
	await create_timer(.4).timeout
	await button(nose,true)
	await button(nose,false)
	if not check(c.actions.talking=="visitor" and c.actions.camera.current,"the second thumb key looks through the peephole"): return
	await tap(KEY_ESCAPE)
	await create_timer(.3).timeout
	await tap(KEY_ESCAPE)
	if not check(c.panel.visible and c.modal_key=="pause","pause with a real player"): return
	await click(find("PauseSettings"))
	await click(find("SettingsTab2"))
	await print_view("controls")
	var sweep=find("SightGlass")
	await click(sweep)
	check(not sweep.holding and sweep.phase==0. and not Input.is_action_pressed("interact"),"controls swallow the left click")
	await click(find("SettingsTab8"))
	var chart=find("MouseStation"); var scroll=find("MousePage")
	var picker=find("Select_thumb_1")
	if not check(is_instance_valid(chart) and chart.is_visible_in_tree() and not scroll.get_v_scroll_bar().visible,"mouse chart fits the page"): return
	await print_view("mouse")
	await button(rear,true)
	check(chart.lights.has(rear) and not Input.is_action_pressed("interact") and driver.active.is_empty(),"live tester lights without interacting")
	await print_view("test")
	await button(rear,false)
	check(not chart.lights.has(rear),"tester releases")
	await click(find("Toggle_reverse_belt"))
	await click(find("Toggle_tap_to_study"))
	var next=driver.KEYS.find(KEY_B)
	picker.select(next); picker.item_selected.emit(next)
	var stored=ConfigFile.new()
	var ok=stored.load(game.qa_settings_path)
	check(ok==OK and game.reverse_belt and game.tap_to_study and stored.get_value("control","reverse_belt") and stored.get_value("control","tap_to_study") and stored.get_value("control","thumb_1")==KEY_B,"local preferences survive a file round trip")
	check("背包" in chart.accessibility_name and "鼠标中键 点按放大" in find("KeyDeck").accessibility_name,"tester and instruction strip describe the live controls")
	var fresh=preload("res://scripts/field_mouse.gd").new()
	stored.set_value("control","thumb_0",KEY_ESCAPE)
	fresh.load_settings(stored)
	check(fresh.keys==[KEY_E,KEY_B],"invalid mappings do not bind a menu action")
	await tap(KEY_ESCAPE)
	await create_timer(.33).timeout
	if not check(not c.panel.visible and game.pointer.gameplay(),"resume the same field"): return
	await button(nose,true)
	check(c.panel.visible and Input.is_physical_key_pressed(KEY_B),"reassigned front key opens B")
	await button(nose,false)
	check(not Input.is_physical_key_pressed(KEY_B) and driver.active.is_empty(),"the inventory cannot swallow mouse-up")
	await tap(KEY_ESCAPE)
	await create_timer(.34).timeout
	wheel(-1); wheel(-1)
	await settled("aid")
	check(p.inventory.equipped=="aid","reversed wheel: two upward detents advance two slots")
	await create_timer(.25).timeout
	if not check(p.study.allowed(p),"walking lens available"): return
	await button(MOUSE_BUTTON_MIDDLE,true); await button(MOUSE_BUTTON_MIDDLE,false)
	await create_timer(.28).timeout
	check(p.study.held and p.study.latched and p.camera.fov<42.,"a click latches the walking lens")
	await button(MOUSE_BUTTON_MIDDLE,true); await button(MOUSE_BUTTON_MIDDLE,false)
	await create_timer(.24).timeout
	check(not p.study.held and p.study.phase==0. and p.camera.fov>60.,"a second click restores view")
	await button(MOUSE_BUTTON_MIDDLE,true,true); await button(MOUSE_BUTTON_MIDDLE,false,true)
	await create_timer(.23).timeout
	check(not p.study.held and not p.study.latched,"the pad trigger remains momentary")
	driver.keys=[KEY_SHIFT,KEY_SHIFT]
	await button(rear,true); await button(nose,true)
	await button(rear,false)
	check(Input.is_action_pressed("sprint") and driver.active.size()==1,"two physical buttons can share an action")
	game.pointer.lose_focus()
	driver.clear()
	await process_frame; await process_frame
	check(not Input.is_action_pressed("sprint") and driver.active.is_empty(),"losing focus drops the last owner")
	await button(nose,false)
	game.pointer.focused=true; game.pointer.engaged=true
	await button(nose,true)
	await key_event(KEY_SHIFT,true)
	await button(nose,false)
	check(Input.is_action_pressed("sprint") and driver.active.is_empty(),"a physical key can finish a thumb hold")
	await key_event(KEY_SHIFT,false)
	check(not Input.is_action_pressed("sprint"),"no action left down")
	await button(nose,true)
	var before_hit=p.impact.left
	p.impact.left=.4
	await key_event(KEY_SHIFT,true)
	p.impact.left=before_hit
	await button(nose,false)
	check(Input.is_action_pressed("sprint") and driver.active.is_empty(),"an impact can discard the thumb hold without dropping a real Shift")
	await key_event(KEY_SHIFT,false)
	await button(nose,true)
	await tap(KEY_ESCAPE)
	await button(nose,false)
	check(c.modal_key=="pause" and not Input.is_action_pressed("sprint") and driver.active.is_empty(),"pause cannot strand a held thumb binding")
	await tap(KEY_ESCAPE)
	await create_timer(.35).timeout
	var cabinet=c.wardrobe.cabinets.rig("bath_storage")
	if not check(is_instance_valid(cabinet),"original upstairs emergency cabinet"): return
	await aim_at(cabinet.exit_position(),"bath_storage")
	if not check(c.aim()=="bath_storage","emergency cabinet is the actual ray target"): return
	await tap(KEY_Q); await tap(MOUSE_BUTTON_LEFT)
	if not check(not c.panel.visible and not p.hidden and not Input.is_action_pressed("interact"),"neither Q nor left click opens or hides in storage"): return
	await tap(KEY_E)
	if not check(c.modal_key=="bath_storage" and c.panel_body.has_node("Transfer"),"E opens the emergency tray"): return
	await tap(KEY_E)
	check(c.panel.visible and c.modal_key=="bath_storage","E cannot select or close a tray item")
	await tap(KEY_ESCAPE)
	check(not c.panel.visible and not game.ui_block and not c.paused and not c.wardrobe.cabinets.storage_users.has(p.peer_id),"one Esc closes the cabinet and restores control")
	await create_timer(.35).timeout
	await facility_clicks()

func facility_clicks():
	game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	c.model.data.stage="facility"; c.public=c.model.public_view()
	c.enter_facility()
	await create_timer(.5).timeout
	game.pointer.engaged=true
	p.inventory.equipped="detector"; p.detector=true; p.inventory.action_until=0.; p.battery=50.
	floor_test.pose(Vector3(0,.01,-14.25),Vector3(0,1.47,-15.66))
	await create_timer(.2).timeout
	var enemies=game.state.monsters
	if not check(not enemies.is_empty(),"facility patrol is live"): return
	var enemy=enemies[0]
	enemy.pos=Vector3(0,0,-15.66); enemy.mode="idle"; enemy.target=0; enemy.poise=60
	await button(MOUSE_BUTTON_LEFT,true)
	check(enemy.mode=="stun" and enemy.poise<60 and p.battery==50. and not Input.is_action_pressed("interact"),"one left click attacks without using the detector or holding E")
	await button(MOUSE_BUTTON_LEFT,false)
	await button(MOUSE_BUTTON_RIGHT,true); await button(MOUSE_BUTTON_RIGHT,false)
	check(p.battery==45. and p.emf_until>0.,"right click uses the held detector")
	if not reach("security"): return
	await button(MOUSE_BUTTON_LEFT,true); await button(MOUSE_BUTTON_LEFT,false)
	check(not p.monitor and not Input.is_action_pressed("interact"),"click cannot operate the station")
	await tap(KEY_E)
	check(p.monitor,"only interact opens the station")
