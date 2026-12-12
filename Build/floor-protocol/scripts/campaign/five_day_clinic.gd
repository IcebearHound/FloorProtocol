extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"community_crate":"five_medical_trolley","hospital_trolley":"five_medical_trolley","hospital_lane":"five_medical_lane","hospital_table":"five_medical_table","hospital_wheelchair":"five_medical_wheelchair","hospital_isolation":"five_medical_isolation","hospital_phone":"five_medical_phone","nurse":"five_medical_nurse"}
const DOOR="service_Hospital_Door_swing"
const CART_PICKUP_TITLE="密封医疗箱 / 用品车把手"
var CART_START:
	get: return Space.point(c,"B01",Vector3(-80.65,.04,-49))
var CART_ROUTE:
	get: return [Space.point(c,"B01",Vector3(-80.65,.04,-44.8)),Space.point(c,"B01",Vector3(-85.6,.04,-44.3)),Space.point(c,"B01",Vector3(-86,.04,-43.45))]
var CHAIR_START:
	get: return Space.point(c,"B01",Vector3(-80.65,.04,-40.4))
var CHAIR_ROUTE:
	get: return [Space.point(c,"B01",Vector3(-80.65,.04,-37.41)),Space.point(c,"B01",Vector3(-84.4,.04,-37.41))]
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
var labels={}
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
		["five_medical_table","洁净桌 · 送达标签",Space.point(c,"B01",Vector3(-86,1.2,-41.4)),Space.point(c,"B01",Vector3(-84.7,.04,-42.7))],
		["five_medical_wheelchair","病人轮椅 · 握把",CHAIR_START+Vector3(0,1,0),CHAIR_START+Vector3(0,0,-1.2)],
		["five_medical_isolation","病区隔离门",Space.point(c,"B01",Vector3(-83.1,1.2,-37.4)),Space.point(c,"B01",Vector3(-84,.04,-37.4))],
		["five_medical_phone","护士站独立内线",Space.point(c,"B01",Vector3(-86.6,1.2,-40.4)),Space.point(c,"B01",Vector3(-85,.04,-40.4))],
		["five_medical_nurse","林护士 · 医疗示范",Space.point(c,"B01",Vector3(-85,1.35,-39.5)),Space.point(c,"B01",Vector3(-84.2,.04,-39.5))]]:
		w.anchor(row[0],row[1],row[2],row[3])
	c.targets.five_medical_isolation.set_meta("door_proxy",DOOR)
	cart=body("MedicalSupplyTrolley",Vector3(.7,.85,.7)); cart.add_child(w.visitors.asset("district/CopyPaperBox",.65)); cart.get_child(1).position.y=.7
	cart.set_meta("campaign_target","five_medical_trolley")
	cart.add_child(w.Assets.instantiate("trolley"))
	chair=body("PatientWheelchair",Vector3(.72,1.2,1.15)); chair.add_child(w.Assets.instantiate("wheelchair"))
	chair.set_meta("campaign_target","five_medical_wheelchair")
	patient=load("res://scripts/staff_avatar.gd").new(); chair.add_child(patient); patient.build(false,3,"cast/psx/Character_Male_34"); patient.locomotion="seated"; patient.position.y=.25
	bed=body("CrossingEmergencyBed",Vector3(1.25,1.05,3.0)); bed.add_child(preload("res://assets/five-day/bed.scn").instantiate()); bed.rotation.y=PI/2
	kit=w.visitors.asset("medical/Med_2",.28); props.add_child(kit); kit.position=Space.point(c,"B01",Vector3(-86.1,1.18,-40.55))
	dressing=w.visitors.asset("medical/Med_14",.15); props.add_child(dressing); dressing.position=Space.point(c,"B01",Vector3(-86.1,1.14,-40.15))
	medical_card.setup(w.root); card=medical_card.paper; medical_card.place("clinic",props,Space.point(c,"B01",Vector3(-86.1,1.1,-39.95)),false)
	nurse=load("res://scripts/staff_avatar.gd").new(); props.add_child(nurse); nurse.build(false,3,"cast/psx/Character_24_Female_Doctor"); nurse.position=Space.point(c,"B01",Vector3(-84.9,0,-39.2)); nurse.rotation.y=-PI/2
	demo.setup(self)
	label("supply","密封医疗用品",CART_START+Vector3(0,1.1,0))
	label("table","洁净台 · H03-17",Space.point(c,"B01",Vector3(-86,1.4,-40.7)))
	extension_plaque()

func body(title: String,size: Vector3) -> CharacterBody3D:
	var node=CharacterBody3D.new(); node.name=title; node.collision_layer=1; node.collision_mask=11; node.floor_snap_length=.3; props.add_child(node)
	var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); collider.shape.size=size; collider.position.y=size.y/2; node.add_child(collider)
	return node

func label(key: String,text: String,at: Vector3):
	var node=Label3D.new(); node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.text=text; node.font_size=28; node.pixel_size=.0035; node.billboard=BaseMaterial3D.BILLBOARD_ENABLED; props.add_child(node); node.position=at; labels[key]=node

func restore(): demo.restore(); medical_card.restore(); props=null; cart=null; chair=null; bed=null; labels={}; nurse=null; card=null; kit=null; dressing=null; care_pose=""

func route_waypoints(key: String,start: Vector3) -> Array:
	if c.public.five_day.event!="D3-02" or not is_instance_valid(cart): return []
	var state=c.public.five_day.world.get("clinic",{})
	if not state.get("delivered",false) or key not in ["five_medical_lane","five_medical_table","five_medical_wheelchair","five_medical_isolation","five_medical_phone","five_medical_nurse"]: return []
	var at=start-cart.global_position
	if absf(at.x)<1.25 and at.z<.7 and at.z> -2.5:
		return [cart.global_position+Vector3(1.4,0,-.95)]
	return []

func grip_target(player) -> String:
	# An open door's broad interaction area must not steal a held wheel handle.
	# Physical reach, line of sight and a close aimed grip still remain required.
	if c==null or c.public.five_day.event!="D3-02" or c.game.ui_block or not Input.is_physical_key_pressed(KEY_E): return ""
	for row in [["trolley",cart,"five_medical_trolley"],["wheelchair",chair,"five_medical_wheelchair"]]:
		if not is_instance_valid(row[1]) or not w.Rules.available(c.public,w.Rules.find_task(c.public,row[0])): continue
		var target=c.targets.get(row[2])
		if not is_instance_valid(target) or player.global_position.distance_to(row[1].global_position)>2.5: continue
		var toward=target.global_position-player.camera.global_position
		if (-player.camera.global_basis.z).dot(toward.normalized())>.96 and c.Reach.accessible(player,target): return row[2]
	return ""

func initialize(event: String):
	if event!="D3-02": return
	var f=c.model.data.five_day
	var bed_at=Space.point(c,"B01",Vector3(-76.7,.04,-45.4))
	f.world["clinic"]={"cart":[CART_START.x,CART_START.y,CART_START.z],"cart_leg":0,"cart_owner":0,"chair":[CHAIR_START.x,CHAIR_START.y,CHAIR_START.z],"chair_leg":0,"chair_owner":0,"chair_yaw":0.0,"bed":[bed_at.x,bed_at.y,bed_at.z],"bed_crossing":false,"bed_clear":false,"collected":false,"delivered":false,"isolated":false,"surface":false,"supplies":false,"recorded":false,"kit":false}
	w.set_door(DOOR,true)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-02": return ""
	var s=c.model.data.five_day.world.clinic
	if task=="trolley" and int(s.cart_leg)<CART_ROUTE.size(): return "按住把手，跟随用品车到洁净桌前。"
	if task=="lane" and not s.bed_clear: return "站在走廊侧边，让急救床完整通过。"
	if task=="wheelchair" and int(s.chair_leg)<CHAIR_ROUTE.size(): return "扶稳轮椅，跟随病人通过已打开的隔离门。"
	if task=="door":
		var pivot=c.door_pivot(DOOR)
		if is_instance_valid(pivot) and absf(pivot.rotation.y)>.06: return "等隔离门合实，先移开门扇旁的阻挡。"
	return ""

func prepare_hold(event: String,task: String,who: Dictionary):
	if event!="D3-02" or task not in ["trolley","wheelchair","door","surface","supplies","record"]: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{})
	var job=w.Rules.find_task(c.model.data,task); var id=int(who.get("id",0))
	if f.event!=event or f.failed or hold.is_empty() or job.is_empty() or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	var primary=int(hold.actor)
	if primary==id: return
	var input=w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-100))<=.3
	if live and not w.request_context(primary,station).is_empty(): return
	# Preserve the actual trolley pose and the nurse's demonstrated work when
	# a released or disconnected operator is replaced by a validated teammate.
	hold.actor=id; w.inputs.erase(primary)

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
	var title="用品车 → 洁净桌" if trolley else "轮椅 → 隔离门内"
	var data={"id":task,"event":"D3-02","source":"five_day","kind":"push_route","key":"E","title":title,"seconds":0}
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
	data.tip="对准把手 · 松开 E 即停"
	if leg>=route.size():
		data.status="pending"; data.status_text="已到洁净桌前" if trolley else "已通过隔离门"
		data.tip="等待现场确认"
	elif owner>0 and owner!=peer or claim>0 and claim!=peer:
		data.status="waiting"; data.status_text="同伴正在握把" if owner>0 and owner!=peer else "同伴正在接手"
		data.tip="待同伴松开后再接手"
	elif reply=="rejected":
		data.status="blocked"; data.status_text="当前无法握把"; data.tip=str(attempt.get("reason",""))
	elif reply=="accepted" and owner==peer and claim==peer:
		data.status="active"; data.status_text="正在推行 · 跟紧把手"
	elif not attempt.is_empty():
		data.status="pending"; data.status_text="握把已确认 · 等待位置同步" if reply=="accepted" else "等待主机确认"
		data.tip="保持 E · 对准把手"
	elif owner==peer:
		data.status="pending"; data.status_text="正在松手 · 等待位置同步"
	elif progress>0:
		data.status="paused"; data.status_text="已停在原处"
		data.tip="对准把手再按住 E，继续推行"
	else:
		data.status="idle"; data.status_text="按住 E 握把，跟车走"
	return data

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-02": return
	var s=c.model.data.five_day.world.clinic
	match task:
		"cargo": s.collected=true
		"trolley": s.delivered=true; s.bed_crossing=true
		"door": s.isolated=true
		"surface": s.surface=true
		"supplies": s.supplies=true
		"record": s.recorded=true
		"kit": s.kit=true

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D3-02" or not f.world.has("clinic"): return
	var s=f.world.clinic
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
			node.velocity=direction.normalized()*minf(.9,direction.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if node.is_on_floor() else 6)
			if not step_wheels(node,delta): node.move_and_slide()
			if pair[1]=="chair" and direction.length()>.15: s.chair_yaw=atan2(direction.x,direction.z)
			s[pair[1]]=[node.position.x,node.position.y,node.position.z]
			if Vector2(node.position.x,node.position.z).distance_to(Vector2(pair[3][int(s[leg])].x,pair[3][int(s[leg])].z))<.15: s[leg]=int(s[leg])+1
		else: pair[2].velocity=Vector3.ZERO
		if not hold.is_empty():
			# Common hold_tick runs immediately after this method. Its elapsed
			# increment is offset so the bar follows real completed route travel.
			var seconds=float(w.Rules.find_task(c.model.data,pair[0]).get("seconds",1))
			var fraction=route_fraction(pair[4],pair[3],int(s[leg]),pair[2].position)
			hold.progress=maxf(0,fraction*seconds-clampf(delta,0,.25))
	for id in held:
		if held[id].task=="door": w.set_door(DOOR,false)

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

func extension_plaque():
	# The authored Madduck landline already sits at the original target.
	# Add a presentation-only desk card beside it, not a second phone.
	var phone=c.map.get_node_or_null("Buildings/B01/Landline_phone")
	if not is_instance_valid(phone): return
	var plate=MeshInstance3D.new(); plate.name="NurseExtensionDeskCard"
	var mesh=BoxMesh.new(); mesh.size=Vector3(.162,.123,.012); plate.mesh=mesh
	var material=StandardMaterial3D.new()
	material.albedo_color=Color("334b43"); material.roughness=.92; plate.material_override=material
	props.add_child(plate)
	plate.global_position=phone.global_position+Vector3(.16,.027,.274)
	plate.rotation.y=PI*.5
	# The route passes the back of the desk card before reaching the handset.
	for face in [-1.0,1.0]:
		var title=Label3D.new(); title.text="内线"; title.font=labels.table.font
		title.font_size=28; title.pixel_size=.0024; title.outline_size=0; title.modulate=Color("f1ebd3")
		plate.add_child(title); title.position=Vector3(0,.001,.007*face)
		title.rotation.y=PI if face<0 else 0.0
	plate.hide(); labels["extension"]=plate


func door_intercept(id: int,key: String) -> bool:
	if key==DOOR and c.model.data.five_day.world.get("clinic",{}).get("isolated",false) and not c.model.flag(DOOR+"_open"):
		c.send_message(id,"隔离门已关。走药房侧通口，不回应门外询问。"); return true
	return false

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.world.get("clinic",{})
	props.visible=not s.is_empty()
	for node in [cart,chair,bed]: node.collision_layer=1 if props.visible else 0
	if s.is_empty(): return
	var f=c.public.five_day
	var calling=f.event=="D3-02" and f.done.has("door") and not f.done.has("extension")
	var plaque=labels.get("extension")
	if is_instance_valid(plaque):
		plaque.visible=calling; labels.table.visible=not calling
	cart.get_child(1).visible=not s.get("collected",false) or s.get("crate_loaded",false) or s.get("delivered",false)
	for pair in [["cart",cart,"five_medical_trolley"],["chair",chair,"five_medical_wheelchair"],["bed",bed,""]]:
		pair[1].position=Vector3(s[pair[0]][0],s[pair[0]][1],s[pair[0]][2])
		if not pair[2].is_empty():
			var target=c.targets[pair[2]]; target.position=pair[1].position+Vector3(0,1,0); target.set_meta("approach",pair[1].position+Vector3(0,0,-1.3))
	chair.rotation.y=float(s.chair_yaw)
	# The grip stays on the actual rear handles. Turning requires the player
	# to follow around the solid open leaf, rather than pulling through it.
	var handle=Vector3(0,0,-.62).rotated(Vector3.UP,float(s.chair_yaw))
	c.targets.five_medical_wheelchair.position=chair.position+handle+Vector3.UP
	c.targets.five_medical_wheelchair.set_meta("approach",chair.position+Vector3(0,0,-1.6).rotated(Vector3.UP,float(s.chair_yaw)))
	# Between pickup and delivery, the navigation pin names the shared
	# handle, not the crate, and the old billboard does not cover either.
	var moving_supply=c.public.five_day.event=="D3-02" and s.get("collected",false) and not s.get("delivered",false)
	c.targets.five_medical_trolley.set_meta("title","用品车把手" if moving_supply else CART_PICKUP_TITLE)
	labels.supply.visible=not moving_supply
	labels.supply.position=cart.position+Vector3(0,1.1,0)
	demo.visuals()

func dialogue(task: String) -> String:
	match task:
		"cargo": return "密封医疗箱已放进背包。选中拿出，对准用品车按 E 放上车，再握住把手沿医院大厅送到洁净桌前。"
		"trolley":
			var donated=c.model.data.five_day.world.get("hospital_visit",{}).get("donated",false)
			return ("林护士：早上那块帆布也是你们给的吧？谢谢。\n" if donated else "")+"林护士：放这张桌子。那边别放，脏的还没收。谢了，正等这个。\n有抓伤的，也有自己摔的。你往边上让让，车要过。"
		"lane": return "急救床已通过。林护士看向帘子那边：被咬了会怎样还不知道，现在都先留院观察。"
		"label": return "密封用品 · H03-17。交接记录与箱签相符，物资送入洁净区。"
		"wheelchair": return "病人：护士，我老婆找着没有？她知不知道我在这儿？\n隔离门外随即传来几乎一样的询问。林护士：先把门拉上。"
		"door": return "隔离门已合实。经药房侧通口到护士站，用座机核对家属位置。"
		"extension": return "内线护士核对登记：病人的妻子在另一隔离区，正在接受观察，没有到这扇门外来。"
		"surface": return "林护士腾出洁净操作面，待回收的污染用品留在另一侧。"
		"supplies": return "林护士示范从医疗包取出密封用品，检查包装，将未使用用品保留在干净一侧。"
		"record": return "林护士翻到记录页：要是真伤着了，记一下几点。送来时给我们看。"
		"kit": return "这个带上。里面有张卡，怎么用都画着，别扔。这包是给住户备的，你拿着。\n应急医疗包、图示卡及护士站频道已存入随身记录。"
	return ""
