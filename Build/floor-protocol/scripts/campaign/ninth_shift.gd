extends RefCounted
## Spare clock 09. No request takes the player's word for how long they
## held the spring. Hold and release are both resolved on the host, with
## the same aim, range and ownership checks as the fuse presses.
const Aim=preload("res://scripts/campaign/physical_items.gd")
const Pair=preload("res://scripts/campaign/double_entry.gd")
const PRESS=["order_console_0","order_console_1","order_console_2","order_console_3","order_console_4"]
const NOTES=["order_note_0","order_note_1","order_note_2","order_note_3","order_note_4","order_note_5"]
const BEAT=.40
const NINTH=8.*BEAT
const LIMIT=NINTH+1.65
const RANGE=2.39

static func armed(s: Dictionary) -> bool:
	return Pair.active(s) and s.has("spare_09") and not s.spare_09.has("spent")

static func used(s: Dictionary) -> bool:
	return Pair.active(s) and s.has("spare_09") and s.spare_09.has("spent")

static func cooling(s: Dictionary) -> float:
	return maxf(0.,float(s.get("missed_09",0.))-s.elapsed)

static func offered(s: Dictionary) -> bool:
	return Pair.active(s) and s.power_done and not s.has("spare_09") and not s.get("elevator_called",false)

static func nearest(g,p,selected: String) -> String:
	if not offered(g.state): return ""
	if selected in PRESS and g.world.targets.has(selected): return selected
	var best=INF; var result=""
	for key in PRESS:
		if not g.world.targets.has(key): continue
		var dist=p.position.distance_squared_to(g.world.targets[key].position)
		if dist>=best: continue
		best=dist; result=key
	return result

static func stamps(seconds: float) -> int:
	return 0 if seconds<=0. else mini(9,1+floori(seconds/BEAT))

static func reset(p):
	p.hold_progress=0.
	p.hold_key=""

static func facing(g,p,key: String) -> bool:
	if not g._near(p,key,RANGE): return false
	var origin=g.world.targets[key].position
	var offset=Vector3(p.position.x-origin.x,0,p.position.z-origin.z)
	var front=g.orders.labels[key].global_basis.z.normalized()
	return offset.dot(front)>maxf(.24,.45*offset.length()) and Aim.aimed(p,g.world.targets[key].area,RANGE+.18)

static func permitted(g,p,key: String) -> bool:
	if not offered(g.state) or cooling(g.state)>0. or p.station_latched: return false
	if p.focus_blocked or not g.campaign.survival.usable(p): return false
	if g.state.get("grip",{}).get(p.peer_id,0.)>0.: return false
	return facing(g,p,key)

static func step(g,p,delta: float) -> bool:
	var s=g.state
	if not Pair.active(s) or g.subway.active(): return false
	var key=p.task_target
	if key not in PRESS:
		if p.hold_key in PRESS: reset(p)
		return false
	if not p.task_hold and p.hold_key!=key: return false
	if not permitted(g,p,key):
		reset(p)
		return true
	if p.hold_key!=key:
		p.hold_key=key; p.hold_progress=0.
	if p.task_hold:
		p.hold_progress+=delta
		if p.hold_progress>=LIMIT:
			reset(p)
			p.station_latched=true
			s["missed_09"]=s.elapsed+4.
			g.director.add_pressure(2.)
			g.broadcast_sound("drawer_catch",g.world.targets[key].position)
			g.notify_player(p.peer_id,"它替你答了。等灯复位，九号一亮就松手。",3.7)
		return true
	var elapsed=p.hold_progress
	reset(p)
	if elapsed<NINTH:
		if elapsed>.43: g.notify_player(p.peer_id,"松早了。等第九盏灯亮。",1.6)
		return true
	if elapsed>=LIMIT: return true
	# This receipt belongs to the shift, not to the peer who signed it.
	# A simultaneous second release, reconnect or restore cannot rearm it.
	s["spare_09"]={"at":s.elapsed,"station":key,"signed":p.name_tag}
	s.erase("missed_09")
	g.broadcast_sound("foil_press",g.world.targets[key].position)
	g.log_event("九号替班",p.name_tag)
	g.task_complete("签下九号替班单",p.peer_id)
	g.campaign.facility_story.checkpoint()
	return true

static func substitute(g,p) -> bool:
	# Called only where an uninterrupted grip would begin an execution.
	# Being watched, standing behind a wall or breaking free costs nothing.
	var s=g.state
	if not armed(s): return false
	s.spare_09["spent"]=s.elapsed
	s.spare_09["taken"]=p.name_tag
	s.mimic_active=false
	s.mimic_repel_until=s.elapsed+9.
	s.grip.clear()
	g.broadcast_sound("spindle_return",s.mimic)
	g.log_event("九号签退",p.name_tag)
	g.campaign.facility_story.checkpoint()
	return true
