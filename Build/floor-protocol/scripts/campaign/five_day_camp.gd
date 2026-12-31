extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const KEY="compound_G-E"
const BINDINGS={"camp_survivor":"five_camp_survivor","compound_gate":"five_camp_gate","compound_track":"five_camp_track"}
const WARNING_X=52.0
const Retreat=preload("res://scripts/campaign/east_retreat.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var thrum=preload("res://scripts/campaign/gate_thrum.gd").new()
var patrol: Node3D
var second_handle=preload("res://scripts/campaign/second_handle.gd").new()
var props: Node3D
var cart: CharacterBody3D
var pedestrian: Node3D
var pedestrian_body: StaticBody3D
var wedge: Node3D
var wedge_body: StaticBody3D
var wedge_home=Transform3D.IDENTITY
var fittings: Node3D
var hands={}
var grip_tokens={}
const Lines=preload("res://scripts/dialogue/story_speech_sequence.gd")
const ResidentGrip=preload("res://scripts/campaign/curb_rescue.gd")
var relief: SkeletonModifier3D
var double_grip: SkeletonModifier3D
var reach_time=0.
var rise=0.
const RAIL=Vector3(35.2,.13,-1.8)
const PARK=Vector3(33.2,.13,-4.)
const PUSH_FROM=.802
const HANDLE=Vector3(.672673,0,.73994)
const WINCH_SIDE=Vector3(33.49,.14,2.47)
const SILL=Vector3(34.75,1.11,4.63)
var original_gate={}

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="CampRetreat"; w.root.add_child(props)
	# The street is already in shot before the cart and gate become active.
	patrol=preload("res://scripts/campaign/east_patrol.gd").new()
	patrol.name="EastPatrol"; w.root.add_child(patrol)
	w.anchor("five_camp_survivor","路边有人",Space.point(c,"east_gate",Vector3(43,1,-21)),Space.point(c,"east_gate",Vector3(42,.05,-21)))
	w.anchor("five_camp_gate","东门绞盘",Space.point(c,"east_gate",Vector3(34,1.1,1.7)),Space.point(c,"east_gate",Vector3(33.1,.05,1.7)))
	w.anchor("five_camp_track","卡轨的推车",Space.point(c,"east_gate",Vector3(35,1,-1.8)),Space.point(c,"east_gate",Vector3(33.7,.05,-1.8)))
	w.anchor("five_camp_latch","侧门插销",Space.point(c,"east_gate",SILL),Space.point(c,"east_gate",SILL+Vector3(-1.12,-.97,.21)))
	second_handle.setup(self)
	cart=CharacterBody3D.new(); cart.name="BlockedTrolley"; cart.collision_layer=1; cart.collision_mask=9; props.add_child(cart)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.49,.70,.65); shape.position.y=.36; cart.add_child(shape)
	cart.add_child(w.Assets.instantiate("trolley")); cart.rotation.y=atan2(HANDLE.x,HANDLE.z)
	# Original indexed scissor gate keeps its articulation. Reserve a real 1.2m
	# strip at its south jamb for the independent pedestrian leaf.
	var row=c.compound_gates.gates.get(KEY,{})
	if not row.is_empty():
		var left=row.leaves[0]; original_gate={"anchor":left.anchor,"span":left.span}
		left.anchor=float(left.anchor)+1.2; left.span=float(left.span)-1.2; row.last_opening=-1
		pedestrian=Node3D.new(); pedestrian.name="LateTeammatePassage"; props.add_child(pedestrian)
		pedestrian.position=Space.point(c,"east_gate",Vector3(35.2,0,-float(original_gate.anchor)))
		var visual=w.Assets.instantiate("isolation_grid"); pedestrian.add_child(visual)
		var bounds=preload("res://scripts/asset_library.gd").new().bounds(visual)
		visual.scale=Vector3(1.12/maxf(.01,bounds.size.x),1.6/maxf(.01,bounds.size.y),1)
		visual.position=Vector3(.6,0,0)-Vector3(bounds.get_center().x*visual.scale.x,bounds.position.y*visual.scale.y,bounds.get_center().z)
		pedestrian_body=StaticBody3D.new(); pedestrian_body.collision_layer=1; pedestrian.add_child(pedestrian_body)
		var door_shape=CollisionShape3D.new(); door_shape.shape=BoxShape3D.new(); door_shape.shape.size=Vector3(1.2,1.6,.18); door_shape.position=Vector3(.6,.8,0); pedestrian_body.add_child(door_shape)
		# Reuse the indexed rubber stop at the original main leaf's roller.
		# The opposite jamb keeps this small prop clear of the late passage.
		var stop_leaf=row.leaves[-1]
		wedge=w.Assets.instantiate("door_wedge"); wedge.name="PrepositionedGateStop"; props.add_child(wedge); wedge.scale=Vector3.ONE*2
		wedge_home=props.global_transform.affine_inverse()*row.node.global_transform*Transform3D(Basis(Vector3.UP,PI/2).scaled(Vector3.ONE*2),Vector3(float(stop_leaf.anchor)+float(stop_leaf.sign)*.79,.025,0))
		wedge.transform=wedge_home
		wedge_body=StaticBody3D.new(); wedge_body.collision_layer=1; wedge.add_child(wedge_body)
		var stop_shape=CollisionShape3D.new(); stop_shape.shape=BoxShape3D.new(); stop_shape.shape.size=Vector3(.05,.032,.14); stop_shape.position.y=.016; wedge_body.add_child(stop_shape)
	var depth=pedestrian.position.z-1.3 if is_instance_valid(pedestrian) else SILL.z
	c.targets.five_camp_latch.position.z=depth
	c.targets.five_camp_latch.set_meta("approach",c.targets.five_camp_latch.position+Vector3(-1.12,-.97,.21))

func restore():
	if is_instance_valid(patrol): patrol.silence()
	patrol=null
	thrum.clear()
	if c and not original_gate.is_empty() and c.compound_gates.gates.has(KEY):
		var row=c.compound_gates.gates[KEY]; row.leaves[0].anchor=original_gate.anchor; row.leaves[0].span=original_gate.span; row.last_opening=-1
		for leaf in row.leaves:
			if is_instance_valid(leaf.node): leaf.node.rotation.y=0
	for mod in hands.values():
		if is_instance_valid(mod): mod.queue_free()
	hands.clear()
	grip_tokens.clear()
	if is_instance_valid(relief): relief.queue_free()
	if is_instance_valid(double_grip): double_grip.queue_free()
	relief=null; double_grip=null; rise=0.; reach_time=0.
	original_gate={}; props=null; cart=null; pedestrian=null; pedestrian_body=null; wedge=null; wedge_body=null; fittings=null

func initialize(event: String):
	var f=c.model.data.five_day
	# Keep a single optional cue across event boundaries and checkpoint loads.
	if event in ["D3-05","D4-01","D4-03"] and f.world.has("camp"):
		f.world.camp["patrol_at"]=float(f.elapsed)-float(f.event_seconds)
	if event!="D3-04": return
	grip_tokens.clear()
	var at=Space.point(c,"east_gate",RAIL)
	f.world["camp"]={"cart":[at.x,at.y,at.z],"cleared":false,"locked":false,"door_angle":0.0,"warning":false,"started":false,"rescued":false,"damaged":false,"impact":0.0,"dead":false}
	var gate=c.compound_gates.state(KEY); gate.opening=1.0; gate.target=1.0; gate.pressure=0.0
	w.spawn_actor("camp_survivor",1,Space.point(c,"east_gate",Vector3(43,.04,-21)),"fallen")
	for i in 4:
		w.spawn_actor("camp_pursuer_"+str(i),[0,1,2,5][i],Space.point(c,"east_gate",Vector3(69+i*1.2,.04,-1.65)),"approaching")
	# Preserve actual pre-retreat members/cargo, not the generic home spawn.
	c.remember_members()

func owns_gate(key: String) -> bool:
	return w and w.enabled() and key==KEY and not c.public.five_day.get("world",{}).get("camp",{}).is_empty()

func intercept(id: int,key: String) -> bool:
	if not owns_gate(key): return false
	var s=c.public.five_day.world.camp
	if s.locked: c.send_message(id,"走旁边的小门。" if s.get("daylight_route",false) else "门轴撞坏了。")
	elif not s.cleared: c.send_message(id,"推车卡住了。")
	else: c.send_message(id,"绞盘在门内。")
	return true

func owns_actor(key: String) -> bool: return key.begins_with("camp_")

func inner(p) -> bool:
	var at=Space.legacy(c,"east_gate",p.global_position-c.ORIGIN)
	return at.x<34.5 and at.x> -60 and at.z> -47 and at.z<51 and not p.downed

func all_inner() -> bool:
	return not c.game.players.is_empty() and c.game.players.values().all(func(p): return inner(p))

func can_work(id: int) -> bool:
	var p=c.game.players.get(id)
	return is_instance_valid(p) and not p.captured and p.get("focus_blocked")!=true and not str(c.member_tokens.get(id,"")).is_empty()

func live_grip(id: int,task: String,station: String) -> bool:
	var input=w.inputs.get(id,{})
	if input.get("event","")!="D3-04" or input.get("task","")!=task or not input.get("held",false) or float(c.model.data.total_time)-float(input.get("at",-1))>.3: return false
	return can_work(id) and grip_tokens.get(id)==c.member_tokens[id] and not w.request_context(id,station).is_empty()

func assist_eligible(event: String,task: String,who: Dictionary) -> bool:
	# Helpers use the same ordinary E hold, without taking the primary's hold.
	if event!="D3-04" or task!="close" or not w: return false
	var f=c.model.data.five_day; var hold=f.holds.get("close",{}); var id=int(who.get("id",0))
	if f.event!=event or f.failed or f.done.has(task) or not f.done.has("track") or not f.world.get("camp",{}).get("cleared",false): return false
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id or who.get("station","")!="compound_gate" or not can_work(id): return false
	return live_grip(primary,task,"compound_gate") and not w.request_context(id,"compound_gate").is_empty()

func claim_close(event: String,task: String,who: Dictionary):
	# The existing hold hook also hands over rail clearing and the final latch.
	# A resident who releases E or leaves the station must not keep the only
	# work slot during the countdown. Physical cart/gate positions stay intact.
	if event!="D3-04" or task not in ["survivor","track","close","lock"] or not w: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{}); var id=int(who.get("id",0))
	var job=w.Rules.find_task(c.model.data,task)
	if f.event!=event or f.failed or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if task in ["close","lock"] and not f.world.get("camp",{}).get("cleared",false): return
	if not can_work(id) or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary>0 and not live_grip(primary,task,station):
		# Two requests can straddle a release before the next physics tick.
		# Only the objects retain their travel, never a half-lifted resident.
		if task=="survivor": f.holds.erase(task)
		else: hold.actor=id
		if w.inputs.get(primary,{}).get("task")==task: w.inputs.erase(primary)
	elif primary>0 and primary!=id and task!="close": return
	grip_tokens[id]=c.member_tokens[id]

func place_wedge(withdrawn: bool):
	if not is_instance_valid(wedge): return
	var pose=wedge_home
	if withdrawn and c.compound_gates.gates.has(KEY):
		pose.origin+=props.global_basis.inverse()*c.compound_gates.gates[KEY].node.global_basis*Vector3(0,0,.65)
	if wedge.transform!=pose: wedge.transform=pose

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-04": return ""
	var s=c.model.data.five_day.world.camp
	if task=="arrive" and not s.warning: return "追击者还没越过街口警示线。"
	if task=="track" and not s.cleared: return "按住把小车推离门轨，松手即停。"
	if task=="close" and float(c.compound_gates.state(KEY).opening)>.001: return "按住拉门。有人站在门轨上时，先让开。"
	if task=="lock":
		if not all_inner(): return "还有同伴在外侧，让他们从南侧窄通道进来。"
		if float(s.door_angle)<PI/2-.02: return "按住落锁，等侧门合实。让开门扇扫过的位置。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event=="D4-02" and task in ["route","rest"]:
		var state=c.model.data.five_day.world.get("camp",{})
		if not state.is_empty():
			# Patrol permits the separate pedestrian passage for daytime errands;
			# the damaged main folding gate stays closed. Sleep is all-home gated.
			state["daylight_route"]=task=="route"
			state.door_angle=0.0 if state.daylight_route else PI/2
		return
	if event=="D3-03" and task=="pack":
		# No timer, victim or pursuer yet. The camera can see the gate.
		var gate=c.compound_gates.state(KEY)
		gate.opening=1.; gate.target=1.
		return
	if event!="D3-04": return
	var s=c.model.data.five_day.world.camp
	match task:
		"arrive": s.started=true
		"survivor": s.rescued=true; c.model.data.five_day.world.actors.camp_survivor.phase="escaping"
		"lock":
			grip_tokens.clear()
			s.locked=true
			for key in c.model.data.five_day.world.actors:
				if key.begins_with("camp_pursuer"): c.model.data.five_day.world.actors[key].phase="advancing_to_gate"

func operating(id: int) -> String:
	if not w or not w.enabled() or c.public.five_day.event!="D3-04": return ""
	for task in ["survivor","track","close","lock"]:
		var hold=c.public.five_day.holds.get(task,{})
		if hold.get("working",false) and int(hold.actor)==id: return task
	return ""

func sync_grips(delta: float):
	var f=c.public.five_day
	var twin=w.actors.get("camp_pursuer_1")
	var returns=f.event in ["D3-04","D3-05"] and is_instance_valid(twin) and not twin.moving
	if returns:
		var phase=f.world.actors.get("camp_pursuer_1",{}).get("phase","")
		returns=phase not in ["left","dispersing"] and twin.global_position.distance_to(c.targets.five_camp_latch.global_position)<2.16
	if returns:
		if not is_instance_valid(double_grip):
			double_grip=ResidentGrip.new()
			double_grip.install(twin.avatar,true)
			double_grip.rise=1.
	elif is_instance_valid(double_grip):
		double_grip.queue_free(); double_grip=null
	if f.event!="D3-04" and hands.is_empty() and not is_instance_valid(relief): return
	for id in hands.keys():
		var mod=hands[id]; var p=c.game.players.get(id)
		if f.event!="D3-04" or not is_instance_valid(mod) or not is_instance_valid(p) or p.equipment!=mod.equipment:
			if is_instance_valid(mod): mod.queue_free()
			hands.erase(id)
	if f.event!="D3-04":
		if is_instance_valid(relief): relief.queue_free(); relief=null
		return
	for id in c.game.players:
		var p=c.game.players[id]
		if hands.has(id) or operating(id).is_empty() or not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): continue
		var mod=preload("res://scripts/campaign/gate_hands.gd").new()
		p.equipment.rig.add_child(mod); mod.build(self,p); hands[id]=mod
	var helper=w.actors.get("camp_survivor")
	var phase=f.world.actors.get("camp_survivor",{}).get("phase","left")
	var hold=f.holds.get("survivor",{})
	var pulling=hold.get("working",false)
	reach_time=float(hold.get("progress",0.)) if pulling else 0.
	var next=smoothstep(.35,1.38,reach_time)
	rise=next if pulling else move_toward(rise,0.,delta*3.8)
	if is_instance_valid(helper) and phase!="left" and is_instance_valid(helper.avatar.skeleton):
		if not is_instance_valid(relief):
			relief=ResidentGrip.new()
			relief.install(helper.avatar,false)
		relief.waiting=phase=="fallen"
		relief.helping=assisting(f)
		if relief.helping: relief.winch=Transform3D(Basis(Vector3.UP,2.15),c.ORIGIN+Space.point(c,"east_gate",WINCH_SIDE))
		relief.rise=rise
		relief.breath=float(f.event_seconds)*3.2
		relief.carried=1. if f.holds.get("close",{}).get("working",false) else .0
	elif is_instance_valid(relief): relief.queue_free(); relief=null

func grip_target(p) -> String:
	if c==null or c.game.ui_block or c.public.five_day.event!="D3-04": return ""
	var f=c.public.five_day
	var holding=w.hold_event=="D3-04" and Input.is_physical_key_pressed(KEY_E)
	var job=w.local_hold if holding else ""
	# During the push the camera looks ahead, not straight down at the bar.
	# Keep that grip within reach on release, until turning or stepping away.
	if job.is_empty():
		if f.holds.is_empty(): return ""
		for name in ["track","close","lock"]:
			if int(f.holds.get(name,{}).get("actor",0))==p.peer_id and not f.done.has(name):
				job=name; break
		if job.is_empty(): return ""
		holding=false
	if f.done.has(job): return ""
	var key={"survivor":"five_camp_survivor","track":"five_camp_track","close":"five_camp_gate","lock":"five_camp_latch"}.get(job,"")
	if key.is_empty(): return ""
	var target=c.targets[key]
	var look=-p.camera.global_basis.z; var toward=p.camera.global_position.direction_to(target.global_position)
	if not holding:
		var offset=p.global_position-target.global_position
		if Vector2(offset.x,offset.z).length()>1.04 or look.y>-.18: return ""
		if Vector2(look.x,look.z).normalized().dot(Vector2(toward.x,toward.z).normalized())<.92: return ""
	if look.dot(toward)<(.68 if holding else .80): return ""
	return key if c.Reach.accessible(p,target) else ""

func follow_grip(p,input: Vector2,delta: float) -> Vector2:
	if absf(input.x)>.1 or input.y>.05: return Vector2.INF
	var key=grip_target(p)
	if key.is_empty() or operating(p.peer_id)!=w.local_hold: return Vector2.INF
	var target=c.targets[key].global_position
	if w.local_hold=="survivor":
		var line=p.global_position-target; line.y=0.
		var angle=atan2(line.x,line.z)
		p.yaw=lerp_angle(p.yaw,angle,1.-exp(-delta*11.))
		p.pitch=lerpf(p.pitch,lerpf(-.529,-.253,rise),1.-exp(-delta*9.))
		return Vector2(line.x,line.z).normalized()*clampf((.934-line.length())*8.,-2.5,1.7)
	var goal=cart.global_position+HANDLE*PUSH_FROM if w.local_hold=="track" else target+Vector3.LEFT*.626
	var error=goal-p.global_position
	var aim=target-p.camera.global_position
	p.yaw=lerp_angle(p.yaw,atan2(-aim.x,-aim.z),1.-exp(-delta*10.))
	var tilt=-.436 if w.local_hold=="track" else -.45 if w.local_hold=="close" else -.395
	p.pitch=lerpf(p.pitch,tilt,1.-exp(-delta*8.))
	return Vector2(error.x,error.z).limit_length(.34)*8.

func at_handle(p) -> bool:
	var offset=p.global_position-cart.global_position
	offset.y=0
	return offset.length()<2.12 and offset.normalized().dot(HANDLE)>.34

func reach_hint(p,station: String) -> String:
	if station=="compound_track":
		return "" if at_handle(p) else "绕到黄把手这边"
	var offset=p.global_position-w.station_target(station).global_position
	if offset.x>-.18: return "从门内操作"
	if offset.length()>1.97: return "靠近插销" if c.public.five_day.done.has("close") else "靠近绞盘"
	return ""

func assisting(f: Dictionary) -> bool:
	var person=f.world.actors.get("camp_survivor",{})
	if person.get("phase","")!="safe" or f.done.has("close"): return false
	var xyz=person.position
	return Space.legacy(c,"east_gate",Vector3(xyz[0],xyz[1],xyz[2])).distance_to(WINCH_SIDE)<.44

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D3-04" or f.failed: return
	var s=f.world.camp; var gate=c.compound_gates.state(KEY)
	# A reused peer number cannot supply a few frames of work from an old
	# wrist, trolley or winch pulse. This includes helpers on the same wheel.
	for id in grip_tokens.keys():
		if not held.has(id) or not can_work(id) or grip_tokens[id]!=held[id].get("token",""):
			grip_tokens.erase(id)
	for id in held.keys():
		if not grip_tokens.has(id):
			held.erase(id); w.inputs.erase(id)
	# Hands only bear weight within reach. Letting go, losing the link or
	# stepping away relinquishes the grip. No half-lift is banked at the kerb.
	var pull=f.holds.get("survivor",{})
	if not pull.is_empty():
		var id=int(pull.actor)
		if held.get(id,{}).get("task","")!="survivor":
			f.holds.erase("survivor")
		else:
			var offset=c.game.players[id].global_position-c.targets.five_camp_survivor.global_position
			if absf(Vector2(offset.x,offset.z).length()-.934)>.165:
				pull.progress=0.
				pull.working=true
				held.erase(id)
	var push=false; var operators=0; var latching=false
	var waiting=f.done.has("close") and not s.locked and not all_inner()
	for name in ["track","close","lock"]:
		if f.holds.has(name): f.holds[name].working=false
	for id in held.keys():
		match held[id].task:
			"track":
				if not at_handle(c.game.players[id]):
					held.erase(id); continue
				# A held interaction walks us to the bar. The trolley cannot
				# roll from the far edge of the interaction volume.
				var offset=c.game.players[id].global_position-cart.global_position-HANDLE*PUSH_FROM
				offset.y=0.
				if offset.length()<.183: push=true
			"close": operators+=1
			"lock":
				if waiting:
					held.erase(id); continue
				latching=true
	var goal=c.ORIGIN+Space.point(c,"east_gate",PARK)
	if push and not s.cleared:
		var direction=goal-cart.global_position; direction.y=0
		cart.velocity=direction.normalized()*minf(1.0,direction.length()/maxf(delta,.001))+Vector3.DOWN*.5
		cart.move_and_slide()
		s.cart=[cart.position.x,cart.position.y,cart.position.z]
		if Vector2(goal.x-cart.global_position.x,goal.z-cart.global_position.z).length()<.04: s.cleared=true
	else: cart.velocity=Vector3.ZERO
	var blocked=""
	if operators>0 and s.cleared:
		place_wedge(true)
		# The rescued resident can lend strength only after reaching the
		# second grip. Nobody operates the winch after the last player lets go.
		var force=minf(1.8,1.+.2*(operators-1)+(.5 if assisting(f) else 0.))
		var next=maxf(0,float(gate.opening)-delta*force/6.0)
		if c.compound_gates.obstructed(c.compound_gates.gates[KEY],next): blocked="close"
		else: gate.opening=next
	if latching:
		var next=minf(PI/2,float(s.door_angle)+delta*PI/3)
		if passage_obstructed(next): blocked="lock"
		else: s.door_angle=next
	elif waiting and float(s.door_angle)>0.:
		# A returning resident can arrive while the bolt is sliding. Until
		# it seats, give back the same passage without sweeping through them.
		var next=maxf(0.,float(s.door_angle)-delta*PI/3)
		if not passage_obstructed(next): s.door_angle=next
		if f.holds.has("lock"): f.holds.lock.progress=1.5*float(s.door_angle)/(PI/2)
	# Measure travel, not time at the keyboard. A jam cannot fill the ring;
	# an assisted gate finishes the instant the two heads meet.
	for who in held.values():
		var hold=f.holds.get(who.task,{})
		if int(hold.get("actor",0))!=int(who.id): continue
		hold.working=true
		if blocked==who.task: hold["jammed"]=true
		else: hold.erase("jammed")
		match who.task:
			"track":
				var left=Vector2(goal.x-cart.global_position.x,goal.z-cart.global_position.z).length()
				who["travel_ratio"]=1. if s.cleared else 1.-left/RAIL.distance_to(PARK)
			"close": who["travel_ratio"]=1.-float(gate.opening)
			"lock":
				# The first 1.5 seconds swing the leaf, then slide the bolt.
				if float(s.door_angle)<PI/2 or not blocked.is_empty():
					who["travel_ratio"]=.75*float(s.door_angle)/(PI/2)
				elif float(hold.progress)<1.5: who["travel_ratio"]=.75
	c.compound_gates.pose(c.compound_gates.gates[KEY],float(gate.opening))

func passage_obstructed(angle: float) -> bool:
	if not is_instance_valid(pedestrian): return true
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=BoxShape3D.new(); query.shape.size=Vector3(1.25,1.7,.3); query.collision_mask=2
	query.transform=Transform3D(Basis(Vector3.UP,angle),pedestrian.global_position)*Transform3D(Basis.IDENTITY,Vector3(.6,.85,0))
	return not pedestrian.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("camp",{})
	if s.is_empty(): return
	# Restore an already confirmed daytime route from older campaign saves.
	if f.event=="D4-02" and f.done.has("route") and not s.has("daylight_route"):
		s["daylight_route"]=true; s.door_angle=0.0
	s.impact=maxf(0,float(s.impact)-delta)
	if f.failed and f.failure=="camp":
		if not s.dead:
			s.dead=true
			for p in c.game.players.values():
				var nearest=INF
				var skin=""
				for key in f.world.actors:
					if not key.begins_with("camp_pursuer") or not is_instance_valid(w.actors.get(key)): continue
					var distance=p.global_position.distance_squared_to(w.actors[key].global_position)
					if distance<nearest:
						nearest=distance
						skin=w.actors[key].avatar.appearance
				c.vitals.down(p,{"kind":"camp","skin":skin})
		return
	if f.event!="D3-04": return
	for key in f.world.actors:
		if key.begins_with("camp_pursuer") and float(f.world.actors[key].position[0])-Space.offset(c,"east_gate").x<=WARNING_X: s.warning=true
	if not f.done.has("arrive") and s.warning:
		for id in c.game.players:
			var p=c.game.players[id]
			if p.downed or p.hidden or p.captured or p.traversing: continue
			var at=Space.legacy(c,"east_gate",p.global_position-c.ORIGIN)
			if at.x<42 and at.x>30 and absf(at.z)<8:
				w.finish_task("D3-04","arrive",{"id":id,"online":c.game.players.keys(),"station":"compound_gate","all_here":all_inner()}); break

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	body.precise_steps=true; body.max_step=.38
	if state.phase=="left": body.moving=false; return
	if state.phase=="dispersing":
		var route=[Space.point(c,"east_gate",Vector3(52.2,.04,-1.65)),Space.point(c,"east_gate",Vector3(52.2,.04,9)),Space.point(c,"east_gate",Vector3(60.2,.04,9)),Space.point(c,"east_gate",Vector3(69,.04,9))]
		var leg=int(state.get("disperse_leg",0))
		# Return through the walkable entrance, around fences and landscaping.
		body.travel_speed=2.0; body.max_step=.38; body.travel(c,c.ORIGIN+route[mini(leg,route.size()-1)],delta)
		if Vector2(body.position.x-route[mini(leg,route.size()-1)].x,body.position.z-route[mini(leg,route.size()-1)].z).length()<.5:
			state["disperse_leg"]=leg+1
			if leg>=route.size()-1: state.phase="left"
		return
	if key.begins_with(Retreat.PREFIX):
		Retreat.move(c,key,body,state,delta)
		return
	var f=c.model.data.five_day; var s=f.world.get("camp",{})
	if s.is_empty(): return
	body.moving=false
	if key=="camp_survivor":
		var at=Space.legacy(c,"east_gate",body.position)
		if state.phase=="fallen":
			# After the two-hour cut there is no one to help at the curb.
			if s.locked: state.phase="left"; return
			var rescuer=c.game.players.get(int(f.holds.get("survivor",{}).get("actor",0)))
			var yaw=-PI/2
			if is_instance_valid(rescuer):
				var offset=rescuer.global_position-body.global_position
				yaw=atan2(offset.x,offset.z)
			body.rotation.y=lerp_angle(body.rotation.y,yaw,1.-exp(-delta*16.))
			body.avatar.locomotion="idle"
			return
		var help=not s.locked and not f.done.has("close")
		var destination=WINCH_SIDE if help else Vector3(28.4,.13,2.32)
		var goal=destination
		if at.x>37.53: goal=Vector3(37.32,.13,-5.8) if at.z< -5.8 else Vector3(37.3,.13,.85)
		elif at.x>35.24 and at.z<.65: goal=Vector3(37.32,.13,.85)
		elif at.x>34.54: goal=Vector3(34.32,.13,.85)
		elif at.x>33.80 and at.z<1.36: goal=Vector3(33.12,.13,.85)
		if s.locked and at.x>35.45: goal=Vector3(38.5,.13,6.7)
		body.travel_speed=3.55
		body.move_direct(c.ORIGIN+Space.point(c,"east_gate",goal),delta)
		if at.x<34.5: state.phase="safe"
		body.avatar.locomotion="run" if body.moving else "idle"
		if at.distance_to(WINCH_SIDE)<.28 and help:
			body.rotation.y=2.15
			if f.holds.get("close",{}).get("working",false): body.avatar.locomotion="interact"
		if not help and at.distance_to(destination)<.3: state.phase="left"; body.moving=false
		return
	var index=int(key.trim_prefix("camp_pursuer_")); var goal=Space.point(c,"east_gate",Vector3(WARNING_X-1,.04,-1.65))
	if Space.active(c) and int(state.get("approach_leg",0))<4:
		# Cross the original site's actual open fence entrance before turning
		# toward the compact east gate, rather than pursuing through its wall.
		var route=[Space.point(c,"east_gate",Vector3(60.2,.04,-1.65)),Space.point(c,"east_gate",Vector3(60.2,.04,9)),Space.point(c,"east_gate",Vector3(52.2,.04,9)),Space.point(c,"east_gate",Vector3(52.2,.04,-1.65))]
		var leg=int(state.get("approach_leg",0)); body.travel_speed=2.6
		body.move_direct(c.ORIGIN+route[leg],delta)
		if body.near(c.ORIGIN+route[leg],.4): state.approach_leg=leg+1
		return
	var lane=[-2.64,2.42,.45,-1.08][index]
	# One runner is the double of the woman at the second handle.
	var double_at_gate=index==1 and s.cleared
	if s.started: goal=Space.point(c,"east_gate",Vector3(36.18,.13,lane))
	if double_at_gate and s.started:
		# Stop outside the moving main leaf, beside the last latch. The
		# second yellow band should be visible through the bars at eye level.
		goal=c.targets.five_camp_latch.position+Vector3(1.12,-.98,-.56)
	if s.dead: goal=Space.point(c,"east_gate",Vector3(30,.04,(index-1.5)*1.1))
	if state.phase=="blocked":
		if double_at_gate: body.rotation.y=-PI/2; body.avatar.locomotion="idle"; return
		if f.event=="D3-05" and index in thrum.GROUP and c.compound_gates.gates.has(KEY): thrum.approach(self,body,index,delta)
		return
	body.travel_speed=3.55 if double_at_gate else 3.2 if s.locked else 1.7 if not s.started else .63+index*.049
	body.max_step=.38
	body.move_direct(c.ORIGIN+goal,delta)
	body.avatar.locomotion=("run" if s.locked or double_at_gate else "walk") if body.moving else "idle"
	if not body.moving and s.started: body.rotation.y=-PI/2
	if s.locked and Space.legacy(c,"east_gate",body.position).x<36.5 and Vector2(body.position.x-goal.x,body.position.z-goal.z).length()<.35:
		state.phase="blocked"
		# The physical latch ends the countdown. Only a resident who
		# spoke on the way back has a voice to repeat through the bars.
		if double_at_gate and s.rescued and f.event=="D3-05":
			c.model.record_dialogue(Lines.GATE_OUTSIDE,Lines.GATE_REPLY,0,"five_camp_latch","actor",key)
		if not s.damaged:
			s.damaged=true; s.impact=1.0; c.game.sound.spatial("door",c.ORIGIN+Space.point(c,"east_gate",Vector3(35.2,1,0)),-10)

func visuals(delta: float=0.):
	if not is_instance_valid(props): return
	patrol.sync(c,delta)
	var s=c.public.five_day.get("world",{}).get("camp",{}); props.visible=not s.is_empty()
	cart.collision_layer=1 if props.visible else 0
	if is_instance_valid(pedestrian_body): pedestrian_body.collision_layer=1 if props.visible else 0
	if is_instance_valid(wedge_body): wedge_body.collision_layer=1 if props.visible else 0
	if not original_gate.is_empty() and c.compound_gates.gates.has(KEY):
		var row=c.compound_gates.gates[KEY]; var left=row.leaves[0]
		var anchor=float(original_gate.anchor)+(1.2 if props.visible else 0.0)
		if left.anchor!=anchor:
			left.anchor=anchor; left.span=float(original_gate.span)-(1.2 if props.visible else 0.0); row.last_opening=-1
		for leaf in row.leaves:
			var leaf_rotation=leaf.node.rotation
			leaf_rotation.y=(thrum.SETTLED+sin(float(s.get("impact",0))*40)*float(s.get("impact",0))*.008+thrum.shake(c.public.five_day,s))*float(leaf.sign) if s.get("damaged",false) else 0.0
			if leaf.node.rotation!=leaf_rotation: leaf.node.rotation=leaf_rotation
	if s.is_empty():
		if not thrum.arms.is_empty() or not thrum.players.is_empty(): thrum.clear()
		return
	# Route the approach onto the street side of the trolley. The navigation
	# mesh was baked without it; a straight line to the winch cuts through it.
	var post=c.targets.five_camp_gate
	if s.started!=post.get_meta("inside",not s.started):
		post.set_meta("inside",s.started)
		post.set_meta("title","东门绞盘" if s.started else "东门")
		post.set_meta("approach",Space.point(c,"east_gate",Vector3(33.1,.13,1.7) if s.started else Vector3(37.32,.13,-.73)))
	# Older saves need no added camp field: aperture/hold determine the stop.
	place_wedge(s.get("locked",false) or float(c.compound_gates.state(KEY).opening)<.999 or float(c.public.five_day.holds.get("close",{}).get("progress",0))>0)
	if not c.game.authority:
		for key in c.public.five_day.world.actors:
			if not owns_actor(key) or not is_instance_valid(w.actors.get(key)): continue
			var phase=str(c.public.five_day.world.actors[key].phase); var actor=w.actors[key]
			var running=phase in ["escaping","fleeing","advancing_to_gate","safe"] or key=="camp_pursuer_1" and s.cleared
			actor.avatar.locomotion="idle" if phase=="fallen" or (key=="camp_pursuer_1" and phase=="blocked") else ("run" if running else "walk") if actor.moving else "idle"
			if key=="camp_survivor" and assisting(c.public.five_day) and c.public.five_day.holds.get("close",{}).get("working",false): actor.avatar.locomotion="interact"
	var cart_position=Vector3(s.cart[0],maxf(.13,float(s.cart[1])),s.cart[2])
	if cart.position!=cart_position: cart.position=cart_position
	var grip=c.targets.five_camp_track
	var next=cart_position+HANDLE*.27+Vector3.UP*.85
	if grip.position!=next:
		grip.position=next; grip.set_meta("approach",cart_position+HANDLE*1.27)
	if is_instance_valid(pedestrian):
		var door_rotation=pedestrian.rotation; door_rotation.y=float(s.door_angle)
		if pedestrian.rotation!=door_rotation: pedestrian.rotation=door_rotation
	if not is_instance_valid(fittings):
		fittings=preload("res://scripts/campaign/gate_fittings.gd").new()
		props.add_child(fittings); fittings.build(self)
	fittings.sync(self,s,delta)
	second_handle.update(c)
	thrum.sync(self,delta)
	sync_grips(delta)

func dialogue(task: String) -> String:
	match task:
		"survivor": return Lines.GATE_WARNING
		"arrive": return "街口的警报响了。有人正往东门来。"
		"track": return "推车停在路边，门轨空了。"
		"close": return "折叠门合上了。侧门还开着。"
		"lock": return "我们把侧门插上了。"
	return ""
