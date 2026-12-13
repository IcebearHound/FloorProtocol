extends "res://dev/qa_five_day_continuous.gd"
## Start at a real D3-03 or D3-04 checkpoint. Stop at D3-05.
## FLOOR_PROTOCOL_SKIP_MEDIC=1 takes the unassisted route from D3-04.
## FLOOR_PROTOCOL_GATE_RETRY=1 also lets the first countdown expire.
var sounds={}
var crossings={}
var highest=0.
var closest=INF
var skipped=false
var watching=false
var errors={}
var snapped={}

func snap(tag: String):
	if snapped.has(tag): return
	snapped[tag]=true
	capture_endpoint(tag)

func watch_gate():
	if not watching or not is_instance_valid(c) or not c.active or not is_instance_valid(p): return
	var f=c.public.five_day
	var g=c.five_day.camp
	if not is_instance_valid(g.fittings): return
	for key in ["warning","rollers","motor","click","impact"]:
		if g.fittings.get(key).playing: sounds[key]=true
	if f.event!="D3-04": return
	if f.done.has("arrive"): snap("approach")
	for key in f.world.actors:
		if not key.begins_with("camp_flee_"): continue
		var body=c.five_day.actors.get(key)
		if not is_instance_valid(body) or absf(body.position.x-g.cart.position.x)>.64: continue
		if absf(body.position.z)>5.: continue
		highest=maxf(highest,body.position.y)
		closest=minf(closest,body.position.distance_to(g.cart.position))
		crossings[key]=true
	var h=g.hands.get(p.peer_id)
	if not is_instance_valid(h) or not h.usable() or h.contacts.size()!=2 or not h.arm_root.is_visible_in_tree(): return
	var job=h.sampled
	if job.is_empty() or job!=g.operating(p.peer_id) or h.frame<Engine.get_process_frames()-1: return
	var progress=f.holds[job].progress
	if progress>.64:
		errors[job]=maxf(errors.get(job,0.),h.error)
		if progress>1.12: snap(job+"-grip")

func aim(target: Node3D):
	await super.aim(target)
	if target==c.targets.get("five_camp_survivor"): await capture_endpoint("survivor")

func travel(job: String) -> float:
	var g=c.five_day.camp
	if job=="track": return g.cart.position.distance_to(g.Space.point(c,"east_gate",g.RAIL))
	if job=="close": return 1.-float(c.compound_gates.state(g.KEY).opening)
	return c.public.five_day.world.camp.door_angle

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if c.public.five_day.event!="D3-04": return await super.physical(task_id,move_to_station)
	if task_id=="survivor":
		if not await super.physical(task_id,move_to_station): return false
		return check(c.public.five_day.world.camp.rescued and c.public.five_day.gate_remaining<0,"rescue is optional and takes place before the alarm")
	var g=c.five_day.camp
	var task=c.State.FiveDay.find_task(c.public,task_id)
	if not await walk(task.station,point(task.station)): return false
	var target=c.five_day.station_target(task.station)
	await aim(target)
	if not check(c.aim()==c.five_day.physical_key(task.station),"normal ray finds "+task_id): return false
	await capture_endpoint(task_id+"-aim")
	if task_id=="close":
		check(g.assisting(c.public.five_day)!=skipped,"only the rescued resident reaches the second grip")
	if task_id=="lock":
		check(absf(target.position.z-g.pedestrian.position.z)<1.4 and target.position.distance_to(c.targets.five_camp_gate.position)>2.5,"the latch belongs to the real side leaf, not the winch")
	var start=p.global_position
	var before=float(c.model.data.total_time)
	key(KEY_E,true,true)
	for tick in 48:
		if tick%6==0: held_poll(KEY_E)
		await step()
	key(KEY_E,false,true)
	await step(10)
	var parked=travel(task_id)
	var progress=c.public.five_day.holds.get(task_id,{}).get("progress",0.)
	var paused_at=p.global_position
	await step(18)
	if not check(parked>0. and is_equal_approx(parked,travel(task_id)) and progress>0. and progress==c.public.five_day.holds.get(task_id,{}).get("progress",0.) and g.operating(p.peer_id).is_empty() and paused_at.distance_to(p.global_position)<.05,"release stops body, grip, motion and progress: "+task_id): return false
	if not check(c.aim()==c.five_day.physical_key(task.station),"resume without walking or re-aiming: "+task_id): return false
	key(KEY_E,true,true)
	for tick in 520:
		if c.public.five_day.done.has(task_id) or c.public.five_day.event!="D3-04" or c.failure: break
		if tick%6==0: held_poll(KEY_E)
		await step()
	key(KEY_E,false,true)
	var seconds=float(c.model.data.total_time)-before-28.*DT
	await step(4)
	print("GATE_RUN ",task_id," active seconds=",seconds," distance=",p.global_position.distance_to(start)," wrist error=",errors.get(task_id,-1))
	if not check(not c.failure and (c.public.five_day.event=="D3-05" if task_id=="lock" else c.public.five_day.done.has(task_id)),"E alone completes "+task_id): return false
	if task_id=="track": check(p.global_position.distance_to(start)>2.7 and c.public.five_day.world.camp.cleared,"player advances with trolley rather than pushing at a distance")
	if task_id=="close": check(absf(seconds-(6. if skipped else 4.))<.23 and travel(task_id)>.999,"actual aperture takes six seconds alone or four with rescue")
	if task_id=="lock": check(absf(seconds-2.)<.23 and c.public.five_day.world.camp.locked,"hinge and bolt take two seconds together")
	return true

func retry_gate() -> bool:
	if not await walk("missed last gate",point("compound_gate")): return false
	for tick in 4800:
		if c.failure: break
		await step()
	if not check(c.failure and c.public.five_day.failure=="camp" and c.public.five_day.gate_remaining==0 and p.downed,"waiting through the alarm loses the gate"): return false
	await capture_endpoint("missed")
	key(KEY_ENTER); key(KEY_ENTER,false)
	await step(25)
	p=game.local_player
	if not await wait_actual_loading(): return false
	return check(c.active and not c.failure and not p.downed and c.public.five_day.event=="D3-04" and c.public.five_day.gate_remaining<0 and not c.public.five_day.world.camp.started,"Enter restores pre-alarm retreat and player")

func unassisted():
	if not await drink_water(): return
	if not await walk("east gate retreat",point("compound_gate")): return
	for tick in 2400:
		if c.public.five_day.done.has("arrive") or c.failure: break
		await step()
	if not check(c.public.five_day.done.has("arrive") and not c.public.five_day.world.camp.rescued,"a direct run to the gate skips the rescue"): return
	for job in ["track","close","lock"]:
		if not await physical(job): return

func route():
	if OS.get_environment("FLOOR_PROTOCOL_GATE_RETRY")=="1" and not await retry_gate(): return
	skipped=OS.get_environment("FLOOR_PROTOCOL_SKIP_MEDIC")=="1"
	watching=true
	RenderingServer.frame_post_draw.connect(watch_gate)
	if skipped: await unassisted()
	else: await super.route()
	await step(40)
	watching=false
	RenderingServer.frame_post_draw.disconnect(watch_gate)
	if c.public.five_day.event!="D3-05": return
	print("GATE_VIEW ",errors," runners=",crossings.keys()," max y=",highest," cart clearance=",closest," sounds=",sounds.keys())
	check(c.public.five_day.world.camp.damaged and c.public.five_day.gate_remaining<0,"the double hits the closed gate after the deadline clears")
	check(errors.size()==3 and errors.values().max()<.02,"both visible wrists follow each moving grip after reaching it")
	if not skipped: check(crossings.size()==3 and highest<.4 and closest>1.,"all three diners stay off the trolley")
	else:
		var fit=c.five_day.camp.fittings
		check(c.public.five_day.world.actors.camp_survivor.phase=="left" and fit.rescue.visible and not fit.spill.visible,"after the time cut only the dropped torch remains at the curb")
	check(sounds.size()==5,"alarm, castors, winch, bolt and impact all play in the scene")
	await capture_endpoint("impact")
