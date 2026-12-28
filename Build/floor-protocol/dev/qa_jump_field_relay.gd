extends "res://dev/qa_switchboard_relay.gd"
## Keep the normal lobby, controller and server alive. A snap back at the apex
## is easy to miss if only the final grounded position is asserted.
func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",15.): return
	if not await join_at("spawn"): return
	await step(28)
	p=game.local_player
	game.pointer.engaged=true
	if not check(game.pointer.gameplay() and not game.ui_block and p.grounded,"free movement at spawn"): return
	for direction in [0,KEY_A,KEY_D,KEY_W,KEY_S,0]:
		await jump_once(direction)
	await join_at("landed")

func jump_once(direction: int):
	var label=OS.get_keycode_string(direction) if direction else "standing"
	var origin=p.global_position
	var previous=origin
	var eye=p.camera.global_position
	var revision=p.trail_revision
	var rise=0.
	var step_m=0.
	var eye_m=0.
	var in_air=0
	if direction: key(direction)
	key(KEY_SPACE)
	for tick in 80:
		await physics_frame
		if tick==4: key(KEY_SPACE,false)
		if direction and tick==20: key(direction,false)
		var at=p.global_position
		rise=maxf(rise,at.y-origin.y)
		step_m=maxf(step_m,at.distance_to(previous))
		eye_m=maxf(eye_m,p.camera.global_position.distance_to(eye))
		if not p.grounded: in_air+=1
		previous=at
		eye=p.camera.global_position
	print("JUMP_SAMPLE ",side," ",label," height=",rise," step=",step_m," camera=",eye_m," airborne=",in_air," corrections=",p.trail_revision-revision)
	check(in_air>5 and rise>.23,label+": real takeoff")
	check(revision==p.trail_revision and step_m<.165 and eye_m<.19,label+": no authoritative rewind or view snap")
	# A side jump in the host's bedroom can land on a piece of furniture.
	check(p.grounded and p.motion_guard.supported(p,p.global_position),label+": actual landing")
