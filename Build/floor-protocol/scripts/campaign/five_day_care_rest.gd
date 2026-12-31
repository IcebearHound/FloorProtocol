extends RefCounted
## Every identity consents. A watcher stays mobile while others rest, then rotates.
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
const Mat=preload("res://scripts/campaign/bedside_mat.gd")
const Rest=preload("res://scripts/campaign/rest_motion.gd")
const PadMotion=preload("res://scripts/pad_motion.gd")
const SIT=.92
const STAND=.66
var pad: Node3D
var original={}
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var poses={}
var overlay: CanvasLayer
var display
var threshold
var hid_hud=false
func holding() -> bool:
	return not poses.is_empty() and care!=null and is_instance_valid(care.c.game.local_player) and poses.has(care.c.game.local_player.peer_id)

func sleeping() -> bool:
	return holding() and poses[care.c.game.local_player.peer_id].night

func fit(shaft: Vector3,blanket: Node3D):
	pad=Mat.new().unfold(care.w.root,shaft,blanket)

func set_pad(active: bool):
	if not is_instance_valid(pad) or pad.visible==active: return
	pad.visible=active
	var area=care.c.targets.get("bath")
	if not is_instance_valid(area): return
	if active:
		# Do not resize a shared shape from the packed residential scene.
		var hit=area.get_child(0)
		original={"at":area.transform,"shape":hit.shape,"title":area.get_meta("title"),"approach":area.get_meta("approach")}
		hit.shape=BoxShape3D.new()
		hit.shape.size=Vector3(.46,.70,.65)
		area.global_position=pad.to_global(Vector3(0,.36,.235))
		area.set_meta("title","内门旁的靠墙坐垫")
		area.set_meta("approach",area.get_parent().to_local(pad.to_global(Vector3(0,.09,.93))))
	elif not original.is_empty():
		area.transform=original.at; area.get_child(0).shape=original.shape
		area.set_meta("title",original.title); area.set_meta("approach",original.approach)
		original.clear()

func at_pad(p) -> bool:
	if not is_instance_valid(p) or not is_instance_valid(pad): return false
	var at=pad.to_local(p.global_position)
	# The patient steps back from this clear strip, never across the washer,
	# stock case or through the closed door.
	return absf(at.x)<.81 and absf(at.y)<.19 and at.z>.13 and at.z<1.32

func seated(id: int) -> bool:
	return poses.has(id) and poses[id].phase>=.88 and not poses[id].rising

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
	if ready and (s.active or s.members.get(token,{}).get("ready",false)): return
	if not ready:
		if not s.members.get(token,{}).get("ready",false): return
		s.members[token].ready=false; s.erase("line_waiting")
		s.active=false; s.elapsed=0.0; care.c.model.data.five_day.holds.erase("rest"); care.w.commit(); return
	var why=care.minimum_rest()
	if not why.is_empty(): care.c.send_message(id,why); return
	var patient_id=care.injured_id()
	if id==patient_id and not at_pad(care.c.game.players[id]):
		care.c.send_message(id,"靠近内门旁的蓝色坐垫。"); return
	for peer in care.c.game.players:
		var member=str(care.c.member_tokens.get(peer,"")); var p=care.c.game.players[peer]; var at=p.position-care.c.ORIGIN
		if not s.members.has(member): s.members[member]={"ready":false,"position":[at.x,at.y,at.z]}
	if patient_id and not at_pad(care.c.game.players[patient_id]):
		s.members[care.c.member_tokens[patient_id]].ready=false
	s.members[token].ready=true
	var at=care.c.game.players[id].position-care.c.ORIGIN; s.members[token].position=[at.x,at.y,at.z]
	if s.members.keys().all(func(member): return s.members[member].ready and here(id_for(member))):
		# Consent is not a teleport. Anyone who moved while waiting rests
		# where they are now; the patient gets the one padded place.
		for peer in care.c.game.players:
			var start=care.c.game.players[peer].position-care.c.ORIGIN
			if poses.has(peer): start=poses[peer].motion.start-care.c.ORIGIN
			s.members[care.c.member_tokens[peer]].position=[start.x,start.y,start.z]
		var ordered=s.members.keys(); ordered.sort(); var patient=care.c.model.data.five_day.injury.token
		# The treated patient rests first. With two people they briefly take
		# the second watch; larger groups can keep the patient resting throughout.
		ordered.erase(patient); ordered.append(patient)
		# at_receiver() deliberately closes the line during an active shift.
		# Sample the actual powered receiver only once the whole team agrees.
		s["line_waiting"]=care.w.refuge_radio.ringing(care.c.model.data)
		s.watchers=ordered.slice(0,mini(2,ordered.size())); s.active=true; s.waiting=[]
		if not care.position_work.is_empty(): care.end_position()
	care.w.commit()
func watcher(s: Dictionary) -> String:
	if s.get("watchers",[]).is_empty(): return ""
	return str(s.watchers[mini(s.watchers.size()-1,0 if float(s.elapsed)<4 else 1)])
func tick(delta: float):
	if care.c.model.data.five_day.event!="D5-07": return
	initialize(); var s=state()
	if not s.active:
		var hurt=care.injured_id()
		if not s.finished and hurt and s.members.get(care.c.member_tokens[hurt],{}).get("ready",false) and not at_pad(care.c.game.players[hurt]):
			s.members[care.c.member_tokens[hurt]].ready=false
			care.w.commit()
		return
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
	var bedside=f.world.get("medical_care",{})
	if is_instance_valid(pad):
		var me=care.c.game.local_player
		var hurt=care.c.game.players.get(int(f.injury.get("actor",0)))
		var settle=not bedside.get("comfort",false) and care.comfort_ready(care.c.public)
		if settle and not bedside.get("comfort_support",{}).is_empty(): return "[ 空格 ] 起身" if me==hurt else ""
		if (settle or bedside.get("comfort",false)) and me==hurt and not at_pad(me): return "靠近内门旁的蓝垫"
		if settle:
			if me==hurt: return "[ E ] 靠墙坐稳"
			return "[ E ] 扶伤者坐稳" if at_pad(hurt) else "等伤者到蓝垫旁"
	var blocker=missing(bedside)
	if not blocker.is_empty(): return "[ 空格 ] 起身" if holding() else blocker
	return "[ E ] 靠墙歇到天亮" if care.c.game.players.size()==1 else "[ E ] 准备轮班"

func watch_goal(s: Dictionary) -> Dictionary:
	if s.get("active",false): return {"key":"","title":"守住卫生间内门"}
	var members=s.get("members",{})
	var total=maxi(members.size(),care.c.game.players.size())
	if total<=1: return {"key":"" if holding() else "bath","title":"靠墙歇到天亮"}
	var ready=members.values().filter(func(row): return row.ready).size()
	var mine=ready_here(s)
	var task="等同伴准备" if mine else "到墙边轮班守夜"
	return {"key":"" if mine or holding() else "bath","title":"%s  %d / %d"%[task,ready,total]}

func input(event: InputEvent) -> bool:
	if care.c.public.five_day.event!="D5-07" or not event is InputEventKey or not event.pressed or event.echo: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	var p=care.c.game.local_player
	var bedside=care.c.public.five_day.world.get("medical_care",{})
	var s=bedside.get("rotation",{})
	var supported=int(bedside.get("comfort_support",{}).get("patient",0))==p.peer_id
	if key==KEY_E and supported and not s.get("active",false):
		if bedside.get("comfort",false) and not ready_here(s): care.c.request("five_medical","rest_ready","")
		return true
	var move=key in [KEY_W,KEY_A,KEY_S,KEY_D]
	# Esc still opens the chapter pause sheet; it mustn't withdraw a shift.
	if key!=KEY_SPACE and not (move and supported): return false
	if not supported and not ready_here(s) and not holding(): return false
	if key==KEY_SPACE: p.consume_jump()
	if supported and not s.get("active",false): care.c.request("five_medical","rise","")
	elif ready_here(s): care.c.request("five_medical","rest_cancel","")
	return true

# A shift, post-treatment support and the reverse animation all own the
# capsule. A watcher remains a real walking player with ordinary inputs.
func role(f: Dictionary,id: int) -> String:
	if f.get("event","")!="D5-07": return ""
	var bedside=f.get("world",{}).get("medical_care",{})
	var s=bedside.get("rotation",{})
	if not s.get("active",false):
		return "support" if int(bedside.get("comfort_support",{}).get("patient",0))==id else ""
	for member in s.get("live",{}):
		if int(s.live[member])!=id or not s.members.has(member): continue
		if s.members.size()>1 and member==watcher(s): return ""
		return "watch"
	return ""

func fixed(f: Dictionary,id: int) -> bool:
	return poses.has(id) or not role(f,id).is_empty()

func take_seat(p,f: Dictionary,night: bool):
	var start=p.global_position
	var padded=int(f.injury.get("actor",0))==p.peer_id and at_pad(p)
	var door=care.c.door_pivot("bath_door")
	# From this wall the door is only 70 cm away. Frame the handle and
	# the light at the threshold together, not the floor under our feet.
	var aim=door.to_global(Vector3(.47,.79,-.064))
	# Additional sleepers keep their own floor positions instead of all
	# snapping onto the injured person's mat at a change of watch.
	var seat=pad.to_global(Vector3(0,0,Mat.SEAT)) if padded else start
	var front=Vector3.LEFT if padded else (aim-start).slide(Vector3.UP).normalized()
	var item={"key":"refuge","bed":false,"yaw":atan2(front.x,front.z)-PI,"point":seat+Vector3.UP*.18,"floor_pad":Mat.HEIGHT if padded else 0.}
	var motion=Rest.new(start,p.avatar.global_basis.z,item)
	var view=p.camera.global_transform if p.local else Transform3D.IDENTITY
	var eye=seat+front*.044+Vector3.UP*(1.04 if padded else .89)
	var lens=Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
	poses[p.peer_id]={"avatar":p.avatar.transform,"motion":motion,"view":view,"lens":lens,"padded":padded,"phase":0.,"rising":false,"night":night,"moved":true,"door":1. if night or not padded else 0.,"yaw":p.yaw,"pitch":p.pitch,"breath":0.}
	p.remote_walk.reset(); p.campaign_pose_history.clear()
	p.avatar.play_action("seated",3.2)

func pose(p,delta:=0.) -> bool:
	if care==null or care.c==null: return false
	var f=care.c.public.get("five_day",{})
	var job=role(f,p.peer_id)
	if not poses.has(p.peer_id) and job.is_empty(): return false
	if f.get("event","") not in ["D5-07","E-01"]:
		release(p,false); return false
	if p.downed or p.hidden or p.traversing or p.captured or not is_instance_valid(pad):
		release(p); return false
	if not poses.has(p.peer_id): take_seat(p,f,job=="watch")
	var row=poses[p.peer_id]
	var night=job=="watch"
	var shift=f.world.medical_care.rotation if night else {}
	row.night=night
	row.rising=job.is_empty() or (night and float(shift.elapsed)>8.-STAND)
	if p.local:
		p.consume_jump()
		if delta>0 and job=="support" and not care.c.game.ui_block and care.c.game.pointer.gameplay():
			var moving=PadMotion.walk().length()>.28
			if moving and not row.moved: care.c.request("five_medical","rise","")
			row.moved=moving
	if row.rising: row.phase=maxf(0.,row.phase-delta*SIT/STAND)
	else: row.phase=minf(SIT,row.phase+delta)
	if row.phase<=0. and job.is_empty():
		# Own this last physics tick too. consume_jump() excludes the next
		# input edge, not another poll of the current one by walking physics.
		release(p)
		return delta>0.
	var motion=row.motion
	var turn=smoothstep(.0,.49,row.phase)
	var down=smoothstep(.27,.88,row.phase)
	if row.padded:
		var stand=pad.to_global(Vector3(0,0,Mat.SEAT+.41))
		var planted=pad.to_global(Vector3(0,0,.30))
		p.global_position=motion.start.lerp(stand,turn).lerp(planted,down)
	else: p.global_position=motion.start
	p.velocity=Vector3.ZERO; p.target_pos=p.position; p.grounded=true
	if row.phase>=SIT: row.breath+=delta
	motion.pose(p,row.phase+(row.breath if row.phase>=SIT else 0.))
	if p.local:
		# While catching our breath, follow the dressed hand to the knees.
		# On consent, lift the gaze to the door without standing in between.
		if night: row.door=move_toward(row.door,1.,delta/.68)
		var glance=smoothstep(0.,1.,row.door)
		var look=smoothstep(0.,.81,row.phase)
		var start: Vector3=row.view.basis.get_euler()
		var aim: Vector3=row.lens.basis.get_euler()
		aim.x=lerpf(-1.,aim.x,glance)
		aim.y=lerp_angle(motion.seat_yaw+PI,aim.y,glance)
		# Turn about the vertical, even starting with the mat straight below
		# us. Slerping the two opposing downward views would roll the horizon.
		var pitch=lerpf(start.x,aim.x,look)-.119*sin(PI*down)
		var lens=Transform3D(Basis.from_euler(Vector3(pitch,lerp_angle(start.y,aim.y,look),start.z*(1.-look))),row.view.origin.lerp(row.lens.origin,down))
		lens.origin.x=lerpf(p.global_position.x,row.lens.origin.x,down)
		lens.origin.z=lerpf(p.global_position.z,row.lens.origin.z,down)
		lens.origin+=motion.forward.z*.086*sin(PI*down)
		p.camera.global_transform=lens
		p.arm_motion.conceal()
		if is_instance_valid(p.lamp): p.lamp.hide()
	return true

func release(p,return_to_start:=true):
	if not poses.has(p.peer_id): return
	var row=poses[p.peer_id]
	row.motion.release(p)
	if p.avatar.action=="seated": p.avatar.action_until=p.avatar.clock
	p.avatar.transform=row.avatar
	if return_to_start and not p.downed and not p.hidden and not p.traversing and not p.captured:
		p.global_position=row.motion.start
		p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		p.motion_guard.air_since=-1.; p.motion_guard.travel_credit=0.
		p.remote_walk.reset(); p.campaign_pose_history.clear()
	if p.local:
		if return_to_start:
			p.yaw=row.yaw; p.pitch=row.pitch; p.camera.global_transform=row.view
		p.consume_jump()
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
	set_pad(f.event=="D5-07")
	for id in poses.keys():
		if not care.c.game.players.has(id): poses.erase(id)
	overlay.visible=f.event=="D5-07" and s.get("active",false)
	if not overlay.visible:
		cover_hud(false)
		if threshold.visible: threshold.finish()
		return
	var p=care.c.game.local_player; var asleep=pose(p) and sleeping()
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
	set_pad(false); original.clear(); pad=null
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
