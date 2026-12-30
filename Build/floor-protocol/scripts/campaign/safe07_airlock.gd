extends RefCounted
## Authority owns the relay, the physical leaves still use SlidingDoor.
## The pressure accumulator still works during a blackout. Only the
## entry side, cycle phase and deadline travel with the door commands.
const A="door_screening"
const B="door_reception"
const RAIL={A:6.75,B:1.76}
const LABEL={A:"外闸 A",B:"内闸 B"}
const BEAM=.57
const SEALED=.84
enum {IDLE,BOARD,SEAL,BALANCE,LEAVE,PARK}

# On the double-entry shift the lift hall has no exterior return handle.
# People on the staff side can open the double doors for their team.
static func return_only(game,key: String,at: Vector3) -> bool:
	return key=="door_entry" and game.state.has("double_entry") and at.z>10.76 and not game.world.doors[key].opened

static func route(game,start: Vector2i,end: Vector2i) -> Array[Vector2i]:
	var nav=game.nav
	if not return_only(game,"door_entry",Vector3(0.,0.,start.y*.5)) or end.y>=22:
		return nav.get_id_path(start,end)
	# One directional restriction, local to this route query. Patrols and
	# the return trip still see the full opening; no global nav rebake.
	var clear: Array[Vector2i]=[]
	for x in range(-4,5):
		var cell=Vector2i(x,21)
		if not nav.is_point_solid(cell):
			clear.append(cell)
			nav.set_point_solid(cell,true)
	var path=nav.get_id_path(start,end)
	for cell in clear: nav.set_point_solid(cell,false)
	return path

static func other(key: String) -> String:
	return B if key==A else A

static func trips(at: Vector3,key: String) -> bool:
	return absf(at.x)<1.39 and absf(at.z-RAIL[key])<=BEAM

static func inside(at: Vector3) -> bool:
	return absf(at.x)<1.47 and at.z>RAIL[B]+BEAM and at.z<RAIL[A]-BEAM

static func reachable(game,at: Vector3,key: String) -> bool:
	# No operating the inner door through the office or the east glass.
	if absf(at.x)>1.86: return false
	if trips(at,key): return true
	var eye=at+Vector3.UP*1.33
	var jamb=Vector3(0.,eye.y,RAIL[key]+signf(at.z-RAIL[key])*.21)
	return game.clear_line(eye,jamb)

static func drive(game,key: String,open: bool):
	var door=game.world.doors[key]
	if door.opened==open: return
	door.opened=open
	game.state.doors[key]=open
	game.broadcast_sound("door" if open else "lift_seal",Vector3(0,1.65,RAIL[key]))

static func request(game,key: String,at: Vector3) -> bool:
	var s=game.state
	var cycle=s.get("airlock",{})
	if not cycle.is_empty():
		# A held release can be reversed from the chamber. Never shut a
		# door on another player in response to a second button press.
		if cycle.phase==LEAVE and key==cycle.entry and inside(at):
			cycle.entry=other(key)
			cycle.phase=BOARD
			cycle.until=s.elapsed
			return true
		return false
	var opposite=game.world.doors[other(key)]
	if opposite.opened or opposite.amount>0.: return false
	s["airlock"]={"entry":key,"phase":LEAVE if inside(at) else BOARD,"until":s.elapsed+5.2}
	if inside(at): s.airlock.entry=other(key)
	drive(game,key,true)
	return true

static func occupants(game) -> Array[Vector3]:
	var group: Array[Vector3]=[]
	for p in game.players.values():
		# A downed teammate still breaks the safety beam.
		if not p.captured and not p.hidden: group.append(p.position)
	var s=game.state
	for m in s.get("monsters",[]): group.append(m.pos)
	if s.get("mimic_active",false) or s.get("mimic_execute_until",0)>s.elapsed: group.append(s.mimic)
	return group

static func tick(game):
	var s=game.state
	if not s.has("airlock"): return
	var cycle=s.airlock
	var entry=cycle.entry
	var exit=other(entry)
	var occupied=false
	var crossing=false
	var opening=exit if cycle.phase in [LEAVE,PARK] else entry
	for at in occupants(game):
		occupied=occupied or inside(at)
		crossing=crossing or trips(at,opening)
	match cycle.phase:
		BOARD:
			if not crossing and (occupied or s.elapsed>=cycle.until):
				drive(game,entry,false)
				cycle.phase=SEAL
		SEAL,PARK:
			if crossing:
				drive(game,opening,true)
				cycle.phase=BOARD if opening==entry else LEAVE
				cycle.until=s.elapsed+1.
			elif game.world.doors[opening].amount<=0.:
				if not occupied:
					s.erase("airlock")
				else:
					# Someone boarded through the release door as it shut.
					cycle.entry=opening
					cycle.erase("hold")
					cycle.phase=BALANCE
					cycle.until=s.elapsed+SEALED
					game.broadcast_sound("safe07_bleed",Vector3(0.,2.48,4.33))
		BALANCE:
			if s.elapsed>=cycle.until:
				cycle.phase=LEAVE
				cycle.until=s.elapsed+1.28
				drive(game,exit,true)
		LEAVE:
			if not occupied and not crossing and s.elapsed>=cycle.until:
				drive(game,exit,false)
				cycle.phase=PARK

static func status(s: Dictionary,key: String) -> String:
	var cycle=s.get("airlock",{})
	if cycle.is_empty(): return ""
	var entry=cycle.entry
	match cycle.phase:
		BOARD: return "进入气闸，离开黄线" if key==entry else "等候 · "+LABEL[entry]+" 开启中"
		SEAL: return "关闭"+LABEL[entry]+" · 请勿靠门"
		BALANCE: return "密闭均压 · 即将开启"+LABEL[other(entry)]
		LEAVE: return "请从"+LABEL[other(entry)]+" 离开"
		PARK: return "正在闭锁"
	return ""

static func resume(s: Dictionary):
	# Old saves have only B. Settle interrupted closing strokes to their
	# saved command, then resume the single open side or the pressure timer.
	var flags=s.doors
	var cycle=s.get("airlock",{})
	if not flags.has(A) or not flags.has(B): return
	if flags[B] and flags[A]: flags[A]=false
	if not flags[A] and not flags[B]:
		if cycle.get("phase",IDLE) not in [SEAL,BALANCE,PARK] or not RAIL.has(cycle.get("entry","")):
			s.erase("airlock")
		return
	var open=A if flags[A] else B
	if cycle.get("phase",IDLE)==LEAVE and cycle.get("entry","")==other(open): return
	s["airlock"]={"entry":open,"phase":BOARD,"until":s.elapsed+4.}
