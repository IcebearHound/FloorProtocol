extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## One host clock owns the reveal, collision gate and pursuit. All transforms
## are persisted in world state; a late client only presents that state.
const BINDINGS={"alley_panel":"five_alley_panel","alley_gate":"five_alley_gate","shop_safe":"five_shop_safe"}
var PANEL:
	get: return Space.point(c,"B05",Vector3(24.3,1.25,-85.9))
var START:
	get: return Space.point(c,"B05",Vector3(26,.16,-90.5))
var GATE:
	get: return Space.point(c,"B05",Vector3(27.05,.15,-79.5))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var lamps=[]
var hinges=[]
var panel_label: Label3D
var gate_label: Label3D
var gate_back_label: Label3D
var route_label: Label3D
var indicator: OmniLight3D
var previous_lamps=-1
var decoration_collisions=[]
var module_visual: Node3D
var spent_module: Node3D
var tester_visual: Node3D
var wedge_visual: Node3D
var cover_hinge: Node3D
var previous_step=-1
var previous_gate=-1.0

func setup(world):
	w=world; c=w.c
	props=Node3D.new(); props.name="AlleyRepairAndEscape"; w.root.add_child(props)
	w.anchor("five_alley_panel","巷道照明 · 封装模块维修箱",PANEL,Space.point(c,"B05",Vector3(25.2,.16,-85.9)))
	# Imported leaf piles are decoration, not invisible walls across the lane.
	for node in c.map.get_node("Buildings/B05").get_children():
		if str(node.name).begins_with("Dry_leaves"):
			for body in node.find_children("*","StaticBody3D",true,false):
				decoration_collisions.append([body,body.collision_layer]); body.collision_layer=0
	w.anchor("five_alley_gate","近路门 · 门楔临时阻挡",GATE+Vector3(0,1,1),GATE+Vector3(0,0,1.8),"door_wedge")
	w.anchor("five_shop_safe","便利店大路 · 全队脱离追击",Space.point(c,"B05",Vector3(24,1.3,-59.4)),Space.point(c,"B05",Vector3(24,.16,-58.7)))
	panel_label=label("巷道照明配电箱",PANEL+Vector3(.12,1,0),.004)
	gate_label=label("近路 → 便利店大路",GATE+Vector3(0,2.6,0),.005)
	gate_back_label=label(gate_label.text,GATE+Vector3(0,2.6,-.12),.005); gate_back_label.rotation.y=PI
	gate_label.position.z+=.12
	panel_label.rotation.y=PI/2
	route_label=label("↑ 便利店 / 大路",Space.point(c,"B05",Vector3(27,1.5,-75)),.006)
	route_label.rotation.y=PI
	# Preserve the original fuse box. Authored internals and lid move with
	# authoritative hold progress, so interruption/rejoin retains their pose.
	var mount=Node3D.new(); props.add_child(mount); mount.position=PANEL; mount.rotation.y=PI/2
	var tray=MeshInstance3D.new(); mount.add_child(tray); tray.position=Vector3(0,.02,.18)
	tray.mesh=BoxMesh.new(); tray.mesh.size=Vector3(.8,.04,.32)
	var tray_material=StandardMaterial3D.new(); tray_material.albedo_color=Color("525857"); tray_material.roughness=.85; tray.material_override=tray_material
	module_visual=w.Assets.instantiate("lighting_module"); mount.add_child(module_visual); module_visual.position=Vector3(0,.14,.025)
	spent_module=w.Assets.instantiate("lighting_module"); mount.add_child(spent_module); spent_module.position=module_visual.position
	tester_visual=w.Assets.instantiate("power_tester"); mount.add_child(tester_visual); tester_visual.position=Vector3(.32,-.2,.2); tester_visual.rotation.x=PI/2
	wedge_visual=w.Assets.instantiate("door_wedge"); props.add_child(wedge_visual); wedge_visual.position=GATE+Vector3(.08,.025,.03)
	cover_hinge=Node3D.new(); mount.add_child(cover_hinge); cover_hinge.position=Vector3(-.15,0,.12)
	var cover=w.Assets.instantiate("repair_cover"); cover_hinge.add_child(cover); cover.position.x=.15
	indicator=OmniLight3D.new(); props.add_child(indicator); indicator.position=PANEL+Vector3(.12,0,0); indicator.omni_range=.65; indicator.light_energy=.6
	var source: MeshInstance3D
	for node in c.map.get_node("StreetLights").get_children():
		if node is MeshInstance3D: source=node; break
	if source:
		var base=preload("res://scripts/campaign/huaiyin_streetlights.gd").pole_base(source)
		for i in 3:
			var mesh=source.duplicate(); props.add_child(mesh); mesh.global_transform=source.global_transform
			mesh.global_position+=c.ORIGIN+Space.point(c,"B05",Vector3(29.4,.15,-83-i*4.3))-base
			var light=OmniLight3D.new(); props.add_child(light); light.position=Space.point(c,"B05",Vector3(27.7,4.8,-83-i*4.3)); light.omni_range=7; light.light_energy=2; light.light_color=Color("ffe3b5"); lamps.append(light)
	var lib=preload("res://scripts/asset_library.gd").new()
	for side in 2:
		var hinge=Node3D.new(); props.add_child(hinge); hinge.position=GATE+Vector3(-3.35 if side==0 else 3.35,0,0); hinges.append(hinge)
		var body=AnimatableBody3D.new(); hinge.add_child(body); body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=2
		var sign=1 if side==0 else -1
		for i in 3:
			var mesh=preload("res://assets/five-day/metal_gate.scn").instantiate(); var bounds=lib.bounds(mesh); mesh.scale=Vector3(1.12/bounds.size.x,2.25/bounds.size.y,1)
			mesh.position=Vector3((i*1.12 if side==0 else -(i+1)*1.12),0,0)-bounds.position*mesh.scale; body.add_child(mesh)
		var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new(); collision.shape.size=Vector3(3.35,2.25,.12); collision.position=Vector3(sign*1.675,1.125,0); body.add_child(collision)

func label(text: String,at: Vector3,size: float) -> Label3D:
	var node=Label3D.new(); node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.text=text; node.font_size=32; node.pixel_size=size; node.double_sided=false
	props.add_child(node); node.position=at; return node

func restore():
	for item in decoration_collisions:
		if is_instance_valid(item[0]): item[0].collision_layer=item[1]
	decoration_collisions=[]; props=null; lamps=[]; hinges=[]; previous_lamps=-1; module_visual=null; spent_module=null; tester_visual=null; wedge_visual=null; cover_hinge=null; previous_step=-1; previous_gate=-1.0

func initialize(event: String):
	if event!="D2-04": return
	c.model.data.five_day.world["alley"]={"step":0,"light_at":-1.0,"lamps":0,"gate":0.0,"wedged_until":-1.0,"closing":false,"escaped":false,"clear_seconds":0.0}

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D2-04": return ""
	var f=c.model.data.five_day; var s=f.world.alley
	if task=="wedge":
		if not f.items.get("wedge",false): return "门楔还未领取；可以继续向大路跑，拉开距离。"
		for p in c.game.players.values():
			if p.position.z-c.ORIGIN.z<GATE.z+1: return "还有队员在门后，先让他们通过。"
		if gate_occupied(): return "让开门扇扫过的区域，再卡入门楔。"
	if task=="escape":
		if not f.world.actors.has("alley_figure") or f.world.actors.alley_figure.phase not in ["pursuit","leaving"]: return "灯正在依次亮起，留意巷道尽头。"
		if float(s.clear_seconds)<1.5: return "全队到便利店大路，离开巷道并拉开与追击者的距离。"
	return ""

func prepare_hold(event: String,task: String,who: Dictionary):
	if event!="D2-04" or task not in ["isolate","module","cover"]: return
	var hold=c.model.data.five_day.holds.get(task,{})
	if hold.is_empty() or int(hold.actor)==int(who.id): return
	var input=w.inputs.get(int(hold.actor),{})
	if c.game.players.has(int(hold.actor)) and input.get("event","")==event and input.get("task","")==task and float(c.model.data.total_time)-float(input.get("at",-100))<=.3: return
	# Changing hands does not put an extracted module back into its socket.
	# Only the next server-validated operator may claim the preserved hold.
	hold.actor=int(who.id)

func effect(event: String,task: String,who: Dictionary):
	if event!="D2-04": return
	var f=c.model.data.five_day; var s=f.world.alley
	match task:
		"isolate": s.step=1
		"module": s.step=2
		"cover": s.step=3
		"light":
			s.step=4; s.light_at=float(c.model.data.total_time)
			w.spawn_actor("alley_figure",1,START,"wall"); f.world.actors.alley_figure.yaw=-PI/2; f.world.actors.alley_figure.target=int(who.id); f.world.actors.alley_figure["exit_corner_passed"]=false
		"wedge": s.closing=true
		"escape": s.escaped=true; f.world.actors.alley_figure.phase="leaving"

func gate_occupied() -> bool:
	var gate: Vector3=GATE
	for p in c.game.players.values():
		if in_gate_sweep(p,gate): return true
	# A cached body must not block the gate after a durable departure. A live
	# actor still blocks it even when its model is hidden by the scene.
	var states=c.model.data.five_day.world.get("actors",{})
	for key in w.actors:
		if states.get(key,{}).get("phase","")=="left": continue
		if in_gate_sweep(w.actors[key],gate): return true
	return false

func in_gate_sweep(body,gate: Vector3) -> bool:
	if not is_instance_valid(body): return false
	var at=body.global_position-c.ORIGIN-gate
	return absf(at.x)<3.8 and at.z> -3.8 and at.z<1.0 and absf(at.y)<3

func safe_team() -> bool:
	var body=w.actors.get("alley_figure")
	if not is_instance_valid(body): return false
	if c.model.data.five_day.world.actors.get("alley_figure",{}).get("phase","") not in ["pursuit","leaving"]: return false
	for p in c.game.players.values():
		var at=Space.legacy(c,"B05",p.global_position-c.ORIGIN)
		# Crossing the mouth of the alley establishes the safe road. Faster
		# members may keep moving home instead of waiting on one map marker.
		if p.downed or p.traversing: return false
		if not c.residential_space.inside_home(c,p.global_position) and (at.z< -65.5 or absf(at.y)>.9): return false
		if p.global_position.distance_to(body.global_position)<11: return false
	return not c.game.players.is_empty()

func tick(delta: float):
	var f=c.model.data.five_day
	if not f.world.has("alley"): return
	var s=f.world.alley; var now=float(c.model.data.total_time)
	if float(s.light_at)>=0: s.lamps=clampi(1+int((now-float(s.light_at))/1.1),0,3)
	if s.closing:
		if not gate_occupied():
			s.gate=minf(1,float(s.gate)+delta*2)
			if float(s.gate)>=1: s.closing=false; s.wedged_until=now+7
	elif float(s.wedged_until)>0 and now>=float(s.wedged_until):
		if not gate_occupied(): s.gate=maxf(0,float(s.gate)-delta*1.3)
	if f.event=="D2-04" and not s.escaped:
		s.clear_seconds=float(s.clear_seconds)+delta if safe_team() else 0.0
		if float(s.clear_seconds)>=1.5 and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"escape")):
			# The outcome is the team's physical escape, even when nobody stays
			# within interaction reach of the convenience-store rendezvous marker.
			for id in c.game.players:
				var p=c.game.players[id]
				if p.downed or p.hidden or p.traversing: continue
				w.finish_task("D2-04","escape",{"id":int(id),"online":c.game.players.keys(),"station":"shop_safe","token":c.member_tokens.get(id,""),"all_here":true})
				break

func owns_actor(key: String) -> bool: return key=="alley_figure"

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var s=c.model.data.five_day.world.alley; var now=float(c.model.data.total_time); var elapsed=now-float(s.light_at)
	body.moving=false
	if state.phase=="wall":
		if elapsed>=2.4: state.phase="turn"
	elif state.phase=="turn":
		body.rotation.y=lerp_angle(-PI/2,0,clampf((elapsed-2.4)/1.2,0,1))
		if elapsed>=4.2:
			state.phase="pursuit"; state.until=now+.6
			preload("res://scripts/campaign/five_day_story_feedback.gd").record(c.model,"D2-04","chase_call","",{"id":int(state.target)},"alley_light")
			c.send_message(int(state.target),"往便利店的大路跑！","activity")
	elif state.phase=="pursuit":
		var p=c.game.players.get(int(state.target))
		if not body.pursuit.exposed(p):
			for candidate in c.game.players.values():
				if body.pursuit.exposed(candidate): p=candidate; state.target=candidate.peer_id; break
		if not body.pursuit.exposed(p) or now<float(state.until): body.moving=false; return
		var target=p.global_position
		if float(s.wedged_until)>0 and now>=float(s.wedged_until) and float(s.gate)>0:
			# The actor pulls back before the wedged leaves swing toward it.
			# Without this, its own collision would hold the door shut forever.
			body.travel_speed=2.8; body.move_direct(c.ORIGIN+START,delta); return
		# This surveyed side lane is outside the legacy navmesh. Swept physical
		# segments lead around the shop corner before native street navigation.
		var corner=c.ORIGIN+Space.point(c,"B05",Vector3(25,.16,-74.5))
		# Reaching the surveyed corner advances the route. Its z is -74.5,
		# so using z < -73 alone would aim here forever after arrival.
		if body.near(corner,.4) or Space.legacy(c,"B05",body.position).z>= -73: state["exit_corner_passed"]=true
		if not state.get("exit_corner_passed",false) and Space.legacy(c,"B05",body.position).z< -73 and Space.legacy(c,"B05",p.position-c.ORIGIN).z> -73: target=corner
		elif Space.legacy(c,"B05",body.position).z< -63 and Space.legacy(c,"B05",p.position-c.ORIGIN).z> -63: target=c.ORIGIN+Space.point(c,"B05",Vector3(24,.16,-62))
		body.travel_speed=3.85; body.avatar.locomotion="run"
		if Space.legacy(c,"B05",body.position).z< -63: body.move_direct(target,delta)
		else: body.travel(c,target,delta)
		body.pursuit.present_target(c,body,p,1.4)
	elif state.phase=="leaving":
		body.travel_speed=2.4; body.move_direct(c.ORIGIN+START,delta)
		if body.position.distance_to(START)<.4: state.phase="left"

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.world.get("alley",{})
	props.visible=not s.is_empty()
	for hinge in hinges: hinge.get_child(0).collision_layer=1 if props.visible else 0
	if s.is_empty(): return
	var holds=c.public.five_day.holds
	var isolate_progress=clampf(float(holds.get("isolate",{}).get("progress",0))/float(w.Rules.find_task(c.public,"isolate").get("seconds",1)),0,1)
	var module_progress=clampf(float(holds.get("module",{}).get("progress",0))/float(w.Rules.find_task(c.public,"module").get("seconds",1)),0,1)
	var cover_progress=clampf(float(holds.get("cover",{}).get("progress",0))/float(w.Rules.find_task(c.public,"cover").get("seconds",1)),0,1)
	var step=int(s.step)
	# First withdraw the failed module; then seat the spare from the side
	# tray. The two physical parts stay distinct after interrupted work.
	var seated=Vector3(0,.14,.025); var tray=Vector3(.3,.04,.2)
	spent_module.position=Vector3(-.3,.04,.2) if step>=2 else seated.lerp(Vector3(-.3,.04,.2),clampf(module_progress/.48,0,1))
	module_visual.position=seated if step>=2 else tray.lerp(seated,clampf((module_progress-.48)/.52,0,1))
	tester_visual.visible=step<2
	tester_visual.position=Vector3(.32,-.2,.2).lerp(Vector3(.12,-.02,.16),isolate_progress) if step==0 else Vector3(.12,-.02,.16)
	cover_hinge.rotation.y=-1.35*((1.0-cover_progress) if int(s.step)==2 else 1.0 if int(s.step)==1 else 0.0)
	wedge_visual.visible=float(s.gate)>=.99 and float(s.wedged_until)>float(c.public.total_time)
	if previous_step>=0 and step!=previous_step and step in [1,2,3]: c.game.sound.spatial("switch",c.ORIGIN+PANEL,-25)
	previous_step=step
	for i in lamps.size(): lamps[i].visible=int(s.lamps)>i
	if previous_lamps>=0 and int(s.lamps)>previous_lamps:
		c.game.sound.spatial("switch",c.ORIGIN+Space.point(c,"B05",Vector3(27,3,-83-(int(s.lamps)-1)*4.3)),-24)
	previous_lamps=int(s.lamps)
	for i in hinges.size(): hinges[i].rotation.y=(PI/2 if i==0 else -PI/2)*(1-float(s.gate))
	if previous_gate>=0 and previous_gate<.99 and float(s.gate)>=.99: c.game.sound.spatial("door",c.ORIGIN+GATE,-23)
	previous_gate=float(s.gate)
	panel_label.text=["巷道照明 · 待检修","巷道照明 · 已断路","模块卡扣已就位","盖板已闭合","巷道照明 · 通电"][int(s.step)]
	indicator.light_color=Color("67ffa0") if int(s.step)>0 else Color("ffac43")
	route_label.visible=int(s.lamps)>=2
	gate_label.text="近路 → 便利店大路"
	gate_back_label.text=gate_label.text
	var body=w.actors.get("alley_figure")
	if is_instance_valid(body):
		var state=c.public.five_day.world.actors.alley_figure
		body.visible=state.phase!="left" and int(s.lamps)>=3
		if body.visible and not body.avatar.has_node("AuthoredSmile"):
			var face=w.Assets.instantiate("smile_animation"); face.name="AuthoredSmile"; body.avatar.add_child(face); face.bind(body.avatar)
		body.avatar.model.rotation.z=.14 if state.phase=="turn" else 0.0

func dialogue(task: String) -> String:
	match task:
		"call": return "周师傅：灯又坏了。我这边还没弄完，走不开。换的东西都在维修箱里，你到了给我打电话，我跟你说怎么弄。\n手机地图：便利店东侧巷道。"
		"isolate": return "周师傅：等它亮了再拆。\n测试器确认断路，许可指示亮起。"
		"module": return "周师傅：对，卡扣往你这边扳。\n封装快拆模块接口匹配，卡扣已锁定。"
		"cover": return "盖板锁扣扣紧，合闸位置已可操作。"
		"light": return "第一盏灯亮了。周师傅：亮了吗？"
		"wedge": return "门楔卡住近路门，抵挡只能维持片刻，继续去大路！"
		"escape": return "周师傅：人都出来了吗？先回家。四处门都检查一下，我把要修的位置发给你。\n前门、后门、车库卷帘门、车库室内小门。"
	return ""
