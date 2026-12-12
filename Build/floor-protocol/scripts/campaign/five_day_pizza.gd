extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## A cancellable shared meal. Body stays at its validated aisle position while
## avatar/camera use the booth pose; no collision teleport into native furniture.
const BINDINGS={"pizza_table":"five_pizza_table","pizza_counter":"five_pizza_counter","pizza_window":"five_pizza_window"}
const MEAL_SECONDS=7.0
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var food=[]
var saved={}
var label: Label3D
var radio: Node3D
var modifiers={}
var slices={}
var food_segments=[]
const Slice=preload("res://scripts/campaign/five_day_pizza_slice.gd")
const Hands=preload("res://scripts/campaign/five_day_pizza_hands.gd")

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="PizzaMeal"; w.root.add_child(props)
	w.anchor("five_pizza_table","邻里聚餐 · 卡座",Space.point(c,"B06",Vector3(59.4,1.1,-64.1)),Space.point(c,"B06",Vector3(59.9,.05,-64.1)))
	w.anchor("five_pizza_counter","店主 · 打包留餐",Space.point(c,"B06",Vector3(60,1.2,-67.2)),Space.point(c,"B06",Vector3(60,.05,-66.4)))
	w.anchor("five_pizza_window","窗边 · 东侧街口",Space.point(c,"B06",Vector3(60,1.5,-62.1)),Space.point(c,"B06",Vector3(60,.05,-63.1)))
	for at in [Space.point(c,"B06",Vector3(58.4,.862,-63.1)),Space.point(c,"B06",Vector3(61.6,.862,-63.1)),Space.point(c,"B06",Vector3(58.4,.862,-65.45)),Space.point(c,"B06",Vector3(61.6,.862,-65.45))]:
		var node=Node3D.new(); props.add_child(node); node.position=at; food.append(node)
		var source=w.Assets.instantiate("pizza"); var segments=[]
		for segment in 8:
			var piece=Slice.build(source); node.add_child(piece); piece.rotation.y=segment*TAU/8; segments.append(piece)
		source.free(); food_segments.append(segments)
	var bag=w.Assets.instantiate("transparent_bag"); props.add_child(bag); bag.position=Space.point(c,"B06",Vector3(60,1,-67.2))
	radio=w.Assets.instantiate("radio"); radio.name="ShopEmergencyRadio"; props.add_child(radio); radio.position=Space.point(c,"B06",Vector3(61.65,1,-62.45)); radio.rotation.y=PI
	var host=load("res://scripts/staff_avatar.gd").new(); host.name="PizzaHost"; props.add_child(host); host.build(false,3,"cast/psx/Character_Male_34"); host.position=Space.point(c,"B06",Vector3(60.2,.04,-68)); host.rotation.y=0
	label=Label3D.new(); label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.font_size=24; label.pixel_size=.003; props.add_child(label); label.position=Space.point(c,"B06",Vector3(59.4,1.65,-64.1)); label.rotation.y=PI/2

func initialize(event: String):
	if event!="D3-03": return
	c.model.data.five_day.world["pizza"]={"active":false,"elapsed":0.0,"seats":{},"eaten":false,"packed":false,"initiator":0}
	w.set_door("pizza_entry_0",true); w.set_door("pizza_entry_1",true)
	c.model.record_dialogue("披萨店主 · 原登记电话","都过来吃吧，我明天不开了。今天这些总得吃掉。你们家几个？一块儿来。",0)

func inside(p) -> bool:
	var at=Space.legacy(c,"B06",p.global_position-c.ORIGIN)
	return at.x>57.2 and at.x<62.6 and at.z< -62.0 and at.z> -67.1 and not p.downed and not p.hidden and not p.traversing

func together() -> bool:
	return not c.game.players.is_empty() and c.game.players.values().all(func(p): return inside(p))

func start(who: Dictionary) -> bool:
	var s=c.model.data.five_day.world.pizza
	if s.active: return true
	if not together(): c.send_message(int(who.id),"请让全队走进店内卡座旁，再一起分享这顿饭。"); return true
	s.seats={}; var ids=c.game.players.keys(); ids.sort()
	for i in ids.size(): s.seats[str(ids[i])]=i
	s.active=true; s.elapsed=0.0; s.initiator=int(who.id); w.commit()
	return true

func cancel(id: int):
	var s=c.model.data.five_day.world.get("pizza",{})
	if not s.get("active",false) or not s.seats.has(str(id)): return
	s.active=false; s.elapsed=0.0; s.seats={}; w.commit()
	c.send_message(id,"已起身。等大家就位后，可重新开始分享；未消耗任何留餐。")

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-03": return ""
	var s=c.model.data.five_day.world.pizza
	if task=="gather" and not together(): return "请让全队进入店内卡座旁。"
	if task=="share" and (not s.active or float(s.elapsed)<MEAL_SECONDS or not together()): return "坐下分享这顿饭，按空格可随时起身。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-03": return
	var s=c.model.data.five_day.world.pizza
	if task=="share":
		s.active=false; s.eaten=true; s.seats={}
		for id in c.game.players:
			if not c.model.data.get("nutrition",{}).has(str(id)): Nutrition.bind(c.model.data,id,c.member_tokens.get(id,"five-meal-"+str(id)))
			var profile=Nutrition.state(c.model.data,id); profile.hunger=minf(100,float(profile.hunger)+45)
			c.game.players[id].stamina=c.game.players[id].stamina_limit()
	elif task=="pack": s.packed=true

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("pizza",{})
	if f.event!="D3-03" or not s.get("active",false): return
	var ids=c.game.players.keys(); var changed=ids.size()!=s.seats.size()
	for id in ids:
		if not s.seats.has(str(id)): changed=true
	if changed or not together():
		s.active=false; s.elapsed=0.0; s.seats={}; w.commit(); return
	s.elapsed=minf(MEAL_SECONDS,float(s.elapsed)+delta)
	if float(s.elapsed)>=MEAL_SECONDS:
		var id=int(s.initiator)
		w.finish_task("D3-03","share",{"id":id,"online":ids,"station":"pizza_table","all_here":true,"token":c.member_tokens.get(id,"")})

func seated(id: int) -> bool:
	if not w or not w.enabled(): return false
	var s=c.public.five_day.get("world",{}).get("pizza",{})
	return c.public.five_day.event=="D3-03" and s.get("active",false) and s.get("seats",{}).has(str(id))

func pose(p) -> bool:
	if not seated(p.peer_id):
		release(p); return false
	var entering=not saved.has(p.peer_id)
	if entering: saved[p.peer_id]={"avatar":p.avatar.transform,"top":p.avatar.top_level,"camera":p.camera.transform if p.local else Transform3D.IDENTITY}
	var seat=int(c.public.five_day.world.pizza.seats[str(p.peer_id)])
	var column=seat%2; var booth=seat/4; var side=(seat/2)%2
	var at=c.ORIGIN+Space.point(c,"B06",Vector3(58.38 if column==0 else 61.56,.05,-62.35-2.32*booth-1.67*side))
	var yaw=PI if side==0 else 0.0
	p.velocity=Vector3.ZERO; p.avatar.top_level=true; p.avatar.global_position=at; p.avatar.global_rotation=Vector3(0,yaw,0); p.avatar.locomotion="seated"; p.avatar.moving=false
	if p.local:
		if entering: p.yaw=yaw+PI; p.pitch=0
		p.arm_motion.conceal(); p.lamp.visible=false
		p.camera.global_position=at+Vector3(0,1.15,0); p.camera.global_rotation=Vector3(p.pitch,p.yaw,0)
	return true

func release(p):
	if not saved.has(p.peer_id): return
	var row=saved[p.peer_id]; p.avatar.top_level=row.top; p.avatar.transform=row.avatar; p.avatar.locomotion="idle"
	if p.local:
		p.camera.transform=row.camera
		if c.public.five_day.world.get("pizza",{}).get("eaten",false): p.stamina=p.stamina_limit()
	saved.erase(p.peer_id)

func restore():
	if c:
		for p in c.game.players.values(): release(p)
	for modifier in modifiers.values():
		if is_instance_valid(modifier): modifier.queue_free()
	modifiers={}; slices={}; food_segments=[]; saved={}; food=[]; props=null; label=null; radio=null

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.world.get("pizza",{}); props.visible=not s.is_empty()
	if s.is_empty(): return
	ensure_hands()
	var eaten=s.get("eaten",false); var active=s.get("active",false); var elapsed=float(s.get("elapsed",0))
	for row in food.size():
		food[row].visible=not s.get("packed",false)
		for segment in 8:
			food_segments[row][segment].visible=not eaten and not (active and elapsed>.4 and segment<int(s.get("seats",{}).size())/4+1)
	for id in slices:
		var pieces=slices[id]; var bite=0 if elapsed<2.5 else 1 if elapsed<4.8 else 2
		for index in pieces.size(): pieces[index].visible=active and s.get("seats",{}).has(str(id)) and elapsed>.35 and elapsed<6.1 and index==bite
	label.text="空格 · 起身" if s.active else "柜台可打包" if s.eaten else "到卡座入座"
	for p in c.game.players.values():
		if not seated(p.peer_id): release(p)

func dialogue(task: String) -> String:
	match task:
		"gather": return "店主：坐吧，趁热吃。今天这些总得分掉。"
		"share": return "大家吃完了这一轮披萨。店里暂时安静下来。"
		"pack": return "店主递来留餐：明天不开门了，这些带回去。窗外有人跑过，他接起电话：你慢慢说，谁进去了？\n每名在场玩家一份披萨，已放入共享库存。"
		"window": return "东侧街口的人群正从营地方向跑来。社区广播：附近居民尽快返回小区，从东侧折叠门进入。"
	return ""

func mouth_amount() -> float:
	var elapsed=float(c.public.five_day.world.get("pizza",{}).get("elapsed",0))
	if elapsed<2.6: return smoothstep(.6,1.5,elapsed)*(1.0-smoothstep(2.0,2.6,elapsed))
	if elapsed<5.0: return smoothstep(3.0,3.8,elapsed)*(1.0-smoothstep(4.5,5.0,elapsed))
	return smoothstep(5.2,5.65,elapsed)*(1.0-smoothstep(5.9,6.3,elapsed))

func ensure_hands():
	for id in modifiers.keys():
		var modifier=modifiers[id]; var p=c.game.players.get(id)
		if not is_instance_valid(modifier) or not is_instance_valid(p) or modifier.equipment!=p.equipment:
			if is_instance_valid(modifier): modifier.queue_free()
			modifiers.erase(id)
			for piece in slices.get(id,[]):
				if is_instance_valid(piece): piece.queue_free()
			slices.erase(id)
	for id in c.game.players:
		var p=c.game.players[id]
		if modifiers.has(id) or not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): continue
		var modifier=Hands.new(); p.equipment.rig.add_child(modifier); modifier.build(self,p); modifiers[id]=modifier
		var source=w.Assets.instantiate("pizza"); var pieces=[]
		for bite in 3:
			var piece=Slice.build(source,bite); props.add_child(piece); piece.hide(); pieces.append(piece)
		source.free(); slices[id]=pieces

func bind_slice(p,equipment):
	if not slices.has(p.peer_id) or not equipment.chains.has("right") or not equipment.palms.has("right"): return
	var basis=p.avatar.global_basis.orthonormalized()
	var palm=equipment.world_pose(equipment.chains.right.hand).origin+basis*equipment.palm_contact("right",basis,1,1)
	for piece in slices[p.peer_id]: piece.global_transform=Transform3D(basis,palm-basis*Vector3(.09,-.012,0))
