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
	game.pointer.engaged=true
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	if not check(c.aim()=="home_door" and not game.pointer.blocked(),"real door at crosshair"): return
	var latch=c.door_pivot("home_door").get_node("Latch")
	check(driver.keys==driver.DEFAULTS,"stable default thumb keys")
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
	check("背包" in chart.accessibility_name and "点按细看" in find("KeyDeck").accessibility_name,"tester and instruction strip describe the live controls")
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
	await button(MOUSE_BUTTON_LEFT,true); await button(MOUSE_BUTTON_LEFT,false)
	await create_timer(.28).timeout
	check(p.study.held and p.study.latched and p.camera.fov<42.,"a click latches the walking lens")
	await button(MOUSE_BUTTON_LEFT,true); await button(MOUSE_BUTTON_LEFT,false)
	await create_timer(.24).timeout
	check(not p.study.held and p.study.phase==0. and p.camera.fov>60.,"a second click restores view")
	await button(MOUSE_BUTTON_LEFT,true,true); await button(MOUSE_BUTTON_LEFT,false,true)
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
