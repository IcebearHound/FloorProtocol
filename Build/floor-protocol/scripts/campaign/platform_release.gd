extends RefCounted
## One clock for both sets of doors. Only the host samples the physical
## carriage: a look, a click or a packet naming a wave never buys a ride.
const Line=preload("res://scripts/campaign/night_junction.gd")

static func cleared(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	return (data.get("stage")=="home" and f.get("event")=="E-02" and not f.failed
		and f.done.has_all(["terminal","medical"]) and not f.done.has("arrive")
		and f.get("world",{}).has("evacuation") and not f.world.evacuation.arrived)

static func wait_checkpoint(data: Dictionary) -> bool:
	if not cleared(data) or data.five_day.done.has("train"): return false
	var s=data.five_day.world.evacuation
	var j=s.get("junction",{})
	return not s.boarded and j.get("dwell",0.)<0. and j.people.is_empty()

# Older journeys only had the bridge checkpoint. Keep the verified call,
# consumed card and bags together, but discard everything owned by the ride.
static func legacy_wait(data: Dictionary) -> Dictionary:
	var copy=data.duplicate(false)
	copy.checkpoint={}
	copy=copy.duplicate(true)
	var f=copy.five_day
	var s=f.world.evacuation
	f.done.erase("train"); f.done.erase("board"); f.holds.clear()
	copy.evidence.erase("five_train_observed")
	copy.evidence.erase("five_evac_train")
	for key in ["watch","seats","walkers","card_return","pa_announced","knock_at"]: s.erase(key)
	s.boarded=false; s.departed=false; s.observed_train=false
	s.ride_seconds=0.; s.manifest={}; s.waiting=[]
	var old=s.get("junction",{})
	s.junction=Line.make(int(old.get("seed",data.seed)))
	Line.register(s.junction,old.get("crew",{}).keys())
	return copy

static func landing(e,slot: int) -> Vector3:
	return e.c.ORIGIN+e.entry+Vector3((slot%3-1)*.73,-.04,1.83+floori(slot/3.)*.77)

# Called only on the host's accepted retry, after the actual door has been
# measured and before guests receive the new round. Continue uses saved feet.
static func regroup(e):
	var c=e.c
	var cargo=e.route.state().cargo
	var carrier=c.member_tokens.find_key(cargo.holder)
	if not c.game.players.has(carrier): carrier=1
	var slot=1 if c.game.players.size()==1 else 0
	for id in c.game.players:
		var p=c.game.players[id]
		c.rehouse_player(id,landing(e,slot),false)
		p.traversing=false; p.crouching=false
		p.yaw=0.; p.target_yaw=0.; p.pitch=0.
		if p.inventory.equipped in ["evac_toolbox","medical_record"]: p.inventory.equipped="none"
		slot+=1
	# Return the one original case to its carrier, packed in their bag
	# until drawn. A guest may still be loading when the host starts ticking.
	var at=c.game.players[carrier].global_position-c.ORIGIN+Vector3.UP*.65
	cargo.mode="held"; cargo.holder=c.member_tokens[carrier]
	cargo.position=[at.x,at.y,at.z]; cargo.erase("stowed")
	c.public=c.model.public_view()
	c.remember_members(false)
	c.model._checkpoint()
	if not c.model.save_game(): c.message(c.model.error)

static func tick(e,s: Dictionary,dt: float) -> bool:
	var j=s.junction
	var c=e.c
	if j.delay>0.:
		# Leave the bay empty until the last missing passenger comes back.
		var wait=Line.CHANGE*.5 if not j.people.is_empty() else 0.
		j.delay=maxf(wait,j.delay-dt)
		return false
	if not j.people.is_empty(): return false
	if j.dwell<0.:
		for p in c.game.players.values():
			if p.downed or p.global_position.distance_squared_to(c.ORIGIN+e.entry)>49.: continue
			j.dwell=0.; j.delay=Line.CHANGE*.5
			e.journey.announce()
			return true
		return false
	if j.dwell<Line.DWELL:
		j.dwell=minf(Line.DWELL,j.dwell+dt)
		return false
	var riders={}
	for id in c.game.players:
		var p=c.game.players[id]
		var token=c.member_tokens.get(id,"")
		var at=p.global_position-c.ORIGIN
		# Hold on the beam, not on a guessed choice. A passenger can
		# still finish crossing in either direction before the lock.
		var outer=e.entry.z+.34 if e.Space.active(c) else e.Station.Screens.EDGE+.34
		if absf(at.x-e.entry.x)<1.04 and absf(at.y-e.entry.y)<1.9 and at.z>=e.interior.end.z and at.z<outer:
			j.dwell=Line.DWELL
			return false
		if not e.interior.has_point(at): continue
		if not e.aboard(p) or p.captured or p.lift_riding or not j.crew.has(token) or (id!=1 and not c.ready_peers.has(id)): return false
		riders[id]=token
	var kind=Line.train(j)
	if not riders.is_empty() and kind==Line.SAFE:
		# The real service waits for the rest of the manifest and case.
		# The ordinary board task still owns seating and departure.
		var first=riders.keys()[0]
		e.w.finish_task("E-02","train",{"id":first,"token":riders[first],"station":"train_door","all_here":false,"online":c.game.players.keys()})
		return true
	j.dwell=minf(Line.DWELL+Line.CLOSE,j.dwell+dt)
	if j.dwell<Line.DWELL+Line.CLOSE: return false
	# Park only the physical capsules on the platform. The same ticket,
	# carried inventory and rescue identity enter the optical encounter.
	var n=0
	for id in riders:
		Line.open_room(j,riders[id],kind,-1)
		c.rehouse_player(id,landing(e,n))
		n+=1
	var cargo=s.route.cargo
	if e.case_aboard(cargo):
		var at=e.entry+Vector3(1.19,0.,1.42)
		cargo.position=[at.x,cargo.position[1],at.z]
		e.route.case_contact={}
		e.route.land_case(cargo)
	Line.roll(j)
	e.journey.announce()
	return true
