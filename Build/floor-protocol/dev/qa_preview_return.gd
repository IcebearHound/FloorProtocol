extends "res://dev/qa_hallway_hud.gd"
## Isolated home and a real wrong-train room. Only the OS focus sample is
## simulated; no focus change or mouse grab is sent to the desktop.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trip=preload("res://dev/qa_night_trip.gd")

class RestorePointer extends "res://scripts/pointer_policy.gd":
	var foreground=true
	func _window_has_focus() -> bool: return foreground
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus() and engaged
	func refresh():
		if owns_focus() and resume_pending and not blocked(): resume_pending=false

func settle():
	for i in 5: await physics_frame
	await process_frame
	await process_frame

func switch_back(place: String):
	var mouse=game.pointer
	var before=game.state.elapsed
	mouse.foreground=false
	mouse.lose_focus()
	mouse.resume_from_ui()
	Trip.key(c,MOUSE_BUTTON_LEFT)
	await settle()
	check(game.solo_clock_held() and not mouse.engaged and game.state.elapsed==before,place+": no background click or simulation")
	# The window notification arrives before the first positive native sample.
	mouse.gain_focus()
	await settle()
	check(not mouse.owns_focus() and not mouse.engaged,place+": minimise/restore race remains safe")
	mouse.foreground=true
	await settle()
	check(mouse.owns_focus() and not mouse.engaged and not mouse.resume_pending,place+": no second focus signal or auto-grab needed")

func drill():
	var mouse=RestorePointer.new()
	mouse.game=game; mouse.window=root; mouse.focused=true; mouse.engaged=true
	game.pointer=mouse
	c.actions.finish(true)
	c.close_panel()
	await settle()
	var serial=p.inventory.serial
	for i in 2:
		await switch_back("home "+str(i))
		Trip.key(c,MOUSE_BUTTON_LEFT)
		check(mouse.engaged and p.inventory.serial==serial and not game.ui_block,"first click only restores control")
	var preview=preload("res://dev/preview_metro.gd").new()
	preview.place_at_dawn(c)
	preview.free()
	var f=c.model.data.five_day
	for task in ["batch","route","answer","terminal"]: f.done[task]=true
	var journey=c.five_day.evacuation.journey
	var j=Line.make(8)
	var token=c.member_tokens[1]
	f.world.evacuation.junction=j
	Line.register(j,[token])
	Line.open_room(j,token,"veil",-1)
	Line.roll(j,"")
	journey.announce()
	await settle()
	var lens=journey.lens
	if not check(p.rail_phase=="escape" and is_instance_valid(lens) and lens.visible,"喜轿专列 on screen"): return
	var row=j.people[token]
	var room=j.rooms[row.room]
	await switch_back("train")
	check("鼠标左键" in lens.guide.prompt,"recapture shown inside the carriage")
	Trip.key(c,MOUSE_BUTTON_LEFT)
	check(mouse.engaged and j.people[token].serial==row.serial,"no passenger action on re-entry")
	Trip.key(c,KEY_F1)
	check(not mouse.engaged,"F1 reaches the window from a private view")
	Trip.key(c,MOUSE_BUTTON_LEFT)
	var start=row.d
	room.t=0.
	Input.action_press("forward")
	await settle()
	Input.action_release("forward")
	check(row.d>start,"real forward input moves the passenger")
	Trip.key(c,KEY_ESCAPE)
	await settle()
	check(c.paused and c.panel.visible and not lens.visible and lens.room.render_target_update_mode==SubViewport.UPDATE_DISABLED,"pause, not the last train frame")
	await switch_back("paused train")
	check(c.panel.visible and c.paused and not lens.visible,"focus cannot dismiss pause")
	Trip.key(c,KEY_ESCAPE)
	await settle()
	check(not c.paused and lens.visible and not mouse.engaged and row.serial==j.people[token].serial,"same room, explicit recapture")
	Trip.key(c,MOUSE_BUTTON_LEFT)
	# Cross the red phase with one hit left. Only shorten the rescue window
	# after actual damage and the on-screen rescue view have been observed.
	p.health=1.; p.hurt_until=0.; room.t=3.6; row.guard=0.
	Input.action_press("forward")
	for i in 70:
		if p.downed: break
		await physics_frame
	Input.action_release("forward")
	await settle()
	if not check(p.downed and c.vitals.view.busy(),"the rescue strip is above the bride"): return
	for i in 90: await physics_frame
	check(not lens.clinch.visible and lens.lens.get_shader_parameter("bruise")<=.42,"the strike withdraws while the rescue clock owns the room")
	p.rescue_left=.1
	for i in 160:
		if c.failure: break
		await physics_frame
	await settle()
	check(c.failure and c.modal_key=="failure" and c.panel.is_visible_in_tree() and not lens.visible,"failure sheet and retry are not covered by the carriage")
	await floor_test.shot("veil-retry")
