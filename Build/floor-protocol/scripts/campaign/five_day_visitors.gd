extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
const DELIVERY_WAIT_SECONDS=18.0
## One host-owned delivery at a time. Packages and clue props share the same
## serializable actor state as their carrier, including late joins.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var delivery: Node3D
var delivery_label: Label3D
const Print=preload("res://scripts/campaign/parcel_print.gd")
var fake_box: Node3D
var fake_grip
var fake_label: Label3D
var repair_phone: Node3D
var repair_label: Node3D
var repair_grip: SkeletonModifier3D
var peek=preload("res://scripts/campaign/five_day_delivery_peek.gd").new()
var shop_sequence=preload("res://scripts/campaign/five_day_shop_sequence.gd").new()
var receipt: Node3D
var clerk=preload("res://scripts/campaign/window_clerk.gd").new()
var missing=[]
var emergency_lamp: OmniLight3D
var porch_fill: OmniLight3D
func doorstep(express:=false) -> Vector3:
	# The A02 recess narrows at the window return. Keep the full 65 cm
	# carton inside the slab, past the leaf, with a separate left-hand bay
	# for a simultaneous express order. Both targets follow their boxes.
	return c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(-.43 if express else .36,.3,1.25)

func setup(world):
	w=world; c=w.c
	fake_box=null; fake_grip=null; fake_label=null; repair_phone=null; repair_label=null; repair_grip=null
	props=Node3D.new(); props.name="FiveDayDeliveries"; w.root.add_child(props)
	peek.setup(self)
	shop_sequence.setup(self)
	if DisplayServer.get_name()!="headless" and c.map.has_node("Buildings/HouseA"):
		preload("res://scripts/campaign/ceiling_listener.gd").new().install(world)
	# Simulate daylight bouncing off the pale front siding, not a camera flash.
	porch_fill=OmniLight3D.new(); props.add_child(porch_fill)
	porch_fill.position=c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(-.44,2.12,.44)
	porch_fill.light_color=Color("ffe8ce"); porch_fill.light_energy=.32
	porch_fill.light_specular=.035; porch_fill.light_cull_mask&=~c.home_lighting.LAYER
	porch_fill.omni_range=3.35; porch_fill.omni_attenuation=1.1; porch_fill.hide()
	var at=doorstep()
	w.anchor("five_delivered_parcel","门边的纸箱",at-Vector3.UP*.16,at+Vector3(0,-.3,1.0))
	c.targets.five_delivered_parcel.get_child(0).shape.size=Vector3(.663,.45,.44)
	receipt=preload("res://scripts/campaign/till_ribbon.gd").new()
	receipt.install(c,props)
	emergency_lamp=preload("res://scripts/campaign/display_stock.gd").generator(props,c)

func asset(key: String,length: float) -> Node3D:
	var library=preload("res://scripts/asset_library.gd").new(); var object=library.instantiate(key); var b=library.bounds(object)
	var scale_factor=length/maxf(.001,maxf(b.size.x,maxf(b.size.y,b.size.z)))
	object.scale*=scale_factor; object.position=-b.get_center()*scale_factor
	var holder=Node3D.new(); holder.add_child(object); return holder

func initialize(event: String):
	if event=="D2-01":
		w.spawn_actor("fake_courier",1,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4),"arriving")

func guard(event: String,task: String,who: Dictionary) -> String:
	var actors=c.model.data.five_day.world.actors
	if event=="D1-01" and task=="slip" and not peek.observing(int(who.id),"D1-01/slip"): return "从猫眼看清周师傅展示的维修单。"
	if event=="D1-05":
		var shop_reason=shop_sequence.guard(task,int(who.id))
		if not shop_reason.is_empty(): return shop_reason
		if task in ["bag","refuse"] and not actors.has("shop_customer"): return "店外还没有人来。"
		if task=="paper_map" and actors.shop_customer.phase not in ["departed","left"]: return "等店外的人沿街离开，店长会把地图交给你。"
		if task in ["store","rest"]:
			if c.model.flag("home_door_open"): return "先亲手关好前门。"
			if c.model.data.five_day.branches.get("broken_window",false) and not c.model.data.five_day.world.get("window",{}).get("boarded",false): return "先临时封住破窗。"
	if event=="D2-01":
		if task in ["ask","label","reject","open"] and actors.fake_courier.phase!="waiting": return "先等来人走到门外。"
		if task=="escape" and actors.fake_courier.chasing: return "甩开它的视线，躲好十秒。"
		if task in ["real_label","receive"]:
			if actors.get("real_courier",{}).get("phase","") not in ["waiting","leaving","left"]: return "等快递员放下箱子并退开。"
			if not c.model.data.five_day.world.get("delivery_placed",false) or c.model.data.five_day.world.get("delivery_received",false): return "门边还没有可领取的包裹。"
	return ""

func effect(event: String,task: String,who: Dictionary):
	var f=c.model.data.five_day; var actors=f.world.actors
	Feedback.Door.unlock(f,event+"/"+task,who)
	match event+"/"+task:
		"D1-05/flashlight":
			var player=c.game.players[int(who.id)]
			player.inventory.equipped="flashlight"
			if not who.get("owns_flashlight",false): player.flashlight=false
		"D1-05/refuse":
			var visitor=actors.shop_customer; visitor.phase="window_shift"; visitor["flicker_at"]=float(c.model.data.total_time); visitor["shift_from"]=visitor.position.duplicate()
		"D1-05/store":
			w.Rules.publish_story_sms(c.model,"D1-05/zhou_upstairs","周师傅 · 通讯录","早上我举着手机给你看单子，门里有人照着我的敲法，回了两下。声音在门顶上。\n刚翻到你家那张旧工单。背面写着：上楼见红线，手电照脸，别晃。")
		"D2-01/label":
			var torn="摄像头两台，玻璃另包" if f.order.get("glass",false) else "摄像头两台，单件"
			w.Rules.evidence(c.model,"dispatch_half","保温箱 · 分拣联","%s。他念的是黄联上的字。面单底下还是披萨，单号那一截被撕掉了。"%torn)
		"D2-01/reject": actors.fake_courier.phase="leaving"
		"D2-01/open": w.Hunt.admit(w,["fake_courier"],int(who.id))
		"D2-01/escape":
			actors.fake_courier.chasing=false
			actors.fake_courier.phase="leaving"
			if actors.fake_courier.get("printing",false):
				w.air.delivery.reset(); actors.fake_courier.erase("printing")
				w.Rules.evidence(c.model,"cod","没有收件人的面单","脚步声远了。地上掉了一截面单，签名和我的一模一样。")
		"D2-01/receive":
			# Collecting the box cannot bring an already departed body back.
			if actors.real_courier.phase=="waiting": actors.real_courier.phase="leaving"
			f.world.delivery_received=true
		"D5-02/folder":
			var tail=str(f.codes.repair)
			w.Rules.publish_story_sms(c.model,"D5-02/other_flat","周师傅 · 通讯录","尾号 "+tail+" 的单子又派给我了，还是你家。报修的人说你们在他楼上走了一宿，问能不能轻点。他发来两张照片。\n你家那盏吊扇，是我装的。")

func delivery_wait(state: Dictionary,delta: float):
	var world=c.model.data.five_day.world
	if not state.has("delivery_spoken"): state["delivery_spoken"]=bool(world.get("delivery_received",false))
	if not state.has("waiting_elapsed"): state["waiting_elapsed"]=0.0
	if not state.delivery_spoken and world.get("delivery_placed",false) and c.model.data.five_day.event=="D2-01":
		state.delivery_spoken=true
		Feedback.record(c.model,"D2-01","delivery_spoken","",{"id":0},"visitor")
		w.commit()
	state.waiting_elapsed=minf(DELIVERY_WAIT_SECONDS,float(state.waiting_elapsed)+clampf(delta,0,.25))
	if float(state.waiting_elapsed)>=DELIVERY_WAIT_SECONDS: state.phase="leaving"

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	if key=="shop_customer" and state.phase=="window_shift":
		var at=state.shift_from; var destination=c.ORIGIN+Vector3(at[0]+1.05,at[1],at[2]); body.travel_speed=2.4; body.move_direct(destination,delta)
		if float(c.model.data.total_time)-float(state.flicker_at)>=.55: state.phase="leaving"
		return
	if key=="shop_customer":
		if state.phase=="trading": shop_sequence.face_window(body,delta)
		elif state.phase=="leaving":
			# The shop's sloped EntranceWalk is physically continuous but its
			# baked nav island stops at the curb. Follow that short clear walk
			# with swept body collision before returning to street navigation.
			var goal=c.ORIGIN+Space.point(c,"B05",Vector3(5,.2,-66))
			if Space.active(c):
				# Leave along the entrance apron, then east to the street.
				# The old northbound leg cuts into the relocated parking slab.
				var legs=[c.ORIGIN+Vector3(5,.04,-63.1),c.ORIGIN+Vector3(27,.04,-63.1)]
				var leg=int(state.get("exit_leg",0)); goal=legs[mini(leg,1)]
				var diff=body.global_position-goal; diff.y=0
				if diff.length()<.25:
					if leg==0: state.exit_leg=1
					else: state.phase="departed"
			body.travel_speed=1.9; body.move_direct(goal,delta)
			var old=Space.legacy(c,"B05",body.global_position-c.ORIGIN)
			if not Space.active(c) and Vector2(old.x,old.z).distance_to(Vector2(5,-66))<.6: state.phase="departed"
		elif state.phase=="departed":
			body.travel_speed=1.9; body.travel(c,c.ORIGIN+Vector3(40,.04,-45) if Space.active(c) else c.ORIGIN+Space.point(c,"B05",Vector3(5,.2,-55)),delta)
			if c.game.players.values().all(func(p): return p.global_position.distance_to(body.global_position)>22): state.phase="left"
	if key in ["fake_courier","real_courier"]:
		var goal=body.global_position; body.travel_speed=1.5
		if state.phase=="arriving":
			goal=c.Layout.home_point(c,"Visitor")
			if key=="fake_courier": goal.z+=.39
		elif state.phase=="backing": goal=c.Layout.home_point(c,"Visitor")+Vector3(0,0,4)
		elif state.phase=="leaving": goal=c.Layout.home_point(c,"Visitor")+Vector3(0,0,8 if key=="real_courier" else 4)
		body.travel(c,goal,delta)
		if state.phase=="waiting" and not state.get("chasing",false): body.rotation.y=PI
		if state.phase=="arriving" and body.near(goal,.4):
			state.phase="waiting" if key=="fake_courier" else "backing"
			if key=="real_courier": c.model.data.five_day.world["delivery_placed"]=true
		elif state.phase=="backing" and body.near(goal,.5):
			state.phase="waiting"
			if key=="real_courier": delivery_wait(state,0.0)
		elif state.phase=="leaving" and body.near(goal,.5): state.phase="left"
		elif key=="real_courier" and state.phase=="waiting": delivery_wait(state,delta)

func exposed_aunt_arrival():
	var f=c.model.data.five_day
	if f.event!="D1-03" or not f.branches.get("aunt_exposed",false) or f.done.has("ask"): return
	var row=f.world.actors.get("aunt",{}); var body=w.actors.get("aunt")
	# The original body must finish its outdoor walk. Prior pursuit is already
	# independent evidence; do not force the household to ask her identity again.
	if row.get("phase","")!="waiting" or not is_instance_valid(body) or not body.visible: return
	for id in c.game.players:
		var player=c.game.players[id]
		if not is_instance_valid(player) or not w.sheltered_inside_home(player): continue
		var who=w.request_context(int(id),"visitor")
		if who.is_empty(): continue
		# This only stages the actual arrival. Refusal and the existing physical E
		# door action stay as two player choices, with their original consequences.
		w.finish_task("D1-03","ask",who)
		return

func tick():
	exposed_aunt_arrival()
	shop_sequence.tick()
	var f=c.model.data.five_day; var actors=f.world.actors
	if f.event=="D1-05" and f.done.has("flashlight") and not actors.has("shop_customer"):
		var counter=c.targets.get("shop")
		for id in c.game.players:
			var player=c.game.players[id]
			if not is_instance_valid(player) or player.downed or player.hidden or player.traversing: continue
			if not player.effective_flashlight() or player.inventory.amount("flashlight",player)<1 or not shop_sequence.inside(player): continue
			if not is_instance_valid(counter) or not c.Reach.accessible(player,counter,w.interaction.SCENE_RANGE): continue
			# The player tries the delivered lamp with the existing F switch.
			Feedback.record(c.model,"D1-05","flashlight_lit","",{"id":int(id)},"shop")
			w.spawn_actor("shop_customer",4,Space.point(c,"B05",shop_sequence.CUSTOMER),"trading")
			shop_sequence.start(actors.shop_customer)
			w.commit()
			break
	if f.event=="D2-01" and actors.get("fake_courier",{}).get("phase","")=="left" and not actors.has("real_courier"):
		w.spawn_actor("real_courier",4,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,8),"arriving")

func repair_display():
	var f=c.public.five_day; var actor=w.actors.get("repair")
	var showing=f.event=="D1-01" and f.done.has("ask") and not f.done.has("admit") and f.world.actors.get("repair",{}).get("phase","")=="waiting"
	if not is_instance_valid(actor): return
	if not actor.has_meta("wearing_vest"):
		var clothes=preload("res://scripts/campaign/visiting_clothes.gd")
		clothes.dress(actor.avatar,clothes.VEST)
		actor.set_meta("wearing_vest",true)
	if showing and not is_instance_valid(repair_phone):
		repair_phone=Node3D.new(); repair_phone.name="RepairWorkOrderPhone"; actor.add_child(repair_phone)
		var device=preload("res://scripts/campaign/phone_device.gd")
		var body=Node3D.new(); body.scale=Vector3.ONE*.0176; repair_phone.add_child(body)
		device.build_handset(body); device.set_display(body,device.Display.WORK_ORDER)
		repair_label=preload("res://scripts/campaign/repair_ticket.gd").handset(body,str(f.codes.repair))
		repair_grip=preload("res://scripts/campaign/repair_phone_grip.gd").new()
		repair_grip.configure(actor.avatar,repair_phone)
	if not is_instance_valid(repair_phone): return
	repair_phone.visible=showing
	if is_instance_valid(repair_grip):
		repair_grip.presenting=showing; repair_grip.lens=peek.lens_transform().origin
	if not showing:
		if actor.avatar.locomotion=="offer": actor.avatar.locomotion="idle"
		return
	actor.avatar.locomotion="offer"

func visuals():
	if not is_instance_valid(props): return
	repair_display()
	var f=c.public.five_day
	c.targets.five_delivered_parcel.collision_layer=4 if f.event=="D2-01" and f.world.get("delivery_placed",false) and not f.world.get("delivery_received",false) else 0
	porch_fill.visible=f.event in ["D1-01","D1-03","D2-01","D4-01"] or not f.get("delivery",{}).get("visit",{}).is_empty()
	emergency_lamp.visible=f.event=="D1-05"
	var customer=f.world.actors.get("shop_customer",{}); var flicker=float(customer.get("flicker_at",-100)); var age=float(c.public.get("total_time",0))-flicker
	# One soft dip; no full-white flash or repeated strobe. Evidence and the
	# neighbouring-window movement remain available at reduced light change.
	emergency_lamp.light_energy=2.4*(1.0-.45*sin(PI*clampf(age/.55,0,1))) if age>=0 and age<.55 else 2.4
	receipt.update(self,f,customer)
	clerk.update(self,customer)
	for key in ["shop_customer","fake_courier"]:
		var actor=w.actors.get(key)
		if not is_instance_valid(actor): continue
		if key=="shop_customer" and actor.has_node("ShopEvidenceBag"):
			actor.get_node("ShopEvidenceBag").lifting=customer.get("phase","") in ["trading","window_shift"]
		if actor.has_meta("clue_props"): continue
		actor.set_meta("clue_props",true)
		if key=="shop_customer":
			preload("res://scripts/campaign/counterfeit_bag.gd").new().install(actor)
		else:
			fake_box=preload("res://scripts/campaign/five_day_assets.gd").instantiate("insulated_box")
			actor.add_child(fake_box); fake_box.position=Vector3(0,1.047,.376)
			fake_box.rotation.x=-.14
			fake_label=Print.new().attach(fake_box,true,"")
			fake_label.get_parent().picking(f.order.get("glass",false))
			fake_grip=preload("res://scripts/campaign/linen_grip.gd").new()
			fake_grip.bind(actor.avatar,Vector3(.256,1.226,.32))
	if is_instance_valid(fake_box):
		var row=f.world.actors.get("fake_courier",{})
		fake_box.visible=not row.has("withdraw_by") and (not row.get("chasing",false) or float(c.public.total_time)<float(row.until)-.4)
		if is_instance_valid(fake_grip): fake_grip.active=fake_box.visible
	if f.world.get("delivery_placed",false):
		if not is_instance_valid(delivery):
			delivery=preload("res://scripts/campaign/post_carton.gd").order(.65); props.add_child(delivery); delivery.position=doorstep()
			delivery.position.y-=.218 # Set the carton base on the porch slab.
			delivery_label=Print.new().attach(delivery,false,f.codes.order)
		delivery.visible=not f.world.get("delivery_received",false)

static func valid(world: Variant) -> bool:
	if not world is Dictionary or not world.get("actors",{}) is Dictionary: return false
	if not Feedback.Door.valid(world.get("door_topics",[])): return false
	if not preload("res://scripts/campaign/door_hunt.gd").valid(world): return false
	var fake=world.get("actors",{}).get("fake_courier",{})
	if not fake is Dictionary or not fake.get("printing",false) is bool: return false
	var customer=world.get("actors",{}).get("shop_customer",{})
	if not customer is Dictionary or not preload("res://scripts/campaign/five_day_shop_sequence.gd").valid(customer): return false
	var state=world.get("actors",{}).get("real_courier",{})
	if not state is Dictionary: return false
	# Both fields are additive: untouched legacy actor dictionaries remain valid.
	if state.has("delivery_spoken") and not state.delivery_spoken is bool: return false
	if state.has("waiting_elapsed"):
		var elapsed=state.waiting_elapsed
		if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>DELIVERY_WAIT_SECONDS: return false
	return true
