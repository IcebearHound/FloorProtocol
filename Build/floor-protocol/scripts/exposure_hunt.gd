extends RefCounted
## One timed pursuer per exposed identity. Use the existing patrol's walk,
## doors, attack, counter and stun rules; never steal another player's hunt.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const DURATION=20.
const RANGE=6.5
const FIRST_SLOT=4 # Existing rotation owns 0–2 and the borrower owns 3.

static func find(s: Dictionary,id: int) -> Dictionary:
	for m in s.get("monsters",[]):
		if m.get("pursuing",-1)==id: return m
	return {}

static func seconds(s: Dictionary,id: int) -> int:
	var m=find(s,id)
	return 0 if m.is_empty() else maxi(0,ceili(m.pursuit_end-s.elapsed))

# Search the walk grid rather than the sparse route markers. A wall may
# conceal the approach, but there must be a short, real route to the target.
static func approach(g,p) -> Vector3:
	var goal=g.reachable_cell(p.position)
	if not g.nav.is_in_boundsv(goal) or g.nav.is_point_solid(goal): return Vector3.INF
	var center=Vector2(p.position.x,p.position.z)
	var back=Vector2.DOWN.rotated(-(p.yaw if p.local else p.target_yaw))
	for radius in [8.,11.,15.,19.]:
		for i in 24:
			var angle=ceilf(i*.5)*PI/12.*(-1. if i%2 else 1.)
			var sample=center+back.rotated(angle)*radius
			var cell=Levels.cell(Vector3(sample.x,p.position.y,sample.y))
			# Snap samples on walls to a nearby aisle, even in narrow wings.
			if g.nav.is_in_boundsv(cell) and g.nav.is_point_solid(cell):
				cell=g.reachable_cell(Vector3(sample.x,p.position.y,sample.y))
			if not g.nav.is_in_boundsv(cell) or g.nav.is_point_solid(cell): continue
			var at=Levels.point(cell)
			if Levels.private_floor(at) or not Levels.flight(at).is_empty(): continue
			if g.players.values().any(func(ally):return ally.position.distance_to(at)<RANGE): continue
			if g.state.monsters.any(func(other):return other.pos.distance_to(at)<1.6): continue
			var route=g.nav.get_id_path(cell,goal)
			if not route.is_empty() and route.size()<=54: return at
	return Vector3.INF

static func start(g,p,fresh: bool) -> bool:
	var s=g.state
	var until=s.elapsed+DURATION if fresh else p.exposure_resume_until
	var m=find(s,p.peer_id)
	if m.is_empty():
		var at=approach(g,p)
		if not at.is_finite(): return false
		var slot=FIRST_SLOT
		while s.monsters.any(func(actor):return actor.home==slot): slot+=1
		var facing=p.position-at
		s["pursuit_serial"]=int(s.get("pursuit_serial",200000))+1
		m={"home":slot,"key":g.cast.PREFIX+"Killer","kind":"stalker","serial":s.pursuit_serial,
			"pos":at,"yaw":atan2(facing.x,facing.z),"mode":"run","target":p.peer_id,
			"pursuing":p.peer_id,"spawned":s.elapsed,"seen":s.elapsed,"until":0.,
			"heading":Vector3.ZERO,"hit":false,"patrol":slot*17,"patrol_until":until}
		s.monsters.append(m)
	# Hitting the cap again extends the same chase without cancelling a
	# successful counter or creating a second attacker on top of the first.
	m["pursuit_end"]=until
	if s.night_phase!="hunt":
		s.night_phase="hunt"; s.phase_until=until; s.encounters+=1
		s["exposure_wave"]=true
	else: s.phase_until=maxf(s.phase_until,until)
	p.exposure_resume_until=0.
	if fresh:
		p.exposure_spent=true
		g.notify_player(p.peer_id,"暴露 100 · 追兵已锁定你，撑过 %d 秒。"%int(DURATION),4)
		g.log_event("暴露追击",p.name_tag)
	return true

static func retire(g,all_hunters:=false):
	var s=g.state
	for i in range(s.monsters.size()-1,-1,-1):
		var m=s.monsters[i]
		if not m.has("pursuing"): continue
		var p=g.players.get(m.pursuing)
		if not all_hunters and is_instance_valid(p):
			if m.mode=="kill" and s.elapsed<m.until: continue
			if not p.downed and not p.captured and s.elapsed<m.pursuit_end: continue
		var key="monster_"+str(m.serial)
		g.lockers.cancel(key); g.lockers.passes.erase(key)
		s.monsters.remove_at(i)
		# Path caches use the array index, not the stable visual slot.
		for slot in range(i,s.monsters.size()+1):
			g.monsters.paths.erase(slot); g.monsters.path_clocks.erase(slot)
	if all_hunters:
		s.erase("exposure_wave")
		for p in g.players.values(): p.exposure_resume_until=0.

static func tick(g):
	if not g.authority or g.subway.active(): return
	retire(g)
	for p in g.players.values():
		var now=g.state.elapsed
		var fresh=p.exposure>=100. and not p.exposure_spent
		if not fresh and p.exposure_resume_until<=now: continue
		if now<p.exposure_retry_at or not g.monsters.eligible(p): continue
		if not start(g,p,fresh): p.exposure_retry_at=now+1.
