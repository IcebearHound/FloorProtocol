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
	if p.lost and not await preload("res://dev/lost_walk.gd").solve(self): return false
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
	var brace=c.five_day.underground.brace
	await step(36)
	if c.public.five_day.branches.get("extra_bar",false):
		var dock=brace.Struggle.spare_dock(c.targets.five_final_bar.position)
		if not check(brace.body.visible and brace.body.position.is_equal_approx(dock) and brace.body.collision_layer==0,"paid brace parks in the second socket clear of the open ladder"): return
	elif not check(brace.body.visible and brace.body.position.is_equal_approx(brace.STOCK) and brace.body.collision_layer==0,"unused spare stays at the case, never across the lid"): return
	if not check(c.handbook.destination()=="five_false_platform" and c.goal_text().contains("白线外"),"choosing inspection points at the platform rather than a device upstairs"): return
	if not await rail(false): return
	for at in [Vector3(-2.15,-10.07639,-27.93884),Vector3(-2.15,-9.305532,-30.5)]:
		if not await walk_line("original dry branch to metro gate",c.ORIGIN+at): return
	if not await metro_gate(): return
	for at in station_route():
		if not await walk_line("actual false-station route "+str(at),c.ORIGIN+at): return
	var a=c.five_day.false_platform
	p.yaw=PI*.5; p.pitch=0; await step(140)
	if not check(not a.cues.turned and not c.public.five_day.done.has("inspect"),"facing away does not spend the one early turn"): return
	p.yaw=-PI*.5; p.pitch=0; await step(3)
	if not check(is_instance_valid(a.cues.lamp) and a.cues.lamp.is_visible_in_tree() and not a.cues.shut,"inspection light mounted, actual gate still open"): return
	if not a.Space.active(c):
		var deck=a.architecture.deck
		var bay=TriangleMesh.new()
		var floor_at=c.ORIGIN+a.queue_point(0)
		var lit=a.portal.is_visible_in_tree() and a.portal.get_active_material(0)==deck and deck.get_shader_parameter("inspection")
		lit=lit and bay.create_from_faces(a.portal.global_transform*a.portal.mesh.get_faces())
		var hit=bay.intersect_segment(floor_at+Vector3.UP*.16,floor_at-Vector3.UP*.16) if lit else {}
		if not check(not hit.is_empty() and absf(hit.position.y-c.ORIGIN.y-a.FLOOR)<.005,"inspection beam lands on the real floor below the first waiting person"): return
		var sign=a.gate.get_node("CheckInLane02")
		var labels=sign.find_children("StationPrint*","MeshInstance3D",false,false)
		if not check(labels.size()==1 and labels[0].is_visible_in_tree() and labels[0].get_meta("station_print")==preload("res://scripts/campaign/station_signs.gd").CHECK_IN,"02 white-line instruction rides on the moving grille"): return
	var before=a.cues.lamp.light_energy
	print("PLATFORM_WAIT first=",a.crowd[0].position," last=",a.crowd[-1].position," light=",before," seen=",a.state().seen.values())
	if not check(a.crowd[0].near(c.ORIGIN+a.queue_point(0),.1) and a.crowd[1].near(c.ORIGIN+a.queue_point(1),.1),"opened queue takes its marks from a pre-broadcast save"): return
	await capture_endpoint("platform-wait")
	await step(195)
	if not check(a.cues.turned and a.cues.lamp.light_energy>before*2.,"single moving face catches the inspection light"): return
	# No aim(target), no interaction key. Watch the real people straight
	# ahead until the original automatic observation accepts the view.
	for frame in 130:
		if c.public.five_day.done.has("inspect"): break
		await step()
	if not check(c.public.five_day.done.has("inspect") and absf(p.pitch)<.02,"a level gaze from WAIT completes inspection without inspecting one's feet"): return
	await observe_queue()
func observe_queue():
	await step(45)
	var queue=c.public.five_day.world.false_platform.crowd
	if not check(c.handbook.destination()=="five_hatch" and c.goal_text().contains("通往车站的铁门"),"after inspection, HUD and map agree on the return route and gate"): return
	if not check(absf(angle_difference(queue[0].yaw,-PI*.5))<.17 and absf(angle_difference(queue[1].yaw,PI*.5))<.17 and c.public.five_day.world.false_platform.danger.is_empty(),"a single member looks back before crossing, no pursuit outside the line"): return
	if not check(c.five_day.false_platform.train.all(func(record):return not record.node.visible),"actual false station has no train"): return
	# A resumed observation save may have been looking away.
	p.yaw=-PI*.5; p.pitch=0; await step(3)
	await capture_endpoint("false-platform-observation")
	var a=c.five_day.false_platform
	if not await walk_line("hear the chain before the white line",c.ORIGIN+a.WAIT+Vector3(2.2,0,0)): return
	if not check(a.cues.near and a.cues.chain.playing and not a.cues.impact.playing and not a.inside(p) and a.state().danger.is_empty(),"approaching the line plays the overhead chain without sealing the gate"): return
	if not check(c.notice_kind==a.LINE_NOTICE and not c.notice.text.is_empty(),"warning reaches the player before crossing"): return
	var source=a.cues.chain
	if not check(source.global_position.distance_to(a.gate.global_position)<.65 and source.bus=="SFX","sound comes from the overhead grille"): return
	await capture_endpoint("platform-line")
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
	if not check(c.five_day.false_platform.can_close() and "关好盖板" in c.five_day.hint("five_hatch"),"the same lid now closes instead of starting another descent"): return
	if not await physical("back"): return
	if c.public.five_day.branches.get("extra_bar",false):
		await step(36)
		if not check(brace.body.position.is_equal_approx(brace.SEATED) and brace.body.collision_layer==1,"sealing the hatch reinstates the spare"): return
	if not check(not is_instance_valid(c.five_day.false_platform.cues.rig),"return releases the platform light and sound sources"): return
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
