extends RefCounted
## Every identity consents. A watcher stays mobile while others rest, then rotates.
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var poses={}
var overlay: CanvasLayer
var display
var threshold
var hid_hud=false
func sleeping() -> bool:
	return not poses.is_empty() and care!=null and is_instance_valid(care.c.game.local_player) and poses.has(care.c.game.local_player.peer_id)

func setup(owner):
	_care=weakref(owner)
	overlay=CanvasLayer.new(); overlay.layer=15; care.w.root.add_child(overlay)
	display=preload("res://scripts/campaign/night_watch.gd").new()
	overlay.add_child(display)
	threshold=preload("res://scripts/campaign/bath_threshold.gd").new()
	care.w.root.add_child(threshold)
	overlay.hide()
func state() -> Dictionary: return care.state().get("rotation",{})
func initialize():
	if care.state().is_empty(): return
	if not care.state().has("rotation"):
		care.state()["rotation"]={"members":{},"watchers":[],"elapsed":0.0,"active":false,"finished":false,"waiting":[]}
	refresh_live()
func refresh_live():
	var s=state(); s["live"]={}
	for id in care.c.game.players:
		var token=str(care.c.member_tokens.get(id,""))
		if token.length()==64: s.live[token]=int(id)
func here(id: int) -> bool:
	var p=care.c.game.players.get(id)
	return is_instance_valid(p) and not p.downed and not p.traversing and not p.hidden and care.c.Layout.in_bathroom(care.c,p.global_position)
func id_for(token: String) -> int:
	for id in care.c.game.players:
		if care.c.member_tokens.get(id,"!")==token: return int(id)
	return 0
func request(id: int,ready: bool):
	if care.c.model.data.five_day.event!="D5-07" or not here(id): return
	initialize(); var s=state(); var token=str(care.c.member_tokens.get(id,""))
	if token.is_empty() or s.finished: return
	if ready and s.active and s.members.get(token,{}).get("ready",false): return
	if not ready:
		if not s.members.get(token,{}).get("ready",false): return
		s.members[token].ready=false; s.erase("line_waiting")
		s.active=false; s.elapsed=0.0; care.c.model.data.five_day.holds.erase("rest"); care.w.commit(); return
	var why=care.minimum_rest()
	if not why.is_empty(): care.c.send_message(id,why); return
	for peer in care.c.game.players:
		var member=str(care.c.member_tokens.get(peer,"")); var p=care.c.game.players[peer]; var at=p.position-care.c.ORIGIN
		if not s.members.has(member): s.members[member]={"ready":false,"position":[at.x,at.y,at.z]}
	s.members[token].ready=true
	var at=care.c.game.players[id].position-care.c.ORIGIN; s.members[token].position=[at.x,at.y,at.z]
	if s.members.keys().all(func(member): return s.members[member].ready and here(id_for(member))):
		var ordered=s.members.keys(); ordered.sort(); var patient=care.c.model.data.five_day.injury.token
		# The treated patient rests first. With two people they briefly take
		# the second watch; larger groups can keep the patient resting throughout.
		ordered.erase(patient); ordered.append(patient)
		# at_receiver() deliberately closes the line during an active shift.
		# Sample the actual powered receiver only once the whole team agrees.
		s["line_waiting"]=care.w.refuge_radio.ringing(care.c.model.data)
		s.watchers=ordered.slice(0,mini(2,ordered.size())); s.active=true; s.waiting=[]
	care.w.commit()
func watcher(s: Dictionary) -> String:
	if s.get("watchers",[]).is_empty(): return ""
	return str(s.watchers[mini(s.watchers.size()-1,0 if float(s.elapsed)<4 else 1)])
func tick(delta: float):
	if care.c.model.data.five_day.event!="D5-07": return
	initialize(); var s=state()
	if not s.active: return
	s.waiting=[]
	for token in s.members:
		var id=id_for(token)
		if not here(id): s.waiting.append(token)
	# New identities are never silently covered by another person's consent.
	for id in care.c.game.players:
		var token=str(care.c.member_tokens.get(id,""))
		if not s.members.has(token):
			s.erase("line_waiting"); s.active=false; s.elapsed=0.0; care.c.send_message(0,"新队员到场，请在卫生间重新确认轮班。"); return
	if not s.waiting.is_empty() or not care.minimum_rest().is_empty(): return
	s.elapsed=minf(8,float(s.elapsed)+clampf(delta,0,.25))
	if s.elapsed<8: return
	s.finished=true; s.active=false
	var id=id_for(watcher(s))
	if not here(id): s.finished=false; s.active=true; return
	var who={"id":id,"online":care.c.game.players.keys(),"station":"bath","all_here":true,"token":care.c.member_tokens[id]}
	care.c.model.data.five_day.holds.rest={"actor":id,"station":"bath","progress":8.0}
	care.w.finish_task("D5-07","rest",who)
func ready_here(s: Dictionary) -> bool:
	var token=Identity.token(care.c,care.c.game.local_player.peer_id)
	return s.get("members",{}).get(token,{}).get("ready",false)

static func missing(s: Dictionary) -> String:
	if not s.get("consumed",false): return "先包扎好伤口"
	if s.get("record",{}).is_empty(): return "先填好伤情卡"
	if not s.get("lamp_fixed",false): return "先把手电夹好"
	if float(s.get("light_seconds",0))<=0: return "给手电换电池"
	if not s.get("comfort",false): return "先让伤者坐稳或喝水"
	return ""

func hint() -> String:
	var s=care.c.public.five_day.world.get("medical_care",{}).get("rotation",{})
	if care.c.public.five_day.event!="D5-07": return ""
	if s.get("active",false): return ""
	if ready_here(s): return "[ 空格 ] 取消轮班"
	var f=care.c.public.five_day
	var blocker=missing(f.world.get("medical_care",{}))
	if not blocker.is_empty(): return blocker
	return "[ E ] 靠墙歇到天亮" if care.c.game.players.size()==1 else "[ E ] 准备轮班"

func watch_goal(s: Dictionary) -> Dictionary:
	if s.get("active",false): return {"key":"","title":"守住卫生间内门"}
	var members=s.get("members",{})
	var total=maxi(members.size(),care.c.game.players.size())
	if total<=1: return {"key":"bath","title":"靠墙歇到天亮"}
	var ready=members.values().filter(func(row): return row.ready).size()
	var mine=ready_here(s)
	var task="等同伴准备" if mine else "到墙边轮班守夜"
	return {"key":"" if mine else "bath","title":"%s  %d / %d"%[task,ready,total]}

func input(event: InputEvent) -> bool:
	if care.c.public.five_day.event!="D5-07" or not event is InputEventKey or not event.pressed or event.echo or (event.physical_keycode if event.physical_keycode else event.keycode) not in [KEY_SPACE,KEY_ESCAPE]: return false
	var s=care.c.public.five_day.world.get("medical_care",{}).get("rotation",{})
	if not ready_here(s): return false
	care.c.request("five_medical","rest_cancel",""); return true
func pose(p) -> bool:
	if care==null or care.c==null: return false
	var f=care.c.public.get("five_day",{}); var s=f.get("world",{}).get("medical_care",{}).get("rotation",{})
	if f.get("event","")!="D5-07" or not s.get("active",false): release(p); return false
	var token=""
	for member in s.members:
		if int(s.get("live",{}).get(member,0))==p.peer_id: token=member; break
	if token.is_empty() or (s.members.size()>1 and token==watcher(s)): release(p); return false
	if not poses.has(p.peer_id): poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY}
	var at=s.members[token].position; p.position=care.c.ORIGIN+Vector3(at[0],at[1],at[2]); p.velocity=Vector3.ZERO; p.avatar.locomotion="seated"; p.avatar.moving=false
	if p.local:
		p.camera.position=Vector3(0,1.04,0); p.arm_motion.conceal()
		if is_instance_valid(p.lamp): p.lamp.hide()
		var door=care.c.door_pivot("bath_door")
		if is_instance_valid(door): p.camera.look_at(door.to_global(Vector3(.47,.075,-.064)))
	return true
func release(p):
	if not poses.has(p.peer_id): return
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	if p.local: p.camera.transform=old.camera
	poses.erase(p.peer_id)
func cover_hud(covered: bool):
	if covered==hid_hud: return
	if not is_instance_valid(care.c.ui): return
	if covered and not care.c.ui.visible: return
	hid_hud=covered
	care.c.ui.visible=not covered

func showing_clock() -> bool:
	return is_instance_valid(overlay) and overlay.visible

func suspend():
	if not is_instance_valid(overlay) or not is_instance_valid(threshold) or not threshold.visible: return
	overlay.hide()
	cover_hud(false)
	threshold.pause(true)
	care.w.media.drip.stream_paused=true

func visuals():
	if not is_instance_valid(overlay): return
	var f=care.c.public.five_day; var s=f.world.get("medical_care",{}).get("rotation",{})
	overlay.visible=f.event=="D5-07" and s.get("active",false)
	if not overlay.visible:
		cover_hud(false)
		if threshold.visible: threshold.finish()
		for p in care.c.game.players.values(): release(p)
		return
	var p=care.c.game.local_player; var asleep=pose(p)
	var progress=clampf(float(s.elapsed)/8.,0,1)
	var solo=s.members.size()==1
	var unbroken=solo or not s.watchers.has(Identity.token(care.c,p.peer_id))
	var phase=progress if unbroken else fmod(progress*2,1.)
	var stall=""
	if not s.waiting.is_empty(): stall="等同伴回来。"
	elif not f.world.medical_care.lamp_fixed or f.world.medical_care.light_seconds<=0: stall="灯灭了，起身去看看。"
	var blocked=care.c.panel.visible or care.c.game.ui_block
	overlay.visible=not blocked
	cover_hud(asleep and not blocked)
	var peek=asleep and not blocked and care.c.game.pointer.gameplay() and Input.is_physical_key_pressed(KEY_F)
	display.sync(progress,phase,solo,asleep,stall,peek)
	threshold.sync(care.c.door_pivot("bath_door"),float(s.elapsed),not stall.is_empty())
	for member in care.c.game.players.values():
		if member!=p: pose(member)
func restore():
	if care and care.c:
		for p in care.c.game.players.values(): release(p)
	if hid_hud: cover_hud(false)
	if is_instance_valid(threshold): threshold.finish()
	poses={}; overlay=null; display=null; threshold=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("members") is Dictionary or not s.get("watchers") is Array or not s.get("waiting") is Array or not s.get("active") is bool or not s.get("finished") is bool: return false
	if not s.get("line_waiting",false) is bool: return false
	var n=s.get("elapsed")
	if not (n is int or n is float) or not is_finite(float(n)) or n<0 or n>8 or s.members.size()>64: return false
	if s.finished and (s.active or n!=8): return false
	if s.has("live"):
		if not s.live is Dictionary or s.live.size()>64: return false
		for token in s.live:
			var id=s.live[token]
			if not token is String or token.length()!=64 or not (id is int or id is float) or not is_finite(float(id)) or id<=0 or id!=floor(id): return false
	for token in s.members:
		var row=s.members[token]
		if not token is String or token.length()!=64 or not row is Dictionary or not row.get("ready") is bool or not row.get("position") is Array or row.position.size()!=3: return false
		for v in row.position:
			if not (v is int or v is float) or not is_finite(float(v)) or absf(v)>2000: return false
	for token in s.watchers+s.waiting:
		if not token is String or not s.members.has(token): return false
	if s.active and (s.watchers.is_empty() or s.watchers.size()>2 or s.members.values().any(func(row): return not row.ready)): return false
	return true
