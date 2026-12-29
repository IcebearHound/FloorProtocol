extends "res://dev/qa_five_day_continuous.gd"
## Both controls feed the same preference. Use physical taps, not a
## forced crouching field or a second set of posture rules in this test.
func stroke(code: int):
	key(code,true,true)
	await step(4)
	key(code,false,true)
	await step(18)

func route():
	if not check(not game.tap_to_crouch,"old and new preferences hold by default"): return
	var strip=c.handbook.stamina
	key(KEY_CTRL,true,true); await step(23)
	var held=p.crouching and strip.low and p.camera.position.y<1.09
	key(KEY_CTRL,false,true); await step(23)
	if not check(held and not p.crouching and p.camera.position.y>1.57 and not strip.low,"hold has a low silhouette only while pressed"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	var area=c.panel_body
	if not await opening_click(area.find_child("PauseSettings",true,false),"game settings"): return
	if not await opening_click(area.find_child("SettingsTab2",true,false),"controls"): return
	await step(6)
	var button=area.find_child("Toggle_tap_to_crouch",true,false)
	if not check(button and button.is_visible_in_tree() and area.get_parent().get_global_rect().encloses(button.get_global_rect()),"low stance has a visible control"): return
	if not await opening_click(button,"switch stance"): return
	await step(4)
	var deck=area.find_child("KeyDeck",true,false)
	if not check(game.tap_to_crouch and not game.tap_to_run and "点按蹲下" in deck.accessibility_name,"guide separates hold run and toggle crouch"): return
	var area_view=area.find_child("ControlsPage",true,false).get_global_rect()
	if not check(area_view.grow(1.).encloses(deck.get_global_rect()) and "鼠标中键 按住放大" in deck.accessibility_name,"whole active deck and mouse gesture fit"): return
	await capture_endpoint("switch")
	var sweep=area.find_child("SightGlass",true,false)
	var eye=sweep.get_global_rect().get_center()+Vector2(19,-16)
	mouse(root,eye,true,MOUSE_BUTTON_MIDDLE); await step(29)
	if not check(sweep.holding and sweep.phase==1. and deck.held.has("鼠标中键") and not p.study.held,"try the lens on glass, not in the scene"): return
	await capture_endpoint("trial")
	mouse(root,eye,false,MOUSE_BUTTON_MIDDLE); await step(18)
	if not check(sweep.phase==0. and not sweep.holding and not deck.held.has("鼠标中键"),"release trial and visual mouse key"): return
	game.tap_to_crouch=false; game._load_settings()
	if not check(game.tap_to_crouch,"Control saved in local preferences"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(10)
	await stroke(KEY_CTRL)
	if not check(p.crouching and p.stance.low and strip.low and not Input.is_action_pressed("crouch") and p.camera.position.y<1.09,"release Ctrl and stay low with one native stance"): return
	await capture_endpoint("low")
	if not await phone_app("设置"): return
	if not await opening_click(area.find_child("Settings_操作与辅助",true,false),"phone controls"): return
	await step(8)
	await stroke(KEY_CTRL)
	var phone=area.find_child("GameToggle_tap_to_crouch",true,false)
	if not check(phone and phone.button_pressed and p.stance.low and p.crouching,"using a phone and typing do not stand the player up"): return
	check("鼠标中键" in area.find_child("KeyDeck",true,false).accessibility_name,"phone carries the lens gesture")
	await capture_endpoint("handset")
	key(KEY_TAB); key(KEY_TAB,false); await step(17)
	if not check(p.crouching and strip.low and strip.is_visible_in_tree(),"return low to the same field strip"): return
	await stroke(KEY_SHIFT)
	if not check(not p.crouching and not strip.low,"new sprint request releases the toggle"): return
	await stroke(KEY_CTRL); await stroke(KEY_CTRL)
	if not check(not p.crouching,"second crouch tap stands up"): return
	await stroke(KEY_CTRL)
	if not await phone_app("设置"): return
	if not await opening_click(area.find_child("Settings_操作与辅助",true,false),"control preference on the phone"): return
	await step(8)
	if not await opening_click(area.find_child("GameToggle_tap_to_crouch",true,false),"restore hold"): return
	await step(4)
	check(not game.tap_to_crouch and not p.stance.low and "按住蹲下" in area.find_child("KeyDeck",true,false).accessibility_name,"handset changes the preference and clears the old latch")
	key(KEY_TAB); key(KEY_TAB,false); await step(21)
	check(not p.crouching and not strip.low,"no stale toggle on return")
