extends RefCounted
## A short pressure front, shared by the whole street. The warning and
## shock are clocked by the host, never by particles, framerate or audio.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const PRELUDE=1.08
const GAP=4.81
const PEAK=2.58
const BREATHS=3
const LAST=PRELUDE+GAP*BREATHS+.51
const PROBE=.11
var front={}
var exposed={}
var low={}
var marked={}
var probing=0.
var waiting=0.
var touched=0
var sheet
var local_age=0.

static func eligible(c,p) -> bool:
	if not is_instance_valid(p) or p.downed or p.traversing or p.lift_riding or p.hidden or p.captured or p.monitor or p.restrained(): return false
	if p.dev_flying or p.dev_noclip or c.rides.riders.has(p.peer_id) or c.fence_vault.sessions.has(p.peer_id): return false
	var altitude=p.global_position.y-c.ORIGIN.y
	return altitude>-.69 and altitude<1.35

static func clear_above(c,p) -> bool:
	var from=p.global_position+Vector3.UP*1.17
	return c.game.clear_line(from,from+Vector3.UP*16.)

static func in_street(w,p,margin: float=11.) -> bool:
	if not eligible(w.c,p): return false
	var c=w.c
	if Ground.flat(p.global_position-w.approach("home_door")).length_squared()<margin*margin: return false
	if c.residential_space.inside_home(c,p.global_position): return false
	return clear_above(c,p)

static func heading(p) -> Vector3:
	var dir=Ground.flat(p.velocity)
	if dir.length_squared()<.36: dir=Ground.flat(Ground.forward(p))
	return dir.normalized() if dir.length_squared()>.0001 else Vector3.FORWARD

func reset():
	front={}
	exposed.clear()
	marked.clear()
	low.clear()
	probing=0.
	waiting=0.
	touched=0
	remove_visuals()

func remove_visuals():
	if is_instance_valid(sheet):
		sheet.retire()
	sheet=null
	local_age=0.

func watch(w,dt: float):
	var c=w.c
	for p in c.game.players.values():
		if not in_street(w,p): continue
		var destination=w.approach("hospital_trolley")
		if Ground.flat(destination-p.global_position).length()<9.: continue
		waiting+=dt
		if waiting<.73: return
		front={"t":0.,"eye":p.global_position,"bearing":heading(p),"gust":0,"open":[],"taken":[]}
		w.Rules.publish_story_sms(c.model,"D3-02/siphon","社区气象台","水不往下走的时候，蹲下，或者进屋。别撑伞。")
		c.model.data.revision=int(c.model.data.get("revision",0))+1
		c.sync_state(true)
		return
	waiting=0.

func strike(c):
	for p in c.game.players.values():
		var id=p.peer_id
		if not eligible(c,p) or marked.has(id) or p.crouching or not clear_above(c,p): continue
		# No shock through a roof, on a just-joined body, an eave crossing
		# or a crouch released during the last fraction of the warning.
		if float(exposed.get(id,0.))<1.28 or float(low.get(id,0.))>0.: continue
		if c.vitals.damage(p,minf(11.,maxf(0.,p.health-1.)),"",{"kind":"mist"}):
			marked[id]=true
			front.taken.append(id)
			touched+=1
	front.gust+=1

func tick(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	if f.event!="D3-02" or f.done.has("cargo") or f.failed:
		if not front.is_empty() or waiting>0.: reset()
		return
	if f.world.has("updraft"): return
	probing-=dt
	if front.is_empty():
		if probing<=0.:
			probing=PROBE
			watch(w,PROBE)
		return
	front.t+=dt
	if probing<=0.:
		probing=PROBE
		front.open=[]
		for p in c.game.players.values():
			var id=p.peer_id
			if eligible(c,p) and clear_above(c,p):
				front.open.append(id)
				exposed[id]=float(exposed.get(id,0.))+PROBE
			else: exposed.erase(id)
	for id in c.game.players:
		low[id]=.21 if c.game.players[id].crouching else maxf(0.,low.get(id,0.)-dt)
	if front.gust<BREATHS and front.t>=PRELUDE+PEAK+GAP*front.gust: strike(c)
	if front.t<LAST: return
	f.world["updraft"]="taken" if touched else "grounded"
	var line="有人没来得及低头，风从他的嘴里吹了出来。" if touched else "三次吸气。我们蹲在地上，雨点从脚边挣脱，飞回了天上。"
	w.Rules.evidence(c.model,"rain_backwards","社区气象台 · 无记录",line)
	reset()
	w.commit()

static func guide(row: Dictionary,p) -> Array:
	if row.is_empty() or not is_instance_valid(p) or p.downed or p.restrained(): return []
	var n=mini(int(row.gust)+1,BREATHS)
	if p.peer_id in row.taken: return ["雨在倒流","它已经借走了你的一口气。","等风停，或去医院"]
	if row.gust>=BREATHS: return ["风停了","云里还有一把伞。","去医院门口"]
	if p.peer_id not in row.open: return ["倒悬暴雨","屋檐挡住了吸力。","留在遮挡下，或蹲低穿过雨幕"]
	if p.crouching: return ["倒悬暴雨  %d / 3"%n,"风正从头顶掠过。","保持蹲姿，等吸气结束"]
	return ["倒悬暴雨  %d / 3"%n,"雨点在往天上飞！","蹲下（Ctrl）或躲到屋檐下"]

func present(w,row: Dictionary,dt: float):
	if row.is_empty():
		if is_instance_valid(sheet): remove_visuals()
		return
	var c=w.c
	if not is_instance_valid(c.game.local_player): return
	if not is_instance_valid(sheet):
		sheet=preload("res://scripts/campaign/rain_in_reverse.gd").new()
		w.root.add_child(sheet)
		sheet.mount(c,row)
		local_age=row.t
	local_age=float(row.t) if c.game.authority else clampf(local_age+dt,row.t,row.t+.14)
	sheet.present(c,local_age,PRELUDE,GAP,BREATHS,LAST,c.game.local_player.peer_id in row.open,dt)
