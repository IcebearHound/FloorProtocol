extends RefCounted
## Six independent pressure relays. A and B belong to inbound registration;
## C and D weigh departures. The transfer and patient lobbies have shorter
## timing and their own safety beams. Only commands and clocks replicate.
const A="door_screening"
const B="door_reception"
const C="door_entry_side"
const D="door_entry"
const PAIRS={
	"airlock":[A,B],"outlock":[C,D],
	"transfer_lock":["door_b2_44","door_b2_59"],
	"patient_1":["door_b2_55","door_b2_56"],
	"patient_2":["door_b2_57","door_b2_58"],
	"reserve_lock":["door_b2_48","door_b2_49"]
}
const RAIL={
	A:"airlock",B:"airlock",C:"outlock",D:"outlock",
	"door_b2_44":"transfer_lock","door_b2_59":"transfer_lock",
	"door_b2_55":"patient_1","door_b2_56":"patient_1",
	"door_b2_57":"patient_2","door_b2_58":"patient_2",
	"door_b2_48":"reserve_lock","door_b2_49":"reserve_lock"
}
const LABEL={
	A:"入闸外门",B:"入闸内门",C:"出闸内门",D:"出闸外门",
	"door_b2_44":"转运外门","door_b2_59":"转运内门",
	"door_b2_55":"一室缓冲门","door_b2_56":"一室病房门",
	"door_b2_57":"二室缓冲门","door_b2_58":"二室病房门",
	"door_b2_48":"应急西门","door_b2_49":"应急东门"
}
# A positive direction follows the plan normal (+Z on a horizontal opening,
# +X on a vertical one). A nurse enters in PPE and exits through wash-down.
const ONEWAY={A:-1,B:-1,C:1,D:1,"door_b2_47":1,"door_b2_51":-1,"door_b2_53":-1}
const BOUNDS={
	"airlock":Rect2(-6.,2.,4.,9.),"outlock":Rect2(2.,2.,4.,9.),
	"transfer_lock":Rect2(18.,-4.,9.,3.),"reserve_lock":Rect2(36.,-19.,3.,3.),
	"patient_1":Rect2(30.,-16.,3.,6.),"patient_2":Rect2(30.,-10.,3.,6.)
}
const BEAM=.59
const SEALED=.84
enum {IDLE,BOARD,SEAL,BALANCE,LEAVE,PARK}

static func route(game,start: Vector2i,end: Vector2i) -> Array[Vector2i]:
	return game.nav.get_id_path(start,end)

static func other(key: String) -> String:
	var pair=PAIRS[RAIL[key]]
	return pair[1] if key==pair[0] else pair[0]

static func return_only(game,key: String,at: Vector3) -> bool:
	if not ONEWAY.has(key): return false
	var door=game.world.doors[key]
	# Release and reversal from inside a lock always work, including when
	# the player loaded between the two leaves and no cycle survived.
	if RAIL.has(key) and inside(at,key): return false
	var delta=at-door.root.global_position
	return Vector2(delta.x,delta.z).dot(door.normal)*ONEWAY[key]>.19

static func refused(key: String) -> String:
	match key:
		D: return "出闸只从内侧开启。进区请走 07 窗旁的入闸。"
		B: return "单向入闸。回前厅请走另一侧的出闸。"
		"door_b2_47": return "穿戴间单向进入。离开病区请经脱卸、洗消。"
		_: return "清洁区单向门。请从穿戴间进入病区。"

static func inside(at: Vector3,key: String=A) -> bool:
	var channel=RAIL[key]
	var visit=channel in ["airlock","outlock"]
	if absf(at.y-(0. if visit else -4.2))>1.98: return false
	var room: Rect2=BOUNDS[channel]
	if not room.has_point(Vector2(at.x,at.z)): return false
	if visit: return at.z>room.position.y+BEAM and at.z<room.end.y-BEAM
	return at.x>room.position.x+BEAM and at.x<room.end.x-BEAM

static func trips(game,at: Vector3,key: String) -> bool:
	var door=game.world.doors[key]
	var p=door.root.to_local(at)
	var depth=.84 if door.mechanism=="fold" else BEAM
	return absf(p.y)<1.98 and absf(p.x)<door.opening_width*.5+.32 and absf(p.z)<=depth

static func reachable(game,at: Vector3,key: String) -> bool:
	var door=game.world.doors[key]
	var p=door.root.to_local(at)
	if absf(p.y)>1.98 or absf(p.x)>door.opening_width*.5+.79: return false
	# Reach a reader on this face, not through a side window or another
	# leaf. A beam or a body already at the seam must be able to back out.
	if absf(p.z)<.26 and absf(p.x)<door.opening_width*.5: return true
	var point=Vector3(clampf(p.x,-.38,.38),1.33,signf(p.z)*.17)
	return game.clear_line(at+Vector3.UP*1.33,door.root.to_global(point),1)

static func drive(game,key: String,open: bool):
	var door=game.world.doors[key]
	if door.opened==open: return
	door.opened=open
	game.state.doors[key]=open
	game.broadcast_sound("door" if open else "lift_seal",door.root.global_position+Vector3.UP*1.65)

static func request(game,key: String,at: Vector3) -> bool:
	if return_only(game,key,at): return false
	var s=game.state
	var channel=RAIL[key]
	var cycle=s.get(channel,{})
	var aboard=inside(at,key)
	if not cycle.is_empty():
		if cycle.phase==LEAVE and key==cycle.entry and aboard:
			cycle.entry=other(key)
			cycle.phase=BOARD
			cycle.until=s.elapsed
			return true
		return false
	var opposite=game.world.doors[other(key)]
	if opposite.opened or opposite.amount>0.: return false
	s[channel]={"entry":other(key) if aboard else key,"phase":LEAVE if aboard else BOARD,"until":s.elapsed+5.2}
	drive(game,key,true)
	return true

static func occupants(game) -> Array[Vector3]:
	var group: Array[Vector3]=[]
	for p in game.players.values():
		# A downed teammate still breaks a safety beam.
		if not p.captured and not p.hidden and p.collision_mask&9: group.append(p.position)
	var s=game.state
	for m in s.get("monsters",[]): group.append(m.pos)
	if s.get("mimic_active",false) or s.get("mimic_execute_until",0)>s.elapsed: group.append(s.mimic)
	return group

static func tick(game):
	var group: Array[Vector3]=[]
	var sampled=false
	for channel in PAIRS:
		if not game.state.has(channel): continue
		if not sampled:
			group=occupants(game)
			sampled=true
		step(game,channel,group)

static func step(game,channel: String,group: Array[Vector3]):
	var s=game.state
	var cycle=s[channel]
	var entry=cycle.entry
	var exit=other(entry)
	var occupied=false
	var crossing=false
	var opening=exit if cycle.phase in [LEAVE,PARK] else entry
	for at in group:
		occupied=occupied or inside(at,entry)
		crossing=crossing or trips(game,at,opening)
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
					s.erase(channel)
				else:
					cycle.entry=opening
					cycle.erase("hold")
					cycle.phase=BALANCE
					cycle.until=s.elapsed+SEALED
					var center: Vector2=BOUNDS[channel].get_center()
					var y=game.world.doors[entry].root.global_position.y
					game.broadcast_sound("safe07_bleed",Vector3(center.x,y+2.48,center.y))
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
	var cycle=s.get(RAIL[key],{})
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
	# An interrupted stroke settles onto exactly one end of its own lane.
	for channel in PAIRS:
		var pair=PAIRS[channel]
		var flags=s.doors
		var cycle=s.get(channel,{})
		if not flags.has(pair[0]) or not flags.has(pair[1]):
			s.erase(channel)
			continue
		if flags[pair[0]] and flags[pair[1]]: flags[pair[0]]=false
		if not flags[pair[0]] and not flags[pair[1]]:
			if cycle.get("phase",IDLE) not in [SEAL,BALANCE,PARK] or cycle.get("entry","") not in pair:
				s.erase(channel)
			continue
		var open=pair[0] if flags[pair[0]] else pair[1]
		if cycle.get("phase",IDLE)==LEAVE and cycle.get("entry","")==other(open): continue
		s[channel]={"entry":open,"phase":BOARD,"until":s.elapsed+4.}
