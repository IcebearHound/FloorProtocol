extends "res://dev/qa_pad_field_motion.gd"
## Use the same real Viewport, controller dispatch and physical key states as
## qa_pad_field_motion. Only the room and the transport are replaced.
const Base=preload("res://dev/qa_pad_field_motion.gd")
const Lift=preload("res://scripts/campaign/five_day_well_lift.gd")
const Finder=preload("res://scripts/campaign/mount_finder.gd")
const DoorLens=preload("res://scripts/campaign/door_lens.gd")
const Choices=preload("res://scripts/dialogue/ev_choices.gd")
const Caps=preload("res://scripts/pad_caps.gd")

class Focus extends Base.Gate:
	var desktop=false
	func gameplay(): return focus
	func blocked(): return desktop
	func resume_from_ui(): desktop=false

class Passenger extends Node3D:
	var peer_id=1
	var captured=false
	var hidden=false
	var downed=false
	var lift_riding=false
	var death_until=0.
	var traversing=false
	var collision_mask=9
	var target_pos=Vector3.ZERO
	var velocity=Vector3.ZERO
	var camera=Camera3D.new()

class Fittings extends RefCounted:
	var brakes=0
	var underground:
		get: return {"repair":self}
	var preparation={"surveillance":{"SITES":{"room1":true}}}
	func enabled(): return true
	func state(): return {}
	func engage_brake(_audible): brakes+=1

class Preview extends "res://scripts/campaign/camera_install.gd":
	func refresh(): hint.present("侧院",calibrated_entry(),-angle,78.)

class Story extends Base.Chapter:
	const ORIGIN=Vector3.ZERO
	var member_tokens={1:"operator",2:"visitor"}
	var model={"data":{"total_time":0.,"five_day":{"event":"D5-03","world":{}}}}
	var life_view={"sleeping":false}
	var five_day=Fittings.new()
	var actions={"lens":null}
	var camera_install=Preview.new()
	var lift=Lift.new()
	var installed=[]
	func request(kind,value,target):
		if kind=="five_well_lift": lift.request(1,value)
		if kind=="install_angle": installed.append([target,float(value)])

class Room extends Base.Session:
	var players={}
	func _input(e):
		if field_pad.input(e) or campaign.camera_install.input(e):
			get_viewport().set_input_as_handled()
		elif campaign.actions.lens.visible and campaign.actions.lens.choices.input(e):
			get_viewport().set_input_as_handled()

func ride(frames=1):
	var c=game.campaign
	for i in frames:
		tick()
		c.lift.local_tick(DT)
		c.lift.tick(DT)
		c.model.data.total_time+=DT
		c.public=c.model.data.duplicate(true)

func shaft():
	var c=game.campaign; var lift=c.lift
	lift.c=c; lift._world=weakref(c.five_day)
	lift.geometry={"CENTER":Vector3.ZERO,"BOTTOM":-1.5,"PARKED":-1.,"depth":c.five_day}
	lift.initialize()
	var s=lift.state(); s.height=0.; lift.claim(1)
	c.public=c.model.data.duplicate(true)
	axis(JOY_AXIS_LEFT_X,.93); axis(JOY_AXIS_LEFT_Y,.22); ride()
	check(lift.drive.is_empty() and "按住 S" in lift.hint() and Caps.label("按住 S")=="按住 LS↓","horizontal drift at the upper stop")
	axis(JOY_AXIS_LEFT_X,0.); axis(JOY_AXIS_LEFT_Y,.97); ride(15)
	check(s.height<-.25 and lift.drive.axis==-1 and is_equal_approx(game.local_player.position.y,s.height),"left stick lowers both cage and rider")
	axis(JOY_AXIS_LEFT_Y,.42); ride()
	check(lift.sent_axis==-1,"partial relaxation does not chatter")
	axis(JOY_AXIS_LEFT_Y,.16); var at=s.height; ride()
	check(s.height==at and lift.drive.axis==0 and c.five_day.brakes==1,"centre brakes before next heartbeat")
	axis(JOY_AXIS_LEFT_Y,.42); ride()
	check(s.height==at,"no restart until the stick crosses the on detent")
	axis(JOY_AXIS_LEFT_Y,-.93); ride(3)
	check(s.height>at and lift.drive.axis==1,"reverse immediately")
	game.ui_block=true; game.pointer.desktop=true; at=s.height; ride()
	check(lift.drive.axis==0 and s.height==at and pad.mode=="desk","opening a panel brakes")
	game.ui_block=false; game.pointer.desktop=false; ride()
	check(s.height==at and Axes.stride==Vector2.ZERO,"closing a panel cannot restart a held stick")
	axis(JOY_AXIS_LEFT_Y,0.); axis(JOY_AXIS_LEFT_Y,.94); ride()
	check(s.height<at,"new stroke re-arms")
	pad.connection(PORT,false); at=s.height; ride()
	check(lift.drive.axis==0 and s.height==at and not Axes.active,"disconnect brakes on the next sample")
	keyboard(KEY_S,true); ride(2); keyboard(KEY_S,false); ride()
	check(s.height<at and lift.drive.axis==0,"physical S still drives and stops")
	keyboard(KEY_W,true); ride(4); keyboard(KEY_W,false); ride()
	check(s.height>at and lift.drive.axis==0,"physical W returns")
	axis(JOY_AXIS_LEFT_Y,.99); ride(95)
	check(s.height==lift.geometry.BOTTOM,"renewed descent reaches lower landing")
	axis(JOY_AXIS_LEFT_Y,-.99); ride(95)
	check(s.height==0. and game.local_player.position.y==0.,"full reversal reaches the pavement")
	axis(JOY_AXIS_LEFT_Y,0.); ride()
	# Drop all subsequent packets, including the stop. The host alone must
	# arrest the passenger after the 300 ms input lease.
	lift.request(1,"down")
	for i in 30:
		lift.tick(DT)
		c.model.data.total_time+=DT
	at=s.height
	for i in 15:
		lift.tick(DT)
		c.model.data.total_time+=DT
	print("LEASE 500ms=",at," 750ms=",s.height," rider=",game.local_player.position.y," axis=",lift.drive.get("axis",0))
	check(at<-.3 and at>=-.4 and s.height==at and is_equal_approx(game.local_player.position.y,at),"a missing heartbeat stops the lift and its rider")
	lift.restore(); lift.c=null

func tap(id):
	button(id,true); button(id,false)

func mount(station):
	var camera=game.campaign.camera_install
	camera.key=station; camera.angle=0.; camera.hint=Finder.new()
	game.add_child(camera.hint); camera.refresh()
	game.ui_block=true; game.pointer.desktop=true; tick()
	return camera.hint

func optics():
	var c=game.campaign; var camera=c.camera_install
	c.public.five_day.event="D4-02"
	axis(JOY_AXIS_TRIGGER_RIGHT,.91)
	var finder=mount("camera_room1")
	check(finder.locked and finder.cap(KEY_ENTER)=="RT" and finder.cap(KEY_ESCAPE)=="B" and c.installed.is_empty(),"entering preview with RT held never installs")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	tap(JOY_BUTTON_RIGHT_SHOULDER); tap(JOY_BUTTON_B)
	check(camera.key.is_empty() and camera.angle==0. and c.installed.is_empty(),"locked sight cannot turn; B cancels")
	tick()
	finder=mount("camera_backyard")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(finder.yaw==-5 and finder.cap(KEY_Q)=="LB","LB rotates the live preview")
	tap(JOY_BUTTON_RIGHT_SHOULDER); tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(finder.yaw==5 and finder.cap(KEY_E)=="RB","RB rotates the opposite way")
	axis(JOY_AXIS_TRIGGER_RIGHT,.9); axis(JOY_AXIS_TRIGGER_RIGHT,0.); tick()
	check(c.installed==[["camera_backyard",-5.]] and not game.ui_block,"one RT commits the displayed angle")
	finder=mount("camera_entry")
	pad.desk.point=finder.rect_for(KEY_ESCAPE).get_center(); tap(JOY_BUTTON_A); tick()
	check(camera.key.is_empty() and c.installed.size()==1,"A still clicks the pointer target")
	c.public.five_day.event="D1-01"
	var lens=c.actions.lens; var picker=Choices.new(); game.add_child(picker)
	var heard=[]
	picker.confirmed.connect(func(id): heard.append(id))
	lens.phone_requested.connect(func(): heard.append("phone"))
	picker.dialogue=lens; picker.context_active=true
	lens.enter(game.local_player.camera,picker,false)
	var end={"id":"__end","text":"离开"}
	picker.set_options([{"id":"ask","text":"问来意"},{"id":"check","text":"核对号码"},end])
	game.ui_block=true; game.pointer.desktop=true; tick()
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(picker.selected==1 and lens.response_cap(1)=="RT" and lens.response_cap(0)=="十字←","direction updates the optical selection")
	axis(JOY_AXIS_TRIGGER_RIGHT,.9); axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(heard==["check"],"RT submits the selection rather than stale pointer coordinates")
	axis(JOY_AXIS_TRIGGER_LEFT,.9); check(lens.zoom,"LT brings the label closer")
	axis(JOY_AXIS_TRIGGER_LEFT,0.); check(not lens.zoom,"releasing LT lowers the glass")
	picker.set_options([end]); lens.hint_callback(true)
	tap(JOY_BUTTON_LEFT_SHOULDER); tap(JOY_BUTTON_B)
	check(heard==["check","phone","__end"],"LB calls and B steps away")
	picker.set_options([{"id":"ask","text":"问来意"},end])
	keyboard(KEY_E,true); keyboard(KEY_E,false)
	check(heard.back()=="__end","E cannot select the hovered reply")
	keyboard(KEY_ENTER,true); keyboard(KEY_ENTER,false)
	check(heard.back()=="ask" and lens.response_cap(0)=="1","switch to keyboard without leaving the lens")
	lens.leave()

func run():
	if DisplayServer.get_name()!="headless": quit(2); return
	game=Room.new(); game.campaign=Story.new(); game.pointer=Focus.new(); game.local_player=Passenger.new()
	var c=game.campaign; c.game=game; c.camera_install.c=c
	game.players[1]=game.local_player; c.actions.lens=DoorLens.new()
	pad=Route.new(); game.field_pad=pad
	root.add_child(game); game.add_child(game.local_player); game.local_player.add_child(game.local_player.camera)
	game.add_child(c.actions.lens); game.add_child(pad); pad.setup(game)
	shaft(); optics()
	c.camera_install.c=null
	game.free()
	print("PAD_OPTICS_LIFT ",checks," checks ",failures," failures")
	quit(int(failures>0))
