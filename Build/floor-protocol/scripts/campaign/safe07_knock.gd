extends RefCounted
## One shared rhythm per occupied room. A closed door is always optional:
## opening it cuts off any unfinished reply, even if someone closes it again.
const DOORS=["safe_room_left","safe_room_right"]
const QUIET=.96
const EXTRA=.64
const LIMIT=4
const Replacement=preload("res://scripts/campaign/replacement.gd")

static func reply(taps: Array) -> float:
	return float(taps.back())+QUIET

static func last(taps: Array) -> float:
	return reply(taps)+float(taps.back())-float(taps.front())+EXTRA

static func valid(s: Dictionary,now: float) -> bool:
	if not is_finite(now) or now<0: return false
	var rows=s.get("knocks",{})
	if not rows is Dictionary or rows.size()>DOORS.size(): return false
	for door in rows:
		var row=rows[door]
		if door not in DOORS or not row is Dictionary: return false
		if not row.get("taps") is Array or row.taps.size()>LIMIT or not row.get("slip") is bool: return false
		var opened=row.get("opened")
		if not (opened is int or opened is float) or not is_finite(opened) or opened>now or (opened<0 and opened!=-1): return false
		var previous=-1.
		for t in row.taps:
			if not (t is int or t is float) or not is_finite(t) or t<0 or t>now or t<=previous: return false
			if previous>=0 and (t-previous<.129 or t-previous>QUIET+.001): return false
			previous=t
		if opened>=0 and opened<previous: return false
		if row.slip and (row.taps.is_empty() or last(row.taps)>now+.001 or (opened>=0 and opened<last(row.taps)-.001)): return false
	return true

static func room_for(bed: int) -> String:
	return DOORS[0 if bed in [0,1,4,5] else 1]

static func occupied(view: Dictionary,door: String) -> bool:
	if not view.evidence.has("morning_knock") or view.evidence.has("morning_list") or view.evidence.has("morning_log"): return false
	for resident in view.get("safe07",{}).get("live",{}).values():
		var bed=int(resident.get("bed",-1))
		if bed>=0 and bed<8 and door==room_for(bed): return true
	return false

static func waiting(view: Dictionary,bed: int,inside: bool,door: String) -> bool:
	if not inside or view.stage!="morning" or bed<0 or bed>7: return false
	if door!=room_for(bed): return false
	if view.flags.get(door+"_open",false) or not view.evidence.has("morning_knock"): return false
	if view.evidence.has("morning_list") or view.evidence.has("morning_log"): return false
	return view.safe07.get("knocks",{}).get(door,{}).get("opened",-1)<0

static func listening(row: Dictionary,now: float) -> bool:
	var taps=row.get("taps",[])
	return taps.is_empty() or (taps.size()<LIMIT and now<reply(taps))

static func local(safe,door: String) -> bool:
	var c=safe.c; var p=c.game.local_player
	if not is_instance_valid(p) or door not in DOORS: return false
	var bed=int(safe.live_row(p.peer_id).get("bed",-1))
	return waiting(c.public,bed,safe.inside_room(p,bed),door) and c.Reach.accessible(p,c.targets[door])

static func state(s: Dictionary,door: String) -> Dictionary:
	return s.get_or_add("knocks",{}).get_or_add(door,{"taps":[],"opened":-1.,"slip":false})

static func strike(safe,id: int,door: String):
	var c=safe.c; var data=c.model.data
	if door not in DOORS or data.stage!="morning" or not safe.operable(id,door,c.Reach.RANGE) or not safe.door_closed(door): return
	var bed=int(safe.profile(id).get("bed",-1))
	if not waiting(data,bed,safe.inside_room(c.game.players[id],bed),door): return
	var row=state(data.safe07,door); var now=float(data.total_time)
	if not listening(row,now) or (not row.taps.is_empty() and now-float(row.taps.back())<.13): return
	row.taps.append(now)
	safe.commit()

static func deliver(model,row: Dictionary) -> bool:
	if row.opened>=0 or row.slip or row.taps.is_empty() or float(model.data.total_time)<last(row.taps): return false
	row.slip=true
	model.fact("morning_echo","寝室 · 投递口","敲了 %d 下，门外多回了一下。门下送进第 13 张票：%s。"%[row.taps.size(),Replacement.label(model.data)])
	return true

static func opened(model,door: String):
	if model.data.stage!="morning" or not model.flag(door+"_open"): return
	if not model.data.safe07.get("knocks",{}).has(door) and not occupied(model.data,door): return
	var row=state(model.data.safe07,door)
	if row.opened>=0: return
	deliver(model,row)
	row.opened=float(model.data.total_time)
