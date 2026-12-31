extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Survey=preload("res://assets/clinic_2013/survey.tres")
const Visit=preload("res://scripts/campaign/visit_line.gd")
const DESKS={
	"five_medical_table":"收货处 · 签收牌",
	"five_medical_phone":"院内电话",
	"five_medical_nurse":"林护士 · 应急包",
	Visit.NOTE:"204 建档窗口 · 家属留言",
	Visit.KEY:"病房电话",
}
const BINDINGS={"community_crate":"five_medical_trolley","hospital_trolley":"five_medical_trolley","hospital_lane":"five_medical_lane","hospital_table":"five_medical_table","hospital_wheelchair":"five_medical_wheelchair","hospital_isolation":"five_medical_isolation","hospital_phone":"five_medical_phone","nurse":"five_medical_nurse","hospital_archive":Visit.NOTE,"hospital_relay":Visit.KEY}
const DOOR="service_Hospital_Door_swing"
# The source hospital prop was a metre wide at stock scale; its wheels
# and grips went through the half-open ward door despite the .72 m chassis.
const CHAIR_SCALE=Vector3(.708,.835,.84)
const CART_PICKUP_TITLE="门诊入口的物资车"
const LESSONS=["surface","supplies","record"]
const TASKS_WITH_GRIP=["trolley","wheelchair"]+LESSONS
var CART_START:
	get: return Space.point(c,"B01",Vector3(-80.65,.04,-49))
var CART_ROUTE:
	get: return [Space.point(c,"B01",Vector3(-80.65,.04,-44.8)),Space.point(c,"B01",Vector3(-85.6,.04,-44.3)),Space.point(c,"B01",Vector3(-86,.04,-43.45))]
var CHAIR_START:
	get: return Space.point(c,"B01",Vector3(-80.65,.04,-40.4))
var CHAIR_ROUTE:
	get: return [Space.point(c,"B01",Vector3(-80.65,.04,-37.41)),Space.point(c,"B01",Vector3(-85.38,.04,-37.41))]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var cart: CharacterBody3D
var chair: CharacterBody3D
var bed: CharacterBody3D
var patient: Node3D
var kit: Node3D
var dressing: Node3D
var card: Node3D
var phone
var printed
var extension_view
var intercom
var active_key=""
var grip_tokens={}
var fittings: Node3D
var sheet: MeshInstance3D
var nurse: Node3D
var care_pose=""
var medical_card=preload("res://scripts/campaign/five_day_medical_card.gd").new()
var demo=preload("res://scripts/campaign/five_day_clinic_demo.gd").new()

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="HospitalSupplyAndCare"; w.root.add_child(props)
	# The sealed crate and its trolley share one interaction. A second area at
	# the original height can eclipse the grip after the body settles on floor.
	for row in [["five_medical_trolley",CART_PICKUP_TITLE,CART_START+Vector3(0,1,0),CART_START+Vector3(0,0,-1.2)],
		["five_medical_lane","让出急救通道",Space.point(c,"B01",Vector3(-83.4,1,-42.8)),Space.point(c,"B01",Vector3(-83.4,.04,-42.8))],
		["five_medical_wheelchair","病人轮椅 · 握把",CHAIR_START+Vector3(0,1,0),CHAIR_START+Vector3(0,0,-1.2)],
		["five_medical_isolation","病区隔离门",Space.point(c,"B01",Vector3(-83.1,1.42,-37.4)),Space.point(c,"B01",Vector3(-84,.04,-37.4))]]:
		w.anchor(row[0],row[1],row[2],row[3])
	# Physical props, reticles and waypoints have one source. The portable
	# hand demonstration also runs without a district scene or a map origin.
	var b=c.map.get_node_or_null("Buildings/B01")
	var pose=Transform3D(Basis(Vector3.UP,PI),Space.point(c,"B01",Vector3(-80.64845,0,-36.41154)))
	if is_instance_valid(b): pose=w.root.global_transform.affine_inverse()*b.global_transform
	for key in DESKS:
		var site=Survey.get_meta("stations")[key]
		w.anchor(key,DESKS[key],pose*site[0],pose*site[1])
		c.targets[key].get_child(0).shape.size=site[2]
	for key in BINDINGS.values(): c.targets[key].collision_layer=0
	active_key=""
	if is_instance_valid(b):
		intercom=preload("res://scripts/campaign/visit_instrument.gd").new()
		props.add_child(intercom)
		intercom.fit(b,c.targets[Visit.KEY],c.targets[Visit.NOTE])
	w.bind_leaf("five_medical_isolation",DOOR)
	cart=body("MedicalSupplyTrolley",Vector3(.7,.85,.7))
	var freight=Node3D.new(); freight.name="SealedFreight"
	cart.add_child(freight); freight.position.y=.7
	var cooler=w.Assets.instantiate("insulated_box")
	freight.add_child(cooler); cooler.position.y=-.194
	cart.add_child(w.Assets.instantiate("trolley"))
	chair=body("PatientWheelchair",Vector3(.72,1.2,1.15)); var frame=w.Assets.instantiate("wheelchair")
	chair.add_child(frame); frame.scale*=CHAIR_SCALE
	patient=load("res://scripts/staff_avatar.gd").new(); chair.add_child(patient); patient.build(false,3,"cast/psx/Character_Male_34"); patient.locomotion="seated"; patient.position=Vector3(0,.134,.048)
	bed=body("CrossingEmergencyBed",Vector3(1.25,1.05,3.0)); bed.add_child(preload("res://assets/five-day/bed.scn").instantiate()); bed.rotation.y=PI/2
	kit=preload("res://scripts/campaign/field_clinic.gd").kit(.28); props.add_child(kit); kit.position=Space.point(c,"B01",Vector3(-85.93,1.161,-40.50)); kit.rotation.y=2.02
	dressing=preload("res://scripts/campaign/field_clinic.gd").packet(.15,false); props.add_child(dressing); dressing.position=Space.point(c,"B01",Vector3(-86.15,1.059,-39.775))
	medical_card.setup(w.root); card=medical_card.paper; medical_card.place("clinic",props,Space.point(c,"B01",Vector3(-85.91,1.059,-39.747)),false)
	nurse=load("res://scripts/staff_avatar.gd").new(); props.add_child(nurse); nurse.build(false,3,"cast/psx/Character_24_Female_Doctor"); nurse.position=Space.point(c,"B01",Vector3(-85.34,0,-39.23)); nurse.rotation.y=PI*.83
	var wear=preload("res://scripts/campaign/visiting_clothes.gd")
	wear.dress(nurse,wear.FOB)
	demo.setup(self)
	c.targets.five_medical_trolley.get_child(0).shape.size=Vector3(.64,.39,.34)
	fittings=preload("res://scripts/campaign/ward_fittings.gd").new()
	props.add_child(fittings); fittings.build(self)

func body(title: String,size: Vector3) -> CharacterBody3D:
	var node=CharacterBody3D.new(); node.name=title; node.collision_layer=1; node.collision_mask=11; node.floor_snap_length=.3; props.add_child(node)
	var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); collider.shape.size=size; collider.position.y=size.y/2; node.add_child(collider)
	return node

func restore():
	grip_tokens.clear()
	close_extension()
	retire_sheet()
	if is_instance_valid(phone): phone.restore()
	phone=null; printed=null; intercom=null; active_key=""
	demo.restore(); medical_card.restore()
	props=null; cart=null; chair=null; bed=null; fittings=null; nurse=null
	card=null; kit=null; dressing=null; care_pose=""


func route_waypoints(key: String,start: Vector3) -> Array:
	if c.public.five_day.event!="D3-02" or not is_instance_valid(cart): return []
	var state=c.public.five_day.world.get("clinic",{})
	if not state.get("delivered",false) or key not in ["five_medical_lane","five_medical_table","five_medical_wheelchair","five_medical_isolation","five_medical_phone","five_medical_nurse"]: return []
	var at=start-cart.global_position
	if absf(at.x)<1.25 and at.z<.7 and at.z> -2.5:
		return [cart.global_position+Vector3(1.4,0,-.95)]
	return []

func grip_target(player) -> String:
	if c==null or c.public.five_day.event!="D3-02" or c.game.ui_block or not Input.is_physical_key_pressed(KEY_E): return ""
	var work=w.local_hold
	if work not in ["trolley","wheelchair"] or w.hold_event!="D3-02" or c.public.five_day.done.has(work): return ""
	var body=cart if work=="trolley" else chair
	var key="five_medical_trolley" if work=="trolley" else "five_medical_wheelchair"
	var target=c.targets.get(key)
	if not is_instance_valid(body) or not is_instance_valid(target) or player.global_position.distance_to(body.global_position)>2.38: return ""
	var direction=(target.global_position-player.camera.global_position).normalized()
	# Preserve the grip through the bend but not if the player looks away.
	if (-player.camera.global_basis.z).dot(direction)<.65 or not c.Reach.accessible(player,target): return ""
	return key

# The holder is the last operator accepted by the host, not every
# bystander looking at a handle or holding E near the same trolley.
func pushed_by(id: int):
	var f=c.public.five_day
	if f.event!="D3-02": return null
	var s=f.world.get("clinic",{})
	if f.holds.has("trolley") and int(s.get("cart_owner",0))==id: return cart
	if f.holds.has("wheelchair") and int(s.get("chair_owner",0))==id: return chair
	return null

func follow_grip(player,input: Vector2,delta: float) -> Vector2:
	if absf(input.x)>.1 or input.y>.05 or grip_target(player).is_empty(): return Vector2.INF
	var freight=w.local_hold=="trolley"
	var s=c.public.five_day.world.clinic
	if int(s.cart_owner if freight else s.chair_owner)!=int(player.peer_id): return Vector2.INF
	var node=cart if freight else chair
	# Keep the feet outside the chassis, close enough for two real
	# hands. Allow for the lag of the follow spring and the moving load.
	var arm_length=.74 if freight else .931
	var offset=Vector3(0,0,-arm_length).rotated(Vector3.UP,node.rotation.y)
	var correction=node.global_position+offset-player.global_position
	var to=node.global_position-player.camera.global_position
	player.yaw=lerp_angle(player.yaw,atan2(-to.x,-to.z),1.-exp(-delta*10.5))
	player.pitch=lerpf(player.pitch,-.54 if freight else -.445,1.-exp(-delta*6.))
	return Vector2(correction.x,correction.z).limit_length(.345)*8.

func initialize(event: String):
	if event!="D3-02": return
	grip_tokens.clear()
	var f=c.model.data.five_day
	var bed_at=Space.point(c,"B01",Vector3(-76.7,.04,-45.4))
	f.world["clinic"]={"cart":[CART_START.x,CART_START.y,CART_START.z],"cart_leg":0,"cart_owner":0,"chair":[CHAIR_START.x,CHAIR_START.y,CHAIR_START.z],"chair_leg":0,"chair_owner":0,"chair_yaw":0.0,"bed":[bed_at.x,bed_at.y,bed_at.z],"bed_crossing":false,"bed_clear":false,"collected":false,"delivered":false,"isolated":false,"surface":false,"supplies":false,"recorded":false,"kit":false}
	w.set_door(DOOR,true)

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D3-02": return ""
	var s=c.model.data.five_day.world.clinic
	if task=="kit":
		# Taking the case ends this visit for everyone. A teammate may skip
		# a paused sample, but not interrupt the person still watching it.
		for lesson in LESSONS:
			var hold=c.model.data.five_day.holds.get(lesson,{})
			if int(hold.get("actor",0))!=int(who.id) and live_grip(lesson,hold): return "同伴正在看示范，等他松手后再拿应急包。"
	if task=="trolley" and int(s.cart_leg)<CART_ROUTE.size(): return "握住黄把手，往大厅右边推。找棕色的“收货处”牌子。"
	if task=="extension" and (not s.isolated or c.model.flag(DOOR+"_open")): return "先关好隔离门。"
	if task=="lane" and not s.bed_clear: return "站在走廊侧边，让急救床完整通过。"
	if task=="wheelchair" and int(s.chair_leg)<CHAIR_ROUTE.size(): return "扶稳轮椅，跟随病人通过已打开的隔离门。"
	if task=="door" and not w.interaction.closed(DOOR): return "等隔离门合实，先移开门扇旁的阻挡。"
	return ""

func live_grip(task: String,hold: Dictionary) -> bool:
	if hold.is_empty() or hold.get("released",false): return false
	var actor=int(hold.actor); var input=w.inputs.get(actor,{})
	if input.get("event","")!="D3-02" or input.get("task","")!=task or not input.get("held",false) or float(c.model.data.total_time)-float(input.get("at",-100))>.3: return false
	var who=w.request_context(actor,hold.station)
	return not who.is_empty() and who.get("token","")==grip_tokens.get(task,"")

func prepare_hold(event: String,task: String,who: Dictionary):
	if event!="D3-02" or task not in TASKS_WITH_GRIP: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{})
	var job=w.Rules.find_task(c.model.data,task); var id=int(who.get("id",0))
	if f.event!=event or f.failed or job.is_empty() or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary>0 and primary!=id:
		if live_grip(task,hold): return
		hold.actor=id
		if w.inputs.get(primary,{}).get("task")==task: w.inputs.erase(primary)
	# Only the live pulse is personal. Parking and the demonstration survive
	# a reload, but a slot reused by a different resident inherits no pulse.
	grip_tokens[task]=who.get("token","")

func route_fraction(start: Vector3,route: Array,leg: int,at: Vector3) -> float:
	if leg>=route.size(): return 1.0
	var total=0.0; var travelled=0.0; var previous=Vector2(start.x,start.z)
	for index in route.size():
		var goal=Vector2(route[index].x,route[index].z); var segment=goal-previous
		var length=segment.length(); total+=length
		if index<leg: travelled+=length
		elif index==leg and length>.001:
			travelled+=clampf((Vector2(at.x,at.z)-previous).dot(segment)/length,0,length)
		previous=goal
	return clampf(travelled/maxf(.001,total),0,1)

func push_feedback(task: String,peer: int,attempt: Dictionary) -> Dictionary:
	var s=c.public.five_day.world.get("clinic",{})
	if s.is_empty(): return {}
	var trolley=task=="trolley"
	var title="推物资车" if trolley else "推轮椅"
	var data={"id":task,"event":"D3-02","source":"five_day","kind":"push_route","key":"E","title":title,"seconds":0,"show_progress":false}
	if trolley and not s.get("crate_loaded",false):
		data.status="blocked"; data.status_text="未装箱 · 暂不能推车"
		data.tip="从背包拿出医疗箱后，对准用品车按一下 E 装箱"
		return data
	var prefix="cart" if trolley else "chair"
	var row=s[prefix]; var at=Vector3(row[0],row[1],row[2])
	var route=CART_ROUTE if trolley else CHAIR_ROUTE
	var leg=int(s[prefix+"_leg"])
	# Use the same route projection as the wheels. Public poses survive a
	# released grip; the transient shared hold and its progress do not.
	var progress=route_fraction(CART_START if trolley else CHAIR_START,route,leg,at)
	data.progress=progress
	var owner=int(s.get(prefix+"_owner",0))
	var hold=c.public.five_day.holds.get(task,{})
	var claim=0 if hold.get("released",false) else int(hold.get("actor",0))
	var reply=str(attempt.get("state",""))
	data.tip=""
	if leg>=route.size():
		data.status="pending"; data.status_text="已到收货处" if trolley else "已通过隔离门"
		data.tip="等待现场确认"
	elif owner>0 and owner!=peer or claim>0 and claim!=peer:
		data.status="waiting"; data.status_text="同伴正在握把" if owner>0 and owner!=peer else "同伴正在接手"
		data.tip="待同伴松开后再接手"
	elif reply=="rejected":
		data.status="blocked"; data.status_text="当前无法握把"; data.tip=str(attempt.get("reason",""))
	elif reply=="accepted" and owner==peer and claim==peer:
		data.status="active"; data.status_text="松开即停"
		var left=at.distance_to(route[leg])
		for index in range(leg+1,route.size()): left+=route[index-1].distance_to(route[index])
		data.title=("收货处" if trolley else "观察区")+"  %.1f m"%left
	elif not attempt.is_empty():
		data.status="pending"; data.status_text="握紧把手"
		data.tip=""
	elif owner==peer:
		data.status="pending"; data.status_text="松开把手"
	elif progress>0:
		data.status="paused"; data.status_text="已停在原处"
		data.tip="按住继续"
	else:
		data.status="idle"; data.status_text="按住推行"
	return data

func effect(event: String,task: String,who: Dictionary):
	if event!="D3-02": return
	var s=c.model.data.five_day.world.clinic
	match task:
		"cargo":
			# It was already sitting on the trolley. Securing it never stows
			# the shipment in a backpack or equips over someone else's tool.
			s.collected=true; s.crate_loaded=true
		"trolley": s.delivered=true; s.bed_crossing=true
		"lane":
			var cloth=c.model.data.five_day.world.get("hospital_visit",{}).get("donated",false)
			var detail="我们送来的帆布还叠在桌上。可床单上有同一处缝歪的蓝边。" if cloth else "那条缝歪的蓝边，我在洗衣房见过。"
			w.Rules.evidence(c.model,"empty_bed","分诊记录 · 空床调拨","担架上的床单坐了起来，枕头还是平的。"+detail+"\n林护士取下指夹，空床那条线也停了。")
		"door": s.isolated=true
		"surface": s.surface=true; s.demo_operator=int(who.id)
		"supplies": s.supplies=true; s.demo_operator=int(who.id)
		"record": s.recorded=true
		"kit": s.kit=true

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D3-02" or not f.world.has("clinic"): return
	var s=f.world.clinic
	for id in held.keys():
		var task=held[id].task
		if task not in TASKS_WITH_GRIP or held[id].get("token","")==grip_tokens.get(task,""): continue
		held.erase(id)
		if w.inputs.get(id,{}).get("task")==task: w.inputs.erase(id)
	for pair in [["trolley","cart",cart,CART_ROUTE,CART_START],["wheelchair","chair",chair,CHAIR_ROUTE,CHAIR_START]]:
		var pushers=[]
		for id in held.keys():
			if held[id].task!=pair[0]: continue
			var player=c.game.players.get(id)
			if not is_instance_valid(player) or player.global_position.distance_to(pair[2].global_position)>=2.5:
				held.erase(id); continue
			pushers.append(id)
		var owner=pair[1]+"_owner"; var leg=pair[1]+"_leg"
		var hold=f.holds.get(pair[0],{})
		# The server's accepted shared hold owns the object. Stale input must
		# release that claim as well as stopping the moving body.
		if not hold.is_empty() and int(hold.actor) not in pushers:
			f.holds.erase(pair[0]); hold={}
		s[owner]=int(hold.get("actor",0)) if int(hold.get("actor",0)) in pushers else 0
		if int(s[owner])>0 and int(s[leg])<pair[3].size():
			var goal=c.ORIGIN+pair[3][int(s[leg])]; var node=pair[2]; var direction=goal-node.global_position; direction.y=0
			# Pivot on the open landing, instead of snapping through a right
			# angle in one tick and stranding the operator behind the leaf.
			var yaw_key=pair[1]+"_yaw"
			var heading=float(s.get(yaw_key,0.))
			var target=atan2(direction.x,direction.z)
			if direction.length()>.15:
				heading=rotate_toward(heading,target,delta*1.72)
				s[yaw_key]=heading
			var pace=lerpf(.20,1.13,smoothstep(.52,.99,cos(heading-target)))
			node.velocity=direction.normalized()*minf(pace,direction.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if node.is_on_floor() else 6)
			if not step_wheels(node,delta): node.move_and_slide()
			s[pair[1]]=[node.position.x,node.position.y,node.position.z]
			if Vector2(node.position.x,node.position.z).distance_to(Vector2(pair[3][int(s[leg])].x,pair[3][int(s[leg])].z))<.15: s[leg]=int(s[leg])+1
		else: pair[2].velocity=Vector3.ZERO
		if not hold.is_empty():
			# Common hold_tick runs immediately after this method. Its elapsed
			# increment is offset so the bar follows real completed route travel.
			var seconds=float(w.Rules.find_task(c.model.data,pair[0]).get("seconds",1))
			var fraction=route_fraction(pair[4],pair[3],int(s[leg]),pair[2].position)
			hold.progress=maxf(0,fraction*seconds-clampf(delta,0,.25))

func tick(delta: float):
	var f=c.model.data.five_day
	if not f.world.has("clinic"): return
	var s=f.world.clinic
	if s.bed_crossing and not s.bed_clear:
		var goal=c.ORIGIN+Space.point(c,"B01",Vector3(-87.8,.04,-45.4)); var direction=goal-bed.global_position; direction.y=0
		bed.velocity=direction.normalized()*minf(1.2,direction.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if bed.is_on_floor() else 6)
		if not step_wheels(bed,delta): bed.move_and_slide()
		s.bed=[bed.position.x,bed.position.y,bed.position.z]
		if absf(Space.legacy(c,"B01",bed.position).x+87.8)<.2: s.bed_clear=true

func step_wheels(node: CharacterBody3D,delta: float) -> bool:
	var motion=Vector3(node.velocity.x,0,node.velocity.z)*delta
	if motion.length()<.001: return false
	var raised=node.global_transform
	var support=KinematicCollision3D.new()
	if not node.test_move(raised,Vector3.DOWN*.14,support) or support.get_normal().y<.65: return false
	if node.test_move(raised,Vector3.UP*.22): return false
	raised.origin.y+=.22
	if node.test_move(raised,motion): return false
	raised.origin+=motion; var hit=KinematicCollision3D.new()
	if not node.test_move(raised,Vector3.DOWN*.27,hit) or hit.get_normal().y<.99: return false
	var rise=.22+hit.get_travel().y
	if absf(rise)>.22: return false
	var endpoint=raised; endpoint.origin+=hit.get_travel()+Vector3.UP*.002
	if node.test_move(endpoint,Vector3.ZERO,null,.001,true): return false
	node.global_transform=endpoint; node.velocity.y=0
	return true

func line_live() -> bool:
	var f=c.public.get("five_day",{})
	return f.get("event","")=="D3-02" and f.done.has("door") and not f.done.has("extension") and f.world.get("clinic",{}).get("isolated",false)

func prepare_switch():
	if is_instance_valid(phone): return
	var source=c.map.get_node_or_null("Buildings/B01/Landline_phone")
	if not is_instance_valid(source): return
	phone=preload("res://scripts/campaign/observation_switch.gd").new()
	props.add_child(phone)
	phone.build(source)
	printed=preload("res://scripts/campaign/visiting_hours.gd").new()
	props.add_child(printed)
	printed.hang(source.get_parent())

func open_visit(key: String):
	if is_instance_valid(extension_view) or active_key!=key: return
	if not c.Reach.accessible(c.game.local_player,c.targets[key]): return
	extension_view=preload("res://scripts/campaign/visit_view.gd").new()
	extension_view.open(self,key)

# After station_context and the ordinary host guard. Listen is not a task
# receipt. Patching needs a finished trial, not a client-supplied answer.
func visit_request(who: Dictionary,value: String) -> bool:
	if value.count("/")!=3: return false
	var action=value.get_slice("/",2)
	var wire=value.get_slice("/",3)
	if action=="listen":
		if Visit.ring(c.model.data,Visit.parse(wire)): w.commit()
		return false
	if action not in ["A","B"] or not wire.is_valid_int(): return false
	who["trial"]=int(wire)
	who["circuit"]=0 if action=="A" else 1
	return Visit.patchable(c.model.data,who)

func open_extension():
	if not line_live() or is_instance_valid(extension_view): return
	if not c.Reach.accessible(c.game.local_player,c.targets.five_medical_phone): return
	prepare_switch()
	if not is_instance_valid(phone): return
	extension_view=preload("res://scripts/campaign/observation_view.gd").new()
	extension_view.open(self)

func close_extension():
	if is_instance_valid(extension_view): extension_view.close()

func door_intercept(id: int,key: String) -> bool:
	if key==DOOR and c.model.data.five_day.world.get("clinic",{}).get("isolated",false) and not c.model.flag(DOOR+"_open"):
		c.send_message(id,"门关好了。别答话，从药房旁边的侧门出去。"); return true
	return false

func retire_sheet():
	if is_instance_valid(sheet):
		sheet.hide()
		sheet.queue_free()
	sheet=null

# Inactive areas must leave the ray AND aim assistance, not just lose
# their captions. The pharmacy belongs to civic service, never this list.
func select_station(f: Dictionary):
	var next=""
	if f.event=="D3-02" and not f.failed:
		for task in w.Rules.available_rows(c.public):
			if BINDINGS.has(task.station):
				# Isolation is a landing only. Its real swing leaf owns E.
				if task.station!="hospital_isolation": next=BINDINGS[task.station]
				break
	if next==active_key: return
	if not active_key.is_empty(): c.targets[active_key].collision_layer=0
	active_key=next
	if not next.is_empty(): c.targets[next].collision_layer=4
	for key in ["five_medical_trolley","five_medical_wheelchair"]:
		var moving=cart if key=="five_medical_trolley" else chair
		if key==next: moving.set_meta("campaign_target",key)
		elif moving.has_meta("campaign_target"): moving.remove_meta("campaign_target")

func visuals(delta: float=0.):
	if not is_instance_valid(props): return
	var s=c.public.five_day.world.get("clinic",{})
	props.visible=not s.is_empty()
	for node in [cart,chair,bed]: node.collision_layer=1 if props.visible else 0
	var f=c.public.five_day
	select_station(f)
	if is_instance_valid(intercom): intercom.present(c.public,active_key,delta)
	var linen=f.event=="D3-02" and s.get("collected",false) and not f.done.has("extension") and not f.get("failed",false)
	if not linen and is_instance_valid(sheet): retire_sheet()
	if s.is_empty(): return
	prepare_switch()
	if is_instance_valid(phone):
		if not is_instance_valid(extension_view):
			phone.set_state("calling" if line_live() else "done",0,0)
		printed.refresh(f.event!="D3-02" or f.done.has("extension"))
	fittings.refresh(f,s,c.door_pivot(DOOR))
	cart.get_child(1).visible=not s.get("collected",false) or s.get("crate_loaded",false) or s.get("delivered",false)
	for pair in [["cart",cart,"five_medical_trolley"],["chair",chair,"five_medical_wheelchair"],["bed",bed,""]]:
		var body=pair[1]; var xyz=s[pair[0]]
		body.position=Vector3(xyz[0],xyz[1],xyz[2])
		if pair[2].is_empty(): continue
		var yaw=float(s.get(pair[0]+"_yaw",0.))
		body.rotation.y=yaw
		var target=c.targets[pair[2]]
		var rear=Vector3.FORWARD.rotated(Vector3.UP,yaw)
		target.position=body.position+Vector3.UP+rear*(.32 if body==cart else .525)
		target.set_meta("approach",body.position+rear*(1.31 if body==cart else 1.6))
	c.targets.five_medical_trolley.set_meta("title","物资车的黄把手" if s.collected else CART_PICKUP_TITLE)
	if linen and DisplayServer.get_name()!="headless":
		if not is_instance_valid(sheet):
			sheet=preload("res://scripts/campaign/rising_sheet.gd").new()
			bed.add_child(sheet)
			sheet.mount(f)
		sheet.present(self,s,delta)
	demo.visuals()

func dialogue(task: String) -> String:
	match task:
		"cargo": return "箱签也是 H03-17。蓝带底下压着个旧信封，上面写着「给老钱」，右下角是 006。"
		"trolley":
			var donated=c.model.data.five_day.world.get("hospital_visit",{}).get("donated",false)
			return ("林护士：早上那块帆布也是你们给的吧？谢谢。\n" if donated else "")+"林护士：放这张桌子。那边别放，脏的还没收。谢了，正等这个。\n有抓伤的，也有自己摔的。你往边上让让，车要过。"
		"lane": return "急救床已通过。林护士看向帘子那边：被咬了会怎样还不知道，现在都先留院观察。"
		"label": return "林护士抽走了信。签收牌边上有张便条：06 床找桂兰。轮椅上的人正往这边张望。"
		"wheelchair": return "病人：护士，我老婆找着没有？她知不知道我在这儿？\n隔离门外随即传来几乎一样的询问。林护士：先把门拉上。"
		"door": return "门关上了，外头还在问。走药房旁的侧门回大厅，去挂号窗口旁边打电话。"
		"extension": return "护士查过了。桂兰还在另一边隔离，没来过这扇门。"
		"visit_note": return "二楼那张厂车照片和老钱床头的一模一样。照片下面，桂兰把两个人的暗号写在了粉红联上。"
		"visit_line": return Visit.receipt(c.model.data.five_day)
		"surface": return "林护士把台面擦净，摊开一张和留言单差不多大的卡片。"
		"supplies": return "林护士示范从医疗包取出密封用品，检查包装，将未使用用品保留在干净一侧。"
		"record": return "林护士翻到记录页：要是真伤着了，记一下几点。送来时给我们看。"
		"kit": return "这个带上。里面有张卡，怎么用都画着，别扔。这包是给住户备的，你拿着。\n应急医疗包、图示卡及护士站频道已存入随身记录。"
	return ""
