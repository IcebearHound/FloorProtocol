extends RefCounted
## One street front; the host owns the lift, landing and injury.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Lift=preload("res://scripts/campaign/wind_lift.gd")
const PRELUDE=1.08
const GAP=4.81
const PEAK=2.58
const BREATHS=3
const LAST=PRELUDE+GAP*BREATHS+.51
const PROBE=.11
var front={}
var riders={}
var marked={}
var probing=0.
var waiting=0.
var sheet
var local_age=0.

static func available(c,p) -> bool:
	if not is_instance_valid(p) or p.downed or p.traversing or p.lift_riding or p.hidden or p.captured or p.restrained(): return false
	if p.dev_flying or p.dev_noclip or c.rides.riders.has(p.peer_id) or c.fence_vault.sessions.has(p.peer_id): return false
	return true

static func eligible(c,p) -> bool:
	if not available(c,p) or p.monitor: return false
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
	for p in riders.values():
		if is_instance_valid(p): Lift.release(p,p.wind_lift.foot,false)
	riders.clear()
	front={}
	marked.clear()
	probing=0.
	waiting=0.
	local_age=0.
	remove_visuals()

func remove_visuals():
	if is_instance_valid(sheet): sheet.retire()
	sheet=null

func watch(w,dt: float):
	var c=w.c
	for p in c.game.players.values():
		if not in_street(w,p): continue
		var destination=w.approach("hospital_trolley")
		if Ground.flat(destination-p.global_position).length()<9.: continue
		waiting+=dt
		if waiting<.73: return
		front={"t":0.,"eye":p.global_position,"bearing":heading(p),"gust":0,"open":[],"taken":[],"lifts":{}}
		w.Rules.publish_story_sms(c.model,"D3-02/siphon","社区气象台","雨滴开始上升时，龙卷会把人卷离地面。别去抓同伴，他也会往上掉。")
		c.model.data.revision=int(c.model.data.get("revision",0))+1
		c.sync_state(true)
		return
	waiting=0.

func gather(w,stamp: float):
	var c=w.c
	front.gust+=1
	# One person outdoors starts it for everyone. Even the roof over
	# another player limits the travel, not whether the wind reaches them.
	if front.gust==1:
		for who in c.shoulders.pairs.keys(): c.shoulders.finish(c,who)
		# Park both seats via the regular safe exits, never teleport a
		# trapped passenger back to a bike's distant point of departure.
		for id in c.rides.riders.keys(): c.rides.drop(id,false)
	for p in c.game.players.values():
		if not available(c,p): continue
		var id=p.peer_id
		if not p.local and not c.ready_peers.has(id): continue
		var owner=c.member_tokens.get(id,id)
		if marked.has(owner) or id in front.taken: continue
		c.furniture.release(id,false)
		var path=Lift.lane(p,stamp)
		if path.is_empty(): continue
		c.vitals.cancel(id)
		w.inputs.erase(id)
		marked[owner]=id
		front.lifts[id]=path
		riders[id]=p
		Lift.attach(w,p,path)
	if not riders.is_empty(): c.sync_state(true)

func carry(w,dt: float):
	var c=w.c
	var landed=[]
	var changed=false
	for id in riders.keys():
		var p=riders[id]
		if not is_instance_valid(p) or c.game.players.get(id)!=p:
			if is_instance_valid(p): Lift.release(p,p.wind_lift.foot,false)
			front.lifts.erase(id)
			riders.erase(id)
			changed=true
			continue
		var path=p.wind_lift
		var active=not p.downed and not p.captured and marked.get(c.member_tokens.get(id,id))==id
		var contact=active and Lift.sweep(p,front.t,dt)
		if active and not contact and front.t<path.at+Lift.END: continue
		Lift.release(p,p.position if contact else path.foot,contact)
		riders.erase(id)
		changed=true
		if contact:
			landed.append(p)
			front.taken.append(id)
		else: front.lifts.erase(id)
	if not landed.is_empty():
		# Store the result with the first injuries. Loading during the
		# remaining gusts must not start a second storm on top of them.
		var f=c.model.data.five_day
		if not f.world.has("updraft"):
			f.world.updraft="taken"
			w.Rules.evidence(c.model,"rain_backwards","社区气象台 · 无记录","鞋底离地的时候，街上忽然没了脚步声。我们摔下来的时候，雨还在往上落。")
			c.model.data.revision+=1
		c.vitals.wind_impact(landed)
	if changed: c.sync_state(true)

func tick(w,dt: float):
	var c=w.c
	if not c.game.authority or c.paused: return
	var f=c.model.data.five_day
	if f.event!="D3-02" or f.done.has("cargo") or f.failed or c.failure:
		if not front.is_empty() or waiting>0.: reset()
		return
	if front.is_empty() and f.world.has("updraft"): return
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
		# Retain each landing just long enough for its crown of spray.
		for id in front.taken:
			if front.lifts.has(id) and front.t-front.lifts[id].at>Lift.END+.7: front.lifts.erase(id)
		for p in c.game.players.values():
			if (riders.has(p.peer_id) or eligible(c,p)) and clear_above(c,p): front.open.append(p.peer_id)
	var stamp=PRELUDE+PEAK-Lift.RELEASE+GAP*front.gust
	if front.gust<BREATHS and front.t>=stamp: gather(w,stamp)
	if not riders.is_empty(): carry(w,dt)
	if front.t<LAST: return
	if not f.world.has("updraft"):
		f.world.updraft="grounded"
		w.Rules.evidence(c.model,"rain_backwards","社区气象台 · 无记录","三次吸气。雨点从脚边挣脱，飞回了天上。")
	reset()
	w.commit()

# Reconstruct the same path for the local guest and every bystander,
# including a peer who first sees the front partway through a lift.
func receive(w,row: Dictionary,positions: Dictionary):
	var c=w.c
	if c.failure or c.public.get("five_day",{}).get("event","")!="D3-02": row={}
	var paths=row.get("lifts",{})
	var landed=row.get("taken",[])
	for id in riders.keys():
		var p=riders[id]
		if is_instance_valid(p):
			if c.game.players.get(id)==p and paths.has(id) and id not in landed and not p.downed: continue
			Lift.release(p,positions[id][0] if positions.has(id) else p.wind_lift.foot,id in landed)
		riders.erase(id)
	if row.is_empty():
		local_age=0.
		return
	local_age=maxf(local_age,row.t)
	for id in paths:
		if id in landed: continue
		var p=c.game.players.get(id)
		if not is_instance_valid(p) or p.downed: continue
		if not riders.has(id):
			riders[id]=p
			Lift.attach(w,p,paths[id])
		Lift.follow(p,local_age)

func guest_tick(row: Dictionary,dt: float):
	if row.is_empty(): return
	local_age=clampf(local_age+dt,row.t,row.t+.14)
	for p in riders.values():
		if is_instance_valid(p): Lift.follow(p,local_age)

static func guide(row: Dictionary,p) -> Array:
	if row.is_empty() or not is_instance_valid(p) or p.downed: return []
	if not p.wind_lift.is_empty():
		if row.t-p.wind_lift.at>=Lift.RELEASE: return ["倒悬暴雨","风松手了。","准备着地"]
		return ["倒悬暴雨","双脚离地了。","龙卷正在把所有人往上拉"]
	if p.restrained(): return []
	if p.peer_id in row.taken: return ["倒悬暴雨","鞋底终于碰到了地面。","去医院门口"]
	if row.gust>=BREATHS: return ["风停了","云里还有一把伞。","去医院门口"]
	return ["倒悬暴雨","雨点在往天上飞！","龙卷来了，蹲下也躲不过"]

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
	if c.game.authority: local_age=row.t
	sheet.present(c,local_age,PRELUDE,GAP,BREATHS,LAST,row,dt)
