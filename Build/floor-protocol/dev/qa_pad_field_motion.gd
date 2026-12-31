extends SceneTree
## Headless input-to-consumer regression. Keep ticks explicit so a focus
## change or a full stick reversal can happen between two physics samples.
const Route=preload("res://scripts/field_pad.gd")
const Axes=preload("res://scripts/pad_motion.gd")
const Run=preload("res://scripts/steady_run.gd")
const Ride=preload("res://scripts/campaign/ride_motion.gd")
const Escape=preload("res://scripts/campaign/five_day_hatch_escape.gd")
const PORT=11
const DT=1./60.
var checks=0
var failures=0
var game
var pad

class Eyes extends RefCounted:
	var game
	var captured=false
	var downed=false
	var recall_dials=[]
	var death_until=0.
	var peer_id=1
	var aim=Vector2.ZERO
	func screen_look(v): aim+=v*game.sensitivity
class Gate extends RefCounted:
	var focus=true
	func owns_focus(): return focus
	func gameplay(): return focus and Axes.active
	func _desktop_capture_allowed(): return false
	func release(): pass
	func blocked(): return false
class Rides extends RefCounted:
	const Rider=preload("res://scripts/campaign/ride_pose.gd")
	var riders={}
class Lens extends RefCounted:
	var live=true
class Chapter extends RefCounted:
	var game
	var active=true
	var enabled=true
	var paused=false
	var failure=false
	var modal_key=""
	var public={"five_day":{"event":"D2-03"}}
	var handbook={"page":"home","phone":{"camera_app":null}}
	var rides=Rides.new()
	var dialogue_audio={"replay":{"active":false}}
	var effort=[]
	func request(kind,value,_target):
		if kind=="five_hatch_escape": effort.append(value)
class Hatch extends RefCounted:
	var c
class Session extends Node:
	var pointer=Gate.new()
	var campaign=Chapter.new()
	var spectator
	var hud=RefCounted.new()
	var campaign_loading={"busy":false,"foreground_claimed":false}
	var local_player=Eyes.new()
	var phase="playing"
	var ui_block=false
	var sensitivity=.0019
	var pad_speed=1.
	var pad_rumble=0.
	var invert_y=false
	var ride_first_person=false
	var state={}
	var quitting=false
	var field_pad
	var taps=[]
	var escape
	func _input(e):
		if not pointer.owns_focus() or field_pad.input(e):
			get_viewport().set_input_as_handled()
		elif e is InputEventKey:
			if escape!=null: escape.input(e)
			if e.pressed: taps.append(e.physical_keycode)

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("MISS ",label," mode=",pad.mode," move=",Axes.stride," yaw=",Axes.turn)

func axis(id: int,value: float):
	var e=InputEventJoypadMotion.new()
	e.device=PORT; e.axis=id; e.axis_value=value
	root.push_input(e,true)
	Input.flush_buffered_events()

func button(id: int,pressed: bool):
	var e=InputEventJoypadButton.new()
	e.device=PORT; e.button_index=id; e.pressed=pressed
	root.push_input(e,true)
	Input.flush_buffered_events()

func keyboard(code: int,pressed: bool):
	var e=InputEventKey.new()
	e.physical_keycode=code; e.keycode=code; e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tick():
	pad._physics_process(DT)
	Input.flush_buffered_events()
	pad._process(DT)
	Input.flush_buffered_events()

func handoff(code: int,action: String):
	check(Input.is_physical_key_pressed(code) and Input.is_action_pressed(action),action+" starts")
	var before=game.taps.count(code)
	keyboard(code,true)
	check(game.taps.count(code)==before,action+" transfers without a second press")
	check(not Axes.active and Input.is_physical_key_pressed(code) and Input.is_action_pressed(action),action+" stays down through takeover")
	keyboard(code,false)
	check(not Input.is_physical_key_pressed(code) and not Input.is_action_pressed(action),action+" ends on real key-up")
	Input.action_release(action)

func native_holds():
	# The keyboard or mouse can also own a slot *before* the controller.
	keyboard(KEY_E,true)
	var before=game.taps.count(KEY_E)
	axis(JOY_AXIS_TRIGGER_RIGHT,.86)
	pad.connection(PORT,false); Input.flush_buffered_events()
	check(game.taps.count(KEY_E)==before and Input.is_action_pressed("interact") and Input.is_physical_key_pressed(KEY_E),"disconnect leaves a pre-existing physical E alone")
	keyboard(KEY_E,false)
	check(not Input.is_action_pressed("interact"),"only the real key-up ends that action")
	var mouse=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_MIDDLE; mouse.pressed=true
	Input.parse_input_event(mouse); Input.flush_buffered_events()
	axis(JOY_AXIS_TRIGGER_LEFT,.82)
	pad.connection(PORT,false); Input.flush_buffered_events()
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"unplug does not drop a real middle button")
	mouse.pressed=false
	Input.parse_input_event(mouse); Input.flush_buffered_events()

func exercise(driver):
	var keys={"jump":KEY_SPACE,"interact":KEY_E,"sprint":KEY_SHIFT,"shoulder_check":KEY_ALT}
	for action in keys:
		if not InputMap.has_action(action): InputMap.add_action(action)
		var e=InputEventKey.new(); e.physical_keycode=keys[action]
		if not InputMap.action_has_event(action,e): InputMap.action_add_event(action,e)
	game=Session.new()
	pad=driver.new()
	game.field_pad=pad
	var c=game.campaign; var p=game.local_player
	c.game=game; p.game=game
	root.add_child(game); game.add_child(pad); pad.setup(game)
	axis(JOY_AXIS_LEFT_Y,-.55); axis(JOY_AXIS_RIGHT_X,.25); tick()
	check(Axes.walk().y<-.4 and Axes.forward()<.55 and p.aim.x>0. and p.aim.x<.003,"walk and fine aim")
	axis(JOY_AXIS_LEFT_X,.9); axis(JOY_AXIS_LEFT_Y,-.9)
	button(JOY_BUTTON_LEFT_STICK,true); tick()
	check(Axes.walk().length()<=1.0001 and Run.new().wants(false,true,Axes.walk(),DT),"diagonal sprint")
	button(JOY_BUTTON_LEFT_STICK,false)
	axis(JOY_AXIS_TRIGGER_RIGHT,.82); axis(JOY_AXIS_TRIGGER_RIGHT,.38); tick()
	check(game.taps.count(KEY_E)==1 and Input.is_physical_key_pressed(KEY_E) and Input.is_action_pressed("interact"),"single sustained hold")

	# Softly held sticks still cross both live dead zones. Any pilot vector
	# at the next boundary would cancel the dog returning on autopilot.
	axis(JOY_AXIS_LEFT_X,.26); axis(JOY_AXIS_LEFT_Y,0.)
	c.modal_key="handbook"; c.handbook.page="spiderbot"; tick()
	check(pad.mode=="bot" and Axes.pilot()==Vector3.ZERO,"no transfer to dog")
	check(not Input.is_physical_key_pressed(KEY_E) and not Input.is_action_pressed("interact"),"hold cancelled on entry")
	axis(JOY_AXIS_TRIGGER_RIGHT,.94); axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(game.taps.count(KEY_E)==1,"no automatic handoff")
	axis(JOY_AXIS_LEFT_X,0.); axis(JOY_AXIS_RIGHT_X,0.); tick()
	axis(JOY_AXIS_LEFT_Y,-.9); axis(JOY_AXIS_RIGHT_X,.9); tick()
	check(Axes.pilot().y<-.8 and Axes.pilot().z<-.8,"manual dog drive")
	c.handbook.phone.camera_app=Lens.new()
	p.aim=Vector2.ZERO; tick()
	axis(JOY_AXIS_LEFT_Y,-.26); axis(JOY_AXIS_RIGHT_X,.24); tick()
	check(pad.mode=="camera" and p.aim==Vector2.ZERO and Axes.walk()==Vector2.ZERO,"no slow pan or walk while centring")
	axis(JOY_AXIS_RIGHT_X,0.); axis(JOY_AXIS_RIGHT_X,-.9); tick()
	check(p.aim.x<0.,"centre and turn in one tick")
	axis(JOY_AXIS_TRIGGER_RIGHT,.75); axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(game.taps.back()==KEY_P and not Input.is_physical_key_pressed(KEY_E),"camera shutter only")

	c.handbook.phone.camera_app=null; c.modal_key=""
	axis(JOY_AXIS_LEFT_Y,0.); axis(JOY_AXIS_RIGHT_X,0.); tick()
	var rec={"v":{"car":false},"seat":0,"boarded":true,"orbit":0.,"pitch":0.,"delay":0.,"cabin":c.rides.Rider.Cabin.new()}
	c.rides.riders[1]=rec
	var bike=Ride.new(); bike.motor=true
	p.aim=Vector2.ZERO
	axis(JOY_AXIS_LEFT_X,.46); axis(JOY_AXIS_LEFT_Y,-.9)
	axis(JOY_AXIS_RIGHT_X,.73); axis(JOY_AXIS_RIGHT_Y,.32); tick()
	for i in 30: bike.integrate(DT,Axes.wheel(),false,false,false)
	check(bike.yaw<0. and bike.speed>0. and rec.orbit<0. and rec.pitch<0. and p.aim==Vector2.ZERO,"steering separate from orbit")
	button(JOY_BUTTON_A,true)
	for i in 30: bike.integrate(DT,Axes.wheel(),false,Input.is_action_pressed("jump"),false)
	check(bike.brake and bike.speed==0.,"A brakes")
	button(JOY_BUTTON_A,false)
	var chase=Vector2(rec.orbit,rec.pitch)
	button(JOY_BUTTON_DPAD_LEFT,true); button(JOY_BUTTON_DPAD_LEFT,false)
	check(game.taps.back()==KEY_C,"left D-pad selects the mounted lens")
	game.ride_first_person=true; game.invert_y=true; tick()
	check(rec.cabin.gaze.x<0. and rec.cabin.gaze.y>0. and chase==Vector2(rec.orbit,rec.pitch) and p.aim==Vector2.ZERO,"eye stick inverts exactly once without moving chase")
	rec.v.car=true; rec.seat=1
	button(JOY_BUTTON_DPAD_RIGHT,true); button(JOY_BUTTON_DPAD_RIGHT,false)
	check(game.taps.back()==KEY_G and pad.binding(JOY_BUTTON_DPAD_LEFT)==KEY_C,"car passenger keeps both lens shortcuts")
	button(JOY_BUTTON_RIGHT_STICK,true)
	check(Input.is_action_pressed("shoulder_check"),"R3 holds the rear view")
	button(JOY_BUTTON_RIGHT_STICK,false)
	check(not Input.is_action_pressed("shoulder_check"),"R3 releases the rear view")
	game.invert_y=false; game.ride_first_person=false
	c.rides.riders.clear()

	var hatch=Hatch.new(); hatch.c=c
	var escape=Escape.new(); escape.setup(hatch)
	var caught={"grabbed":true,"escape":{"beat":"sweep","clock":.51,"round":"first"}}
	c.public.five_day={"event":"D5-06","world":{"hatch_struggle":caught},"injury":{"actor":1}}
	game.escape=escape; tick()
	check(pad.mode=="pin" and Axes.stride==Vector2.ZERO,"ignore bike input on grab")
	axis(JOY_AXIS_LEFT_X,0.); axis(JOY_AXIS_LEFT_Y,0.); tick()
	for v in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.ZERO]:
		axis(JOY_AXIS_LEFT_X,v.x); axis(JOY_AXIS_LEFT_Y,v.y); tick()
	button(JOY_BUTTON_Y,true); button(JOY_BUTTON_Y,false)
	axis(JOY_AXIS_TRIGGER_RIGHT,.8); axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(c.effort.is_empty(),"stick, Y and RT cannot bypass the dial")
	for i in 2:
		button(JOY_BUTTON_A,true); button(JOY_BUTTON_A,false)
	check(c.effort==["first"],"A sends a single nonce, even on a double tap")
	caught.escape.round="second"
	button(JOY_BUTTON_A,true); button(JOY_BUTTON_A,false)
	check(c.effort==["first","second"],"a new sweep accepts a new A press")

	game.escape=null; caught.grabbed=false; tick()
	axis(JOY_AXIS_LEFT_Y,-1.); axis(JOY_AXIS_TRIGGER_RIGHT,.83); tick()
	game.pointer.focus=false; pad._physics_process(DT); Input.flush_buffered_events()
	check(not Axes.active and Axes.stride==Vector2.ZERO and not Input.is_action_pressed("interact"),"focus loss before render")
	pad._process(DT); game.pointer.focus=true
	axis(JOY_AXIS_LEFT_X,.9); tick()
	check(not Axes.active,"deflection alone cannot rearm")
	button(JOY_BUTTON_LEFT_STICK,true); tick()
	handoff(KEY_SHIFT,"sprint")
	# The hold from before focus loss is still physically down.
	axis(JOY_AXIS_TRIGGER_RIGHT,.78)
	check(not Axes.active and not Input.is_action_pressed("interact"),"old RT cannot reclaim input from the keyboard")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.); axis(JOY_AXIS_TRIGGER_RIGHT,.88)
	handoff(KEY_E,"interact")
	button(JOY_BUTTON_A,true)
	handoff(KEY_SPACE,"jump")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.); axis(JOY_AXIS_TRIGGER_RIGHT,.88)
	check(Input.is_action_pressed("interact"),"a new hold is live before unplugging")
	pad.connection(PORT,false); Input.flush_buffered_events()
	check(not Axes.active and not Input.is_action_pressed("interact"),"unplug ends hold")
	native_holds()
	game.free()

func run():
	if DisplayServer.get_name()!="headless": quit(2); return
	exercise(Route)
	print("PAD_FIELD_MOTION ",checks," checks ",failures," failures")
	quit(int(failures>0))
