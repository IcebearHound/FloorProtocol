extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const KEY="compound_G-E"
const BINDINGS={"camp_survivor":"five_camp_survivor","compound_gate":"five_camp_gate","compound_track":"five_camp_track"}
const WARNING_X=52.0
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var cart: CharacterBody3D
var pedestrian: Node3D
var pedestrian_body: StaticBody3D
var wedge: Node3D
var wedge_body: StaticBody3D
var wedge_home=Transform3D.IDENTITY
var sign: Label3D
var original_gate={}
var failure_age=0.0

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="CampRetreat"; w.root.add_child(props)
	w.anchor("five_camp_survivor","撤退路线 · 跌倒的幸存者",Space.point(c,"east_gate",Vector3(43,1,-21)),Space.point(c,"east_gate",Vector3(42,.05,-21)))
	w.anchor("five_camp_gate","东门 · 收门与落锁",Space.point(c,"east_gate",Vector3(34,1.1,1.7)),Space.point(c,"east_gate",Vector3(33.1,.05,1.7)))
	w.anchor("five_camp_track","门轨 · 翻倒小车",Space.point(c,"east_gate",Vector3(35,1,-1.8)),Space.point(c,"east_gate",Vector3(33.7,.05,-1.8)))
	cart=CharacterBody3D.new(); cart.name="BlockedTrolley"; cart.collision_layer=1; cart.collision_mask=9; props.add_child(cart)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.8,.65,1.2); shape.position.y=.35; cart.add_child(shape)
	cart.add_child(w.Assets.instantiate("trolley"))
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
	sign=Label3D.new(); sign.font=preload("res://scripts/horror_typography.gd").FONT; sign.font_size=25; sign.pixel_size=.0035; sign.rotation.y=-PI/2; sign.position=Space.point(c,"east_gate",Vector3(35,2.2,1)); props.add_child(sign)
	var marker=Label3D.new(); marker.font=sign.font; marker.font_size=28; marker.pixel_size=.008; marker.text="社区东门警示线"; marker.rotation=Vector3(-PI/2,0,-PI/2); marker.position=Space.point(c,"east_gate",Vector3(WARNING_X,.04,0)); props.add_child(marker)

func restore():
	if c and not original_gate.is_empty() and c.compound_gates.gates.has(KEY):
		var row=c.compound_gates.gates[KEY]; row.leaves[0].anchor=original_gate.anchor; row.leaves[0].span=original_gate.span; row.last_opening=-1
		for leaf in row.leaves:
			if is_instance_valid(leaf.node): leaf.node.rotation.y=0
	original_gate={}; props=null; cart=null; pedestrian=null; pedestrian_body=null; wedge=null; wedge_body=null; sign=null; failure_age=0.0

func initialize(event: String):
	if event!="D3-04": return
	var f=c.model.data.five_day
	var at=Space.point(c,"east_gate",Vector3(35.2,.04,-1.8))
	f.world["camp"]={"cart":[at.x,at.y,at.z],"cleared":false,"locked":false,"door_angle":0.0,"warning":false,"started":false,"rescued":false,"damaged":false,"impact":0.0,"dead":false}
	var gate=c.compound_gates.state(KEY); gate.opening=1.0; gate.target=1.0; gate.pressure=0.0
	w.spawn_actor("camp_survivor",1,Space.point(c,"east_gate",Vector3(43,.04,-21)),"fallen")
	for i in 4:
		w.spawn_actor("camp_pursuer_"+str(i),i%3,Space.point(c,"east_gate",Vector3(69+i*1.2,.04,-1.65)),"approaching")
	# Preserve actual pre-retreat members/cargo, not the generic home spawn.
	c.remember_members()

func owns_gate(key: String) -> bool:
	return w and w.enabled() and key==KEY and not c.public.five_day.get("world",{}).get("camp",{}).is_empty()

func intercept(id: int,key: String) -> bool:
	if not owns_gate(key): return false
	c.send_message(id,"先清开门轨，再按住收门。全员进入内侧后落锁。"); return true

func owns_actor(key: String) -> bool: return key.begins_with("camp_")

func inner(p) -> bool:
	var at=Space.legacy(c,"east_gate",p.global_position-c.ORIGIN)
	return at.x<34.5 and at.x> -60 and at.z> -47 and at.z<51 and not p.downed

func all_inner() -> bool:
	return not c.game.players.is_empty() and c.game.players.values().all(func(p): return inner(p))

func assist_eligible(event: String,task: String,who: Dictionary) -> bool:
	# Helpers use the same ordinary E hold, without taking the primary's hold.
	if event!="D3-04" or task!="close" or not w: return false
	var f=c.model.data.five_day; var hold=f.holds.get("close",{}); var id=int(who.get("id",0))
	if f.event!=event or f.failed or f.done.has(task) or not f.done.has("track") or not f.world.get("camp",{}).get("cleared",false): return false
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id or not c.game.players.has(primary) or who.get("station","")!="compound_gate": return false
	var input=w.inputs.get(primary,{})
	if input.get("event","")!=event or input.get("task","")!=task or not input.get("held",false) or float(c.model.data.total_time)-float(input.get("at",-1))>.3: return false
	return not w.request_context(id,"compound_gate").is_empty() and not w.request_context(primary,"compound_gate").is_empty()

func claim_close(event: String,task: String,who: Dictionary):
	# The existing hold hook also hands over rail clearing and the final latch.
	# A resident who releases E or leaves the station must not keep the only
	# work slot during the countdown. Physical cart/gate positions stay intact.
	if event!="D3-04" or task not in ["track","close","lock"] or not w: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{}); var id=int(who.get("id",0))
	var prerequisite={"track":"arrive","close":"track","lock":"close"}[task]
	var station="compound_track" if task=="track" else "compound_gate"
	if f.event!=event or f.failed or f.done.has(task) or not f.done.has(prerequisite): return
	if task in ["close","lock"] and not f.world.get("camp",{}).get("cleared",false): return
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id: return
	var input=w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-1))<=.3
	if live and not w.request_context(primary,station).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)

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
		for i in 3:
			w.spawn_actor("camp_flee_"+str(i),i,Space.point(c,"B06",Vector3(63.45+i*1.72,.05,-59.7-.29*i)),"fleeing")
		return
	if event!="D3-04": return
	var s=c.model.data.five_day.world.camp
	match task:
		"arrive": s.started=true
		"survivor": s.rescued=true; c.model.data.five_day.world.actors.camp_survivor.phase="escaping"
		"lock":
			s.locked=true
			for key in c.model.data.five_day.world.actors:
				if key.begins_with("camp_pursuer"): c.model.data.five_day.world.actors[key].phase="advancing_to_gate"

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D3-04" or f.failed: return
	var s=f.world.camp; var gate=c.compound_gates.state(KEY); var tasks=[]
	for who in held.values(): tasks.append(who.task)
	if "track" in tasks and not s.cleared:
		var goal=c.ORIGIN+Space.point(c,"east_gate",Vector3(33.2,.04,-4)); var direction=goal-cart.global_position; direction.y=0
		cart.velocity=direction.normalized()*minf(1.1,direction.length()/maxf(delta,.001))+Vector3.DOWN*.5; cart.move_and_slide()
		s.cart=[cart.position.x,cart.position.y,cart.position.z]
		if Vector2(Space.legacy(c,"east_gate",cart.position).x,Space.legacy(c,"east_gate",cart.position).z).distance_to(Vector2(33.2,-4))<.16: s.cleared=true
	if "close" in tasks and s.cleared:
		# Remove the actual stop from the rail before the first gate movement.
		place_wedge(true)
		# Solo has the prepositioned stop; more players may assist but nobody
		# needs an absent/disconnected partner to finish the interaction.
		var force=minf(1.6,1.0+.2*maxi(0,tasks.count("close")-1))
		var next=maxf(0,float(gate.opening)-delta*force/6.0)
		if not c.compound_gates.obstructed(c.compound_gates.gates[KEY],next): gate.opening=next
	if "lock" in tasks and all_inner():
		var next=minf(PI/2,float(s.door_angle)+delta*PI/3)
		if not passage_obstructed(next): s.door_angle=next
	# Generic gate machinery must not continue closing after input expires.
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
			for p in c.game.players.values(): c.vitals.down(p)
		failure_age+=delta
		if failure_age>1.6: w.commit()
		return
	if f.event!="D3-04": return
	for key in f.world.actors:
		if key.begins_with("camp_pursuer") and float(f.world.actors[key].position[0])-Space.offset(c,"east_gate").x<=WARNING_X: s.warning=true
	if not f.done.has("arrive") and s.warning:
		for id in c.game.players:
			var at=Space.legacy(c,"east_gate",c.game.players[id].global_position-c.ORIGIN)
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
	if key.begins_with("camp_flee_"):
		var story=c.model.data.five_day
		var meal=story.world.get("pizza",{})
		if story.event=="D3-03" and not meal.get("crossing",true):
			body.moving=false; return
		var route=[Space.point(c,"B06",Vector3(60,.05,-59.7)),Space.point(c,"east_gate",Vector3(43,.05,-59.1)),Space.point(c,"east_gate",Vector3(43,.05,-9)),Space.point(c,"east_gate",Vector3(32,.05,0))]
		var leg=int(state.get("leg",0))
		if leg>=route.size(): state.phase="left"; body.moving=false; return
		body.travel_speed=3.1; body.travel(c,c.ORIGIN+route[leg],delta); body.avatar.locomotion="run"
		if story.event=="D3-03" and not meal.get("passed",true) and Space.legacy(c,"B06",body.global_position-c.ORIGIN).x<=61.8:
			meal.passed=true
		if body.global_position.distance_to(c.ORIGIN+route[leg])<.65: state["leg"]=leg+1
		return
	var f=c.model.data.five_day; var s=f.world.get("camp",{})
	if s.is_empty(): return
	body.moving=false
	if key=="camp_survivor":
		if state.phase=="escaping":
			var route=[Space.point(c,"east_gate",Vector3(39,.04,-8)),Space.point(c,"east_gate",Vector3(37,.04,1.7)),Space.point(c,"east_gate",Vector3(33,.04,1.7)),Space.point(c,"east_gate",Vector3(31,.04,0))]
			var leg=mini(int(state.get("leg",0)),route.size()-1)
			body.travel_speed=2.8; body.move_direct(c.ORIGIN+route[leg],delta)
			if body.global_position.distance_to(c.ORIGIN+route[leg])<.45: state["leg"]=leg+1
			if Space.legacy(c,"east_gate",body.position).x<34: state.phase="safe"
		body.avatar.locomotion="hide_crouch" if state.phase=="fallen" else "run" if body.moving else "idle"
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
	if s.started: goal=Space.point(c,"east_gate",Vector3(47,.04,-1.65)) if Space.legacy(c,"east_gate",body.position).x>47.2 else Space.point(c,"east_gate",Vector3(36.1,.04,(index-1.5)*1.1))
	if s.dead: goal=Space.point(c,"east_gate",Vector3(30,.04,(index-1.5)*1.1))
	if state.phase=="blocked":
		if float(c.model.data.total_time)>=float(state.until): body.play_action("attack",.8); state.until=float(c.model.data.total_time)+1.5
		return
	body.travel_speed=3.2 if s.locked else 1.7 if not s.started else .65
	body.max_step=.38
	body.move_direct(c.ORIGIN+goal,delta)
	body.avatar.locomotion="run" if s.locked else "walk"
	if s.locked and Space.legacy(c,"east_gate",body.position).x<36.5 and Vector2(body.position.x-goal.x,body.position.z-goal.z).length()<.35:
		state.phase="blocked"
		if not s.damaged:
			s.damaged=true; s.impact=1.0; c.game.sound.spatial("door",c.ORIGIN+Space.point(c,"east_gate",Vector3(35.2,1,0)),-10)

func visuals():
	if not is_instance_valid(props): return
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
			leaf_rotation.y=(.018+sin(float(s.get("impact",0))*40)*float(s.get("impact",0))*.008)*float(leaf.sign) if s.get("damaged",false) else 0.0
			if leaf.node.rotation!=leaf_rotation: leaf.node.rotation=leaf_rotation
	if s.is_empty(): return
	# Older saves need no added camp field: aperture/hold determine the stop.
	place_wedge(s.get("locked",false) or float(c.compound_gates.state(KEY).opening)<.999 or float(c.public.five_day.holds.get("close",{}).get("progress",0))>0)
	if not c.game.authority:
		for key in c.public.five_day.world.actors:
			if not owns_actor(key) or not is_instance_valid(w.actors.get(key)): continue
			var phase=str(c.public.five_day.world.actors[key].phase); var actor=w.actors[key]
			actor.avatar.locomotion="hide_crouch" if phase=="fallen" else "attack" if phase=="blocked" else "run" if phase in ["escaping","fleeing","advancing_to_gate"] else "walk" if actor.moving else "idle"
	var cart_position=Vector3(s.cart[0],s.cart[1],s.cart[2])
	if cart.position!=cart_position: cart.position=cart_position
	if is_instance_valid(pedestrian):
		var door_rotation=pedestrian.rotation; door_rotation.y=float(s.door_angle)
		if pedestrian.rotation!=door_rotation: pedestrian.rotation=door_rotation
	var remaining=float(c.public.five_day.gate_remaining)
	sign.text=("东门已锁 · 门体受损" if s.damaged else "东门已锁 · 追击者接近")+"\n返回住宅加固四处门" if s.locked else "收门倒计时 %d秒\n移开小车 → 收门 → 全员内侧落锁"%ceili(remaining) if remaining>=0 else "社区东门\n南侧窄通道尚未锁闭"
	if s.get("daylight_route",false): sign.text="主门保持关闭\n从南侧人行门出入"

func dialogue(task: String) -> String:
	match task:
		"survivor": return "你把跌倒的居民拉起来。他沿撤退路线向小区跑去：救助队里有几个声音和熟人一模一样，围栏就是这样开的……"
		"arrive": return "追击者越过了警示线。门区计时开始：45秒。清掉小车，再按住把折叠门拉回来。"
		"track": return "门轨已清开。单人可依靠预设门止顺序操作；其他人可从南侧窄通道补进。"
		"close": return "主门已收拢。确认全队进入内侧，再按住锁闭侧边门。"
		"lock": return "全队已进入，侧门锁闭。追击者正冲向折叠门，立即回 House 加固四处门。"
	return ""
