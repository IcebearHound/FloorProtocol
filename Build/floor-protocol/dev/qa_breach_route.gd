extends RefCounted
## The continuous route uses regular movement and key edges. The caller owns
## the unmodified D5-04 save, the chapter scheduler and endpoint captures.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const KEYS=[KEY_A,KEY_W,KEY_D]
const SHOTS=[[-7.48,"latch"],[-6.64,"profile"],[-5.69,"shatter"],[-4.02,"tiles"],[-2.52,"aisle"],[-.11,"handle"]]

static func tap(q,code: int):
	q.key(code); q.key(code,false)

static func wait_phase(q,phase: String,limit: int) -> bool:
	for i in limit:
		if q.c.five_day.refuge.breach.live.get("phase","")==phase: return true
		if q.c.failure: break
		await q.step()
	return q.check(false,"reach the "+phase+" phase of the bathroom encounter")

static func until_time(q,s: Dictionary,at: float) -> bool:
	for frame in 1200:
		if s.time>=at: return true
		if q.c.failure or q.c.five_day.refuge.breach.live.is_empty(): break
		await q.step()
	return q.check(false,"host advances the door clock to "+str(at))

static func closing(q) -> bool:
	var c=q.c
	var b=c.five_day.refuge.breach
	if b.live.is_empty() and c.model.flag("bath_door_open"):
		if not await q.walk("inside lower bathroom before refuge lock",q.point("bath")+Vector3.BACK*.45): return false
		if c.model.flag("bath_door_open"):
			await q.aim(c.targets.bath_door)
			if c.model.flag("bath_door_open"): tap(q,KEY_E)
	if b.state().get("breach","")!="threshold":
		if not await wait_phase(q,"film",900): return false
		var s=b.live
		var id=q.p.peer_id
		var guard=c.five_day.world_guard("D5-04","gather",{"id":id})
		if not q.check(not guard.is_empty() and not c.model.flag("bath_door_open") and b.fixed(id),"shutting the room starts the shot, not the broadcast"): return false
		tap(q,KEY_E)
		if not q.check(s.held.is_empty() and s.runners.is_empty(),"a held door key cannot skip the scene or select a response"): return false
		for shot in SHOTS:
			if not await until_time(q,s,shot[0]): return false
			if s.phase!="film": break
			await q.process_frame; await q.process_frame
			if not q.check(b.film.camera.current and c.public.five_day.event=="D5-04","cinematic camera owns "+shot[1]): return false
			if not s.opened and shot[0]==-5.69:
				if not q.check(c.model.flag("home_door_open") and b.state().doors.front.breached and b.film.fracture.visible,"the third impact releases the front door and debris"): return false
			await q.capture_endpoint("entry-"+shot[1])
	if not await wait_phase(q,"brace",640): return false
	await q.step(2); await q.process_frame; await q.process_frame
	var saved=c.model.data.checkpoint.five_day
	if not q.check(saved.event=="D5-04" and saved.world.refuge_pressure.breach=="threshold" and not saved.world.has("bath_assault"),"only the threshold persists at the checkpoint"): return false
	var at=b.film.lead.global_position
	var gap=at.z-b.crew.door.z
	return q.check(q.p.camera.current and not c.model.flag("bath_door_open") and gap>.3 and gap<.8 and absf(at.x-b.crew.door.x)<.16,"same resident stops in the hall and returns first person before the first blow")

static func retry(q) -> bool:
	var before=q.c.five_day.refuge.breach.live.take
	for i in 1100:
		if q.c.failure: break
		await q.step()
	if not q.check(q.c.failure and q.c.model.data.five_day.failure=="breach","no response breaks the inner door after the last escape window"): return false
	await q.capture_endpoint("door-failed")
	q.c.request("retry")
	await q.step(8)
	q.p=q.game.local_player
	if not await wait_phase(q,"brace",240): return false
	var s=q.c.five_day.refuge.breach.live
	return q.check(s.take!=before and s.wave==0 and s.integrity==100. and s.held.is_empty() and s.runners.is_empty() and s.opened,"retry restores the already broken entrance with fresh inputs, not another film")

static func brace(q) -> bool:
	var b=q.c.five_day.refuge.breach
	var aim=b.crew.door+Vector3.FORWARD*.69
	if b.crew.station(q.p,b.live)!="brace" and not await q.walk_line("approach the real inner door",q.p.position+(aim-q.p.global_position)): return false
	tap(q,KEY_E)
	await q.step(4)
	var s=b.live; var id=q.p.peer_id
	if not q.check(s.held.has(id) and b.fixed(id),"E puts this player's hands on the door"): return false
	for i in Beat.STRIKES.size():
		if not await until_time(q,s,Beat.cue(i)+.05): return false
		if not q.check(s.phase=="brace" and s.wave==i,"the next cue follows the host impact, not key count"): return false
		var code=KEYS[Beat.direction(s,id)]
		if i==0:
			await q.capture_endpoint("door-cue")
			tap(q,code)
			if not q.check(s.picks.get(id)=="early","an early tap spends the first beat"): return false
		if not await until_time(q,s,Beat.STRIKES[i]-.13): return false
		tap(q,code)
		if not q.check(s.picks.get(id)==("early" if i==0 else "hit"),"normal timed input with no second attempt: "+str(i+1)): return false
		if i==1: await q.capture_endpoint("door-hit")
	if not await wait_phase(q,"quiet",90): return false
	return q.check(s.wave==8 and s.integrity>0. and s.integrity<100.,"one miss and seven timed blocks hold the real door")

static func escape(q) -> bool:
	var b=q.c.five_day.refuge.breach
	var aim=b.crew.center+Vector3.FORWARD*.40
	if b.crew.station(q.p,b.live)!="run" and not await q.walk_line("reach the hatch rim",q.p.position+(aim-q.p.global_position)): return false
	tap(q,KEY_E)
	await q.step(3)
	var id=q.p.peer_id
	if not q.check(b.live.runners.has(id) and not b.live.held.has(id),"E at the real cover chooses the ladder instead of bracing"): return false
	if not await until_time(q,b.live,b.live.runners[id].at+2.42): return false
	var day=q.c.public.five_day
	if not q.check(q.p.global_position.y<b.crew.center.y-1.9 and not q.p.traversing and not q.c.five_day.underground.hatch_open(day) and day.event=="D5-04","hiding on the original upper rungs is not early access to the station"): return false
	await q.capture_endpoint("below-cover")
	return await wait_phase(q,"quiet",360)

static func play(q) -> bool:
	if not await closing(q): return false
	var mode=OS.get_environment("FLOOR_PROTOCOL_BREACH")
	if mode=="retry" and not await retry(q): return false
	if mode=="escape":
		if not await escape(q): return false
	elif not await brace(q): return false
	for i in 650:
		if q.c.public.five_day.event!="D5-04" or q.c.failure: break
		await q.step()
	var c=q.c
	var b=c.five_day.refuge.breach
	var result=b.state().get("breach","")
	if not q.check(result==("escaped" if mode=="escape" else "held") and b.live.is_empty() and b.crew.rail.is_empty() and not b.film.owns_ui,"film, hands, cover support and clock have relinquished control"): return false
	return q.check(c.Layout.in_bathroom(c,q.p.global_position) and q.p.camera.current and not c.model.flag("bath_door_open") and c.public.five_day.event=="D5-05","return to the existing, still unverified broadcast inside the locked room")
