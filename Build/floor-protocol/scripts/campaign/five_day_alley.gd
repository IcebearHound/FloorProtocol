extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Street=preload("res://scripts/campaign/dusk_lamps.gd")
const Saddle=preload("res://scripts/campaign/alley_saddle.gd")
const Strings=preload("res://scripts/campaign/lamp_strings.gd")
const PAD="five_alley_pad"
const ONSITE="D2-04/onsite"
const TIP_ID="D2-04/zhou_fence"
# Street navigation starts here, beyond the forecourt and shop corner.
const ROAD_Z=-63.
const RELEASE_GAP=1.85
const BLOWS=[.35,.86,1.38,2.46]
const VANISH=2.66
var pad: MeshInstance3D
var focus: Area3D
## One host clock owns the reveal, collision gate and pursuit. All transforms
## are persisted in world state; a late client only presents that state.
const BINDINGS={"alley_panel":"five_alley_panel","alley_gate":"five_alley_gate","shop_safe":"five_shop_safe"}
var PANEL:
	get: return Space.point(c,"B05",Vector3(24.3,1.25,-85.9))
var START:
	get: return Space.point(c,"B05",Vector3(26.4,.16,-91.6))
var GATE:
	get: return Space.point(c,"B05",Vector3(27.05,.15,-79.5))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var lamps=[]
var strings=Strings.new()
var lenses: Array[BaseMaterial3D]=[]
var hinges=[]
var fittings: Node3D
var previous_lamps=-1
var decoration_collisions=[]
var module_visual: Node3D
var spent_module: Node3D
var tester_visual: Node3D
var wedge_visual: Node3D
var cover_hinge: Node3D
var previous_step=-1
var previous_gate=-1.0
var footprints: Array[Vector3]=[]
var tracked=0

func setup(world):
	w=world; c=w.c
	props=Node3D.new(); props.name="AlleyRepairAndEscape"; w.root.add_child(props)
	w.anchor("five_alley_panel","后巷配电箱",PANEL,Space.point(c,"B05",Vector3(25.2,.16,-85.9)))
	if c.map.get_meta("layout_revision","")=="huaiyin-v6":
		w.anchor(PAD,"检修护垫",Saddle.MARK+Vector3.DOWN*.43,Saddle.MARK+Vector3(0,.15-Saddle.MARK.y,1.16))
		focus=c.targets[PAD]
		# Only the sight ray uses this area. It must protrude on both faces
		# of the 26 cm solid bay; the vault itself queries solids only.
		focus.get_child(0).shape.size=Vector3(Saddle.WIDTH*2.,.7,.32)
		focus.collision_layer=0
	# Imported leaf piles are decoration, not invisible walls across the lane.
	for node in c.map.get_node("Buildings/B05").get_children():
		if str(node.name).begins_with("Dry_leaves"):
			for body in node.find_children("*","StaticBody3D",true,false):
				decoration_collisions.append([body,body.collision_layer]); body.collision_layer=0
	w.anchor("five_alley_gate","铁门拉绳",GATE+Vector3(0,1,1),GATE+Vector3(0,0,1.8))
	w.anchor("five_shop_safe","便利店外的大路",Space.point(c,"B05",Vector3(24,1.3,-59.4)),Space.point(c,"B05",Vector3(24,.16,-58.7)))
	c.targets.five_alley_gate.get_child(0).shape.size=Vector3(.69,1.24,.41)
	c.targets.five_alley_panel.get_child(0).shape.size=Vector3(.69,.74,.83)
	# Preserve the original fuse box. Authored internals and lid move with
	# authoritative hold progress, so interruption/rejoin retains their pose.
	var mount=Node3D.new(); props.add_child(mount); mount.position=PANEL; mount.rotation.y=PI/2
	module_visual=w.Assets.instantiate("lighting_module"); mount.add_child(module_visual); module_visual.position=Vector3(0,.14,.025)
	spent_module=w.Assets.instantiate("lighting_module"); mount.add_child(spent_module); spent_module.position=module_visual.position
	tester_visual=w.Assets.instantiate("power_tester"); mount.add_child(tester_visual); tester_visual.position=Vector3(.32,-.2,.2); tester_visual.rotation.x=PI/2
	wedge_visual=w.Assets.instantiate("door_wedge"); props.add_child(wedge_visual); wedge_visual.position=GATE+Vector3(.08,.025,.03)
	cover_hinge=Node3D.new(); mount.add_child(cover_hinge); cover_hinge.position=Vector3(-.15,0,.158)
	var cover=w.Assets.instantiate("repair_cover"); cover_hinge.add_child(cover); cover.position.x=.15
	fittings=preload("res://scripts/campaign/alley_fittings.gd").new()
	props.add_child(fittings); fittings.setup(self,mount)
	var source: MeshInstance3D
	for node in c.map.get_node("StreetLights").get_children():
		if node is MeshInstance3D: source=node; break
	if source:
		var base=preload("res://scripts/campaign/huaiyin_streetlights.gd").pole_base(source)
		for i in 3:
			var mesh=source.duplicate(); props.add_child(mesh); mesh.global_transform=source.global_transform
			mesh.global_position+=c.ORIGIN+Space.point(c,"B05",Vector3(29.4,.15,-83-i*4.3))-base
			var socket=c.ORIGIN+Space.point(c,"B05",Vector3(27.7,4.8,-83-i*4.3))
			# Prepared and direct map loads duplicate the pole at different
			# times. The reveal needs its own switched glass either way.
			for surface in mesh.mesh.get_surface_count():
				var lens=mesh.get_active_material(surface)
				if lens is BaseMaterial3D and lens.resource_name==Street.STREET_GLASS:
					lens=lens.duplicate(); lens.emission_energy_multiplier=0.
					mesh.set_surface_override_material(surface,lens)
					socket=mesh.to_global(Street.socket(mesh.mesh,surface))
					lenses.append(lens)
					break
			var light=OmniLight3D.new(); props.add_child(light); light.position=Space.point(c,"B05",Vector3(27.7,4.8,-83-i*4.3)); light.omni_range=7; light.light_energy=2; light.light_color=Color("ffe3b5"); lamps.append(light)
			strings.record(mesh,c.ORIGIN+Space.point(c,"B05",Vector3(29.4,.15,-83-i*4.3)),light,socket)
	var lib=preload("res://scripts/asset_library.gd").new()
	for side in 2:
		var hinge=Node3D.new(); props.add_child(hinge); hinge.position=GATE+Vector3(-3.35 if side==0 else 3.35,0,0); hinges.append(hinge)
		var body=AnimatableBody3D.new(); hinge.add_child(body); body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=2
		var sign=1 if side==0 else -1
		for i in 3:
			var mesh=preload("res://assets/five-day/metal_gate.scn").instantiate(); var bounds=lib.bounds(mesh); mesh.scale=Vector3(1.12/bounds.size.x,2.25/bounds.size.y,1)
			mesh.position=Vector3((i*1.12 if side==0 else -(i+1)*1.12),0,0)-bounds.position*mesh.scale; body.add_child(mesh)
		var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new(); collision.shape.size=Vector3(3.35,2.25,.12); collision.position=Vector3(sign*1.675,1.125,0); body.add_child(collision)

func silence():
	if is_instance_valid(fittings) and is_instance_valid(fittings.wail) and fittings.wail.playing: fittings.wail.stop()

func restore():
	silence()
	footprints.clear(); tracked=0
	strings.restore()
	pad=null; focus=null
	lenses.clear()
	for item in decoration_collisions:
		if is_instance_valid(item[0]): item[0].collision_layer=item[1]
	decoration_collisions=[]; props=null; fittings=null; lamps=[]; hinges=[]; previous_lamps=-1; module_visual=null; spent_module=null; tester_visual=null; wedge_visual=null; cover_hinge=null; previous_step=-1; previous_gate=-1.0

func initialize(event: String):
	if event!="D2-04": return
	c.model.data.five_day.world["alley"]={"step":0,"light_at":-1.0,"lamps":0,"gate":0.0,"wedged_until":-1.0,"closing":false,"escaped":false}

# A caller can reach Zhou from the box, not from the kitchen. The physical
# task stays independent, including when the phone has no charge or signal.
func can_call(f: Dictionary,p,member: String) -> bool:
	if f.event!="D2-04" or f.failed or not f.done.has("call") or f.done.has("isolate"): return false
	if member.is_empty() or member in f.world.get("alley",{}).get("callbacks",[]): return false
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.captured or p.lift_riding: return false
	var panel=c.targets.get("five_alley_panel")
	return is_instance_valid(panel) and c.Reach.accessible(p,panel,w.interaction.SCENE_RANGE)

func offer() -> bool:
	var id=c.game.multiplayer.get_unique_id()
	var member=c.public.get("physical_items",{}).get("members",{}).get(str(id),"")
	return can_call(c.public.five_day,c.game.local_player,member)

func call_from_box(who: Dictionary):
	var f=c.model.data.five_day
	if not c.phone_power.voice_online(who.id) or c.phone_power.docked(who.id): return
	if not can_call(f,c.game.players.get(who.id),who.token): return
	var state=f.world.alley
	if not state.has("callbacks"): state.callbacks=[]
	state.callbacks.append(who.token)
	preload("res://scripts/campaign/five_day_story_feedback.gd").record(c.model,f.event,"onsite","",who,"phone")
	w.commit()

func pad_hint() -> String:
	var p=c.game.local_player
	if not is_instance_valid(focus) or focus.collision_layer==0: return ""
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.captured or p.lift_riding or p.dev_flying: return ""
	# The director already handles the actionable Space prompt, refusals
	# and the in-flight session. This marker only guides a distant approach.
	return "靠近黄垫，正对围墙" if p.stamina>=c.fence_vault.COST else "体力不足，也可以走北门"

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D2-04": return ""
	var f=c.model.data.five_day; var s=f.world.alley
	if task=="wedge":
		if not f.items.get("wedge",false): return "没带门楔，快跑回家！"
		return gate_warning(f.world.get("actors",{}))
	if task=="escape":
		var row=f.world.actors.get("alley_figure",{})
		if row.get("phase","")!="pounding" or not safe_team(): return "跑回家，进屋关好前门！"
		var body=w.actors.get("alley_figure")
		if not is_instance_valid(body) or not at_door(body) or float(c.model.data.total_time)-float(s.pound_at)<VANISH: return "别开门！"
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
		"call":
			if is_instance_valid(focus):
				w.Rules.publish_story_sms(c.model,TIP_ID,"周师傅 · 通讯录","嫌北门远，就走你家后门。\n便利店对面，绑黄垫的铁栏能翻。")
		"isolate": s.step=1
		"module": s.step=2
		"cover": s.step=3
		"light":
			s.step=4; s.light_at=float(c.model.data.total_time); s["switched_by"]=int(who.id)
			var owner=c.model.connected_members.get(int(who.id),"")
			if not owner.is_empty(): s["switch_owner"]=owner
			w.spawn_actor("alley_figure",1,START,"wall"); f.world.actors.alley_figure.yaw=-PI/2; f.world.actors.alley_figure.target=int(who.id); f.world.actors.alley_figure["exit_corner_passed"]=false
		"wedge":
			s.closing=true; s["pulled_at"]=float(c.model.data.total_time)
			s["pulled_by"]=int(who.id)
		"escape":
			s.escaped=true
			s["switched_by"]=operator_id(s)
			s.erase("switch_owner")
			var row=f.world.actors.alley_figure
			row.phase="left"; row.moving=false
			footprints.clear(); tracked=0

# Share eligibility, not authority. A client previews the last replicated
# actors; the host tests its own live bodies again before spending the wedge.
func gate_warning(states: Dictionary) -> String:
	for player in c.game.players.values():
		if player.global_position.z-c.ORIGIN.z<GATE.z+1: return "等同伴过门"
	return "铁门被挡住了，快跑！" if gate_occupied(0.,states) else ""

func gate_occupied(closed: float=0.,states=null) -> bool:
	var gate: Vector3=GATE
	for p in c.game.players.values():
		if in_gate_sweep(p,gate,closed): return true
	# A cached body must not block the gate after a durable departure. A live
	# actor still blocks it even when its model is hidden by the scene.
	if states==null: states=c.model.data.five_day.world.get("actors",{})
	for key in w.actors:
		if states.get(key,{}).get("phase","")=="left": continue
		if in_gate_sweep(w.actors[key],gate,closed): return true
	return false

func in_gate_sweep(body,gate: Vector3,closed: float=0.) -> bool:
	if not is_instance_valid(body): return false
	var at=body.global_position-c.ORIGIN-gate
	if absf(at.y)>=3. or absf(at.x)>3.88 or at.z>=1.: return false
	if at.z>=0.: return true
	# The two leaves sweep quarter discs about their hinges. A pursuer
	# behind a nearly closed leaf is no longer in its remaining arc.
	var local=Vector2(3.35-absf(at.x),-at.z)
	var axis=Vector2.RIGHT.rotated(clampf(local.angle(),0.,PI*.5*(1.-closed)))
	var nearest=axis*clampf(local.dot(axis),0.,3.35)
	return nearest.distance_squared_to(local)<.52*.52

# A reconnected operator can have a different seat. A replacement in the
# old seat must not inherit the forced camera or the runner's spoken line.
func operator_id(s: Dictionary,fallback: int=0) -> int:
	if not s.has("switch_owner"): return int(s.get("switched_by",fallback))
	var peer=c.model.connected_members.find_key(s.switch_owner)
	return int(peer) if peer!=null else 0

# The breaker operator is held from the switch throw, including the brief
# darkness. Remote teammates elsewhere never have their view taken over.
func locked(view: Dictionary,id: int) -> bool:
	var f=view.get("five_day",{})
	if f.get("event","")!="D2-04" or f.get("failed",false): return false
	var row=f.world.get("actors",{}).get("alley_figure",{})
	return id>0 and row.get("phase","") in ["wall","turn","rush"] and operator_id(f.world.get("alley",{}),int(row.get("target",0)))==id

func face_runner(p,delta: float):
	var s=c.public.five_day.world.alley
	if float(c.public.total_time)-float(s.light_at)<.24: return
	var ray=figure_point()-p.camera.global_position
	var follow=1.-exp(-delta*10.)
	p.yaw=lerp_angle(p.yaw,atan2(-ray.x,-ray.z),follow)
	p.pitch=lerpf(p.pitch,atan2(ray.y,Vector2(ray.x,ray.z).length()),follow)
	p.target_yaw=p.yaw

# The home's volume includes the outside steps. Test the interior side of
# the fixed frame even while the hinged leaf is still swinging.
func inward() -> Vector3:
	var direction=c.Layout.home_point(c,"EntryInside")-c.Layout.home_point(c,"Visitor")
	direction.y=0.
	return direction.normalized()

func inside(p) -> bool:
	if not c.residential_space.inside_home(c,p.global_position): return false
	return (p.global_position-c.targets.home_door.global_position).dot(inward())>.58

func chaseable(body,p) -> bool:
	return body.pursuit.exposed(p) and not inside(p)

func household_inside() -> bool:
	for p in c.game.players.values():
		if p.downed or p.traversing or not inside(p): return false
	return not c.game.players.is_empty()

func safe_team() -> bool:
	return household_inside() and w.interaction.closed("home_door")

func doorstep() -> Vector3:
	var at=c.targets.home_door.global_position-inward()*.74
	at.y=c.Layout.home_point(c,"Visitor").y
	return at

func at_door(body) -> bool:
	var gap=c.targets.home_door.global_position-body.global_position
	gap.y=0.
	return body.near(doorstep(),.42) and gap.dot(inward())>.31

func tick(delta: float):
	var f=c.model.data.five_day
	if not f.world.has("alley"): return
	var s=f.world.alley; var now=float(c.model.data.total_time)
	if float(s.light_at)>=0: s.lamps=clampi(1+int((now-float(s.light_at))/1.1),0,3)
	if s.closing:
		if not gate_occupied(float(s.gate)):
			s.gate=minf(1,float(s.gate)+delta*2)
			if float(s.gate)>=1: s.closing=false; s.wedged_until=now+7
	elif float(s.wedged_until)>0 and now>=float(s.wedged_until):
		if not gate_occupied(): s.gate=maxf(0,float(s.gate)-delta*1.3)
	if f.event!="D2-04" or s.escaped: return
	var row=f.world.actors.get("alley_figure",{})
	if row.get("phase","") not in ["pursuit","pounding"]: return
	var home=household_inside()
	s["arrived"]=home
	if home and c.model.flag("home_door_open") and not s.get("slammed",false):
		# Only after the last capsule crosses. The ordinary leaf animation,
		# separation and collision still have to finish before the first hit.
		w.set_door("home_door",false)
		s["slammed"]=true
	if not home and s.get("slammed",false): s.slammed=false
	var body=w.actors.get("alley_figure")
	if not home or not w.interaction.closed("home_door") or not is_instance_valid(body) or not at_door(body):
		if row.phase=="pounding":
			row.phase="pursuit"; s.erase("pound_at")
		return
	if row.phase!="pounding":
		body.pursuit.reset(); body.velocity=Vector3.ZERO; body.moving=false
		var toward=inward()
		body.rotation.y=atan2(toward.x,toward.z)
		row.yaw=body.rotation.y
		row.erase("tell"); row.moving=false; row.phase="pounding"
		s["pound_at"]=now
	if now-float(s.pound_at)<VANISH: return
	var id=escape_witness(s)
	w.finish_task("D2-04","escape",{"id":int(id),"online":c.game.players.keys(),"station":"home_door","token":c.member_tokens.get(id,""),"all_here":true})

func escape_witness(s: Dictionary) -> int:
	var id=operator_id(s)
	if c.game.players.has(id): return id
	# This is still a team escape if the operator left. The survivor by
	# the door hears the last blow; no one impersonates the missing caller.
	var closest=INF
	for peer in c.game.players:
		var gap=c.game.players[peer].global_position.distance_squared_to(c.targets.home_door.global_position)
		if gap<closest:
			closest=gap
			id=int(peer)
	return id

func owns_actor(key: String) -> bool: return key=="alley_figure"

func figure_point() -> Vector3:
	var body=w.actors.get("alley_figure")
	return (body.global_position if is_instance_valid(body) else c.ORIGIN+START)+Vector3.UP*1.46

func panel_point() -> Vector3:
	var step=int(c.public.five_day.world.get("alley",{}).get("step",0))
	if not is_instance_valid(fittings) or step<0 or step>3: return c.ORIGIN+PANEL
	var part=fittings.lever if step==3 else fittings.handle(["isolate","module","cover"][step])
	return part.global_position

# Short-lived samples, not a second authority or extra network traffic.
# Follow the actual bends a runner took through the street. Rejoining,
# changing targets and the fence shortcut fall back to native navigation.
func remember(p):
	if tracked!=p.peer_id:
		footprints.clear(); tracked=p.peer_id
	var at=p.global_position
	if Space.legacy(c,"B05",at-c.ORIGIN).z<ROAD_Z: return
	if not footprints.is_empty():
		var last=footprints.back()
		if at.distance_squared_to(last)<.36: return
		if at.distance_to(last)>2. or absf(at.y-last.y)>.65: footprints.clear()
	footprints.append(at)
	if footprints.size()>96: footprints.pop_front()

# A02's navmesh slopes up the sides of the porch, but the collision mesh
# has a solid skirt there. Only the front has three walkable treads. Infer
# the leg from the capsule, so a side contact survives a reload or retarget.
func approach_porch(body,target: Vector3,apron: Vector3,delta: float):
	if at_door(body):
		body.velocity=Vector3.ZERO
		return
	var at=body.global_position
	var side=at.x-apron.x
	var goal=apron
	# Someone already on the landing behind a post need not descend.
	var on_landing=at.y>apron.y+.21 and at.z<apron.z-2.1 and absf(side)<.85
	if on_landing or absf(side)<.50:
		goal=target
	elif at.z<apron.z-.30:
		# Clear the posts before turning across the foot of the stairs.
		goal.x=apron.x+signf(side)*maxf(1.9,absf(side))
	var precise=body.precise_steps
	body.precise_steps=true
	body.move_direct(goal,delta)
	body.precise_steps=precise

func run_street(body,target: Vector3,home: bool,delta: float):
	while not footprints.is_empty() and body.near(footprints[0],.26):
		footprints.pop_front()
	# Never trail a resident through the front door, even if it is open.
	var trace_home=home and not footprints.is_empty() and footprints.back().distance_to(target)<3. and not body.near(target,3.)
	if home:
		var apron=c.ORIGIN+Space.point(c,"A02",Vector3(-12.86,.16,-14.25))
		var offset=body.global_position-apron
		if absf(offset.x)<2.5 and offset.z>=-4.6 and offset.z<.65:
			footprints.clear()
			approach_porch(body,target,apron,delta)
			return
		if not trace_home:
			footprints.clear()
			target=apron
	if not footprints.is_empty():
		target=footprints[0]
	if (not home or trace_home) and body.near(target,2.4):
		body.move_direct(target,delta)
		c.compound_gates.contact(body)
		if not body.moving and not footprints.is_empty(): footprints.clear()
	else:
		body.travel(c,target,delta)
		# Don't keep steering into a missed footfall behind a closing gate.
		if not body.moving and not footprints.is_empty(): footprints.clear()

func release_runner(state: Dictionary,s: Dictionary,now: float):
	state.phase="pursuit"
	# Leave enough time for a half-turn before the first possible windup.
	state.until=now+.88
	s["pull_at"]=state.until
	if not s.get("calling",false) and c.game.players.has(int(state.target)):
		s["calling"]=true
		preload("res://scripts/campaign/five_day_story_feedback.gd").record(c.model,"D2-04","chase_call","",{"id":int(state.target)},"alley_light")

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var s=c.model.data.five_day.world.alley; var now=float(c.model.data.total_time); var elapsed=now-float(s.light_at)
	body.moving=false
	if s.escaped or state.phase=="leaving": # Retire the walk-back in older saves.
		state.phase="left"; body.velocity=Vector3.ZERO; return
	if state.phase in ["wall","turn","rush"]: state.target=operator_id(s,int(state.get("target",0)))
	if state.phase=="wall":
		if not body.is_on_floor(): body.move_direct(body.global_position,delta)
		if elapsed>=2.4:
			state.phase="turn"; state["turned_at"]=now
	elif state.phase=="turn":
		var turning=now-float(state.get("turned_at",float(s.light_at)+2.4))
		body.rotation.y=lerp_angle(-PI/2,0,smoothstep(.15,1.12,turning))
		if turning>=1.42:
			state.phase="rush"; state["rush_at"]=now
	elif state.phase=="rush":
		var operator=c.game.players.get(int(state.target))
		var age=now-float(state.rush_at)
		# Loss of the operator or a blocked lane must not strand a camera.
		if not body.pursuit.exposed(operator) or age>2.6:
			release_runner(state,s,now); return
		body.travel_speed=lerpf(1.7,6.8,smoothstep(0.,.65,age))
		body.move_direct(operator.global_position,delta)
		if body.near(operator.global_position,RELEASE_GAP):
			body.velocity=Vector3.ZERO
			release_runner(state,s,now)
	elif state.phase=="pursuit":
		if body.position.z>=GATE.z-.6: s["loose"]=true
		if not s.get("loose",false) and Strings.tick(self,body,s,now,delta): return
		var p=c.game.players.get(int(state.target))
		if not chaseable(body,p):
			p=null
			for candidate in c.game.players.values():
				if chaseable(body,candidate): p=candidate; state.target=candidate.peer_id; break
		if now<float(state.until): return
		var home=household_inside()
		if p==null and not home: return
		if p!=null: remember(p)
		var target=doorstep() if home else p.global_position
		# The open shortcut buys one hesitation under the sign.
		if not s.has("glare_at") and not s.closing and float(s.wedged_until)<0 and body.position.z>=GATE.z-1.4 and target.z>c.ORIGIN.z+GATE.z+1.0:
			s["glare_at"]=now
		if s.has("glare_at") and now-float(s.glare_at)<1.35:
			body.rotation.y=rotate_toward(body.rotation.y,-.85,delta*3.1)
			return
		# The rattle stops the runner at the moving leaf. If a saved body
		# is already inside its arc, back out instead of pinning it open.
		if s.closing and now-float(s.get("pulled_at",now-.6))<.6:
			if in_gate_sweep(body,GATE,float(s.gate)):
				body.travel_speed=2.8; body.move_direct(c.ORIGIN+START,delta)
			return
		if float(s.gate)>=.999 and now<float(s.wedged_until):
			# The catch only kicks when the pursuing body reaches the shut
			# mesh. A distant pull is not a hit, nor is an open doorway.
			var gap=GATE.z-body.position.z
			if not s.has("impact_at") and gap>=0. and gap<.43 and absf(body.position.x-GATE.x)<3.25 and target.z>c.ORIGIN.z+GATE.z:
				s["impact_at"]=now
				s["impact_x"]=body.position.x-GATE.x
			if s.has("impact_at") and now-float(s.impact_at)<.68:
				body.rotation.y=0.; return
		if float(s.wedged_until)>0 and now>=float(s.wedged_until) and float(s.gate)>0:
			# The actor pulls back before the wedged leaves swing toward it.
			# Without this, its own collision would hold the door shut forever.
			body.travel_speed=2.8; body.move_direct(c.ORIGIN+START,delta); return
		# The street is a navigation handoff, never an immunity boundary.
		# Cross the full verge before turning west, even after a long wedge.
		var at=Space.legacy(c,"B05",body.position)
		var goal=Space.legacy(c,"B05",target-c.ORIGIN)
		var corner=c.ORIGIN+Space.point(c,"B05",Vector3(25,.16,-74.5))
		if body.near(corner,.4) or at.z>=-73.: state["exit_corner_passed"]=true
		if at.z>=ROAD_Z: state["street"]=true
		var distance=body.global_position.distance_to(target)
		body.travel_speed=lerpf(3.55,6.65,smoothstep(3.,11.,distance)) if s.get("loose",false) else Strings.speed(s,now)
		if body.travel_speed>=.05:
			if state.get("street",false):
				run_street(body,target,home,delta)
			else:
				if not state.get("exit_corner_passed",false) and goal.z> -73.: target=corner
				elif goal.z>=ROAD_Z: target=c.ORIGIN+Space.point(c,"B05",Vector3(24,.16,-62.))
				body.move_direct(target,delta)
		if p!=null: body.pursuit.present_target(c,body,p,1.4)

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.world.get("alley",{})
	if is_instance_valid(focus):
		var active=c.public.five_day.event=="D2-04" and not s.is_empty()
		if active and not is_instance_valid(pad): pad=Saddle.new().build(props)
		if is_instance_valid(pad): pad.visible=active
		var layer=4 if active else 0
		if focus.collision_layer!=layer: focus.collision_layer=layer
	props.visible=not s.is_empty()
	for hinge in hinges: hinge.get_child(0).collision_layer=1 if props.visible else 0
	if s.is_empty():
		silence(); return
	var holds=c.public.five_day.holds
	var isolate_progress=clampf(float(holds.get("isolate",{}).get("progress",0))/float(w.Rules.find_task(c.public,"isolate").get("seconds",1)),0,1)
	var module_progress=clampf(float(holds.get("module",{}).get("progress",0))/float(w.Rules.find_task(c.public,"module").get("seconds",1)),0,1)
	var cover_progress=clampf(float(holds.get("cover",{}).get("progress",0))/float(w.Rules.find_task(c.public,"cover").get("seconds",1)),0,1)
	var step=int(s.step)
	# First withdraw the failed module; then seat the spare from the side
	# tray. The two physical parts stay distinct after interrupted work.
	fittings.work=isolate_progress if step==0 else module_progress if step==1 else cover_progress
	fittings.Feed.move_case(spent_module,-1.,1. if step>=2 else clampf(module_progress/.48,0.,1.))
	fittings.Feed.move_case(module_visual,1.,0. if step>=2 else clampf((1.-module_progress)/.48,0.,1.))
	# The spring returns the tester to its stop as the hatch closes.
	var slide=smoothstep(.03,.75,isolate_progress) if step==0 else 1. if step==1 else 1.-smoothstep(.51,.96,cover_progress) if step==2 else 0.
	tester_visual.position=Vector3(.285,-.177,.238).lerp(Vector3(.122,-.167,.238),slide)
	var angle=smoothstep(.812,1.,isolate_progress) if step==0 else 1. if step==1 else 1.-smoothstep(.08,.92,cover_progress) if step==2 else 0.
	cover_hinge.rotation.y=-1.35*angle
	wedge_visual.visible=float(s.gate)>=.99 and float(s.wedged_until)>float(c.public.total_time)
	if previous_step>=0 and step!=previous_step and step in [1,2,3]: c.game.sound.spatial("switch",c.ORIGIN+PANEL,-25)
	previous_step=step
	if previous_lamps!=int(s.lamps):
		for i in lamps.size(): lamps[i].visible=int(s.lamps)>i
		for i in lenses.size(): lenses[i].emission_energy_multiplier=Street.STREET_EMISSION if int(s.lamps)>i else 0.
	if previous_lamps>=0 and int(s.lamps)>previous_lamps:
		c.game.sound.spatial("switch",c.ORIGIN+Space.point(c,"B05",Vector3(27,3,-83-(int(s.lamps)-1)*4.3)),-24)
	previous_lamps=int(s.lamps)
	for i in hinges.size(): hinges[i].rotation.y=(PI/2 if i==0 else -PI/2)*(1-float(s.gate))
	if previous_gate>=0 and previous_gate<.99 and float(s.gate)>=.99: c.game.sound.spatial("door",c.ORIGIN+GATE,-23)
	previous_gate=float(s.gate)
	fittings.refresh(s,float(c.public.total_time),isolate_progress)
	var body=w.actors.get("alley_figure")
	if is_instance_valid(body) and c.public.five_day.world.actors.has("alley_figure"):
		var state=c.public.five_day.world.actors.alley_figure
		body.visible=state.phase!="left" and int(s.lamps)>=3
		if body.visible and not body.avatar.has_node("AuthoredSmile"):
			var face=w.Assets.instantiate("smile_animation"); face.name="AuthoredSmile"; body.avatar.add_child(face); face.bind(body.avatar)
		var recoil=clampf((float(c.public.total_time)-float(s.get("glare_at",-10.)))/1.35,0.,1.)
		# The turn bends at the spine; tilting the imported model itself
		# used to swing the shoes off the ground.
		body.avatar.model.rotation.z=-.14*sin(PI*recoil)
		fittings.passage(self,body,state,s,float(c.public.total_time))
		strings.present(self,body,state,s,float(c.public.total_time))
	else: silence()

func dialogue(task: String) -> String:
	match task:
		"call": return "周师傅：灯又坏了。我这边还没弄完，走不开。换的东西都在维修箱里，你到了给我打电话，我跟你说怎么弄。\n手机地图：便利店东侧巷道。"
		"isolate": return "周师傅：等它亮了再拆。\n测试器确认断路，许可指示亮起。"
		"module": return "周师傅：对，卡扣往你这边扳。\n封装快拆模块接口匹配，卡扣已锁定。"
		"cover": return "盖板锁扣扣紧，合闸位置已可操作。"
		"light": return "第一盏灯亮了。周师傅：亮了吗？"
		"wedge": return "铁门只能挡一会儿，快跑回家！"
		"escape": return "门外突然安静了。"
	return ""
