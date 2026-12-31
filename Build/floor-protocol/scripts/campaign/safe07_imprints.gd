extends RefCounted
## Authority-only cues. Store a few shift-relative times with the ordinary
## round state, never an animation queue, RPC, or a second set of locks.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Census=preload("res://scripts/campaign/safe07_census.gd")
# Director.observing expects feet under the sight point. The visitor
# side of the 01 speaker grille faces the public reference drawer.
const WINDOW=Vector3(-20.314,.113,-.571)
const CABINET=Vector3(-21.327,-.747,3.74)
const OCTAGON=Vector3(0.,0.,-4.359)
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
	# Returning means entering from the octagon, not taking a named lane.
	# Only one chamber can claim the shift's roll call, even on the same tick.
	for outer in Census.CELLS:
		Census.weigh(game,outer)
		var cycle=s.get(Air.RAIL[outer],{})
		if cycle.get("phase",Air.IDLE)!=Air.BALANCE or cycle.has("hold") or cycle.until-s.elapsed<=Air.SEALED-.08: continue
		var returning=cycle.entry==Air.other(outer) and s.get("section_file",{}).get("choice","") in ["sign","withdraw","retire"]
		if returning:
			if book.has("rollcall"): continue
		elif outer!=Air.A or book.has("tracks"): continue
		for p in game.players.values():
			if not awake(s,p) or not Air.inside(p.position,outer) or not calm(s,p): continue
			cycle["hold"]=Census.HOLD if returning else PATTERN
			cycle.until=s.elapsed+cycle.hold
			if returning:
				book["rollcall_gate"]=outer
				book["weighed"]=book[Census.CELLS[outer]].n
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
		if not awake(s,p) or absf(p.position.y)>.71: continue
		var place=Vector2(p.position.x,p.position.z)
		if Rect2(-12.,-10.,24.,12.).has_point(place):
			# Sample the octagonal face the observer can actually see. On
			# the staff side the same test is made from inside the glass.
			var ray=OCTAGON.direction_to(p.position)
			ray.y=0.
			var projection=0.
			for turn in 4:
				projection=maxf(projection,absf(ray.dot(Vector3.BACK.rotated(Vector3.UP,turn*PI*.25))))
			var dist=p.position.distance_to(OCTAGON)
			var face=OCTAGON+ray*(3.172/maxf(.1,projection)) if projection*dist>3.09 else OCTAGON
			face.y=-.135
			if game.director.observing(p,face):
				watching=true
				if not book.has("well") and calm(s,p):
					enter(s,p,"well",5.48)
					return
			elif book.has("well") and not book.has("turned"): witness=p
		elif Rect2(-24.,-1.,6.,6.).has_point(place):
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
