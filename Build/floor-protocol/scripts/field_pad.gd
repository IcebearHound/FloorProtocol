extends Node
## One local driver. Dispatch each rising edge through the same input path
## as the physical key; release the original binding even if a panel opens.
const Caps=preload("res://scripts/pad_caps.gd")
const Axes=preload("res://scripts/pad_motion.gd")
const Selector=preload("res://scripts/campaign/pad_remote.gd")
const Desk=preload("res://scripts/campaign/desk_cursor.gd")
const Typist=preload("res://scripts/campaign/desk_typist.gd")
const Thumb=preload("res://scripts/campaign/thumbstick.gd")
const Escape=preload("res://scripts/campaign/five_day_hatch_escape.gd")
const DEVICE=19017
const LT=101
const RT=102
const TRIGGER_UP=.28
const USE_ITEM=-6
const SHUT=-5
const SHOVE=-4
const STUDY=-3
const FIELD_BUTTONS={STUDY:MOUSE_BUTTON_MIDDLE,USE_ITEM:MOUSE_BUTTON_LEFT,SHOVE:MOUSE_BUTTON_RIGHT}
const CLICK=-1
const RIGHT_CLICK=-2
const FIELD={
	JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_CTRL,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_F,
	JOY_BUTTON_LEFT_SHOULDER:KEY_TAB,JOY_BUTTON_RIGHT_SHOULDER:KEY_B,
	JOY_BUTTON_LEFT_STICK:KEY_SHIFT,JOY_BUTTON_RIGHT_STICK:KEY_ALT,
	JOY_BUTTON_DPAD_UP:KEY_R,JOY_BUTTON_DPAD_DOWN:KEY_N,JOY_BUTTON_DPAD_LEFT:KEY_C,JOY_BUTTON_DPAD_RIGHT:KEY_G,
	JOY_BUTTON_START:KEY_ESCAPE,LT:STUDY,RT:KEY_E,
}
# Never let the field's D-pad Up (R) reset a display or graphics page.
# X is a secondary field action, not the watch's keyboard page shortcut.
const SETTINGS_KEYS={
	JOY_BUTTON_LEFT_SHOULDER:KEY_PAGEUP,JOY_BUTTON_RIGHT_SHOULDER:KEY_PAGEDOWN,
	JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_X:0,
}
const ARROWS={
	JOY_BUTTON_DPAD_UP:Vector2i.UP,JOY_BUTTON_DPAD_DOWN:Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT:Vector2i.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2i.RIGHT
}
const SNAP={RT:KEY_P,JOY_BUTTON_A:KEY_P,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_T,JOY_BUTTON_Y:KEY_Z,JOY_BUTTON_DPAD_UP:KEY_V}
var game
var thumb=Thumb.new()
var rumble=preload("res://scripts/campaign/field_rumble.gd").new()
var pad=-1
var mode=""
var layer: CanvasLayer
var receiver
var desk
var typist
var writing_to: WeakRef
var down={}
var parked={}
var held={}
var left=Vector2.ZERO
var right=Vector2.ZERO
var page=""
var left_ready=true
var right_ready=true
var armed=true
var activated=0
var sidestick=0

func setup(owner):
	game=owner
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_priority=-20
	process_physics_priority=-20
	layer=CanvasLayer.new(); layer.layer=231
	add_child(layer)
	receiver=Selector.new(); receiver.name="Selector"; layer.add_child(receiver)
	typist=Typist.new(); typist.name="Typist"; layer.add_child(typist)
	desk=Desk.new(); desk.name="Pointer"; add_child(desk)
	game.get_window().focus_exited.connect(blur)
	Input.joy_connection_changed.connect(connection)
	set_process(false)
	set_physics_process(false)

func connection(id: int,connected: bool):
	if connected: return
	if id==pad: stop()
	parked.erase(id)

func blur():
	armed=false
	stop()

func _exit_tree():
	if pad>=0: stop()

# A held analogue control keeps reporting samples as it relaxes. After a
# device change or focus loss, drain that channel alone until neutral.
# A second axis may already have centred while the window had no focus.
func park_axes():
	var pending=parked.get(pad,{})
	if down.has(LT): pending[JOY_AXIS_TRIGGER_LEFT]=TRIGGER_UP
	if down.has(RT): pending[JOY_AXIS_TRIGGER_RIGHT]=TRIGGER_UP
	var sticks={JOY_AXIS_LEFT_X:left.x,JOY_AXIS_LEFT_Y:left.y,JOY_AXIS_RIGHT_X:right.x,JOY_AXIS_RIGHT_Y:right.y}
	for axis in sticks:
		if absf(sticks[axis])>Thumb.LOOK_DEAD: pending[axis]=Thumb.LOOK_DEAD
	if not pending.is_empty(): parked[pad]=pending

func draining(event: InputEventJoypadMotion) -> bool:
	var pending=parked.get(event.device)
	if not pending or not pending.has(event.axis): return false
	var amount=event.axis_value
	if event.axis not in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]: amount=absf(amount)
	if amount<=pending[event.axis]:
		pending.erase(event.axis)
		if pending.is_empty(): parked.erase(event.device)
	return true

# A private sequence receives raw events, not field bindings. End the
# previous hold without turning its release into a click. Keep draining
# stick/trigger tails even while another handler owns the whole screen.
func discard(event: InputEvent,skip: int):
	if event.device==DEVICE: return
	if event is InputEventMouseButton and event.pressed and event.button_index in FIELD_BUTTONS.values():
		skip=FIELD_BUTTONS.find_key(event.button_index)
	if pad>=0: stop(skip)
	if not event is InputEventJoypadMotion or draining(event): return
	var trigger=event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]
	var threshold=TRIGGER_UP if trigger else Thumb.LOOK_DEAD
	if (event.axis_value if trigger else absf(event.axis_value))<=threshold: return
	if not parked.has(event.device): parked[event.device]={}
	parked[event.device][event.axis]=threshold

func stop(skip=0):
	rumble.stop()
	if pad<0: return
	park_axes()
	pad=-1
	disarm(skip)
	Caps.active=false; Caps.cursor=false; Caps.sight=null; Axes.active=false
	down.clear(); left=Vector2.ZERO; right=Vector2.ZERO
	left_ready=true; right_ready=true
	mode=""; page=""
	set_process(false); set_physics_process(false)
	if Input.mouse_mode==Input.MOUSE_MODE_HIDDEN: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func disarm(skip=0):
	sidestick=0
	Axes.clear()
	thumb.reset()
	writing_to=null
	if is_instance_valid(typist): typist.close()
	if is_instance_valid(receiver): receiver.close()
	if is_instance_valid(desk): desk.leave()
	var codes=held.values()
	held.clear()
	while not codes.is_empty():
		var value=codes.pop_back()
		if value in codes or value==skip: continue
		if value>0: key(value,false)
		elif value in FIELD_BUTTONS: lens(false,value)

func on_route() -> bool:
	return is_instance_valid(game.campaign) and game.campaign.enabled

func facility() -> bool:
	return on_route() and not game.campaign.active and game.guidance.campaign_facility()

func news() -> bool:
	var c=game.campaign
	return is_instance_valid(c) and c.active and c.public.get("five_day",{}).get("event","")=="D5-01"

func current() -> String:
	if game.quitting or not is_instance_valid(game.hud) or game.campaign_loading.busy or game.campaign_loading.foreground_claimed:
		return "wait"
	if game.phase!="playing" or not is_instance_valid(game.local_player): return "desk"
	var c=game.campaign
	if is_instance_valid(c) and c.active and not c.paused and not c.failure:
		if game.ui_block and c.life_view.sleeping: return "sleep"
		if is_instance_valid(c.handbook.phone.camera_app) and c.handbook.phone.camera_app.live: return "camera"
		if c.modal_key=="handbook" and c.handbook.page=="spiderbot": return "bot"
		if not game.ui_block and Escape.trapped(c.public.get("five_day",{}),game.local_player.peer_id): return "pin"
	return "desk" if game.pointer.blocked() else "field"

func book() -> String:
	var c=game.campaign
	if is_instance_valid(c) and c.active:
		if c.modal_key=="handbook": return c.modal_key+"/"+c.handbook.page
		return c.modal_key
	return game.phase+"/"+game.hud.modal

# Rearm inside the smaller of the cursor and movement dead zones. A small
# but live stick from the phone must not cancel the dog's return pilot.
func latch_sticks():
	left_ready=thumb.cursor(left)==Vector2.ZERO
	right_ready=thumb.cursor(right)==Vector2.ZERO

func sync():
	var next=current()
	var sheet=book() if next=="desk" else ""
	if next==mode and sheet==page: return
	var previous=mode
	mode=next; page=sheet
	if mode not in ["field","pin"]: rumble.stop()
	disarm()
	if previous!="": latch_sticks()
	Caps.cursor=mode=="desk"
	if mode=="desk": desk.enter()
	if previous in ["","wait"] and mode not in ["wait","pin","sleep"]: receiver.show_hint()

func activate(id: int):
	pad=id
	activated=Time.get_ticks_msec()
	Caps.sight=weakref(desk)
	Caps.active=true; Axes.active=true
	# A pad never arms desktop capture. Switching back to the mouse still
	# requires a real, focused click inside the window.
	game.pointer.release()
	set_process(true); set_physics_process(true)
	sync()

func _mouse_takeover(event: InputEventMouse,skip=0) -> bool:
	var releasing=desk.has_press()
	stop(skip)
	if not releasing: return false
	# The nested cancel consumed the Viewport's hover and handled state.
	# Re-hit-test the original local event once, with the pad now stopped.
	# The outer input pass must not deliver it to the GUI a second time.
	get_viewport().push_input(event,true)
	return true

func input(event: InputEvent) -> bool:
	if event.device==DEVICE or (event is InputEventKey and event.has_meta(&"field_pad")): return false
	var button=event is InputEventJoypadButton
	var motion=event is InputEventJoypadMotion
	if not button and not motion:
		if pad<0: return false
		if event is InputEventKey and event.pressed and not event.echo:
			# Taking over with Esc must cancel just the top pad interaction,
			# not also close its parent screen or pause the world beneath it.
			var code=event.physical_keycode if event.physical_keycode else event.keycode
			if code==KEY_ESCAPE and (receiver.opened or typist.opened or (desk.has_press() and get_viewport().gui_is_dragging())):
				if typist.opened: typist.edge(JOY_BUTTON_B,true)
				stop()
				return true
			# The pad owns gameplay while the desktop cursor is released.
			# Let a physical Z use the lit shortcut without losing that focus
			# before the chapter can recheck the target, or capturing the mouse.
			if event.physical_keycode==KEY_Z and mode=="field" and not receiver.opened and on_route() and game.campaign.active and game.campaign.slap.suggested:
				return false
			var transfer=mode=="field" and code in held.values()
			stop(code)
			if transfer: return true
		elif event is InputEventMouseButton and event.pressed:
			return _mouse_takeover(event,FIELD_BUTTONS.find_key(event.button_index) if event.button_index in FIELD_BUTTONS.values() else 0)
		elif event is InputEventMouseMotion and event.screen_relative.length_squared()>=2. and Time.get_ticks_msec()-activated>100:
			return _mouse_takeover(event)
		return false
	if motion and draining(event): return true
	if pad<0:
		if button and not event.pressed: return true
		if motion and (not armed or absf(event.axis_value)<.32): return true
		armed=true
		activate(event.device)
	if event.device!=pad: return true
	sync()
	if button: edge(event.button_index,event.pressed)
	else:
		match event.axis:
			JOY_AXIS_LEFT_X: left.x=event.axis_value
			JOY_AXIS_LEFT_Y: left.y=event.axis_value
			JOY_AXIS_RIGHT_X: right.x=event.axis_value
			JOY_AXIS_RIGHT_Y: right.y=event.axis_value
			JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT:
				var k=LT if event.axis==JOY_AXIS_TRIGGER_LEFT else RT
				edge(k,event.axis_value>(TRIGGER_UP if down.has(k) else .52))
		# A quick centre and push can both arrive before the next tick.
		if not left_ready: left_ready=thumb.cursor(left)==Vector2.ZERO
		if not right_ready: right_ready=thumb.cursor(right)==Vector2.ZERO
	return true

func lids_down() -> bool:
	return mode=="sleep" and held.get(LT,0)==SHUT

# A remains a pointer click on both optical overlays. RT acts on the
# selected response or mount instead of the cursor's last desk position.
func optical_key(k: int) -> int:
	if k not in [RT,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]: return 0
	if not on_route(): return 0
	var c=game.campaign
	if not c.active or c.paused or c.failure or not c.modal_key.is_empty(): return 0
	if k in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		var days=c.get("five_day")
		var port=days.get("siege") if days else null
		if port and port.browsing_faces():
			return KEY_LEFT if k==JOY_BUTTON_DPAD_LEFT else KEY_RIGHT
	var install=c.get("camera_install")
	if install and not install.key.is_empty():
		if k==RT: return KEY_ENTER
		if k==JOY_BUTTON_LEFT_SHOULDER: return KEY_Q
		if k==JOY_BUTTON_RIGHT_SHOULDER: return KEY_E
	var actions=c.get("actions")
	var lens=actions.get("lens") if actions else null
	if is_instance_valid(lens) and lens.is_visible_in_tree():
		if k==RT: return KEY_ENTER
		if k==JOY_BUTTON_DPAD_LEFT: return KEY_LEFT
		if k==JOY_BUTTON_DPAD_RIGHT: return KEY_RIGHT
	return 0

func binding(k: int) -> int:
	if game.phase=="playing" and not game.ui_block and is_instance_valid(game.local_player):
		var person=game.local_player
		if game.campaign.active and game.campaign.public.get("five_day",{}).get("event","")=="D5-04" and game.campaign.five_day.refuge.breach.running():
			if k==JOY_BUTTON_DPAD_LEFT: return KEY_LEFT
			if k==JOY_BUTTON_DPAD_RIGHT: return KEY_RIGHT
			if k==JOY_BUTTON_DPAD_UP: return KEY_UP
			if k==RT: return KEY_E
		if is_instance_valid(game.spectator) and game.spectator.active:
			if k==JOY_BUTTON_LEFT_SHOULDER: return KEY_LEFT
			if k==JOY_BUTTON_RIGHT_SHOULDER: return KEY_RIGHT
		if person.downed and k==JOY_BUTTON_Y: return KEY_X
		if mode=="field" and on_route() and game.campaign.active:
			var ride=game.campaign.rides.riders.get(person.peer_id)
			if ride!=null and ride.v.car:
				if k in [RT,LT]: return 0
				if k==JOY_BUTTON_Y: return KEY_E
				if k==JOY_BUTTON_X and ride.seat!=0: return KEY_F
		if not person.recall_dials.is_empty():
			if k in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]: return KEY_LEFT
			if k in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER]: return KEY_RIGHT
			if k==JOY_BUTTON_A: return KEY_E
			if k==JOY_BUTTON_B: return KEY_ESCAPE
	if mode=="sleep": return SHUT if k==LT else KEY_ESCAPE if k in [JOY_BUTTON_START,JOY_BUTTON_B] else 0
	if mode=="wait": return KEY_ESCAPE if k in [JOY_BUTTON_START,JOY_BUTTON_B] else 0
	if mode=="desk":
		if k in SETTINGS_KEYS:
			var settings=game.campaign.modal_key=="pause" if on_route() and game.campaign.active else game.hud.modal=="settings"
			if settings: return SETTINGS_KEYS[k]
		if game.phase=="playing" and game.state.get("metro",{}).has("escort") and game.hud.rules_visible:
			if k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]: return KEY_LEFT if k==JOY_BUTTON_LEFT_SHOULDER else KEY_RIGHT
			if k==RT: return KEY_E
		if k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER] and game.phase=="playing" and not on_route() and game.hud.rules_visible and preload("res://scripts/shift_log.gd").shown(game):
			return KEY_LEFT if k==JOY_BUTTON_LEFT_SHOULDER else KEY_RIGHT
		var optical=optical_key(k)
		if optical: return optical
		if k in [JOY_BUTTON_A,RT]: return CLICK
		if k==JOY_BUTTON_B: return KEY_ESCAPE
		if k==LT: return RIGHT_CLICK
		if k in [JOY_BUTTON_LEFT_STICK,JOY_BUTTON_RIGHT_STICK]: return 0
	if mode=="camera":
		if k in SNAP: return SNAP[k]
		if k==LT: return KEY_Z
	if mode=="bot":
		if k==JOY_BUTTON_B: return KEY_ESCAPE
		if k==LT: return 0
	# While the repair worker's monitor is actually on screen, focus the
	# recording rather than the wall behind it. held keeps the original
	# edge until release, even if the worker finishes in the meantime.
	if k==LT and mode=="field" and on_route() and game.campaign.active and game.campaign.dialogue_audio.replay.active:
		return KEY_M
	# Study is already held before the second edge. An ordinary RT
	# still operates the world, even with a bottle drawn.
	if mode=="field" and k==RT and held.get(LT,0)==STUDY and on_route() and game.campaign.active:
		var actor=game.local_player
		if is_instance_valid(actor) and actor.inventory.equipped=="rattle": return KEY_T
	if mode=="field" and k==LT and (not on_route() or not game.campaign.active): return USE_ITEM
	if mode=="field" and k==JOY_BUTTON_RIGHT_STICK and facility(): return SHOVE
	if mode=="pin": return KEY_SPACE if k==JOY_BUTTON_A else KEY_ESCAPE if k==JOY_BUTTON_START else 0
	return FIELD.get(k,0)

func start_typing(target):
	if mode!="desk" or not target is LineEdit or not target.has_focus() or not target.editable: return
	disarm()
	if not typist.open(target): desk.enter()

func click(left_button: bool,pressed: bool):
	desk.press(MOUSE_BUTTON_LEFT if left_button else MOUSE_BUTTON_RIGHT,pressed)
	if not left_button: return
	var target=get_viewport().gui_get_hovered_control()
	if pressed:
		writing_to=weakref(target) if target is LineEdit else null
	elif writing_to!=null:
		var at=writing_to.get_ref()
		writing_to=null
		if is_instance_valid(at) and at==target: start_typing(at)

func edge(k: int,pressed: bool):
	if pressed==down.has(k): return
	if not pressed:
		down.erase(k)
		if typist.opened: typist.edge(k,false)
		unbind(k); return
	down[k]=true
	if typist.opened:
		typist.edge(k,true); return
	if mode=="desk" and not receiver.opened and k==JOY_BUTTON_Y and get_viewport().gui_get_focus_owner() is LineEdit:
		start_typing(get_viewport().gui_get_focus_owner())
		return
	if k==JOY_BUTTON_BACK and mode not in ["wait","sleep"]:
		if receiver.opened: close_remote()
		else:
			disarm()
			rumble.stop()
			var pranks=mode=="field" and on_route() and game.campaign.active and game.campaign.slap.reported
			var journal=false
			if mode=="field" and on_route() and game.campaign.active and game.campaign.five_day.enabled():
				var view=game.campaign.public
				journal=view.five_day.event!="D5-06" and not game.campaign.five_day.false_platform.can_vote(view)
			receiver.open(mode,news(),on_route(),facility(),pranks,journal)
			if pranks and game.campaign.slap.suggested:
				receiver.choice=receiver.HOT.find(KEY_Z)
			elif mode=="field" and on_route() and game.campaign.active and game.campaign.shoulders.suggested:
				receiver.page=2
				receiver.choice=receiver.EXTRAS.find(KEY_K)
		return
	if receiver.opened:
		match k:
			JOY_BUTTON_START,JOY_BUTTON_B: close_remote()
			JOY_BUTTON_LEFT_SHOULDER: receiver.flip(-1)
			JOY_BUTTON_RIGHT_SHOULDER: receiver.flip(1)
			JOY_BUTTON_A,RT:
				var hot=receiver.current()
				close_remote()
				if hot: bind(k,hot)
			_:
				if k in ARROWS: receiver.select_by(ARROWS[k])
		return
	bind(k,binding(k))

func close_remote():
	receiver.close()
	latch_sticks()
	if mode=="desk": desk.enter()

func bind(k: int,code: int):
	if not code: return
	var shared=code in held.values()
	# Synthetic and physical presses share Godot's native slot. Do not
	# take ownership of an existing hold or release it on unplug.
	if not shared:
		if code>0 and Input.is_physical_key_pressed(code): return
		if code in FIELD_BUTTONS and Input.is_mouse_button_pressed(FIELD_BUTTONS[code]): return
	held[k]=code
	if not shared: send(code,true)

func unbind(k: int):
	if not held.has(k): return
	var code=held[k]
	held.erase(k)
	if code not in held.values(): send(code,false)

func send(code: int,pressed: bool):
	if code==SHUT: return # Sampled locally, never sent as an input event.
	if code==CLICK or code==RIGHT_CLICK: click(code==CLICK,pressed)
	elif code in FIELD_BUTTONS: lens(pressed,code)
	else: key(code,pressed)

func key(code: int,pressed: bool):
	var ev=InputEventKey.new()
	# Keep Godot's native keyboard slot: InputMap ignores keys on DEVICE,
	# and a physical key-up must release the shared action after stop(skip).
	ev.set_meta(&"field_pad",true)
	ev.pressed=pressed; ev.keycode=code; ev.physical_keycode=code
	# LineEdit inserts Unicode, not keycodes. Leave field shortcuts alone
	# and let the normal phone/PIN handlers consume the same event first.
	if pressed and mode=="desk" and code>=KEY_0 and code<=KEY_9 and get_viewport().gui_get_focus_owner() is LineEdit:
		ev.unicode=code
	Input.parse_input_event(ev)

func lens(pressed: bool,code: int):
	var ev=InputEventMouseButton.new()
	ev.set_meta(&"field_pad",true)
	ev.device=DEVICE; ev.pressed=pressed
	ev.button_index=FIELD_BUTTONS[code]
	ev.position=game.get_viewport().get_visible_rect().size*.5; ev.global_position=ev.position
	Input.parse_input_event(ev)

# A firm stroke is a single attempt, not auto-dodge. Returning to centre
# or crossing to the opposite side re-arms it. Don't snap the walking axis.
func sidestep(value: float):
	if absf(value)<.32:
		sidestick=0; return
	if absf(value)<.62 or signf(value)==sidestick: return
	sidestick=int(signf(value))
	if facility(): game.local_player.try_sidestep(sidestick)

func _physics_process(dt):
	if pad<0: return
	if not game.pointer.owns_focus() or game.quitting:
		blur(); return
	sync()
	if not receiver.opened and mode in ["field","pin"]:
		rumble.tick(game,pad,game.pad_rumble,dt)
	if receiver.opened or typist.opened: return
	var movement=thumb.walk(left) if left_ready else Vector2.ZERO
	if mode in ["field","camera","bot"]:
		Axes.stride=movement
		if mode=="field":
			sidestep(movement.x)
			var gas=Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT)
			var braking=Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT)
			Axes.pedals=Vector2(clampf((gas-.055)/.945,0.,1.),clampf((braking-.055)/.945,0.,1.))
		if mode=="bot": Axes.turn=thumb.walk(right).x if right_ready else 0.

func _process(dt):
	if pad<0: return
	if not game.pointer.owns_focus() or game.quitting:
		blur(); return
	sync()
	if Input.mouse_mode!=Input.MOUSE_MODE_HIDDEN and DisplayServer.get_name()!="headless" and game.pointer._desktop_capture_allowed():
		Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	if receiver.opened:
		receiver.aim(left); return
	if mode=="desk":
		if typist.opened:
			typist.aim(left); return
		if not desk.active:
			latch_sticks()
			desk.enter()
		desk.move(thumb.cursor(left) if left_ready else Vector2.ZERO,thumb.cursor(right).y if right_ready else 0.,dt)
		return
	if mode not in ["field","camera"]: return
	var p=game.local_player
	if not is_instance_valid(p) or p.captured or p.death_until>game.state.get("elapsed",0): return
	var aim=thumb.look(right if right_ready else Vector2.ZERO,dt)
	if aim.is_zero_approx(): return
	var pixels=aim*game.pad_speed/game.sensitivity
	var c=game.campaign
	if is_instance_valid(c) and c.active and c.rides.riders.has(p.peer_id):
		if game.invert_y: pixels.y=-pixels.y
		c.rides.Rider.look(p,c.rides.riders[p.peer_id],pixels)
	else:
		p.screen_look(pixels)
