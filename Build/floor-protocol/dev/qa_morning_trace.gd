extends "res://dev/qa_reception.gd"
## Direct hits and cancellation use the normal input router. Super still walks
## the hall, checks the independent reader and exercises scrub/replay/re-entry.
func click_evidence(node: Node3D):
	var at=c.actions.camera.unproject_position(node.global_position)
	var motion=InputEventMouseMotion.new(); motion.position=at
	game._input(motion)
	var event=InputEventMouseButton.new(); event.position=at
	event.button_index=MOUSE_BUTTON_LEFT; event.pressed=true
	game._input(event); event.pressed=false; game._input(event)

func check_watch_tape() -> bool:
	var receiver=c.safe07.fittings.intercom
	if not check(receiver.tape.frame<receiver.Tape.REVEAL and not receiver.can_report(),"distant silhouette is not a positive identification"): return false
	click_evidence(receiver.handset)
	for shortcut in [KEY_ENTER,KEY_1,KEY_E]:
		key(shortcut); key(shortcut,false)
	if not check(c.actions.talking=="alarm" and not c.public.evidence.has("morning_return"),"early handset, Enter, 1 and E cannot file an unseen report"): return false
	if not await super.check_watch_tape(): return false
	return check(receiver.can_report() and c.actions.textbox.choices.selected==0,"review survives replay and hanging up on this same terminal")

func choose_evidence(station: String,choice: String) -> bool:
	if OS.get_environment("FLOOR_QA_COUNTER_KEYS")=="1":
		return await super.choose_evidence(station,choice)
	await aim(c.targets[station])
	if not check(c.aim()==station,"original target before close-up: "+station): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	var focus=c.actions.evidence_focus
	var picker=c.actions.textbox.choices
	if not check(focus.is_visible_in_tree() and picker.optic==focus and not picker.scroll.is_visible_in_tree(),"no stacked replies at "+station): return false
	key(KEY_SPACE); key(KEY_SPACE,false); await step(4)
	await capture_endpoint("safe07-"+station)
	if station=="alarm":
		if not await check_watch_tape(): return false
		click_evidence(c.safe07.fittings.intercom.handset)
		await step(8)
		return check(not focus.visible and c.public.evidence.has("morning_return"),"physical receiver reports the chosen discrepancy")
	var bowl=c.safe07.serving_bowls[0]
	var stub=c.safe07.fittings.ward.ticket
	var other=stub if choice=="list" else bowl
	var initial=other.transform
	var pair=c.safe07.service_view.setting.sticks
	var marked=pair.is_visible_in_tree()
	var rest=pair.global_transform
	click_evidence(other); await step(12)
	var before=pair.global_position.distance_to(rest.origin)
	await counter_frame()
	var change=pair.global_position.distance_to(rest.origin)
	print("PAIR_LIFT ",focus.current," t=",focus.clock," physics_mm=",before*1000.," drawn_mm=",change*1000.)
	if marked and other==bowl and not check(change>.16,"the pair clears the bowl before it turns"): return false
	if marked and not check(pair.global_transform.is_equal_approx(rest)==(other==stub),"only turning the bowl moves the pair"): return false
	if not check(not focus.current.is_empty() and not other.transform.is_equal_approx(initial) and not c.public.evidence.has("morning_list"),"reaching moves the real object before commitment"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	await counter_frame()
	if marked and not check(pair.is_visible_in_tree() and pair.global_transform.is_equal_approx(rest),"Esc returns the same chopsticks across the rim"): return false
	if not check(other.transform.is_equal_approx(initial) and not c.public.evidence.has("morning_list") and not focus.visible and not game.ui_block and picker.optic==null and picker.scroll.visible,"Esc puts back the other object and releases UI without recording it"): return false
	key(KEY_E); key(KEY_E,false); await step(5)
	key(KEY_SPACE); key(KEY_SPACE,false); await step(3)
	click_evidence(bowl if choice=="list" else stub)
	await step(34)
	if not check(is_instance_valid(focus.hand) and is_instance_valid(focus.hand.arm.patient_arm) and focus.hand.arm.patient_arm.is_visible_in_tree() and focus.hand.cuff.visible,"actual arm and registration band remain in the morning close-up"): return false
	if not check(focus.current==choice and (focus.mark.visible if choice=="list" else stub.position.z>.28),"close-up shows physical change: "+choice): return false
	await capture_endpoint("safe07-"+choice+"-reach")
	for tick in 72:
		if c.public.evidence.has("morning_list"): break
		await step()
	await step(6)
	return check(not focus.visible and not game.ui_block and c.public.evidence.has("morning_bowl" if choice=="list" else "morning_stub"),"only the chosen evidence commits after re-entry: "+choice)
