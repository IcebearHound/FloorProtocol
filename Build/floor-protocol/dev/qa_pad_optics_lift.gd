extends "res://dev/qa_pad_field_motion.gd"
## Use the same real Viewport, controller dispatch and physical key states as
## qa_pad_field_motion. Only the room and the transport are replaced.
const Base=preload("res://dev/qa_pad_field_motion.gd")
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
	var preparation={"surveillance":{"SITES":{"room1":true}}}
	func enabled(): return true
	func state(): return {}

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
	var installed=[]
	func request(kind,value,target):
		if kind=="install_angle": installed.append([target,float(value)])

class Room extends Base.Session:
	var players={}
	func _input(e):
		if field_pad.input(e) or campaign.camera_install.input(e):
			get_viewport().set_input_as_handled()
		elif campaign.actions.lens.visible and campaign.actions.lens.choices.input(e):
			get_viewport().set_input_as_handled()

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
	keyboard(KEY_SHIFT,true); lens.hold_zoom(MOUSE_BUTTON_RIGHT,true)
	check(lens.holds.size()==2,"both held inputs can magnify the peephole")
	game.get_window().focus_exited.emit()
	check(not lens.zoom,"lost mouse and Shift releases cannot pin the lens")
	keyboard(KEY_SHIFT,false)
	lens.pinned=true; lens.hold_zoom(MOUSE_BUTTON_LEFT,true)
	game.get_window().focus_exited.emit()
	check(lens.holds.is_empty() and lens.zoom,"deliberately pinned paper survives a focus change")
	lens.leave()

func run():
	if DisplayServer.get_name()!="headless": quit(2); return
	game=Room.new(); game.campaign=Story.new(); game.pointer=Focus.new(); game.local_player=Passenger.new()
	var c=game.campaign; c.game=game; c.camera_install.c=c
	game.players[1]=game.local_player; c.actions.lens=DoorLens.new()
	pad=Route.new(); game.field_pad=pad
	root.add_child(game); game.add_child(game.local_player); game.local_player.add_child(game.local_player.camera)
	game.add_child(c.actions.lens); game.add_child(pad); pad.setup(game)
	optics()
	c.camera_install.c=null
	game.free()
	print("PAD_OPTICS_LIFT ",checks," checks ",failures," failures")
	quit(int(failures>0))
