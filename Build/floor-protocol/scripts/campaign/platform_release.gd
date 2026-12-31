extends RefCounted
## One clock for both sets of doors. Only the host samples the physical
## carriage: a look, a click or a packet naming a wave never buys a ride.
const Line=preload("res://scripts/campaign/night_junction.gd")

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
		var park=Vector3((n%3-1)*.73,-.04,1.83+floori(n/3.)*.77)
		c.rehouse_player(id,c.ORIGIN+e.entry+park)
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
