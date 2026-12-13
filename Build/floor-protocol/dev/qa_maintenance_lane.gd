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

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var ev=c.five_day.evacuation
	var lane=ev.lane
	if task_id=="steps":
		p.pitch=-1.4; await step(210)
		if not check(ev.route.state().gate_secured and not c.public.five_day.done.has("steps"),"standing over the former floor hotspot cannot verify the gate"): return false
		await aim(c.targets.five_evac_steps)
		if not check(c.aim()=="five_evac_steps" and ev.route.phantom.visible,"turning back reveals the stranger behind the actual locked grille"): return false
		await step(52)
		var token=c.member_tokens[p.peer_id]
		if not check(ev.state().observations[token].steps>.3 and not c.public.five_day.done.has("steps"),"looking at the locked grille begins the encounter"): return false
		p.pitch=-1.4; await step(12)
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
		key(KEY_J); key(KEY_J,false); await step(10)
		if not check(ev.route.state().cargo.mode=="ground" and p.inventory.equipped=="none" and not c.panel.visible,"J sets the original case on the dry bank and frees the hand"): return false
		await aim(c.targets.five_evac_cargo)
		if not check(absf(p.pitch)<=1.4 and c.aim()=="five_evac_cargo","the dropped case is reachable with the normal vertical look limit"): return false
		key(KEY_E); key(KEY_E,false); await step(4)
		if not check(ev.route.carrying(c.public,p.peer_id) and p.inventory.equipped=="evac_toolbox" and not c.panel.visible,"E picks the same case straight back up without paperwork"): return false
		if not await take_out_evac_case(): return false
	if ok and task_id=="sign":
		await step(6)
		check(c.public.five_day.items.plate_rubbing and c.public.five_day.items.blueprint and lane.done,"pressing the correct number keeps both original documents")
		await capture_endpoint("lit-number")
	return ok
