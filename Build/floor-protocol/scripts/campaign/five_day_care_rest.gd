extends RefCounted
## Every identity consents. A watcher stays mobile while others rest, then rotates.
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var poses={}
var overlay: CanvasLayer
var shade: ColorRect
var label: Label
func setup(owner):
	_care=weakref(owner)
	overlay=CanvasLayer.new(); overlay.layer=15; care.w.root.add_child(overlay)
	shade=ColorRect.new(); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter=Control.MOUSE_FILTER_IGNORE; overlay.add_child(shade); shade.color=Color(0,0,0,0)
	label=Label.new(); overlay.add_child(label); label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); label.offset_top=-140; label.offset_bottom=-80; label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; label.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); label.add_theme_font_size_override("font_size",22); label.mouse_filter=Control.MOUSE_FILTER_IGNORE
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
		s.members[token].ready=false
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
			s.active=false; s.elapsed=0.0; care.c.send_message(0,"新队员到场，请在卫生间重新确认轮班。"); return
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

func hint() -> String:
	var s=care.c.public.five_day.world.get("medical_care",{}).get("rotation",{})
	if care.c.public.five_day.event!="D5-07": return ""
	if s.get("active",false): return ("等同伴回到卫生间。" if not s.waiting.is_empty() else "天色正在变亮。")+"\n[ 空格 ] 起身"
	if ready_here(s): return "[ 空格 ] 取消轮班 · 等同伴准备"
	var f=care.c.public.five_day
	if not f.world.get("medical_care",{}).get("comfort",false): return "照料好伤者再休息"
	if care.c.game.players.size()==1: return "[ E ] 靠着浴缸，歇到天亮"
	return "[ E ] 准备交替休息 · 已准备 %d / %d"%[s.get("members",{}).values().filter(func(row): return row.ready).size(),care.c.game.players.size()]
func input(event: InputEvent) -> bool:
	if care.c.public.five_day.event!="D5-07" or not event is InputEventKey or not event.pressed or event.echo or (event.physical_keycode if event.physical_keycode else event.keycode)!=KEY_SPACE: return false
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
	if token.is_empty() or token==watcher(s) or s.members.size()==1: release(p); return false
	if not poses.has(p.peer_id): poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY}
	var at=s.members[token].position; p.position=care.c.ORIGIN+Vector3(at[0],at[1],at[2]); p.velocity=Vector3.ZERO; p.avatar.locomotion="seated"; p.avatar.moving=false
	if p.local: p.camera.position=Vector3(0,1.04,0); p.arm_motion.conceal()
	return true
func release(p):
	if not poses.has(p.peer_id): return
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	if p.local: p.camera.transform=old.camera
	poses.erase(p.peer_id)
func visuals():
	if not is_instance_valid(overlay): return
	var f=care.c.public.five_day; var s=f.world.get("medical_care",{}).get("rotation",{})
	overlay.visible=f.event=="D5-07" and s.get("active",false)
	if not overlay.visible:
		for p in care.c.game.players.values(): release(p)
		return
	var p=care.c.game.local_player; var sleeping=pose(p)
	var progress=clampf(float(s.elapsed)/8.,0,1)
	var solo=s.members.size()==1
	var phase=progress if solo or s.members.size()>2 and sleeping and not s.watchers.has(Identity.token(care.c,p.peer_id)) else fmod(progress*2,1.)
	var line="靠着浴缸合了会儿眼。" if solo else "同伴守着门。" if sleeping else "轮到你守门。"
	var stalled=not s.waiting.is_empty()
	if stalled: line="同伴还没回来。"
	elif progress>.85: line="天快亮了。"
	var alpha=.12 if stalled or (not solo and not sleeping) else .94*smoothstep(0.,.22,minf(phase,1.-phase))
	shade.color=Color(.008,.013,.014,alpha)
	label.text=line+"\n[ 空格 ] 起身"
	for member in care.c.game.players.values(): pose(member)
func restore():
	if care and care.c:
		for p in care.c.game.players.values(): release(p)
	poses={}; overlay=null; shade=null; label=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("members") is Dictionary or not s.get("watchers") is Array or not s.get("waiting") is Array or not s.get("active") is bool or not s.get("finished") is bool: return false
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
