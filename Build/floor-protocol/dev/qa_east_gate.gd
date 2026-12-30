extends "res://dev/qa_five_day_continuous.gd"
## Start at a real D3-03 or D3-04 checkpoint. Stop at D3-05.
## FLOOR_PROTOCOL_SKIP_MEDIC=1 takes the unassisted route from D3-04.
## FLOOR_PROTOCOL_GATE_RETRY=1 also lets the first countdown expire.
var sounds={}
var crossings={}
var prior_clear={}
var highest=0.
var closest=INF
var skipped=false
var watching=false
var errors={}
var snapped={}
var grip=0.
var body_reach=0.
var wrist=0.
var soles=0.
var max_hip=0.
var twin_seen=false
var warning_clip=""
var echo_played=false
var quiet_reply=true
var helper_error=INF

func snap(tag: String):
	if snapped.has(tag): return
	snapped[tag]=true
	capture_endpoint(tag)

func watch_crossings(f: Dictionary,g):
	if f.event not in ["D3-03","D3-04"]: return
	# The leaders may reach the rails under the skyline shot. Use the
	# surveyed cart location before its body is enabled at handoff.
	var rail=g.Space.point(c,"east_gate",g.RAIL) if f.event=="D3-03" else g.cart.position
	for key in f.world.actors:
		if not key.begins_with("camp_flee_") or prior_clear.has(key): continue
		var body=c.five_day.actors.get(key)
		if not is_instance_valid(body) or absf(body.position.x-rail.x)>.64: continue
		if absf(body.position.z-rail.z)>5.: continue
		highest=maxf(highest,body.position.y)
		closest=minf(closest,body.position.distance_to(rail))
		crossings[key]=true

func watch_gate():
	if not watching or not is_instance_valid(c) or not c.active or not is_instance_valid(p): return
	var f=c.public.five_day
	var g=c.five_day.camp
	watch_crossings(f,g)
	if not is_instance_valid(g.fittings): return
	for key in ["warning","rollers","motor","click","impact"]:
		if g.fittings.get(key).playing: sounds[key]=true
	var audio=c.dialogue_audio
	var voice=audio.current_voice
	var source=audio.current.get("source_key","")
	if source=="camp_pursuer_1" and is_instance_valid(c.services.notifications.toast): quiet_reply=false
	if is_instance_valid(voice) and voice.player.playing:
		if source=="camp_survivor" and voice.in_point==0.: warning_clip=voice.player.stream.resource_path
		if source=="camp_pursuer_1" and not echo_played:
			var clip=voice.player.stream.resource_path
			var offset=voice.player.get_playback_position()
			print("GATE_ECHO ",source," in=",voice.in_point," at=",offset," clip=",clip," text=",audio.current.text)
			echo_played=clip==warning_clip and not clip.is_empty() and offset>3.5 and voice.positional and audio.current.text==g.Lines.GATE_REPLY and c.actions.textbox.is_visible_in_tree()
			if echo_played: snap("reply")
	if f.event!="D3-04": return
	if f.done.has("arrive"): snap("approach")
	var h=g.hands.get(p.peer_id)
	if not is_instance_valid(h) or not h.usable() or h.contacts.size()!=2 or not h.arm_root.is_visible_in_tree(): return
	var job=h.sampled
	if job.is_empty() or job!=g.operating(p.peer_id) or h.frame<Engine.get_process_frames()-1: return
	var progress=f.holds[job].progress
	if job=="survivor":
		if progress<.39 or not is_instance_valid(g.relief): return
		body_reach=maxf(body_reach,h.body_error)
		grip=maxf(grip,h.error); wrist=maxf(wrist,g.relief.contact_error)
		soles=maxf(soles,g.relief.foot_error)
		max_hip=maxf(max_hip,g.relief.hip_height)
		var tag="on-feet" if progress>1.39 else "rise" if progress>.91 else "clasp"
		if not snapped.has(tag):
			print("RESCUE ",tag," elapsed=",progress," eye=",p.camera.position.y," hip=",g.relief.hip_height," player=",p.global_position-c.ORIGIN," reach=",h.body_error," hand=",h.error," wrist=",g.relief.contact_error)
			snap(tag)
		return
	if job=="lock" and progress>.9 and is_instance_valid(g.double_grip):
		var twin=g.double_grip
		if p.camera.is_position_in_frustum(twin.cuff.global_position) and p.camera.is_position_in_frustum(twin.actor.global_position+Vector3.UP*1.63):
			twin_seen=true
			snap("same-band")
	if progress>.64:
		errors[job]=maxf(errors.get(job,0.),h.error)
		if progress>(2.65 if job=="close" else 1.12): snap(job+"-grip")
		if progress>3. and job=="close" and is_instance_valid(g.relief) and not snapped.has("winch"):
			helper_error=g.relief.brace_error
			print("HELPER error=",helper_error," ",g.relief.actor.global_position-c.ORIGIN," cuff=",g.relief.cuff.global_position-c.ORIGIN," op=",p.global_position-c.ORIGIN)
			snap("winch")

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
		var gate=c.five_day.camp
		if not await walk("camp_survivor",point("camp_survivor")): return false
		await aim(c.targets.five_camp_survivor)
		if not check(is_instance_valid(gate.relief) and gate.relief.hip_height<.24 and gate.relief.cuff.is_visible_in_tree(),"the resident sits at road level with her hospital band"): return false
		key(KEY_E,true,true)
		for i in 125:
			if i%6==0: held_poll(KEY_E)
			if gate.rise>.25: break
			await step()
		var lifted=gate.rise
		key(KEY_E,false,true)
		await step(29)
		print("LET_GO rise=",lifted," then=",gate.rise," hold=",c.public.five_day.holds," aim=",c.aim())
		if not check(lifted>.24 and gate.rise<.01 and not c.public.five_day.holds.has("survivor") and not c.public.five_day.world.camp.rescued,"release gives up the wrist without spending the rescue"): return false
		snap("released")
		if not await super.physical(task_id,false): return false
		print("LIFT hip=",max_hip," rig=",body_reach," grip=",grip," wrist=",wrist," soles=",soles)
		check(snapped.has("clasp") and snapped.has("rise") and max_hip>1. and body_reach<.018 and grip<.02 and wrist<.018 and soles<.02,"two original sleeves lift to standing; the woman's wrist and feet stay on target")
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
	# Count only residents already past the rail in the input checkpoint
	# separately. A missed crossing after this point must still fail.
	var gate=c.five_day.camp
	var rail=gate.Space.point(c,"east_gate",gate.RAIL)
	var actors=c.public.five_day.world.actors
	for key in actors:
		if not key.begins_with("camp_flee_"): continue
		if int(actors[key].get("leg",0))>=5 and actors[key].position[0]<rail.x-.64: prior_clear[key]=true
	watching=true
	RenderingServer.frame_post_draw.connect(watch_gate)
	if skipped: await unassisted()
	else: await super.route()
	await step(69)
	watching=false
	RenderingServer.frame_post_draw.disconnect(watch_gate)
	if c.public.five_day.event!="D3-05": return
	var twin=c.five_day.actors.get("camp_pursuer_1")
	print("MATCH ",twin_seen," actor=",twin.position," plate=",c.targets.five_camp_latch.position," state=",c.public.five_day.world.actors.camp_pursuer_1)
	var replies=c.public.dialogue_log.filter(func(row): return row.get("source_key","")=="camp_pursuer_1")
	if skipped: check(replies.is_empty() and not echo_played,"there is no voice to copy if the team ran past")
	else:
		check(quiet_reply,"the echo comes from the bars without a competing phone preview")
		check(replies.size()==1 and echo_played,"only the warning's last words return once from outside the gate")
		check(helper_error<.018,"the rescued woman's wrists reach both sides of the second handle")
	check(twin_seen,"both the second band and the same face are in view when locking the gate")
	print("GATE_VIEW ",errors," runners=",crossings.keys()," in checkpoint=",prior_clear.keys()," max y=",highest," cart clearance=",closest," sounds=",sounds.keys())
	check(c.public.five_day.world.camp.damaged and c.public.five_day.gate_remaining<0,"the double hits the closed gate after the deadline clears")
	check(errors.size()==3 and errors.values().max()<.02,"both visible wrists follow each moving grip after reaching it")
	if not skipped:
		var residents=c.public.five_day.world.actors.keys().filter(func(k): return k.begins_with("camp_flee_"))
		check(residents.size() in [3,c.five_day.camp.Retreat.FRONT,c.five_day.camp.Retreat.STREET.size()] and crossings.size()+prior_clear.size()==residents.size() and highest<.4 and closest>1.,"the whole returning crowd clears the trolley, including legacy saves and starts after the first wave")
	else:
		var fit=c.five_day.camp.fittings
		check(c.public.five_day.world.actors.camp_survivor.phase=="left" and fit.rescue.visible and not fit.spill.visible,"after the time cut only the dropped torch remains at the curb")
	check(sounds.size()==5,"alarm, castors, winch, bolt and impact all play in the scene")
	await capture_endpoint("impact")
