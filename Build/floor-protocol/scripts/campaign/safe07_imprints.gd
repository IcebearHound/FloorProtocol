extends RefCounted
## Authority-only cues. Store a few shift-relative times with the ordinary
## round state, never an animation queue, RPC, or a second set of locks.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Census=preload("res://scripts/campaign/safe07_census.gd")
const WINDOW=Vector3(-12.21,.055,-16.89)
const CABINET=Vector3(-14.155,-.499,-12.473)
const PATTERN=2.58

static func awake(s: Dictionary,p) -> bool:
	if s.get("imprints",{}).get("walks",{}).has(p.peer_id): return false
	return not (p.downed or p.hidden or p.captured or p.monitor or p.traversing or p.death_until>s.elapsed)

static func calm(s: Dictionary,p) -> bool:
	if s.get("elevator_called",false) or s.get("night_phase","") in ["hunt","omen"]: return false
	if s.get("mimic_active",false) or s.get("mimic_execute_until",0.)>s.elapsed: return false
	if s.rules.has("bell") and fmod(float(s.elapsed),48.)>=38. and fmod(float(s.elapsed),48.)<44.: return false
	for enemy in s.monsters:
		if enemy.target==p.peer_id or enemy.pos.distance_squared_to(p.position)<36.: return false
	return true

static func enter(s: Dictionary,p,tag: String,span: float):
	var book=s.imprints
	book[tag]=s.elapsed
	book["until"]=s.elapsed+span
	p.safe_until=maxf(p.safe_until,book.until)
	if s.night_phase in ["calm","recovery"]: s.phase_until=maxf(s.phase_until,book.until+.68)

static func tick(game):
	var s=game.state
	if not s.has("imprints"): s["imprints"]={}
	var book=s.imprints
	var cycle=s.get("airlock",{})
	Census.weigh(game)
	# The first impression and the return weigh-in belong to distinct
	# pressure strokes. No second extension during a saved equalisation.
	if cycle.get("phase",Air.IDLE)==Air.BALANCE and not cycle.has("hold") and cycle.until-s.elapsed>Air.SEALED-.08:
		var returning=Census.returning(s)
		for p in game.players.values():
			if not returning and book.has("tracks"): break
			if not awake(s,p) or not Air.inside(p.position) or not calm(s,p): continue
			cycle["hold"]=Census.HOLD if returning else PATTERN
			cycle.until=s.elapsed+cycle.hold
			if returning:
				book["weighed"]=book.headcount.n
				enter(s,p,"rollcall",3.46)
			else:
				book["reverse"]=cycle.entry==Air.B
				enter(s,p,"tracks",3.61)
			break
	if s.get("elevator_called",false): return
	if s.elapsed<book.get("until",0.): return
	var watching=false
	var observing=false
	var witness
	for p in game.players.values():
		if not awake(s,p): continue
		var place=Vector2(p.position.x,p.position.z)
		if Rect2(-7.8,-12.9,13.7,13.93).has_point(place):
			# Deliberately sample the pane, not a point beyond a solid
			# collider. The chair waits for the LAST observer to look away.
			var near=Vector3(-1.,0.,-6.).direction_to(p.position)
			var face=Vector3(-1.,-.14,-6.)+near*(1.397/maxf(.1,maxf(absf(near.x),absf(near.z))))
			if game.director.observing(p,face):
				watching=true
				if not book.has("well") and calm(s,p):
					enter(s,p,"well",5.48)
					return
			elif book.has("well") and not book.has("turned"): witness=p
		elif Rect2(-20.38,-18.84,8.33,7.19).has_point(place):
			var at_window=game.director.observing(p,WINDOW)
			if at_window: observing=true
			if not calm(s,p): continue
			if not book.has("drawers") and game.director.observing(p,CABINET) and p.position.distance_to(CABINET)<5.06:
				enter(s,p,"drawers",3.24)
				return
			if not book.has("copy") and (s.reception_done or s.get("campaign_manifest",false)) and at_window:
				enter(s,p,"copy",4.13)
				return
	if witness and not watching and calm(s,witness):
		book["turned"]=s.elapsed
	if book.has("copy") and not observing and not book.has("closer"):
		book["closer"]=s.elapsed
