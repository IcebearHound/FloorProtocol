extends "res://dev/qa_five_day_continuous.gd"
## Start from an ordinary save at dawn. Verify that the player has to
## turn, look and choose; neither a floor stare nor a stale timer is proof.

func route():
	if not check(c.public.five_day.event=="E-01","dawn save loads at the original radio"): return
	await dawn_evacuation_route()

func aim(target: Node3D):
	await super.aim(target)
	match str(target.name):
		"Interact_pipe": await capture_endpoint("receiver")
		"five_evac_cargo":
			if not c.public.five_day.done.has("open"): await capture_endpoint("take-kit")
		"five_evac_view": await capture_endpoint("gate-ocular")
		"five_evac_support":
			await capture_endpoint("rail")
			var point=target.global_position-c.ORIGIN-c.five_day.evacuation.bridge
			check(absf(point.z-.652)<.035 and absf(point.y-.875)<.035 and absf(point.x)<3.,"ray points at yellow tape on the left pipe")

func recover_case(label: String) -> bool:
	var trip=c.five_day.evacuation
	key(KEY_G); key(KEY_G,false); await step(10)
	var cargo=trip.route.state().cargo
	if not check(cargo.mode=="ground" and p.inventory.equipped=="none" and not c.panel.visible,"G sets the original case down at "+label): return false
	var point=c.ORIGIN+Vector3(cargo.position[0],cargo.position[1],cargo.position[2])
	var nav=c.handbook.navigation_destination()
	if not check(nav.get("key","")=="five_evac_cargo" and nav.goal.distance_to(point)<.01 and "储备箱" not in trip.lane.next_step().title,"a drop at "+label+" sends both map and guidance to the same case, not back to stock"): return false
	await aim(c.targets.five_evac_cargo)
	if not check(absf(p.pitch)<=1.4 and c.aim()=="five_evac_cargo","the dropped case is reachable with the normal vertical look limit"): return false
	key(KEY_E); key(KEY_E,false); await step(4)
	if not check(trip.route.carrying(c.public,p.peer_id) and p.inventory.equipped=="evac_toolbox" and not c.panel.visible,"E picks the same case straight back up without paperwork"): return false
	return await take_out_evac_case()

func cycle_gate() -> bool:
	var ev=c.five_day.evacuation
	var handle="five_gate_metro_far"
	await aim(c.targets[handle])
	if not check(c.aim()==handle and "重新打开" in c.five_day.hint(handle),"the locked grille offers a real return trip"): return false
	key(KEY_E); key(KEY_E,false); await step(8)
	if not check(ev.route.state().gate_manual_open and not ev.route.state().gate_secured and ev.lane.next_step().key==handle,"E reopens instead of leaving the listener waiting for a lock"): return false
	c.request("five_evac_route",handle,"reopen")
	await step(190)
	var gates=c.five_day.underground.state().gates
	if not check(gates.metro>.99 and gates.municipal<.01 and "自动关门" in c.five_day.hint(handle),"duplicate open leaves only the station gate raised"): return false
	await aim(c.targets[handle])
	key(KEY_E); key(KEY_E,false); p.pitch=-1.4; await step(195)
	return check(ev.route.state().gate_secured and not ev.route.state().gate_manual_open and ev.lane.next_step().key=="five_evac_steps","second E releases the hold and returns to listening after the leaf settles")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var ev=c.five_day.evacuation
	var lane=ev.lane
	if task_id=="open":
		if not await recover_case("the bathroom observation point"): return false
		if not check(c.handbook.destination()=="five_hatch" and "车站" in lane.next_step().title,"retaking the case restores the door action without losing the inspection"): return false
	if task_id=="steps":
		p.pitch=-1.4; await step(210)
		if not check(ev.route.state().gate_secured and not c.public.five_day.done.has("steps"),"standing over the former floor hotspot cannot verify the gate"): return false
		if not await cycle_gate(): return false
		await aim(c.targets.five_evac_steps)
		if not check(c.aim()=="five_evac_steps" and ev.route.phantom.visible,"turning back reveals the stranger behind the actual locked grille"): return false
		await step(52)
		var token=c.member_tokens[p.peer_id]
		if not check(ev.state().observations[token].steps>.3 and not c.public.five_day.done.has("steps"),"looking at the locked grille begins the encounter"): return false
		check(lane.relays[0].emission_energy_multiplier>1. and lane.relays[2].emission_energy_multiplier<.1 and c.prompt.text.is_empty(),"first real footstep lights one socket without a prompt over the figure")
		p.pitch=-1.4; await step(12)
		check(lane.relays.all(func(bulb): return bulb.emission_energy_multiplier<.1),"turning away drops every gate contact")
		if not check(ev.state().observations[token].steps==0.,"looking away interrupts the observation"): return false
		await aim(c.targets.five_evac_steps); await step(22)
		Input.action_press("forward"); await step(9); Input.action_release("forward")
		if not check(ev.state().observations[token].steps==0. and not c.public.five_day.done.has("steps"),"even while facing the figure, footsteps interrupt the listening window"): return false
		await step(12)
		await aim(c.targets.five_evac_steps); await step(112)
		await capture_endpoint("footfall")
	elif task_id=="sign":
		p.pitch=-1.4; await step(210)
		if not check(not c.public.five_day.done.has("sign"),"time spent looking at the floor no longer solves the junction"): return false
		var section=c.public.five_day.codes.section
		var miss=1-lane.plates(section).find(section)
		await aim(lane.pads[miss].root)
		if not check(c.aim()=="five_evac_sign" and lane.slot(p)==miss,"the other enamel button is physically selectable"): return false
		await capture_endpoint("junction")
		c.request("five_evac_route","plate:"+str(1-miss),"")
		await step(4)
		if not check(not c.public.five_day.done.has("sign"),"host rejects a correct number sent while looking at the other switch"): return false
		key(KEY_E); key(KEY_E,false); await step(6)
		if not check(lane.rejected==miss and not c.public.five_day.done.has("sign") and not c.panel.visible,"wrong plate gives visible feedback and keeps the player in control"): return false
		await capture_endpoint("wrong-number")
	var ok=await super.physical(task_id,move_to_station)
	if ok and task_id=="steps":
		p.yaw=0.; p.pitch=-.45; await step(18)
		check(not ev.route.phantom.visible and lane.relays.all(func(bulb): return bulb.emission==lane.GREEN),"the last knock clears the grille")
		if not await recover_case("the dry bank"): return false
	if ok and task_id=="sign":
		await step(6)
		check(c.public.five_day.items.plate_rubbing and c.public.five_day.items.blueprint and lane.done,"pressing the correct number keeps both original documents")
		var tip=c.five_day.hint("five_evac_sign")
		var nav=c.handbook.navigation_destination()
		if not check(c.public.five_day.codes.section in tip and "往右" in tip and "左转" in tip and "[ E ]" not in tip,"lit selector identifies the chosen segment and both turns, not another press"): return false
		if not check(nav.get("key")=="five_evac_turn" and nav.goal.distance_to(c.ORIGIN+Vector3(-2.15,-9.305532,-55.5))<.01,"first flag stays in the tunnel instead of pointing through the panel"): return false
		await capture_endpoint("lit-number")
	return ok

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	var ok=await super.walk_line(label,to,sprint,precision)
	var ev=c.five_day.evacuation
	if ok and label=="original dry branch and raised bank" and is_equal_approx(to.z-c.ORIGIN.z,-30.5):
		await aim(c.targets.five_gate_metro_near)
		for handle in ev.route.METRO_CONTROLS:
			if not check(c.targets[handle].collision_layer==0 and c.aim()!=handle and c.five_day.hint(handle).is_empty(),"no E target in the raised passage: "+handle): return false
		c.request("five_evac_route","five_gate_metro_near","auto"); await step(4)
		if not check(c.handbook.destination()=="five_evac_clear" and ev.state().metro_goal>.5 and not ev.route.state().gate_manual_open,"the passage stays open until the last body clears"): return false
	if ok and label=="original bank to shallow bridge head" and to.distance_to(c.ORIGIN+ev.route.start)>.1:
		var nav=c.handbook.navigation_destination()
		if not check(nav.get("key")=="five_evac_bank" and nav.goal.distance_to(c.ORIGIN+ev.route.start)<.01,"the bend hands guidance to the yellow bridge head"): return false
	if ok and label=="original bank to shallow bridge head" and to.distance_to(c.ORIGIN+ev.route.start)<.1:
		p.yaw=PI*.5; p.pitch=-.21; await step(6)
		await capture_endpoint("bridge")
	return ok

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if tag!="held-rail": return
	# Sample only with W released. Encoding a frame while advancing a manual
	# scheduler would move the capsule without the matching campaign ticks.
	var route=c.five_day.evacuation.route
	var rig=route.hand_rigs[p.peer_id]
	var at=p.global_position; var yaw=p.yaw; var pitch=p.pitch
	var cue=c.interaction_indicator
	check(cue.visible and cue.card_layout=="rail" and cue.current.crossing.linked and not c.objective_hud.visible and c.prompt.text.is_empty(),"the live rail replaces both the objective and duplicate Q prompt")
	check(absf(cue.current.get("progress",0.)-inverse_lerp(route.start.x,route.end.x,at.x-c.ORIGIN.x))<.02,"plank gauge follows actual progress")
	p.yaw=PI*.5; p.pitch=-.63; await step(10)
	check(rig.arm_root.visible and route.supported() and rig.snapshot.hands.right.point.distance_to(route.case_grip.global_position)<.003,"left palm on the pipe and right palm on the original handle")
	for side in ["left","right"]:
		var chain=p.equipment.chains[side]; var solver=rig.view_rigs[side].solver
		var elbow=solver.world_pose(chain.forearm).origin
		var wrist=solver.world_pose(chain.hand)
		var fingers=wrist.basis.orthonormalized()*p.equipment.palms[side].frame.y
		var bend=rad_to_deg(fingers.angle_to(wrist.origin-elbow))
		var reach=wrist.origin.distance_to(rig.snapshot.hands[side].point)
		print("RAIL_GRIP ",side," bend_deg=",bend," contact_from_wrist_m=",reach)
		check(bend<36. and reach>.04 and reach<.105,"grip is past the wrist without folding it: "+side)
	await super.capture_endpoint("two-hands")
	p.yaw=PI*.5-.43; p.pitch=-.58
	for frame in 56:
		if route.echoed: break
		await step()
	check(route.echoed and route.water_echo.position.z<route.at.z-.52,"the unoccupied side answers once after stopping")
	await step(11); await super.capture_endpoint("water-echo")
	var echo=route.water_echo.position
	for turn in [1.24,-1.24,PI]:
		p.yaw=PI*.5+turn; await step(22)
		check(route.supported() and p.avatar.global_basis.z.dot(Vector3.LEFT)>.99 and p.global_position.distance_to(at)<.05,"free look cannot pull either hand or the feet off the crossing: "+str(turn))
	check(route.water_echo.position==echo and p.inventory.equipped=="evac_toolbox","turning around keeps the same case in hand")
	p.yaw=yaw; p.pitch=pitch; await step(8)
