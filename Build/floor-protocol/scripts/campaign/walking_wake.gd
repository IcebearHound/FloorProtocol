extends RefCounted
## One shared crossing on the way to the depot. The first clear line
## spends it for the whole party, even if everyone stops to let it pass.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Street=preload("res://scripts/campaign/updraft.gd")
const View=preload("res://scripts/campaign/procession_view.gd")
const LEGACY_MAX_SEEN=4
const SAMPLE=1./15.
const STILL=.38
const DISSOLVE=.66
const STEP=1.02
const FINISH=6.38
const WALK_IN=3.25
const DESK_CLEARANCE=8.
const LANE=[0.,-1.67,1.67,-3.42,3.42]
# Network row per actor: feet, heading, start of dispersal (-1 while walking).
# Server-only motion history and contact checks never enter a save file.
var wave={}
var strides={}
var marked={}
var wait=0.
var accumulated=0.
var stage: View

func reset():
	wave={}
	strides.clear()
	marked.clear()
	wait=0.
	accumulated=0.
	remove_visuals()

func remove_visuals():
	if is_instance_valid(stage):
		stage.hide()
		stage.queue_free()
	stage=null

static func spent(f: Dictionary) -> bool:
	return f.get("world",{}).get("procession",{}).get("seen",0)>0

static func on_errand(f: Dictionary) -> bool:
	return f.event=="D4-02" and not f.failed and not f.done.has("pickup")

func present(w,row: Dictionary,delta: float):
	var f=w.c.public.five_day
	if not on_errand(f) or (row.is_empty() and spent(f)):
		if is_instance_valid(stage): remove_visuals()
		return
	# Dress the cast while the player is still at home. A late join builds
	# at the same bounded rate, following the host's clock, not a new rise.
	if not is_instance_valid(stage):
		stage=View.new()
		stage.hide()
		w.root.add_child(stage)
		stage.prepare()
	stage.fit_more(LANE.size() if row.is_empty() else row.line.size())
	if row.is_empty(): return
	stage.present(w.c,row,delta,self)

static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	var count=record.get("seen")
	return (count is int or count is float) and is_finite(count) and count>=1 and count<=LEGACY_MAX_SEEN and int(count)==count and record.get("claimed") is bool

func measure(c,dt: float):
	for id in strides.keys():
		if not c.game.players.has(id): strides.erase(id)
	for p in c.game.players.values():
		var id=p.peer_id
		if not Street.eligible(c,p):
			strides.erase(id)
			continue
		var here=p.global_position
		if not strides.has(id):
			strides[id]={"at":here,"direction":Vector3.ZERO,"still":STILL,"walked":0.}
			continue
		var record=strides[id]
		var movement=Ground.flat(here-record.at)
		var length=movement.length()
		if length>1.85 or absf(record.at.y-here.y)>.79:
			strides.erase(id)
			continue
		if length<.031:
			record.still+=dt
			continue
		var dir=movement/length
		var blend=1. if record.still>=STILL or dir.dot(record.direction)<.25 else .56
		record.direction=record.direction.lerp(dir,blend).normalized()
		record.at=here
		record.still=0.
		record.walked+=length

static func at_desk(c,point: Vector3) -> bool:
	var desk=c.targets.get("parcel_desk")
	return is_instance_valid(desk) and Ground.flat(point-desk.global_position).length_squared()<DESK_CLEARANCE*DESK_CLEARANCE

static func safe_start(c,point: Vector3,from: Vector3) -> bool:
	if not point.is_finite() or absf(point.y-from.y)>.42: return false
	for member in c.game.players.values():
		if member.global_position.distance_squared_to(point)<3.9*3.9: return false
	for height in [1.71,.69]:
		var offset=Vector3.UP*height
		if not c.game.clear_line(from+offset,point+offset): return false
	return true

func row_ahead(c,here: Vector3,dir: Vector3) -> Array:
	var side=dir.cross(Vector3.UP)
	for scale in [1.,.72]:
		var line=[]
		for j in LANE.size():
			var along=9.15+(.63 if j%2 else -.22)+.46*j
			var at=here+dir*along+side*LANE[j]*scale
			if at_desk(c,at): continue
			var spot=Ground.road(c,at)
			if not safe_start(c,spot,here): continue
			var heading=(-dir-side*LANE[j]*.055).normalized()
			line.append([spot,heading,-1.])
		if line.size()>=3: return line
	return []

# This encounter changes no stage. Publish its evidence immediately but
# let the campaign's serialized writer flush the snapshot off the walk tick.
func publish(c):
	c.model.data.revision=int(c.model.data.get("revision",0))+1
	if c.model.get_script()==c.State: c.model.save_hand()
	else: c.model.save_game()
	c.sync_state(true)

func cross(w):
	var c=w.c
	for id in strides:
		var record=strides[id]
		if record.walked<WALK_IN or record.still>.12: continue
		var p=c.game.players[id]
		if at_desk(c,p.global_position) or not Street.in_street(w,p,12.): continue
		var line=row_ahead(c,p.global_position,record.direction)
		if line.is_empty():
			wait=.28
			continue
		wave={"n":1,"t":0.,"way":record.direction,"line":line,"quiet":[],"taken":[]}
		c.model.data.five_day.world.procession={"seen":1,"claimed":false}
		w.Rules.publish_story_sms(c.model,"D4-02/opposite","04 号 · 叫号","前面有人替您排队。请停下脚步，等他们经过。")
		w.Rules.evidence(c.model,"fourth_queue","取件单 · 背面","有人把我的鞋印剪下来，贴在了队伍最前面。")
		publish(c)
		return

static func delay(index: int) -> float:
	return index*.107

static func pace(n: int,t: float) -> float:
	return smoothstep(.08,.57,t)*(2.76+.12*n+.39*sin(t*3.8+n))

func steer(c,at: Vector3,i: int) -> Vector3:
	var across=wave.way.cross(Vector3.UP)
	var turn=-wave.way
	var nearest=12.
	var sidestep=0.
	for id in strides:
		var d=Ground.flat(c.game.players[id].global_position-at)
		var ahead=d.dot(-wave.way)
		if ahead<-.4 or ahead>12.: continue
		var lateral=across.dot(d)
		if id in wave.quiet or id in wave.taken:
			# Split the line at a stationary shoulder, drawing even closer
			# as the last face passes. Never walk the camera through a skull.
			if ahead<3.3 and absf(lateral)<1.14:
				var side=-signf(lateral) if absf(lateral)>.084 else (1. if i%2 else -1.)
				sidestep+=side*(1.-smoothstep(.54,1.14,absf(lateral)))
		elif ahead>.06 and ahead<nearest and absf(lateral)<3.34:
			nearest=ahead
			turn=-wave.way+across*clampf(lateral/maxf(.94,ahead),-.46,.46)
	return (turn+across*sidestep).normalized()

func reach(c,row: Array) -> bool:
	for id in strides:
		if id in wave.quiet or id in wave.taken: continue
		var p=c.game.players[id]
		var delta=p.global_position-row[0]
		if absf(delta.y)>.65 or Ground.flat(delta).length_squared()>STEP*STEP or delta.dot(row[1])<-.18: continue
		if at_desk(c,p.global_position) or not Street.eligible(c,p) or not Street.clear_above(c,p): continue
		if not c.game.clear_line(row[0]+Vector3.UP*1.45,p.global_position+Vector3.UP*1.24): continue
		var owner=c.member_tokens.get(id,id)
		if marked.has(owner): continue
		if c.vitals.procession_contact(p):
			marked[owner]=true
			wave.taken.append(id)
			c.model.data.five_day.world.procession.claimed=true
			return true
	return false

func advance(c,dt: float) -> bool:
	wave.t+=dt
	wave.quiet=[]
	# Rebind immunity on reconnect; only live peer IDs travel over the wire.
	var before=marked.size()
	if before>0:
		wave.taken=[]
		for id in c.game.players:
			if marked.has(c.member_tokens.get(id,id)): wave.taken.append(id)
	for id in strides:
		if strides[id].still>=STILL: wave.quiet.append(id)
	var alive=false
	for i in wave.line.size():
		var row=wave.line[i]
		if row[2]>=0.:
			if wave.t<row[2]+DISSOLVE: alive=true
			continue
		alive=true
		var t=wave.t-delay(i)
		if t<.73: continue
		if t>=FINISH:
			row[2]=wave.t
			continue
		var from=row[0]
		var dir=row[1].lerp(steer(c,from,i),1.-exp(-dt*6.35)).normalized()
		var at=Ground.floor_at(c,from+dir*dt*pace(wave.n,t-.73))
		if not at.is_finite() or absf(at.y-from.y)>.24 or not c.residential_space.valid_motion(c,from+Vector3.UP*.017,at+Vector3.UP*.017) or not c.game.clear_line(at+Vector3.UP*.19,at+Vector3.UP*3.5):
			row[2]=wave.t
			continue
		row[0]=at
		row[1]=dir
		if t>1.17 and reach(c,row): row[2]=wave.t
	if marked.size()>before: publish(c)
	return alive

func tick(w,delta: float):
	var f=w.c.model.data.five_day
	if not on_errand(f) or not f.done.has("route"):
		if not wave.is_empty() or not strides.is_empty() or not marked.is_empty(): reset()
		return
	if wave.is_empty() and spent(f): return
	accumulated+=delta
	if accumulated<SAMPLE: return
	var dt=accumulated
	accumulated=0.
	measure(w.c,dt)
	if wave.is_empty():
		wait-=dt
		if wait<=0.: cross(w)
		return
	if advance(w.c,dt): return
	reset()
	var words="他们从我身边经过。鞋底全是干的。" if not f.world.procession.claimed else "队尾那张号牌上，多了一个湿手印。指纹和我的一模一样。"
	w.Rules.evidence(w.c.model,"queue_ends","04 号 · 已过号",words)
	publish(w.c)

static func guide(row: Dictionary,p) -> Array:
	if row.is_empty() or not is_instance_valid(p) or p.downed or p.restrained(): return []
	var nearby=false
	for item in row.line:
		if item[2]<0. and item[0].distance_squared_to(p.global_position)<16.*16. and row.way.dot(item[0]-p.global_position)>-1.45: nearby=true
	if not nearby: return []
	var title="逆行队列"
	if p.peer_id in row.taken: return [title,"它们拿走了你的号。","从队伍旁边走过去"]
	if p.peer_id in row.quiet: return [title,"它们开始给你让路了。","别动，等最后一个经过"]
	return [title,"它们只拦走动的人。","停下脚步，或从侧面绕开"]
