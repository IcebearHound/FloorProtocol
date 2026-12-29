extends "res://dev/qa_five_day_continuous.gd"
## Verify both settings surfaces in a normal five-day save and walk the
## original route with one deliberate press per straightaway.
var running=0
var prior=0.
var pressed=0
var sampled=false

func exercise_settings() -> bool:
	if not check(not game.tap_to_run,"the established hold scheme remains default"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	var area=c.panel_body
	var footer=area.find_child("SettingsActions",true,false)
	if not check(area.get_parent().get_global_rect().encloses(footer.get_global_rect()),"pause actions fit without scrolling"): return false
	if not await opening_click(area.find_child("PauseSettings",true,false),"game settings"): return false
	if not await opening_click(area.find_child("SettingsTab0",true,false),"pause sound"): return false
	await step(5)
	var captions=area.find_child("Toggle_noise_cues",true,false)
	if not check(captions and not game.noise_cues and area.find_child("AudioPage",true,false).get_global_rect().encloses(captions.get_global_rect()),"optional direction switch fits in pause screen"): return false
	if not await opening_click(captions,"enable direction markers"): return false
	await capture_endpoint("pause-sound")
	if not await opening_click(c.panel_body.find_child("SettingsTab2",true,false),"controls"): return false
	await step(5)
	var fov=area.find_child("Slider_垂直视野",true,false)
	var point=fov.get_global_rect().get_center()-Vector2(fov.size.x*.24,0)
	mouse(root,point,true); await process_frame
	mouse(root,point,false); await process_frame
	var chosen=game.walking_fov
	if not check(absf(chosen-68.)<=1. and chosen==fov.value,"pause slider selects a narrower walking view"): return false
	if not await opening_click(area.find_child("Toggle_invert_y",true,false),"invert Y"): return false
	var control=c.panel_body.find_child("Toggle_tap_to_run",true,false)
	if not await opening_click(control,"tap to run"): return false
	await step(6)
	var deck=c.panel_body.find_child("KeyDeck",true,false)
	if not check(game.tap_to_run and deck.accessibility_name.contains("B 背包") and deck.accessibility_name.contains("点按奔跑") and not deck.accessibility_name.contains("I 背包"),"the street guide shows the active scheme"): return false
	await capture_endpoint("controls")
	game.tap_to_run=false
	game._load_settings()
	if not check(game.tap_to_run and game.noise_cues,"run and sound preferences survive a reload"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(40)
	if not check(game.invert_y and absf(p.camera.fov-chosen)<.4 and p.arm_motion.view_camera.fov==58,"walking changes field of view without resizing held objects"): return false
	var starting=Vector2(p.yaw,p.pitch)
	p.screen_look(Vector2(12,8))
	if not check(is_equal_approx(p.pitch,starting.y+8*game.sensitivity) and is_equal_approx(p.yaw,starting.x-12*game.sensitivity),"real free look inverts only the requested axis"): return false
	p.screen_look(Vector2(-12,-8))
	await capture_endpoint("narrow-view")
	if not await phone_app("设置"): return false
	if not await opening_click(area.find_child("Settings_声音",true,false),"phone sound"): return false
	await step(8)
	var test=area.find_child("Listen_Master",true,false)
	if not await opening_click(test,"test the receiver"): return false
	var player=area.find_child("Audition",true,false)
	if not check(is_instance_valid(player) and player.playing and player.bus=="Master","phone auditions use local mixer"): return false
	await capture_endpoint("phone-sound")
	var hearing=area.find_child("GameToggle_noise_cues",true,false)
	if not check(hearing and hearing.button_pressed,"the phone reads the same sound preference"): return false
	if not await opening_click(hearing,"disable direction markers"): return false
	if not check(not game.noise_cues,"phone updates the actual preference"): return false
	if not await opening_click(area.find_child("PhoneBack",true,false),"return to settings"): return false
	await step(8)
	if not check(not is_instance_valid(player) or not player.playing,"phone navigation cuts the test tone"): return false
	if not await opening_click(c.panel_body.find_child("Settings_操作与辅助",true,false),"phone controls"): return false
	await step(8)
	var vertical=area.find_child("GameToggle_invert_y",true,false)
	var lens=area.find_child("PhoneSlider_垂直视野",true,false)
	if not check(vertical.button_pressed and lens.value==chosen,"phone inherits the desktop lens and Y axis"): return false
	if not await opening_click(vertical,"normal Y axis"): return false
	lens.value=game.VIEW_DEFAULT
	if not check(not game.invert_y and game.walking_fov==79,"handset can restore the original camera"): return false
	var toggle=c.panel_body.find_child("GameToggle_tap_to_run",true,false)
	var guide=c.panel_body.find_child("KeyDeck",true,false)
	if not check(is_instance_valid(toggle) and toggle.button_pressed and guide.accessibility_name.contains("B 背包"),"the phone reads the same setting and physical backpack key"): return false
	if not await opening_click(toggle,"return to hold"): return false
	if not check(not game.tap_to_run and guide.accessibility_name.contains("按住奔跑"),"handset changes the actual preference"): return false
	await capture_endpoint("phone-controls")
	if not await opening_click(toggle,"restore tap"): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(14)
	return check(game.tap_to_run and not c.panel.visible and not game.ui_block,"control returns to the street")

var sprint_down=false
var canceled=false
var maximum_speed=0.
var captured_run=false
var captured_stop=false
var stable_ticks=0
var stable_drain=0.
var previous_frame=false
var tested_interrupt=false
var on_hold=0

func capture_run():
	await capture_endpoint("steady-run")
	captured_run=true

func tap():
	key(KEY_SHIFT,true,true)
	sprint_down=true; pressed+=1
	if pressed<6: print("SHIFT_TAP ",pressed," at=",p.global_position-c.ORIGIN," latch=",p.pace.latched," ticks=",stable_ticks)

func step_input():
	var settling=sprint_down
	if sprint_down:
		key(KEY_SHIFT,false,true); sprint_down=false
	if not is_instance_valid(p) or not c.active: return
	var pace=p.pace
	var walking=Input.is_action_pressed("forward") and not p.carrying_cargo() and not game.ui_block and game.pointer.gameplay()
	var here=pace.street(p)
	if p.view_running and pace.latched and not Input.is_action_pressed("sprint"): running+=1
	if pace.locked:
		maximum_speed=maxf(maximum_speed,Vector2(p.velocity.x,p.velocity.z).length())
		if not sampled:
			sampled=true
			capture_run()
	if previous_frame and pace.locked:
		stable_ticks+=1
		stable_drain+=prior-p.stamina
	if not walking and p.carrying_cargo() and not pace.latched and pace.seconds<=0.: canceled=true
	prior=p.stamina
	previous_frame=pace.locked
	if not walking or not here or settling: return
	if not tested_interrupt and stable_ticks>65:
		tap(); tested_interrupt=true; on_hold=9
	elif on_hold>0:
		on_hold-=1
		if not pace.latched and not p.view_running and pace.settled==0.: captured_stop=true
	elif not pace.latched and not p.sprint_exhausted:
		tap()

func route():
	if not await exercise_settings(): return
	for mark in ["D2-04","D3-04","D4-03","D5-07","E-02"]:
		if not check(not p.pace.errand({"five_day":{"event":mark,"done":[]}}),"no economy on a timed escape or lockdown: "+mark): return
	if not check(not p.pace.errand({"five_day":{"event":"D1-02","done":["speaker"]}}),"no steady pace during a confrontation"): return
	physics_frame.connect(step_input)
	await super.route()
	physics_frame.disconnect(step_input)
	if sprint_down: key(KEY_SHIFT,false,true)
	var actual=stable_drain*Engine.physics_ticks_per_second/maxi(1,stable_ticks)
	print("STEADY_TRIP ticks=",stable_ticks," cost=",actual," speed=",maximum_speed," taps=",pressed," ran=",running," canceled=",canceled)
	check(stable_ticks>65 and captured_run and running>stable_ticks and maximum_speed>=4.7 and maximum_speed<=5.1,"a released Shift keeps moving without changing top speed")
	check(absf(actual-p.pace.STEADY)<.03,"actual steady stamina cost follows the shoe indicator")
	check(captured_stop,"a second tap drops to walking immediately")
	check(canceled and not p.pace.latched and not p.pace.locked,"a parcel never inherits sprint")
