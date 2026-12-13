extends RefCounted
## Directional escape uses server time and fresh physical input, not client durations.
const DIRECTIONS=["left","up","right"]
const CODES=[KEY_LEFT,KEY_UP,KEY_RIGHT]
var _h: WeakRef
var h:
	get: return _h.get_ref() if _h else null
var pulses={}
var local_clock=0.0
var poses={}
func setup(owner): _h=weakref(owner); pulses={}
func state() -> Dictionary: return h.state().get("escape",{})
func start(id: int):
	var p=h.c.game.players[id]
	var at=p.position-h.c.ORIGIN
	h.state()["escape"]={"phase":0,"progress":0.0,"mode":"direction","ready":false,"tool_spent":false,"assisted":false,"position":[at.x,at.y,at.z],"yaw":float(p.rotation.y)}
func patient_id() -> int:
	var token=h.c.model.data.five_day.injury.get("token","")
	for id in h.c.game.players:
		if h.c.member_tokens.get(id,"!")==token: return int(id)
	return 0
func in_reach(id: int,patient: int,s: Dictionary) -> bool:
	var hurt=h.c.game.players.get(patient)
	var p=h.c.game.players.get(id)
	return patient>0 and id!=patient and is_instance_valid(hurt) and is_instance_valid(p) and h.usable(id,"five_final_pin") and p.global_position.distance_to(hurt.global_position)<1.4 and not (s.bar=="carried" and int(s.holder)==id)
func can_assist(id: int) -> bool:
	return in_reach(id,patient_id(),h.state())
func local_assist() -> bool:
	var f=h.c.public.five_day
	return not h.holding_for_crew() and in_reach(h.c.game.local_player.peer_id,int(f.injury.get("actor",0)),f.world.hatch_struggle)
func has_spacer() -> bool:
	var world=h.c.public.five_day.world
	return world.hatch_struggle.escape.tool_spent or int(world.get("reserve",{}).get("goods",{}).get("parts",0))>0
func request(id: int,value: String):
	if h.c.model.data.five_day.event!="D5-06" or not h.state().get("grabbed",false): return
	var s=state(); var patient=patient_id()
	if s.is_empty() or patient==0: return
	if id==patient and h.usable(id,"five_final_pin"):
		if value in ["mode_direction","mode_hold"]:
			s.mode="hold" if value=="mode_hold" else "direction"; s.progress=0.0; pulses.erase(id); h.w.commit(); return
		if value=="hold" and s.mode=="hold" or value in DIRECTIONS and s.mode=="direction":
			pulses[id]={"token":h.c.member_tokens[id],"value":value,"at":float(h.c.model.data.total_time)}
	elif can_assist(id) and value in ["shoulder","tool"]:
		if value=="tool" and not s.tool_spent:
			var goods=h.w.preparation.reserve.state().goods
			if int(goods.get("parts",0))<1: h.c.send_message(id,"没有剩余垫片可撑开抓握；仍可拉住伤者肩侧协助。"); return
			goods.parts-=1; s.tool_spent=true; h.w.commit()
		pulses[id]={"token":h.c.member_tokens[id],"value":value,"at":float(h.c.model.data.total_time)}
func fresh(id: int) -> bool:
	var p=pulses.get(id,{})
	return not p.is_empty() and p.token==h.c.member_tokens.get(id,"!") and float(h.c.model.data.total_time)-float(p.at)<=.3
func tick(delta: float):
	if not h.state().get("grabbed",false) or state().is_empty(): return
	var s=state(); var id=patient_id()
	h.c.model.data.five_day.injury.actor=id
	if id==0: return
	var helping=false; var tool=false
	for peer in pulses:
		if peer!=id and fresh(int(peer)) and can_assist(int(peer)):
			helping=true; tool=tool or pulses[peer].value=="tool" and s.tool_spent
	if helping: s.assisted=true
	if not fresh(id) or not h.usable(id,"five_final_pin"): return
	var expected=DIRECTIONS[mini(2,int(s.phase))]
	var correct=pulses[id].value==("hold" if s.mode=="hold" else expected)
	if not correct: s.progress=maxf(0,float(s.progress)-delta*.5); return
	s.progress=minf(1.5,float(s.progress)+clampf(delta,0,.25)*(1.8 if tool else 1.45 if helping else 1.0))
	if s.progress<1.5: return
	s.phase+=1; s.progress=0.0; pulses.erase(id)
	if s.phase<3: return
	s.ready=true
	# The model still owns the task transition. Only this completed physical
	# sequence supplies its held-work proof; ordinary hold packets cannot.
	var who=h.w.request_context(id,"hatch_pin")
	if who.is_empty(): return
	h.c.model.data.five_day.holds.release={"actor":id,"station":"hatch_pin","progress":4.0}
	h.w.finish_task("D5-06","release",who)
func input(event: InputEvent) -> bool:
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or not event is InputEventKey: return false
	var id=h.c.game.multiplayer.get_unique_id(); var code=event.physical_keycode
	if id==int(f.injury.get("actor",0)):
		if code==KEY_H and event.pressed and not event.echo:
			h.c.request("five_hatch_escape","mode_direction" if s.get("escape",{}).get("mode","")=="hold" else "mode_hold",""); return true
		if code in CODES or code==KEY_E: return true
	elif h.c.presentation_aim()=="five_final_pin" and code in [KEY_E,KEY_Q]: return true
	return false
func local_tick(delta: float):
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{}); var e=s.get("escape",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or e.is_empty() or not h.c.game.pointer.gameplay() or h.c.game.ui_block: return
	local_clock-=delta
	if local_clock>0: return
	local_clock=.1; var id=h.c.game.multiplayer.get_unique_id(); var value=""
	if id==int(f.injury.get("actor",0)):
		if e.mode=="hold" and Input.is_physical_key_pressed(KEY_E): value="hold"
		elif e.mode=="direction":
			for i in 3:
				if Input.is_physical_key_pressed(CODES[i]): value=DIRECTIONS[i]; break
	elif h.local_edge.is_empty() and h.c.presentation_aim()=="five_final_pin" and local_assist():
		if Input.is_physical_key_pressed(KEY_Q) and has_spacer(): value="tool"
		elif Input.is_physical_key_pressed(KEY_E): value="shoulder"
	if not value.is_empty(): h.c.request("five_hatch_escape",value,"")
static func mode_instruction(hold_mode: bool,progress: float) -> String:
	var action="H 改回方向键" if hold_mode else "H 改用长按 E"
	return action+(" · 本段进度会重来" if progress>0 else "")
func hint() -> String:
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{}); var e=s.get("escape",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or e.is_empty(): return ""
	if h.c.game.multiplayer.get_unique_id()!=int(f.injury.get("actor",0)):
		if not local_assist(): return ""
		return "[ 按住 E ] 拉住同伴"+(" · [ 按住 Q ] 撑开抓握" if has_spacer() else "")
	var hold_mode=e.mode=="hold"
	var action="[ 连续按住 E ] 借力抽回手臂" if hold_mode else "[ 按住方向键 %s ] %s"%[["←","↑","→"][mini(2,int(e.phase))],["向左侧移肩","向上抬起前臂","向右抽回手臂"][mini(2,int(e.phase))]]
	return "%s · 第%d / 3段  %d%%\n%s"%[action,mini(3,int(e.phase)+1),roundi(float(e.progress)/1.5*100),mode_instruction(hold_mode,float(e.progress))]
func pose(p) -> bool:
	if h==null or h.c==null: return false
	var f=h.c.public.get("five_day",{}); var s=f.get("world",{}).get("hatch_struggle",{}); var e=s.get("escape",{})
	var active=f.get("event","")=="D5-06" and s.get("grabbed",false) and p.peer_id==int(f.get("injury",{}).get("actor",0)) and not e.is_empty()
	if not active: release(p); return false
	if not poses.has(p.peer_id): poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY}
	p.velocity=Vector3.ZERO; p.position=h.c.ORIGIN+Vector3(e.position[0],e.position[1],e.position[2]); p.avatar.moving=false; p.avatar.locomotion="hatch_trapped"
	if p.local:
		var effort=clampf(float(e.progress)/1.5,0.,1.)
		var shift=mini(int(e.phase),2)+effort
		var lean=sin(shift*PI/3)
		p.camera.position=Vector3(0,.73+.07*lean,-.14)
		p.camera.rotation=Vector3(-1.31+.08*lean,0,.048*lean)
		p.rotation.y=float(e.yaw); p.arm_motion.conceal()
	return true
func release(p):
	if not poses.has(p.peer_id): return
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	if p.local: p.camera.transform=old.camera
	poses.erase(p.peer_id)
func restore():
	if h and h.c:
		for p in h.c.game.players.values(): release(p)
	pulses={}; poses={}
static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["direction","hold"]: return false
	for key in ["ready","tool_spent","assisted"]:
		if not s.get(key) is bool: return false
	for key in ["phase","progress","yaw"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if s.phase<0 or s.phase>3 or s.phase!=floor(s.phase) or s.progress<0 or s.progress>1.5 or s.ready!=(s.phase==3): return false
	if not s.get("position") is Array or s.position.size()!=3: return false
	for n in s.position:
		if not (n is int or n is float) or not is_finite(float(n)) or absf(n)>2000: return false
	return true
