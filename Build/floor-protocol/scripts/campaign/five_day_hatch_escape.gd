extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Directional escape uses server time and fresh physical input, not client durations.
const DIRECTIONS=["left","up","right"]
const CODES=[KEY_LEFT,KEY_UP,KEY_RIGHT]
const Lip=preload("res://scripts/campaign/hatch_lip.gd")
var _h: WeakRef
var h:
	get: return _h.get_ref() if _h else null
var pulses={}
var local_clock=0.0
var local_value=""
var aid_key=0
var help_since=0.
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
	if value=="stop":
		pulses.erase(id)
		return
	if h.c.model.data.five_day.event!="D5-06" or not h.state().get("grabbed",false): return
	var s=state(); var patient=patient_id()
	if s.is_empty() or patient==0: return
	if id==patient and h.usable(id,"five_final_pin"):
		if value in ["mode_direction","mode_hold"]:
			s.mode="hold" if value=="mode_hold" else "direction"; s.progress=0.0; pulses.erase(id); h.w.commit(); return
		if value=="hold" and s.mode=="hold" or (value in DIRECTIONS or value=="down") and s.mode=="direction":
			pulses[id]={"token":h.c.member_tokens[id],"value":value,"at":float(h.c.model.data.total_time)}
	elif value in ["shoulder","tool"] and not h.live(id) and can_assist(id):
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
	s["support"]=""
	if id==0: return
	var helping=false; var tool=false
	for peer in pulses:
		if peer!=id and fresh(int(peer)) and not h.live(int(peer)) and can_assist(int(peer)):
			helping=true; tool=tool or pulses[peer].value=="tool" and s.tool_spent
	if helping:
		s.assisted=true
		s.support="tool" if tool else "shoulder"
	if not fresh(id) or not h.usable(id,"five_final_pin"): return
	var expected=DIRECTIONS[mini(2,int(s.phase))]
	var correct=pulses[id].value==("hold" if s.mode=="hold" else expected)
	if not correct:
		# The leather stops backsliding. It can't supply effort or
		# defeat the pressure deadline, even with another hand helping.
		if not preload("res://scripts/campaign/second_handle.gd").collected(h.c.model.data):
			s.progress=maxf(0,float(s.progress)-delta*.5)
		return
	s.progress=minf(1.5,float(s.progress)+clampf(delta,0,.25)*(1.8 if tool else 1.45 if helping else 1.0))
	if s.progress<1.5: return
	s.phase+=1; s.progress=0.0; pulses.erase(id)
	if s.phase<3: return
	s.ready=true; s.support=""; pulses.clear()
	# The model still owns the task transition. Only this completed physical
	# sequence supplies its held-work proof; ordinary hold packets cannot.
	var who=h.w.request_context(id,"hatch_pin")
	if who.is_empty(): return
	h.c.model.data.five_day.holds.release={"actor":id,"station":"hatch_pin","progress":4.0}
	h.w.finish_task("D5-06","release",who)
static func trapped(f: Dictionary,id: int) -> bool:
	return f.get("event","")=="D5-06" and f.world.get("hatch_struggle",{}).get("grabbed",false) and int(f.injury.get("actor",0))==id

# Read the chord once by the same rule in both the cue and the simulation.
# Overlapping two directions during a changeover pauses rather than guessing.
static func direction() -> int:
	var pressed=3 if Input.is_physical_key_pressed(KEY_DOWN) else -1
	for i in CODES.size():
		if not Input.is_physical_key_pressed(CODES[i]): continue
		if pressed!=-1: return -2
		pressed=i
	return pressed

func input(event: InputEvent) -> bool:
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or not (event is InputEventKey or event is InputEventMouseButton): return false
	var id=h.c.game.multiplayer.get_unique_id()
	var code=FieldInput.code(event)
	if id==int(f.injury.get("actor",0)):
		if code==KEY_H and event.pressed and not event.is_echo():
			h.c.request("five_hatch_escape","mode_direction" if s.get("escape",{}).get("mode","")=="hold" else "mode_hold","")
		return code in CODES or code in [KEY_DOWN,KEY_H,KEY_E,MOUSE_BUTTON_LEFT,KEY_F,KEY_TAB,KEY_B,KEY_G,KEY_C,KEY_R,KEY_J,KEY_V,KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8]
	if code not in [KEY_E,MOUSE_BUTTON_LEFT]: return false
	if not event.pressed and code==aid_key:
		aid_key=0; send_effort("",0.)
		return true
	if h.c.presentation_aim()!="five_final_pin": return false
	if event.pressed and not event.is_echo() and local_assist() and (code!=MOUSE_BUTTON_LEFT or has_spacer()):
		aid_key=code; help_since=float(h.c.public.total_time)
	return true

# A new effort and its release travel immediately. The heartbeat timeout
# still protects a peer that disappears without sending a key-up.
func send_effort(value: String,delta: float):
	local_clock-=delta
	if value==local_value and (value.is_empty() or local_clock>0.): return
	local_value=value; local_clock=.1
	h.c.request("five_hatch_escape","stop" if value.is_empty() else value,"")

func local_tick(delta: float):
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{}); var e=s.get("escape",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or e.is_empty():
		local_value=""; aid_key=0; return
	if h.c.game.local_player.restrained():
		local_value=""; aid_key=0; return
	var id=h.c.game.multiplayer.get_unique_id(); var value=""
	if h.c.game.pointer.gameplay() and not h.c.game.ui_block:
		if id==int(f.injury.get("actor",0)):
			if e.mode=="hold" and Input.is_physical_key_pressed(KEY_E): value="hold"
			elif e.mode=="direction":
				var arrow=direction()
				if arrow>=0: value="down" if arrow==3 else DIRECTIONS[arrow]
		elif aid_key and FieldInput.held(aid_key) and h.local_edge.is_empty() and h.c.presentation_aim()=="five_final_pin" and local_assist():
			if aid_key==MOUSE_BUTTON_LEFT and has_spacer(): value="tool"
			elif aid_key==KEY_E: value="shoulder"
	if value.is_empty(): aid_key=0
	send_effort(value,delta)

static func mode_instruction(hold_mode: bool,progress: float) -> String:
	var action="H 改回方向键" if hold_mode else "H 改用长按 E"
	if preload("res://scripts/pad_caps.gd").active: action="Y 改回左摇杆" if hold_mode else "Y 改用长按 RT"
	return action+(" · 本段进度会重来" if progress>0 else "")
func hint() -> String:
	var f=h.c.public.five_day; var s=f.world.get("hatch_struggle",{}); var e=s.get("escape",{})
	if f.event!="D5-06" or not s.get("grabbed",false) or e.is_empty(): return ""
	if h.c.game.multiplayer.get_unique_id()!=int(f.injury.get("actor",0)):
		if not local_assist(): return ""
		return "[ 按住 E ] 拉住同伴"+(" · [ 按住 左键 ] 撑开抓握" if has_spacer() else "")
	var hold_mode=e.mode=="hold"
	var action="[ 连续按住 E ] 借力抽回手臂" if hold_mode else "[ 按住方向键 %s ] %s"%[["←","↑","→"][mini(2,int(e.phase))],["向左侧移肩","向上抬起前臂","向右抽回手臂"][mini(2,int(e.phase))]]
	return "%s · 第%d / 3段  %d%%\n%s"%[action,mini(3,int(e.phase)+1),roundi(float(e.progress)/1.5*100),mode_instruction(hold_mode,float(e.progress))]
func pose(p) -> bool:
	if h==null or h.c==null: return false
	var f=h.c.public.get("five_day",{}); var s=f.get("world",{}).get("hatch_struggle",{}); var e=s.get("escape",{})
	var active=f.get("event","")=="D5-06" and s.get("grabbed",false) and p.peer_id==int(f.get("injury",{}).get("actor",0)) and not e.is_empty()
	if not active: release(p); return false
	if not poses.has(p.peer_id):
		poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY,"yaw":p.yaw,"pitch":p.pitch}
	p.velocity=Vector3.ZERO; p.position=h.c.ORIGIN+Vector3(e.position[0],e.position[1],e.position[2]); p.avatar.moving=false; p.avatar.locomotion="hatch_trapped"
	if p.local:
		p.rotation.y=float(e.yaw); p.arm_motion.conceal()
		frame_opening(p,s,e)
	return true

# Look across the broken edge, not vertically down at the operator's feet.
# Blend from the actual aim, without taking a cross product against a
# vertical sightline when approaching from the other side of the bar.
func frame_opening(p,s: Dictionary,e: Dictionary):
	var shift=mini(int(e.phase),2)+clampf(float(e.progress)/1.5,0.,1.)
	var lean=sin(shift*PI/3)
	var weight=smoothstep(0.,.46,float(s.get("load_seconds",2.)))*(1.-smoothstep(2.76,3.,shift))
	var start: Transform3D=p.global_transform*poses[p.peer_id].camera
	var at: Vector3=h.w.root.to_global(h.at)
	var eye=at+Vector3(.15,.735+.045*lean,.88)
	var focus=at+Vector3(-.076,.143+.043*lean,.544)
	var closeup=Transform3D(Basis.looking_at(focus-eye,Vector3.UP),eye)
	p.camera.global_transform=start.interpolate_with(closeup,weight)

func release(p):
	if not poses.has(p.peer_id): return
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	if p.local:
		p.yaw=old.yaw; p.pitch=old.pitch
		p.camera.transform=old.camera
	poses.erase(p.peer_id)
func restore():
	if h and h.c:
		for p in h.c.game.players.values(): release(p)
	pulses={}; poses={}; aid_key=0; local_value=""; local_clock=0.
static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["direction","hold"]: return false
	if s.get("support","") not in ["","tool","shoulder"]: return false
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
