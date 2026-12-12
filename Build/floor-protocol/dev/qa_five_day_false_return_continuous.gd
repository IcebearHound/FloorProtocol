extends "res://dev/qa_five_day_continuous.gd"
## Branch from an actual refuge save. Never prefill tasks, inventory or pose.
func station_route() -> Array:
	var a=c.five_day.false_platform
	return [Vector3(-2.15,-9.305532,-35),Vector3(-2.15,-9.305532,-55.5),Vector3(-30,-9.305532,-55.5),Vector3(-30,-9.305532,-74),Vector3(-28.6,-9.305532,-74),Vector3(-16.6,-5.88637,-74),Vector3(-8,-5.88637,-74),Vector3(-2,-5.88637,-73.58),Vector3(2,-5.88637,-73.58),Vector3(11,-10.07639,-74.08),Vector3(11,-10.07639,-71.95),Vector3(20,-10.07639,-71.95),Vector3(a.WAIT.x,a.WAIT.y,-71.95),a.WAIT]
func rail(up: bool) -> bool:
	var name="access_"+c.five_day.underground.SHAFT+("_up" if up else "_down")
	var target=c.targets[name]
	await aim(target)
	key(KEY_E); key(KEY_E,false); await step(3)
	if not check(c.access.riders.has(1),"normal E engages original ladder "+name): return false
	var action="forward" if up else "back"
	var code=KEY_W if up else KEY_S
	key(code,true,true)
	Input.action_press(action)
	for i in 1500:
		if not c.access.riders.has(1) or c.failure: break
		held_poll(code); Input.action_press(action)
		await step()
	key(code,false,true)
	Input.action_release(action); await step(3)
	return check(not p.traversing and (c.Layout.in_bathroom(c,p.position) if up else p.position.y-c.ORIGIN.y< -9),"normal held movement completes original ladder "+name)
func metro_gate() -> bool:
	await aim(c.targets.five_gate_metro_near)
	if not check(c.aim()=="five_gate_metro_near","normal ray selects independent metro gate"): return false
	var before=float(c.public.five_day.world.underground.gates.metro)
	key(KEY_E); key(KEY_E,false); await step(185)
	var after=float(c.public.five_day.world.underground.gates.metro)
	return check(after>.99 if before<.5 else after<.01,"normal E changes physical independent metro gate")
func route():
	if not check(c.public.five_day.event=="D5-05","actual refuge checkpoint begins false-platform branch"): return
	if c.public.five_day.world.false_platform.get("returned",false) and c.public.five_day.done.has("back"):
		await finish_refuge(); return
	if c.public.five_day.done.has("inspect") and c.public.five_day.world.false_platform.opened:
		if not check(p.position.distance_to(c.ORIGIN+c.five_day.false_platform.WAIT)<2,"continue from actual observation position"): return
		await observe_queue(); return
	if not await refuge_drink(): return
	if not c.public.five_day.done.has("wire") and not await refuge_device("wire"): return
	if not await physical("descend"): return
	if not check(c.handbook.destination()=="five_false_platform" and c.goal_text().contains("白线外"),"choosing inspection points at the platform rather than a device upstairs"): return
	if not await rail(false): return
	for at in [Vector3(-2.15,-10.07639,-27.93884),Vector3(-2.15,-9.305532,-30.5)]:
		if not await walk_line("original dry branch to metro gate",c.ORIGIN+at): return
	if not await metro_gate(): return
	for at in station_route():
		if not await walk_line("actual false-station route "+str(at),c.ORIGIN+at): return
	await step(195)
	if not await physical("inspect",false): return
	await observe_queue()
func observe_queue():
	await step(45)
	var queue=c.public.five_day.world.false_platform.crowd
	if not check(c.handbook.destination()=="five_hatch" and c.goal_text().contains("分隔闸"),"after inspection, HUD and map agree on the return route and gate"): return
	if not check(absf(angle_difference(queue[0].yaw,-PI*.5))<.17 and absf(angle_difference(queue[1].yaw,PI*.5))<.17 and c.public.five_day.world.false_platform.danger.is_empty(),"a single member looks back before crossing, no pursuit outside the line"): return
	if not check(c.five_day.false_platform.train.all(func(record):return not record.node.visible),"actual false station has no train"): return
	# Inspect aims at the interaction anchor below eye height. Look along the
	# real platform before recording the visual evidence, keeping the same pose.
	p.yaw=-PI*.5; p.pitch=0; await step(3)
	await capture_endpoint("false-platform-observation")
	await finish_platform()
func finish_platform():
	var route=station_route(); route.reverse()
	for at in route:
		if not await walk_line("actual false-station return "+str(at),c.ORIGIN+at): return
	for at in [Vector3(-2.15,-9.305532,-30.5)]:
		if not await walk_line("return across original metro gate",c.ORIGIN+at): return
	if not await metro_gate(): return
	for at in [Vector3(-2.15,-10.07639,-27.93884),Vector3(-11.31201,-10.07639,-28.53885)]:
		if not await walk_line("original dry branch to refuge ladder",c.ORIGIN+at): return
	if not await rail(true): return
	if not await physical("back"): return
	if not check(c.handbook.destination()=="pipe","returning from inspection points at the independent radio"): return
	if not check(not c.public.five_day.world.false_platform.opened and c.public.five_day.branches.broadcast_choice=="wait","actual return closes refuge without failure"): return
	await finish_refuge()
func finish_refuge():
	for device in ["archive","radio"]:
		if not c.public.five_day.done.has(device) and not await refuge_device(device): return
	for i in 8000:
		if c.public.five_day.correction_published: break
		await step()
	if not await refuge_device("correction"): return
	check(c.public.five_day.event=="D5-06","actual halfway return can continue after independent correction")
