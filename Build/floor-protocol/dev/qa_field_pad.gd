extends SceneTree
## A real Viewport, Godot's physical key states and a real GUI button.
## No hardware or input emulation outside the game process is required.
const Route=preload("res://scripts/field_pad.gd")
const Axes=preload("res://scripts/pad_motion.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const PORT=11
var pad
var game
var button: Button
var clicks=0
var transfers=0
var checks=0
var failures=0
var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
class Eyes extends Node:
	var downed=false
	var recall_dials=[]
	var captured=false
	var death_until=0.
	var peer_id=1
	var inventory={"equipped":"none"}
	var steps=[]
	func try_sidestep(direction): steps.append(direction)
	var rotation_sum=Vector2.ZERO
	func screen_look(v): rotation_sum+=v
class Gate extends RefCounted:
	var desktop=false
	var focus=true
	func owns_focus(): return focus
	func _desktop_capture_allowed(): return false
	func release(): pass
	func blocked(): return desktop
class RouteDay extends RefCounted:
	var false_platform=preload("res://scripts/campaign/five_day_false_platform.gd").new()
	func enabled(): return true
class Chapter extends Node:
	var five_day=RouteDay.new()
	var active=true
	var enabled=true
	var paused=false
	var failure=false
	var modal_key=""
	var life_view={"sleeping":false}
	var public={"five_day":{"event":"D1-01"}}
	var slap={"reported":false,"suggested":false}
	var shoulders={"suggested":false}
	var handbook={"page":"home","phone":{"camera_app":null}}
	var rides={"riders":{}}
	var dialogue_audio={"replay":{"active":false}}
class HUD extends Node:
	var rules_visible=false
	var modal=""
class Session extends Node:
	var pointer=Gate.new()
	var campaign=Chapter.new()
	var hud=HUD.new()
	var campaign_loading={"busy":false,"foreground_claimed":false}
	var local_player=Eyes.new()
	var spectator
	var phase="playing"
	var ui_block=false
	var sensitivity=.0019
	var pad_speed=1.
	var pad_rumble=0.0
	var invert_y=false
	var state={}
	var quitting=false
	var controller
	var taps=[]
	var guidance:
		get: return self
	func campaign_facility(): return not campaign.active and campaign.enabled
	func _ready():
		for part in [local_player,hud,campaign]: add_child(part)
		controller=Route.new()
		add_child(controller)
		controller.setup(self)
	func _input(e):
		if controller.input(e): get_viewport().set_input_as_handled()
		elif e is InputEventKey and e.pressed: taps.append(e.physical_keycode)

func _initialize(): call_deferred("run")

func check(ok: bool,description: String):
	checks+=1
	if not ok:
		failures+=1; print("FAIL ",description," mode=",pad.mode," keys=",game.taps)

func axis(id: int,value: float,device=PORT):
	var ev=InputEventJoypadMotion.new()
	ev.device=device; ev.axis=id; ev.axis_value=value
	root.push_input(ev,true)

func edge(id: int,pressed: bool):
	var ev=InputEventJoypadButton.new()
	ev.device=PORT; ev.button_index=id; ev.pressed=pressed
	root.push_input(ev,true)

func tap(id: int):
	edge(id,true); edge(id,false)

func pointer_click(at: Vector2):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=at; e.global_position=at
		e.button_index=MOUSE_BUTTON_LEFT; e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)
	await settle()

func keyboard(code: int):
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code; event.physical_keycode=code; event.pressed=pressed
		if pressed and code>=KEY_0 and code<=KEY_9: event.unicode=code
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func escape_overlay():
	var before=game.taps.size()
	keyboard(KEY_ESCAPE)
	await settle()
	check(game.taps.size()==before and not pad.receiver.opened and not pad.typist.opened and not Caps.active,"physical Esc takes over only the top pad interaction")

func device_handoff():
	# Tab opens the handset during a field interaction. Releasing the
	# already depressed trigger must not choose the button under the reticle.
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,.85); await settle()
	check(Input.is_physical_key_pressed(KEY_E),"hold an interaction before switching devices")
	keyboard(KEY_TAB)
	game.pointer.desktop=true; game.campaign.modal_key="handbook"
	game.campaign.handbook.page="home"
	button.position=pad.desk.point-button.size*.5
	button.show()
	var first=clicks
	axis(JOY_AXIS_TRIGGER_RIGHT,.82); axis(JOY_AXIS_TRIGGER_RIGHT,.4); axis(JOY_AXIS_TRIGGER_RIGHT,.24); await settle()
	check(not Caps.active and clicks==first and not Input.is_physical_key_pressed(KEY_E),"softening a trigger after Tab cannot click through the handset")
	var after=clicks
	axis(JOY_AXIS_TRIGGER_RIGHT,.84)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.); await settle()
	check(Caps.cursor and clicks==after+1,"a fresh pull after release can click again")

	# The first intentional button after focus returns should open View,
	# not also accept its selected action on the old trigger's release.
	axis(JOY_AXIS_TRIGGER_RIGHT,.89); pad.blur(); await settle()
	tap(JOY_BUTTON_BACK)
	axis(JOY_AXIS_TRIGGER_RIGHT,.72); axis(JOY_AXIS_TRIGGER_RIGHT,.12)
	await settle()
	check(pad.receiver.opened and not game.taps.has(KEY_V),"rearming with View cannot inherit a held RT")
	if pad.receiver.opened: tap(JOY_BUTTON_B)
	button.hide()
	tap(JOY_BUTTON_BACK)
	await escape_overlay()
	keyboard(KEY_ESCAPE)
	check(game.taps.count(KEY_ESCAPE)==1,"a fresh Esc reaches the underlying handler once")

	# A stick easing back to centre is not an instruction to take the
	# screen back from the mouse or scroll the page under its pointer.
	axis(JOY_AXIS_LEFT_X,.85); axis(JOY_AXIS_LEFT_Y,.58); axis(JOY_AXIS_RIGHT_Y,-.8)
	await pointer_click(Vector2(40,30))
	axis(JOY_AXIS_LEFT_X,.74); axis(JOY_AXIS_RIGHT_Y,-.45); await settle()
	check(not Caps.active,"neither stick tail steals the mouse")
	axis(JOY_AXIS_LEFT_Y,0.); axis(JOY_AXIS_LEFT_Y,-.8)
	axis(JOY_AXIS_LEFT_X,.61)
	check(Caps.cursor and pad.left.y<-.7 and pad.left.x==0.,"recentred axis works independently of the old diagonal")
	axis(JOY_AXIS_LEFT_X,0.); axis(JOY_AXIS_LEFT_Y,0.); axis(JOY_AXIS_RIGHT_Y,0.)

func remote_number():
	var amount=LineEdit.new()
	amount.name="JuxinTransferAmount"
	amount.size=Vector2(360,68); amount.max_length=12
	amount.position=(root.get_visible_rect().size-amount.size)*.5
	root.add_child(amount)
	await pointer_click(amount.get_global_rect().get_center())
	keyboard(KEY_2)
	check(amount.has_focus() and amount.text=="2","real mouse and keyboard start an amount")
	tap(JOY_BUTTON_BACK); tap(JOY_BUTTON_RIGHT_SHOULDER)
	axis(JOY_AXIS_TRIGGER_RIGHT,.86); await settle()
	check(amount.text=="21" and Input.is_physical_key_pressed(KEY_1),"View number reaches the focused amount exactly once")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.); await settle()
	check(not Input.is_physical_key_pressed(KEY_1) and amount.text=="21","release does not repeat a digit")
	keyboard(KEY_0)
	check(not Caps.active and amount.text=="210","keyboard resumes at the same caret")
	amount.free()

func mouse_handoff():
	game.pointer.desktop=true
	game.campaign.modal_key="handbook"
	game.campaign.handbook.page="home"
	button.show()
	var other=Button.new()
	other.position=Vector2(30,25)
	other.size=Vector2(117,61); other.focus_mode=Control.FOCUS_NONE
	other.pressed.connect(func(): transfers+=1)
	root.add_child(other)
	tap(JOY_BUTTON_X)
	await settle()
	button.position=pad.desk.point-button.size*.5
	var first=clicks
	edge(JOY_BUTTON_A,true)
	await settle()
	check(pad.desk.has_press() and root.gui_get_hovered_control()==button,"handset owns a press before the mouse arrives")
	await pointer_click(other.get_global_rect().get_center())
	edge(JOY_BUTTON_A,false); await settle()
	check(not pad.desk.active and not pad.desk.has_press() and transfers==1 and clicks==first,"the first physical click lands once, not on the cancelled control")
	await pointer_click(other.get_global_rect().get_center())
	check(transfers==2,"later mouse clicks are not replayed")
	other.free()

func settle():
	Input.flush_buffered_events()
	for i in 3: await physics_frame
	# A cold boot may catch up three fixed ticks in one rendered frame.
	# process_frame is emitted BEFORE the driver's _process runs.
	await process_frame
	await process_frame
	Input.flush_buffered_events()

func snap(tag: String):
	if DisplayServer.get_name()=="headless" or dir.is_empty(): return
	await process_frame; await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(dir.path_join(tag+".webp"),true,.96)==OK,"frame "+tag)

func run():
	game=Session.new(); root.add_child(game); pad=game.controller
	button=Button.new(); button.size=Vector2(250,136); button.focus_mode=Control.FOCUS_NONE
	button.position=(root.get_visible_rect().size-button.size)*.5
	button.pressed.connect(func(): clicks+=1)
	root.add_child(button); button.hide()
	axis(JOY_AXIS_LEFT_X,.12)
	check(not Caps.active and not Axes.active,"resting drift cannot steal control")
	axis(JOY_AXIS_LEFT_X,.63)
	axis(JOY_AXIS_RIGHT_X,.9)
	await settle()
	check(Caps.active and not Caps.cursor and Axes.active and Axes.walk().x>.25 and Axes.walk().x<.9,"analog movement")
	check(game.local_player.rotation_sum.x>0.,"right stick turns")
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_RIGHT_X,0.)
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	game.campaign.enabled=false
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	game.campaign.enabled=true
	await settle()
	check(game.taps.slice(-2)==[KEY_B,KEY_B],"RB opens the right pack, never spends a battery")
	tap(JOY_BUTTON_DPAD_RIGHT); await settle()
	check(game.taps[-1]==KEY_G,"field drop uses the physical item action")
	game.campaign.slap.reported=true
	tap(JOY_BUTTON_BACK); tap(JOY_BUTTON_DPAD_DOWN); tap(JOY_BUTTON_DPAD_RIGHT); tap(JOY_BUTTON_DPAD_RIGHT)
	check(pad.receiver.name_at(pad.receiver.choice)=="扇巴掌" and pad.receiver.current()==KEY_Z,"View Z names the slap")
	tap(JOY_BUTTON_A); await settle()
	tap(JOY_BUTTON_BACK); tap(JOY_BUTTON_RIGHT_SHOULDER); tap(JOY_BUTTON_RIGHT_SHOULDER); tap(JOY_BUTTON_DPAD_RIGHT)
	check(pad.receiver.extras(pad.receiver.choice)=="拒绝" and pad.receiver.current()==KEY_X,"View X keeps its ordinary action")
	tap(JOY_BUTTON_A); await settle()
	check(game.taps.slice(-2)==[KEY_Z,KEY_X] and pad.held.is_empty(),"each remote key gets one press and releases")
	game.campaign.slap.suggested=true
	tap(JOY_BUTTON_BACK)
	check(pad.receiver.current()==KEY_Z,"ready slap is preselected on View")
	tap(JOY_BUTTON_A); await settle()
	check(game.taps[-1]==KEY_Z and pad.held.is_empty(),"View A dispatches the physical Z action")
	game.campaign.slap.suggested=false
	game.campaign.slap.reported=false
	tap(JOY_BUTTON_BACK)
	check(pad.receiver.name_at(8)=="值夜簿" and pad.receiver.HOT[8]==KEY_J,"journal in the field action bank")
	check(pad.receiver.name_at(7)=="切换" and pad.receiver.extras(1)=="拒绝","ordinary labels return on opt-out")
	tap(JOY_BUTTON_B)
	edge(JOY_BUTTON_RIGHT_STICK,true); await settle()
	check(Input.is_physical_key_pressed(KEY_ALT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),"R3 looks back in the neighbourhood")
	edge(JOY_BUTTON_RIGHT_STICK,false); await settle()
	game.campaign.active=false
	axis(JOY_AXIS_TRIGGER_LEFT,.85); await settle()
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"facility LT still uses equipment")
	axis(JOY_AXIS_TRIGGER_LEFT,0.); await settle()
	edge(JOY_BUTTON_RIGHT_STICK,true); await settle()
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not Input.is_physical_key_pressed(KEY_ALT),"R3 counter in the facility")
	tap(JOY_BUTTON_BACK); await settle()
	check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and pad.receiver.command(9)=="推开","facility guide and release")
	edge(JOY_BUTTON_RIGHT_STICK,false); tap(JOY_BUTTON_B)
	axis(JOY_AXIS_LEFT_X,.45); await settle()
	check(game.local_player.steps.is_empty() and Axes.walk().x>0.,"partial stick only walks")
	for value in [.99,.78,.57,.95,-1.,0.,-.91]:
		axis(JOY_AXIS_LEFT_X,value); await settle()
	check(game.local_player.steps==[1,-1,-1],"one dodge attempt per deliberate lateral stroke")
	axis(JOY_AXIS_LEFT_X,0.); game.campaign.active=true; await settle()
	game.campaign.dialogue_audio.replay.active=true
	axis(JOY_AXIS_TRIGGER_LEFT,.85); await settle()
	check(Input.is_physical_key_pressed(KEY_M) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"LT magnifies the repair recording, not the scene")
	game.campaign.dialogue_audio.replay.active=false
	axis(JOY_AXIS_TRIGGER_LEFT,0.); await settle()
	check(not Input.is_physical_key_pressed(KEY_M) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"last frame cannot strand zoom or study")
	axis(JOY_AXIS_TRIGGER_LEFT,.85); await settle()
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and not Input.is_physical_key_pressed(KEY_M),"fresh LT returns to field inspection")
	game.local_player.inventory.equipped="rattle"
	axis(JOY_AXIS_TRIGGER_RIGHT,.88); await settle()
	check(Input.is_physical_key_pressed(KEY_T) and not Input.is_physical_key_pressed(KEY_E),"study + operate casts a drawn rattle without opening the door")
	game.local_player.inventory.equipped="none"
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.); await settle()
	check(not Input.is_physical_key_pressed(KEY_T) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"changing hand in the throw releases both edges")
	edge(JOY_BUTTON_Y,true); await settle()
	check(Input.is_physical_key_pressed(KEY_F),"hold Y opens the resting player's eyes")
	edge(JOY_BUTTON_Y,false); await settle()
	check(not Input.is_physical_key_pressed(KEY_F),"release Y lets the eyelids close")
	axis(JOY_AXIS_TRIGGER_RIGHT,.74)
	axis(JOY_AXIS_TRIGGER_RIGHT,.4)
	await settle()
	check(Input.is_physical_key_pressed(KEY_E) and game.taps.count(KEY_E)==1,"trigger crosses once, remains held")
	axis(JOY_AXIS_TRIGGER_RIGHT,.84,PORT+1)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.,PORT+1)
	await settle()
	check(Input.is_physical_key_pressed(KEY_E) and game.taps.count(KEY_E)==1,"a second pad cannot release our hold")
	button.show()
	game.pointer.desktop=true
	game.campaign.modal_key="handbook"
	await settle()
	check(Caps.cursor and pad.desk.active and not Input.is_physical_key_pressed(KEY_E) and Axes.walk()==Vector2.ZERO,"handoff releases the original key")
	var map=Control.new()
	map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map.position=Vector2(77,83); map.scale=Vector2(.56,.71)
	root.add_child(map)
	var projected=Caps.pointer_at(map)
	check(projected.is_equal_approx((pad.desk.point-map.position)/map.scale),"map, radio and pointer use one canvas transform")
	map.free()
	axis(JOY_AXIS_TRIGGER_RIGHT,.81)
	axis(JOY_AXIS_TRIGGER_RIGHT,.04)
	await settle()
	check(clicks==0,"held trigger does not click through")
	tap(JOY_BUTTON_A); await settle()
	check(clicks==1,"point and click a real button")
	edge(JOY_BUTTON_A,true)
	game.campaign.handbook.page="gallery"
	await settle()
	edge(JOY_BUTTON_A,false)
	await settle()
	check(clicks==1,"switching screen mid-press cancels")
	var address=LineEdit.new()
	address.name="NetworkAddress"; address.size=Vector2(360,48)
	address.position=(root.get_visible_rect().size-address.size)*.5
	root.add_child(address)
	address.grab_focus()
	await settle()
	check(not pad.typist.opened and pad.desk.active,"automatic focus does not force a keyboard")
	tap(JOY_BUTTON_A); await settle()
	check(pad.typist.opened and not pad.desk.active and not pad.receiver.visible,"release on editor gives the stick to the keyboard")
	tap(JOY_BUTTON_A); await settle()
	check(address.text.length()>0 and clicks==1,"typed text, no click-through")
	await snap("type")
	tap(JOY_BUTTON_B); await settle()
	check(not pad.typist.opened and address.text.is_empty() and pad.desk.active,"cancel edits and restore pointer")
	tap(JOY_BUTTON_Y); tap(JOY_BUTTON_A); await settle()
	check(pad.typist.opened and not address.text.is_empty(),"a second edit is pending")
	await escape_overlay()
	check(address.text.is_empty() and address.has_focus(),"physical Esc restores the same original text and editor as pad B")
	tap(JOY_BUTTON_Y); await settle()
	tap(JOY_BUTTON_A); tap(JOY_BUTTON_START); await settle()
	check(not pad.typist.opened and address.text.length()>0 and not game.taps.has(KEY_ESCAPE),"finish editing without pause")
	tap(JOY_BUTTON_Y); await settle()
	address.queue_free(); await settle()
	check(not pad.typist.opened and pad.desk.active,"removing an input returns control")

	axis(JOY_AXIS_LEFT_X,.84)
	await settle()
	game.campaign.handbook.page="spiderbot"
	await settle()
	check(not Caps.cursor and Axes.pilot()==Vector3.ZERO,"no steering inherited from a cursor")
	axis(JOY_AXIS_LEFT_X,0.)
	await settle()
	axis(JOY_AXIS_LEFT_Y,-.83)
	axis(JOY_AXIS_RIGHT_X,.92)
	await settle()
	check(Axes.pilot().y<-.6 and Axes.pilot().z<-.7,"vehicle translation and steering")
	axis(JOY_AXIS_LEFT_Y,0.)
	axis(JOY_AXIS_RIGHT_X,0.)
	game.campaign.handbook.page="camera"
	var sensor=Finder.new()
	game.add_child(sensor); game.campaign.handbook.phone.camera_app=sensor
	await settle()
	tap(JOY_BUTTON_X); tap(JOY_BUTTON_Y); tap(JOY_BUTTON_A)
	await settle()
	check(game.taps.slice(-3)==[KEY_T,KEY_Z,KEY_P],"camera does not activate world items")
	sensor.live=false; game.campaign.modal_key=""; game.pointer.desktop=false; button.hide()
	game.ui_block=true; game.pointer.desktop=true; game.campaign.life_view.sleeping=true
	await settle()
	check(pad.mode=="sleep" and not pad.desk.active and not pad.receiver.visible,"no cursor or selector over the bed")
	axis(JOY_AXIS_TRIGGER_LEFT,.83)
	tap(JOY_BUTTON_BACK); tap(JOY_BUTTON_A)
	await settle()
	check(pad.lids_down() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),"LT on the pillow is not a click")
	check(not pad.receiver.visible and not Input.is_physical_key_pressed(KEY_SPACE),"bed keeps ordinary commands out")
	axis(JOY_AXIS_TRIGGER_LEFT,.36); await settle()
	check(pad.lids_down(),"softening a held trigger does not open the eyes")
	axis(JOY_AXIS_TRIGGER_LEFT,.17); await settle()
	check(not pad.lids_down(),"release permits a glance")
	axis(JOY_AXIS_TRIGGER_LEFT,.91); await settle()
	game.ui_block=false; game.pointer.desktop=false; game.campaign.life_view.sleeping=false
	await settle()
	check(not pad.lids_down() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"a held trigger cannot study a wall on waking")
	axis(JOY_AXIS_TRIGGER_LEFT,0.); await settle()
	game.campaign.public.five_day={"event":"D5-06","world":{"hatch_struggle":{"grabbed":true}},"injury":{"actor":1}}
	await settle()
	axis(JOY_AXIS_LEFT_X,-1.); await settle()
	check(Input.is_physical_key_pressed(KEY_LEFT) and Axes.walk()==Vector2.ZERO,"trapped wrist takes the stick")
	axis(JOY_AXIS_LEFT_X,0.); axis(JOY_AXIS_LEFT_Y,-1.)
	await settle()
	check(not Input.is_physical_key_pressed(KEY_LEFT) and Input.is_physical_key_pressed(KEY_UP),"direction release before next effort")
	tap(JOY_BUTTON_Y); await settle()
	check(game.taps[-1]==KEY_H,"change escape mode")
	axis(JOY_AXIS_LEFT_Y,0.)
	game.campaign.public.five_day.event="D5-01"
	await settle()
	tap(JOY_BUTTON_BACK); await settle()
	check(pad.receiver.opened and not Input.is_physical_key_pressed(KEY_UP),"remote clears physical effort")
	await snap("remote")
	tap(JOY_BUTTON_RIGHT_SHOULDER); tap(JOY_BUTTON_DPAD_RIGHT); tap(JOY_BUTTON_DPAD_DOWN)
	await settle()
	check(pad.receiver.current()==KEY_7,"number bank")
	await snap("digits")
	axis(JOY_AXIS_TRIGGER_RIGHT,1.); await settle()
	check(not pad.receiver.opened and Input.is_physical_key_pressed(KEY_7),"hold selected number")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_TRIGGER_LEFT,.64)
	await settle()
	check(not Input.is_physical_key_pressed(KEY_7) and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"release exact key; hold lens")
	pad.connection(PORT,false)
	await settle()
	check(not Caps.active and not Axes.active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE),"unplug releases lens")
	axis(JOY_AXIS_TRIGGER_RIGHT,.7); await settle()
	pad.blur(); await settle()
	axis(JOY_AXIS_LEFT_X,.95); await settle()
	check(not Caps.active and not Input.is_physical_key_pressed(KEY_E),"regaining focus is not consent")
	tap(JOY_BUTTON_BACK); tap(JOY_BUTTON_LEFT_SHOULDER); await settle()
	check(pad.receiver.current()==0 and pad.receiver.page==pad.receiver.GUIDE,"left from the main bank opens help")
	await snap("map")
	tap(JOY_BUTTON_LEFT_SHOULDER); tap(JOY_BUTTON_DPAD_RIGHT); await settle()
	check(pad.receiver.current()==KEY_X,"extra action X stays reachable even with mapped face button X")
	await snap("extras")
	tap(JOY_BUTTON_B)
	var keyboard=InputEventKey.new(); keyboard.pressed=true; keyboard.physical_keycode=KEY_A
	root.push_input(keyboard,true)
	check(not Caps.active and not pad.receiver.visible,"keyboard takes over")
	await device_handoff()
	await remote_number()
	await mouse_handoff()
	button.free()
	game.free()
	await process_frame
	print("FIELD_PAD checks=",checks," failures=",failures)
	quit(1 if failures else 0)

class Finder extends Node:
	var live=true
