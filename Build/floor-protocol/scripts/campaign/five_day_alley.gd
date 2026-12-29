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
const CLEAR_SECONDS=1.5
var pad: MeshInstance3D
var focus: Area3D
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

func restore():
	strings.restore()
	pad=null; focus=null
	lenses.clear()
	for item in decoration_collisions:
		if is_instance_valid(item[0]): item[0].collision_layer=item[1]
	decoration_collisions=[]; props=null; fittings=null; lamps=[]; hinges=[]; previous_lamps=-1; module_visual=null; spent_module=null; tester_visual=null; wedge_visual=null; cover_hinge=null; previous_step=-1; previous_gate=-1.0

func initialize(event: String):
	if event!="D2-04": return
	c.model.data.five_day.world["alley"]={"step":0,"light_at":-1.0,"lamps":0,"gate":0.0,"wedged_until":-1.0,"closing":false,"escaped":false,"clear_seconds":0.0}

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
		if not f.items.get("wedge",false): return "没带门楔，往便利店跑！"
		return gate_warning(f.world.get("actors",{}))
	if task=="escape":
		if not f.world.actors.has("alley_figure") or f.world.actors.alley_figure.phase not in ["pursuit","leaving"]: return "灯正在依次亮起，留意巷道尽头。"
		if float(s.clear_seconds)<CLEAR_SECONDS: return "全员跑到便利店外的大路上。"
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
				w.Rules.publish_story_sms(c.model,TIP_ID,"周师傅 · 通讯录","嫌北门远就走你家后门。便利店对面，绑黄垫的铁栏能翻。")
		"isolate": s.step=1
		"module": s.step=2
		"cover": s.step=3
		"light":
			s.step=4; s.light_at=float(c.model.data.total_time); s["switched_by"]=int(who.id)
			w.spawn_actor("alley_figure",1,START,"wall"); f.world.actors.alley_figure.yaw=-PI/2; f.world.actors.alley_figure.target=int(who.id); f.world.actors.alley_figure["exit_corner_passed"]=false
		"wedge":
			s.closing=true; s["pulled_at"]=float(c.model.data.total_time)
			s["pulled_by"]=int(who.id)
		"escape": s.escaped=true; f.world.actors.alley_figure.phase="leaving"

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

func on_road(p) -> bool:
	var at=Space.legacy(c,"B05",p.global_position-c.ORIGIN)
	return (at.z>=ROAD_Z and absf(at.y)<=.9) or c.residential_space.inside_home(c,p.global_position)

func chaseable(body,p) -> bool:
	return body.pursuit.exposed(p) and not on_road(p)

func safe_team() -> bool:
	var body=w.actors.get("alley_figure")
	if not is_instance_valid(body): return false
	if c.model.data.five_day.world.actors.get("alley_figure",{}).get("phase","") not in ["pursuit","leaving"]: return false
	for p in c.game.players.values():
		if p.downed or p.traversing: return false
		if on_road(p): continue
		# A lead can still earn an early escape on the forecourt. Once on
		# the road, a close pursuer can neither reset the clock nor hit.
		var at=Space.legacy(c,"B05",p.global_position-c.ORIGIN)
		if at.z< -69.5 or absf(at.y)>.9: return false
		if p.global_position.distance_to(body.global_position)<11: return false
	return not c.game.players.is_empty()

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
	if f.event=="D2-04" and not s.escaped:
		s.clear_seconds=float(s.clear_seconds)+delta if safe_team() else 0.0
		if float(s.clear_seconds)>=CLEAR_SECONDS and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"escape")):
			# The outcome is the team's physical escape, even when nobody stays
			# within interaction reach of the convenience-store rendezvous marker.
			for id in c.game.players:
				var p=c.game.players[id]
				if p.downed or p.hidden or p.traversing: continue
				w.finish_task("D2-04","escape",{"id":int(id),"online":c.game.players.keys(),"station":"shop_safe","token":c.member_tokens.get(id,""),"all_here":true})
				break

func owns_actor(key: String) -> bool: return key=="alley_figure"

func figure_point() -> Vector3:
	var body=w.actors.get("alley_figure")
	return (body.global_position if is_instance_valid(body) else c.ORIGIN+START)+Vector3.UP*1.46

func panel_point() -> Vector3:
	var step=int(c.public.five_day.world.get("alley",{}).get("step",0))
	if not is_instance_valid(fittings) or step<0 or step>3: return c.ORIGIN+PANEL
	var part=fittings.lever if step==3 else fittings.handle(["isolate","module","cover"][step])
	return part.global_position

func running_out(p) -> bool:
	var at=p.global_position-c.ORIGIN-GATE
	# A physical exit, not a sight check. Include the whole gate and the
	# turn towards the road, but not someone in the shop behind the wall.
	return absf(at.y)<1.6 and at.z> -5.2 and at.z<14. and at.x> -3.6 and at.x<5.4

func witnessed() -> bool:
	var face=figure_point()
	for p in c.game.players.values():
		if p.downed or p.hidden or p.traversing: continue
		if running_out(p): return true
		if p.get("focus_blocked")==true or (p.local and c.game.ui_block): continue
		var eye=p.global_position+Vector3.UP*(1.02 if p.crouching else 1.52)
		if absf(eye.y-face.y)>2.5 or eye.distance_squared_to(face)>22.*22.: continue
		var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
		# Let a peripheral glimpse of either the face or the torso count
		# from anywhere along the lane, even beside the cabinet or a pole.
		for at in [face,face-Vector3.UP*.55]:
			if forward.dot(eye.direction_to(at))>.62 and c.game.clear_line(eye,at): return true
	return false

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var s=c.model.data.five_day.world.alley; var now=float(c.model.data.total_time); var elapsed=now-float(s.light_at)
	body.moving=false
	if state.phase=="wall":
		# The wall mark comes from the older map; find this street's
		# pavement with the same body before the light exposes the shoes.
		if not body.is_on_floor(): body.move_direct(body.global_position,delta)
		# Give someone listening at the box a chance to see the turn.
		# Running for the exit or looking away cannot freeze the pursuit.
		if elapsed>=2.4 and (elapsed>=5.4 or witnessed()):
			state.phase="turn"; state["turned_at"]=now
	elif state.phase=="turn":
		var turning=now-float(state.get("turned_at",float(s.light_at)+2.4))
		body.rotation.y=lerp_angle(-PI/2,0,clampf(turning/1.2,0,1))
		if turning>=1.8:
			state.phase="pursuit"; state.until=now+.6
			s["pull_at"]=now+.6
	elif state.phase=="pursuit":
		if body.position.z>=GATE.z-.6: s["loose"]=true
		if not s.get("loose",false) and Strings.tick(self,body,s,now,delta): return
		var p=c.game.players.get(int(state.target))
		if not chaseable(body,p):
			p=null
			for candidate in c.game.players.values():
				if chaseable(body,candidate): p=candidate; state.target=candidate.peer_id; break
		if p==null or now<float(state.until): return
		var target=p.global_position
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
		# This surveyed side lane is outside the legacy navmesh. Swept physical
		# segments lead around the shop corner before native street navigation.
		var corner=c.ORIGIN+Space.point(c,"B05",Vector3(25,.16,-74.5))
		# Reaching the surveyed corner advances the route. Its z is -74.5,
		# so using z < -73 alone would aim here forever after arrival.
		if body.near(corner,.4) or Space.legacy(c,"B05",body.position).z>= -73: state["exit_corner_passed"]=true
		if not state.get("exit_corner_passed",false) and Space.legacy(c,"B05",body.position).z< -73 and Space.legacy(c,"B05",p.position-c.ORIGIN).z> -73: target=corner
		body.travel_speed=3.85 if s.get("loose",false) else Strings.speed(s,now)
		if body.travel_speed<.05:
			body.pursuit.present_target(c,body,p,1.4)
			return
		if not s.get("calling",false):
			s["calling"]=true
			preload("res://scripts/campaign/five_day_story_feedback.gd").record(c.model,"D2-04","chase_call","",{"id":int(state.target)},"alley_light")
		if Space.legacy(c,"B05",body.position).z<ROAD_Z: body.move_direct(target,delta)
		else: body.travel(c,target,delta)
		body.pursuit.present_target(c,body,p,1.4)
	elif state.phase=="leaving":
		body.travel_speed=2.4; body.move_direct(c.ORIGIN+START,delta)
		if body.position.distance_to(START)<.4: state.phase="left"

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
	if s.is_empty(): return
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
	if is_instance_valid(body):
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
