extends "res://dev/qa_morning_trace.gd"
## Resume a real morning save. Walk out, choose the breakfast evidence and
## read the door log; no inserted facts or forced calls. Super also checks
## early report rejection, glass dragging, arrows, R and Esc / reconnect.
func capture_endpoint(tag: String="endpoint"):
	if tag.begins_with("watch-") or tag in ["safe07-alarm","safe07-freeze","safe07-rewind","safe07-reader","facility-arrival"]:
		await super.capture_endpoint(tag)

func choose_evidence(station: String,choice: String) -> bool:
	if station=="alarm":
		await aim(c.targets[station])
		await capture_endpoint("watch-entrance")
	return await super.choose_evidence(station,choice)

func rail_point(deck,frame: int) -> Vector2:
	var point=deck.Parts.RACK+Vector3.RIGHT*(float(frame)/deck.Tape.LAST-.5)*deck.SPAN
	return c.actions.camera.unproject_position(deck.to_global(point))

func move_pointer(at: Vector2):
	var motion=InputEventMouseMotion.new()
	motion.position=at; game._input(motion)

func left_button(at: Vector2,down: bool):
	var mouse=InputEventMouseButton.new()
	mouse.position=at; mouse.button_index=MOUSE_BUTTON_LEFT; mouse.pressed=down
	game._input(mouse)

func check_watch_tape() -> bool:
	var deck=c.safe07.fittings.intercom
	var tape=deck.tape
	if not check(is_instance_valid(tape) and tape.frame<tape.REVEAL,"capture starts before identification"): return false
	left_button(rail_point(deck,34),true)
	left_button(rail_point(deck,34),false)
	click_evidence(deck.handset)
	if not check(tape.frame==34 and not deck.can_report() and not c.public.evidence.has("morning_return"),"one detent before the reveal is still too early to report"): return false
	click_evidence(deck.caps.replay)
	if not await super.check_watch_tape(): return false
	tape=deck.tape
	left_button(rail_point(deck,12),true)
	if not check(tape.frame==12 and not tape.rolling and deck.dragging,"rack starts a drag on frame 12"): return false
	await step(12); await capture_endpoint("watch-12")
	var latch_error=deck.cord.to_global(deck.Parts.SET+deck.Parts.TAIL-deck.Parts.POST).distance_to(deck.handset.to_global(deck.Parts.TAIL))
	print("RECEIVER_FLEX end_mm=",latch_error*1000.," hook=",deck.hook.rotation.x," lift=",deck.lift)
	if not check(latch_error<.0001 and deck.hook.rotation.x<-.15,"hook moves and the return flex stays seated within 0.1 mm"): return false
	var max_error=0.
	for frame in tape.LAST+1:
		var at=rail_point(deck,frame)
		move_pointer(at)
		var actual=c.actions.camera.unproject_position(deck.shuttle.global_position)
		max_error=maxf(max_error,absf(actual.x-at.x))
		if tape.frame!=frame or not deck.dragging:
			return check(false,"rack mismatch at frame "+str(frame)+" found "+str(tape.frame))
	if not check(max_error<1.25,"all 48 detents stay on the frame under the pointer; max screen error "+str(max_error)): return false
	var off=c.actions.camera.unproject_position(deck.handset.global_position)
	move_pointer(off); left_button(off,false)
	if not check(not deck.dragging and tape.frame==47 and c.actions.talking=="alarm" and not c.public.evidence.has("morning_return"),"dragging off glass over the grip clamps but does not answer"): return false
	click_evidence(deck.caps.next)
	if not check(tape.frame==47 and not tape.rolling and deck.pressed=="next","forward stop on final frame"): return false
	left_button(rail_point(deck,35),true)
	left_button(rail_point(deck,35),false)
	click_evidence(deck.caps.next)
	if not check(tape.frame==36 and deck.caps.next.position.z<deck.Parts.KEYS.next[0].z+.025,"one visible key stroke advances one frame"): return false
	await capture_endpoint("watch-36")
	click_evidence(deck.caps.back)
	if not check(tape.frame==35 and not tape.rolling,"physical rewind returns to the reveal frame exactly"): return false
	click_evidence(deck.caps.replay)
	if not check(tape.frame==0 and tape.rolling,"physical replay returns to the head"): return false
	# Hang up with a drag still held: Esc must also release pointer capture.
	left_button(rail_point(deck,22),true)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(16)
	if not check(not deck.dragging and not is_instance_valid(tape) and not game.ui_block and p.camera.current and deck.idle.visible and deck.glass.material_override==null,"Esc disposes screen even mid-drag"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	tape=deck.tape
	click_evidence(deck.caps.end)
	await step(16); await counter_frame()
	if not check(not is_instance_valid(tape) and c.actions.talking.is_empty() and p.camera.current and not game.ui_block and not c.public.evidence.has("morning_return"),"red hang-up key releases the real call without filing"): return false
	if not check(deck.handset.position.is_equal_approx(deck.Parts.SET) and is_zero_approx(deck.hook.rotation.x) and deck.cord.basis.is_equal_approx(Basis.IDENTITY),"handset, hook and cable settled back on the rest"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	return check(is_instance_valid(deck.tape) and deck.can_report() and c.actions.talking=="alarm","the existing evidence picker can report the reviewed call")
