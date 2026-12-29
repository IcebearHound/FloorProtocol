extends "res://scripts/campaign/guest_stage.gd"
## Wait for a *real* reading session of the old plan. The owner sees the
## inside of a tiny room. A partner facing them gets a view from the street.
const House=preload("res://scripts/campaign/folded_house.gd")
const SPAN=23.
const STRIDE=.62
var owner_body
var signer=""
var watchers={}
var miniature
var first=-1.
var last_step=0
var finished=false
var passer_body

static func active(f) -> bool:
	return f.done.has("folder") and f.items.get("blueprint",false) and not f.done.has("lock")

static func axes(p) -> Basis:
	return Basis(Vector3.UP,p.yaw)

static func page(p) -> Vector3:
	return eye(p)+axes(p)*Vector3(.0,-.514,-.466)

static func reading(w,p) -> bool:
	var session=w.underground.focus_sessions.get(p.peer_id,{})
	return not session.is_empty() and w.c.member_tokens.get(p.peer_id,"")==session.token and w.c.model.data.total_time-session.at<=.65

func release():
	shared={}
	watchers.clear()
	owner_body=null
	passer_body=null
	signer=""

func unfolded(w,now: float):
	var c=w.c
	for p in c.game.players.values():
		if not present_body(p) or not reading(w,p): continue
		var key=c.member_tokens.get(p.peer_id,"")
		if key.is_empty() or float(w.underground.state().route_read.get(key,0.))<1.25: continue
		signer=key
		owner_body=p
		shared={"holder":p.peer_id,"at":now,"open":-1.,"step":0.,"escape":-1.,"passer":0}
		break

func tick(w,dt: float):
	var c=w.c
	var now=float(c.model.data.five_day.event_seconds)
	if shared.is_empty():
		if not finished and not c.model.has_fact("five_scale_room"): unfolded(w,now)
		return
	var owner_id=shared.holder
	if not is_instance_valid(owner_body) or c.game.players.get(owner_id)!=owner_body or c.member_tokens.get(owner_id)!=signer or not Items.live(owner_body) or owner_body.restrained():
		release()
		return
	if shared.open<0.:
		if not reading(w,owner_body): shared.open=now
		return
	if now-shared.open>SPAN or shared.escape>=0. and now-shared.escape>3.43:
		release()
		return
	if shared.escape>=0.:
		if not is_instance_valid(passer_body) or c.game.players.get(shared.passer)!=passer_body or not Items.live(passer_body):
			release()
		return
	if reading(w,owner_body):
		release()
		return
	var visible=[]
	var goal=page(owner_body)+Vector3.UP*.11
	var advance=0.
	var leader=0
	for p in c.game.players.values():
		if not present_body(p) or p.perch.active() or reading(w,p): continue
		if p!=owner_body and (p.global_position-owner_body.global_position).dot(axes(owner_body).z)>-.53: continue
		if not sees(c,p,goal,3.42,.858 if p==owner_body else .925): continue
		var id=p.peer_id
		visible.append(id)
		var previous=watchers.get(id,{})
		if previous.is_empty() or previous.body!=p:
			watchers[id]={"body":p,"feet":p.global_position,"span":0.}
			continue
		var delta=p.global_position-previous.feet
		previous.feet=p.global_position
		var step=delta.dot(axes(p).z)
		# Neither teleporting past the case nor standing on the spot can
		# substitute for walking backwards while watching the paper person.
		if delta.length()>.05+dt*5.8: previous.span=0.
		else: previous.span=clampf(previous.span+step,0.,STRIDE)
		if previous.span>advance:
			advance=previous.span
			leader=id
	for id in watchers.keys():
		if id not in visible: watchers.erase(id)
	shared.step=snappedf(advance/STRIDE,.01)
	if advance<STRIDE: return
	shared.escape=now
	shared.passer=leader
	passer_body=c.game.players[leader]
	finished=true
	var words="我退了一步。纸屋里那个人还在朝我走。" if leader==owner_id else "同伴倒着走，屋里的人往前走。门从我胸口打开，另一个人从背面迈了出来。"
	remember(w,"scale_room","蓝色文件夹 · 一比十","合上图纸，手上多了一间 101。"+words)

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	var reader=c.game.players.get(s.holder)
	if not is_instance_valid(reader) or not present_body(p) or s.escape>=0.: return []
	if s.open<0. or float(c.public.five_day.event_seconds)-s.open>13.: return []
	if p==reader:
		if p.pitch>-.34: return ["一比十","图纸合上了，手里的房子还开着。","低头看看"]
		return ["一比十","屋里那个人在学你走路。","看着它，往后退一步"]
	if sees(c,p,page(reader)+Vector3.UP*.11,3.43,.78):
		return ["一比十","他手里托着一间 101。","对着小门倒退一步"]
	return []

func sample(w,s: Dictionary,_dt: float):
	var c=w.c
	var reader=c.game.players.get(s.holder)
	var p=c.game.local_player
	if not is_instance_valid(reader) or not is_instance_valid(p) or s.open<0.:
		hide()
		return
	var elapsed=time-s.open
	var back=time-s.escape if s.escape>=0. else -1.
	var inward=p==reader
	if not is_instance_valid(miniature):
		miniature=House.new()
		add_child(miniature)
		miniature.layout()
	if first!=s.at:
		first=s.at
		last_step=0
		if elapsed<.37: c.game.sound.spatial("other_fold",page(reader),-21.)
	var drag=floori(s.step*3.1)
	if drag>last_step:
		last_step=drag
		c.game.sound.spatial("other_patter",page(reader),-25.+drag)
	if s.escape>=0. and last_step<4:
		last_step=4
		if back<.54: c.game.sound.spatial("other_latch",page(reader),-18.)
	var base=axes(reader)
	var here=page(reader)
	if inward and is_instance_valid(p.camera):
		here+=p.camera.global_position-eye(p)
		if p.inventory.equipped=="blueprint": here-=base.x*.084
	var amount=smoothstep(.0,1.09,elapsed)*(1.-smoothstep(SPAN-.54,SPAN,elapsed))*(1.-smoothstep(2.25,3.4,back))
	var see=c.game.clear_line(eye(reader),here+Vector3.UP*.104)
	if not see or (inward and (not p.camera.current or p.monitor or c.game.ui_block)):
		hide()
		return
	var lean=.035*sin(elapsed*2.4)
	var tilt=-.136-.026*sin(elapsed*3.1)
	global_transform=Transform3D(base*Basis.from_euler(Vector3(tilt,lean,lean*.41)),here)
	miniature.turn(elapsed,amount,s.step,back,inward)
	if back>1. and back<2.2:
		var witness=c.game.players.get(s.passer)
		if not present_body(witness): return
		var face=p.camera.global_position if witness==p and is_instance_valid(p.camera) else eye(witness)
		if c.game.clear_line(here+Vector3.UP*.124,face):
			miniature.step_out(face,witness!=reader,back)
