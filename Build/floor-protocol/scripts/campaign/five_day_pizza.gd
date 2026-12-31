extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## A cancellable shared meal. Body stays at its validated aisle position while
## avatar/camera use the booth pose; no collision teleport into native furniture.
const BINDINGS={"pizza_table":"five_pizza_table","pizza_counter":"five_pizza_counter","pizza_window":"five_pizza_window"}
const MEAL_SECONDS=7.0
const SignalTime=preload("res://scripts/campaign/east_signal.gd")
const Retreat=preload("res://scripts/campaign/east_retreat.gd")
var cinema=preload("res://scripts/campaign/last_order.gd").new()
const CALLER="小满披萨 · 原登记电话"
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var food=[]
var saved={}
var radio: Node3D
var fittings: Node3D
var modifiers={}
var slices={}
const Booth=preload("res://scripts/campaign/booth_toast.gd")
var drinks=Booth.new()
var food_segments=[]
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const SEATS=Booth.SEATS
const Slice=preload("res://scripts/campaign/five_day_pizza_slice.gd")
const Hands=preload("res://scripts/campaign/five_day_pizza_hands.gd")

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="PizzaMeal"; w.root.add_child(props)
	w.anchor("five_pizza_table","邻里聚餐 · 卡座",Space.point(c,"B06",Vector3(58.65,1.007,-63.12)),Space.point(c,"B06",Vector3(59.97,.05,-63.14)))
	w.anchor("five_pizza_counter","店主 · 打包留餐",Space.point(c,"B06",Vector3(60,1.20,-67.2)),Space.point(c,"B06",Vector3(60,.05,-66.4)))
	w.anchor("five_pizza_window","窗边 · 东侧街口",Space.point(c,"B06",Vector3(60,1.5,-62.1)),Space.point(c,"B06",Vector3(60,.05,-63.1)))
	props.hide()

func set_tables():
	# Centre each tray between the two places. The table setting temporarily
	# replaces the imported used dishes while the shop is serving.
	var source=w.Assets.instantiate("pizza")
	var wedges=[]
	for segment in 8:
		wedges.append(Slice.build(source,0,segment))
	source.free()
	for front in Booth.TRAYS:
		var at=drinks.place(front)+Vector3(0,Booth.TRAY_HEIGHT,-.79)
		var node=Node3D.new(); props.add_child(node); node.position=Space.point(c,"B06",at); food.append(node)
		var segments=[]
		for segment in 8:
			var piece=wedges[segment].duplicate(); node.add_child(piece); piece.rotation.y=segment*TAU/8
			piece.position=piece.basis.x*.002
			piece.scale.y*=.49
			segments.append(piece)
		food_segments.append(segments)
	for piece in wedges: piece.free()
	radio=w.Assets.instantiate("radio"); radio.name="ShopEmergencyRadio"; props.add_child(radio); radio.position=Space.point(c,"B06",Vector3(62.01,1.52,-62.065)); radio.rotation.y=PI
	var host=load("res://scripts/staff_avatar.gd").new(); host.name="PizzaHost"; props.add_child(host); host.build(false,3,"cast/psx/Character_13"); host.position=Space.point(c,"B06",Vector3(60.11,.04,-67.89)); host.rotation.y=0
	fittings=preload("res://scripts/campaign/diner_fittings.gd").new()
	props.add_child(fittings); fittings.build(self)
	drinks.build(self)

func initialize(event: String):
	if event!="D3-03": return
	c.model.data.five_day.world["pizza"]={"active":false,"elapsed":0.0,"seats":{},"eaten":false,"packed":false,"initiator":0}
	w.set_door("pizza_entry_0",true); w.set_door("pizza_entry_1",true)
	c.model.record_dialogue(CALLER,"今天我请客。靠窗那桌给你们留着呢，趁热来。明天就歇了。",0)

func inside(p) -> bool:
	var at=Space.legacy(c,"B06",p.global_position-c.ORIGIN)
	return at.x>57.2 and at.x<62.6 and at.z< -62.0 and at.z> -67.1 and not p.downed and not p.hidden and not p.traversing and not p.captured

func together() -> bool:
	if c.game.players.is_empty() or c.game.players.size()>SEATS.size(): return false
	for id in c.game.players:
		if str(c.member_tokens.get(id,"")).is_empty() or not inside(c.game.players[id]): return false
	return true

func guest_list() -> Dictionary:
	var guests={}
	for id in c.game.players: guests[str(id)]=c.member_tokens[id]
	return guests

func same_table(s: Dictionary) -> bool:
	if not together() or s.seats.size()!=c.game.players.size(): return false
	if not c.game.players.has(int(s.get("initiator",0))): return false
	for id in c.game.players:
		if not s.seats.has(str(id)): return false
		if s.has("guests") and s.guests.get(str(id))!=c.member_tokens[id]: return false
	# Older occupied saves only named the seats. Bind them once, after the
	# original head count and every place have been checked.
	if not s.has("guests"): s.guests=guest_list()
	return true

func start(who: Dictionary,publish: bool=true) -> bool:
	var s=c.model.data.five_day.world.pizza
	if s.active or s.eaten: return true
	if not c.game.players.has(int(who.id)): return false
	if not together(): c.send_message(int(who.id),"请让全队走进店内卡座旁，再一起分享这顿饭。"); return true
	s.seats={}; s.guests=guest_list(); var ids=c.game.players.keys(); ids.sort()
	for i in ids.size(): s.seats[str(ids[i])]=SEATS[i]
	s.active=true; s.elapsed=0.0; s.initiator=int(who.id); s.toasts={}; s.covers=ids.size()
	if publish: w.commit()
	return true

func can_raise(id: int) -> bool:
	return seated(id) and drinks.available(c.public.five_day.world.pizza,id,MEAL_SECONDS)

func toast(id: int):
	var f=c.model.data.five_day
	if f.event!="D3-03" or not c.game.players.has(id): return
	var s=f.world.get("pizza",{})
	if not drinks.available(s,id,MEAL_SECONDS) or not same_table(s): return
	if not s.has("toasts"): s.toasts={}
	s.toasts[str(int(s.seats[str(id)]))]=maxf(.26,float(s.elapsed))
	w.commit()

func stand(s: Dictionary):
	s.active=false; s.seats={}; s.erase("toasts"); s.erase("guests")
	if not s.eaten: s.erase("covers")

func cancel(id: int):
	var s=c.model.data.five_day.world.get("pizza",{})
	if not s.get("active",false) or not s.seats.has(str(id)): return
	stand(s); s.elapsed=0.0; w.commit()

func reel_time(f: Dictionary) -> float:
	if cinema.skipped and c.solo_screening(): return SignalTime.LENGTH
	return SignalTime.elapsed(f)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-03": return ""
	var s=c.model.data.five_day.world.pizza
	if task=="window":
		var f=c.model.data.five_day
		if not SignalTime.running(f) or reel_time(f)<SignalTime.LENGTH: return "广播响了。"
	if task=="gather" and not together(): return "请让全队进入店内卡座旁。"
	if task=="share" and (not s.active or float(s.elapsed)<MEAL_SECONDS or not same_table(s)): return "坐下分享这顿饭，按 Esc 可随时起身。"
	return ""

func effect(event: String,task: String,who: Dictionary):
	if event!="D3-03": return
	var s=c.model.data.five_day.world.pizza
	if task=="gather":
		# The authority just checked the booth and everyone in it. The
		# existing timed share stays cancellable and owns all nutrition.
		start(who,false)
	elif task=="share":
		s.souvenir=drinks.keepsake(s)
		s.covers=s.seats.size(); s.eaten=true; stand(s)
		for id in c.game.players:
			Nutrition.bind(c.model.data,id,c.member_tokens[id])
			var profile=Nutrition.state(c.model.data,id); profile.hunger=minf(100,float(profile.hunger)+45)
			c.game.players[id].stamina=c.game.players[id].stamina_limit()
	elif task=="pack":
		SignalTime.begin(c.model.data.five_day,int(who.id))
		s.packer_token=c.member_tokens.get(int(who.id),"")
	elif task=="window":
		s.erase("packer_token")

func crossing(f: Dictionary,s: Dictionary):
	# A save from the former window interaction may already have some
	# residents in the street. Resume them without awarding a second box.
	if not s.has("reel_at"): SignalTime.begin(f,int(s.get("initiator",0)))
	var t=reel_time(f)
	Retreat.stage(w,t)
	s.crossing=t>=Retreat.FIRST
	if t<SignalTime.LENGTH or c.game.players.is_empty(): return
	s.passed=true
	var present=c.game.players.keys()
	var id=int(s.get("packer",0))
	# A returning packer may have a new socket by the end of the call.
	var owner=str(s.get("packer_token",""))
	if not owner.is_empty():
		id=0
		for peer in present:
			if c.member_tokens.get(peer,"")==owner:
				id=int(peer); break
	if not id in present: id=int(present[0])
	w.finish_task("D3-03","window",{"id":id,"online":present,"station":"pizza_window","token":c.member_tokens.get(id,"")})

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("pizza",{})
	if f.event!="D3-03": return
	if SignalTime.running(f):
		crossing(f,s)
		return
	if not s.get("active",false): return
	if not same_table(s):
		stand(s); s.elapsed=0.0; w.commit(); return
	s.elapsed=minf(MEAL_SECONDS,float(s.elapsed)+delta)
	if float(s.elapsed)>=MEAL_SECONDS:
		var id=int(s.initiator)
		w.finish_task("D3-03","share",{"id":id,"online":c.game.players.keys(),"station":"pizza_table","all_here":true,"token":c.member_tokens[id]})

func seated(id: int) -> bool:
	if not w or not w.enabled(): return false
	var s=c.public.five_day.get("world",{}).get("pizza",{})
	return c.public.five_day.event=="D3-03" and s.get("active",false) and s.get("seats",{}).has(str(id))

func pose(p) -> bool:
	if c and SignalTime.running(c.public.get("five_day",{})):
		release(p)
		p.velocity=Vector3.ZERO
		p.avatar.moving=false
		p.avatar.locomotion="idle"
		if p.local:
			p.consume_jump()
			p.arm_motion.conceal()
			p.lamp.visible=false
		return true
	if not seated(p.peer_id):
		release(p); return false
	var entering=saved.get(p.peer_id,{}).get("body")!=p.get_instance_id()
	if entering: saved[p.peer_id]={"body":p.get_instance_id(),"avatar":p.avatar.transform,"top":p.avatar.top_level,"yaw":p.yaw,"pitch":p.pitch,"camera":p.camera.transform if p.local else Transform3D.IDENTITY}
	var seat=int(c.public.five_day.world.pizza.seats[str(p.peer_id)])
	var at=c.ORIGIN+Space.point(c,"B06",drinks.place(seat))
	var yaw=drinks.facing(seat)
	p.velocity=Vector3.ZERO; p.avatar.top_level=true; p.avatar.global_position=at; p.avatar.global_rotation=Vector3(0,yaw,0); p.avatar.locomotion="seated"; p.avatar.moving=false
	if p.local:
		if entering: p.yaw=wrapf(yaw+PI,-PI,PI); p.pitch=-.435
		p.arm_motion.conceal(); p.lamp.visible=false
		p.camera.global_position=at+Basis(Vector3.UP,yaw)*Vector3(0,1.253,-.092); p.camera.global_rotation=Vector3(p.pitch,p.yaw,0)
	return true

func release(p):
	if not saved.has(p.peer_id): return
	var row=saved[p.peer_id]; saved.erase(p.peer_id)
	if row.body!=p.get_instance_id(): return
	p.avatar.top_level=row.top; p.avatar.transform=row.avatar; p.avatar.locomotion="idle"
	if p.local:
		p.yaw=row.yaw; p.pitch=row.pitch; p.camera.transform=row.camera
		if c.public.five_day.world.get("pizza",{}).get("eaten",false): p.stamina=p.stamina_limit()

func restore():
	cinema.finish(c,true)
	drinks.clear()
	if c:
		for p in c.game.players.values(): release(p)
	for modifier in modifiers.values():
		if is_instance_valid(modifier): modifier.queue_free()
	modifiers={}; slices={}; food_segments=[]; saved={}; food=[]; props=null; radio=null; fittings=null

func visuals(delta: float=0.):
	if not is_instance_valid(props): return
	var f=c.public.five_day; var s=f.world.get("pizza",{})
	# The owner never came back to erase the last invitation.
	Signs.menu(c.map,not s.is_empty() or "D3-03" in f.get("history",[]) or int(c.public.day)>3)
	props.visible=not s.is_empty() and f.event in ["D3-03","D3-04"]
	if props.visible and not is_instance_valid(fittings): set_tables()
	var settings=Booth.places(s,c.game.players.size()) if props.visible else []
	if is_instance_valid(fittings):
		fittings.sync(self,s,delta)
		drinks.sync(s,props.visible,settings)
	cinema.present(self,delta)
	if not props.visible:
		for p in c.game.players.values(): release(p)
		return
	if s.active: ensure_hands()
	var eaten=s.get("eaten",false); var active=s.get("active",false); var elapsed=float(s.get("elapsed",0))
	# Exactly one more portion than hands. An answering cup and the
	# uninvited bite refer to the same wedge, even when a toast comes late.
	var occupied=Booth.served(s)
	var extra=Booth.extra_piece(settings)
	var pull=smoothstep(4.86,5.73,elapsed) if active else 0.
	for row in food.size():
		var seat=int(Booth.TRAYS[row])
		food[row].visible=not s.get("packed",false) and (seat in settings or seat+2 in settings)
		for segment in 8:
			var piece=food_segments[row][segment]
			var held=(seat in occupied and segment==6) or (seat+2 in occupied and segment==2)
			var drawn=active and row==extra.x and segment==extra.y
			piece.visible=not eaten and not (active and elapsed>.35 and held) and not (drawn and pull>=1.)
			if segment in [2,4,6]:
				var depth=pull if drawn else 0.
				piece.position=piece.basis.x*(.002-.115*depth)-Vector3.UP*(.029*depth*depth)
	if drinks.contacts: drinks.contacts.serve(self)
	for id in slices:
		var pieces=slices[id]; var bite_index=bite()
		for index in pieces.size(): pieces[index].visible=active and s.get("seats",{}).has(str(id)) and elapsed>.35 and elapsed<6.1 and index==bite_index
	for p in c.game.players.values():
		if not seated(p.peer_id): release(p)

func dialogue(task: String) -> String:
	match task:
		"gather": return "店主：坐。汽水都倒好了，碰一个吧。"
		"share": return "吃完了。柜台上的铃响了一声。"
		"pack": return "店主：托着底，烫。\n电话响了。店主：喂？……你说谁进去了？"
		"window": return "社区广播："+SignalTime.ADDRESS
	return ""

func mouth_amount() -> float:
	var elapsed=float(c.public.five_day.world.get("pizza",{}).get("elapsed",0))
	if elapsed<2.6: return smoothstep(.6,1.5,elapsed)*(1.0-smoothstep(2.0,2.6,elapsed))
	if elapsed<5.0: return smoothstep(3.0,3.8,elapsed)*(1.0-smoothstep(4.5,5.0,elapsed))
	return smoothstep(5.2,5.65,elapsed)*(1.0-smoothstep(5.9,6.3,elapsed))

func ensure_hands():
	var seats=c.public.five_day.world.pizza.seats
	for id in modifiers.keys():
		var modifier=modifiers[id]; var p=c.game.players.get(id)
		var segment=6 if int(seats.get(str(id),0))%4<2 else 2
		var moved=slices[id][0].get_meta("pie_segment",segment)!=segment
		if moved or not is_instance_valid(modifier) or not is_instance_valid(p) or modifier.equipment!=p.equipment:
			if is_instance_valid(modifier): modifier.queue_free()
			modifiers.erase(id)
			for piece in slices.get(id,[]):
				if is_instance_valid(piece): piece.queue_free()
			slices.erase(id)
	for id in c.game.players:
		var p=c.game.players[id]
		if modifiers.has(id) or not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): continue
		var modifier=Hands.new(); p.equipment.rig.add_child(modifier); modifier.build(self,p); modifiers[id]=modifier
		var pieces=[]
		# Take the exact segment that disappears from this side of the tray.
		var segment=6 if int(seats.get(str(id),0))%4<2 else 2
		for bite in 3:
			# Each hand owns these three fresh instances. Dress them in
			# place rather than duplicating a live scene on the seating frame.
			var piece=w.Assets.instantiate("pizza")
			Slice.cut(piece,piece.scene_file_path,bite,segment)
			preload("res://scripts/held_prop_factory.gd").close_pizza_cuts(piece,Slice.BITTEN[bite])
			for mesh in piece.find_children("*","MeshInstance3D",true,false): mesh.scale.y*=.49
			props.add_child(piece); piece.hide(); pieces.append(piece)
		slices[id]=pieces

func bite() -> int:
	var elapsed=float(c.public.five_day.world.pizza.elapsed)
	return 0 if elapsed<2.34 else 1 if elapsed<4.75 else 2
