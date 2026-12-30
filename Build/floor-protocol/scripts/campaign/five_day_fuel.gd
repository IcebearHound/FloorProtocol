extends RefCounted
var charge_panel=preload("res://scripts/campaign/five_day_charge_panel.gd").new()
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Sight=preload("res://scripts/campaign/five_day_interaction.gd")
const Shift=preload("res://scripts/campaign/forecourt_shift.gd")
const Story=preload("res://scripts/campaign/five_day_story_feedback.gd")
const BINDINGS={"fuel_counter":"five_fuel_counter","fuel_cart":"five_fuel_cart","fuel_panel":"five_fuel_panel","fuel_window":"five_fuel_window","fuel_gate":"five_fuel_gate","fuel_call":Shift.DESK,"fuel_clock":Shift.CLOCK_FACE,"fuel_owner":Shift.CLAIM}
var CART_START:
	get: return Space.point(c,"B02",Shift.CART)
var CART_END:
	get: return Space.point(c,"B02",Shift.DOCK)
var GATE_AT:
	get: return Space.point(c,"B02",Shift.GATE)
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var cart: CharacterBody3D
var gate: AnimatableBody3D
var radio: Node3D
var props: Node3D
var stage: Node3D
var gate_query=PhysicsShapeQueryParameters3D.new()
var original_staff: Node3D
var drawer
var previous_gate=-1.0
var active_contacts=-1


func setup(world):
	w=world; c=w.c; charge_panel.setup(w); props=Node3D.new(); props.name="FuelEmergencyCollection"; w.root.add_child(props)
	original_staff=c.map.get_node("Buildings/GasStation/加油站值班员")
	_stage_counter_display(c.map)
	w.anchor("five_fuel_counter","加油站领取窗",Space.point(c,"B02",Vector3(-110.8,1.5,16.05)),Space.point(c,"B02",Shift.REGISTER))
	w.anchor("five_fuel_cart","电源回收车",CART_START+Vector3(0,.8,.35),CART_START+Vector3(0,0,1.2))
	w.anchor("five_fuel_panel","03 对讲机",Space.point(c,"B02",Vector3(-109.27,1.554,16.014)),Space.point(c,"B02",Shift.RADIO))
	w.anchor("five_fuel_window","窗前观察点",Space.point(c,"B02",Vector3(-112,1.55,16.05)),Space.point(c,"B02",Shift.LOOKOUT))
	w.anchor(Shift.CLAIM,"黄车司机 · 取车联",Space.point(c,"B02",Shift.TICKET),Space.point(c,"B02",Shift.WAIT))
	c.targets[Shift.CLAIM].get_child(0).shape.size=Vector3(.69,.76,.38)
	# Address the person or read his copy. Both go through the same
	# front-of-table reach, unobstructed ray and host evidence check.
	var driver=CollisionShape3D.new()
	driver.shape=BoxShape3D.new()
	driver.shape.size=Vector3(.58,.823,.449)
	driver.position=Shift.OWNER-Shift.TICKET+Vector3.UP*1.431
	c.targets[Shift.CLAIM].add_child(driver)
	w.anchor("five_fuel_gate","03 补胎位 · 手动闸",GATE_AT+Vector3(1.45,1.2,.38),GATE_AT+Vector3(1.4,0,1.4))
	for on_clock in [true,false]:
		var operator_at=Space.point(c,"B02",Shift.WALK_UP if on_clock else Shift.APPROACH)
		var centre=Shift.CLOCK if on_clock else Shift.CALL
		var station=Shift.CLOCK_FACE if on_clock else Shift.DESK
		var keys=Shift.CARDS if on_clock else Shift.KEYS
		w.anchor(station,"01 岛 · 签退卡" if on_clock else "02 岛 · 值守内线",Space.point(c,"B02",centre+Vector3(0,1.66,-.21)),operator_at)
		c.targets[station].get_child(0).shape.size=Vector3(1.42,.44,.12)
		for i in keys.size():
			w.anchor(keys[i],"工卡" if on_clock else "内线按键",Space.point(c,"B02",Shift.button(i,on_clock)),operator_at)
			c.targets[keys[i]].get_child(0).shape.size=Vector3(.59,.354,.105)
	c.targets.five_fuel_panel.get_child(0).shape.size=Vector3(.68,.61,.24)
	c.targets.five_fuel_gate.get_child(0).shape.size=Vector3(.48,.7,.3)
	c.targets.five_fuel_cart.get_child(0).shape.size=Vector3(.58,.48,.24)
	radio=preload("res://scripts/radio_prop.gd").place(props,Space.point(c,"B02",Vector3(-109.53,1.465,15.886)),0,.27)
	cart=CharacterBody3D.new(); cart.name="SharedPowerCrate"; cart.collision_layer=1; cart.collision_mask=11; cart.floor_snap_length=.3; props.add_child(cart)
	cart.set_meta("campaign_target","five_fuel_cart")
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.7,.8,.7); shape.position.y=.4; cart.add_child(shape)
	var trolley=preload("res://scripts/campaign/five_day_assets.gd").instantiate("trolley"); cart.add_child(trolley)
	gate=AnimatableBody3D.new(); gate.name="InspectionIsolationGrid"; gate.sync_to_physics=false; gate.collision_layer=1; gate.collision_mask=2; props.add_child(gate)
	var lib=preload("res://scripts/asset_library.gd").new()
	for i in 3:
		var part=preload("res://assets/five-day/metal_gate.scn").instantiate(); var bounds=lib.bounds(part)
		part.scale=Vector3(1.1/bounds.size.x,2.2/bounds.size.y,1)
		part.position=Vector3(-1.65+i*1.1,-1.1,0)-bounds.position*part.scale; gate.add_child(part)
	var blocker=CollisionShape3D.new(); blocker.shape=BoxShape3D.new(); blocker.shape.size=Vector3(3.3,2.2,.12); gate.add_child(blocker)
	gate_query.shape=blocker.shape; gate_query.collision_mask=2; gate_query.exclude=[gate.get_rid()]
	drawer=preload("res://scripts/campaign/fuel_drawer.gd").new()
	drawer.mount(props,Space.point(c,"B02",drawer.SILL))
	stage=preload("res://scripts/campaign/fuel_forecourt.gd").new()
	props.add_child(stage); stage.setup(self)

func initialize(event: String):
	if event!="D2-03": return
	c.model.data.five_day.world["fuel"]={"cart":[CART_START.x,CART_START.y,CART_START.z],"cart_owner":0,"gate":0.0,"registered":false,"collected":false,"charged":false}
	w.spawn_actor("fuel_staff",4,Space.point(c,"B02",Vector3(-110.8,.14,14.7)),"counter")
	c.model.data.five_day.world.actors.fuel_staff.skin="cast/psx/Character_09"; c.model.data.five_day.world.actors.fuel_staff.yaw=0.0

func align_unused_cart(f: Dictionary):
	# The old standing mark is now inside the cab. Only re-seat a witness
	# on that old lane, never rewind someone who already left the bay.
	var actor=f.world.get("actors",{}).get("fuel_shadow",{})
	if actor.get("phase","") in ["watching","crossing"]:
		var at=actor.position
		var spot=Space.legacy(c,"B02",Vector3(at[0],at[1],at[2]))
		if absf(spot.x-Shift.CAB.x)<1.1 and spot.z>Shift.REAR:
			spot.x=Shift.BAY.x
			var migrated=Space.point(c,"B02",spot)
			actor.position=[migrated.x,migrated.y,migrated.z]
			actor.skin=c.RESIDENT_SKINS[Shift.DRIVER]
			if is_instance_valid(w.actors.get("fuel_shadow")):
				w.actors.fuel_shadow.queue_free()
				w.actors.erase("fuel_shadow")
	# A pre-registration checkpoint from the previous apron has the stock
	# crate outside the canopy. Never relocate a signed-for or moved cart.
	if f.event!="D2-03" or f.done.has("register"): return
	var state=f.world.get("fuel",{})
	var at=state.get("cart",[])
	if at.size()!=3 or state.get("registered",false) or int(state.get("cart_owner",0))!=0: return
	if Vector3(at[0],at[1],at[2]).is_equal_approx(Space.point(c,"B02",Vector3(-110,.14,24))):
		state.cart=[CART_START.x,CART_START.y,CART_START.z]

func restore():
	if is_instance_valid(original_staff): original_staff.show()
	original_staff=null; props=null; cart=null; gate=null; radio=null
	if drawer: drawer.dismiss()
	drawer=null; previous_gate=-1.0; stage=null; active_contacts=-1

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D2-03": return ""
	var state=c.model.data.five_day.world.fuel
	if task in ["register","power"]: return counter_hint(c.game.players[who.id],task=="power",c.model.data)
	if task=="cart" and not cart_arrived(state): return "站在黄把手这头，按住推到窗口白框。"
	if task=="isolate" and float(state.gate)<.99: return "从外侧拉到底，确保车道和闸下都没人。"
	if task=="empty":
		var shadow=w.actors.get("fuel_shadow")
		var phase=c.model.data.five_day.world.actors.get("fuel_shadow",{}).get("phase","")
		if phase in ["watching","crossing"] or is_instance_valid(shadow) and shadow.position.distance_to(inspection_point()-c.ORIGIN-Vector3.UP*Shift.BAY.y)<3.5: return "看着车旁的小口，等人影走出去。"
	return ""

func counter_hint(p,pickup: bool,view: Dictionary={}) -> String:
	var at=drawer.base.to_local(p.global_position)
	if at.z<.3 or at.z>(2.13 if pickup else 3.3) or absf(at.x)>1.72: return "走到社区领取窗正面"
	if pickup and not drawer.ready(c.public if view.is_empty() else view): return "等值班员把托盘推出来"
	return ""

# Initial E, the ongoing host grip and the visible prompt agree on which
# side of the prop actually has a handle. Let go without losing travel.
func grip_hint(key: String,p) -> String:
	if key=="five_fuel_cart":
		var at=p.global_position-cart.global_position
		if absf(at.x)>.9 or at.z<.42 or at.z>1.9 or absf(at.y)>.65: return "绕到回收车的黄把手后面"
	elif key=="five_fuel_gate":
		var grip=p.global_position-c.ORIGIN-GATE_AT
		if grip.z<.35 or grip.z>2.4 or absf(grip.x-1.4)>1.2 or absf(grip.y)>.65: return "到黄线外，靠近右侧橙色手柄"
	return ""

func call_hint(key: String) -> String:
	var f=c.public.five_day
	if not Shift.calling(f): return ""
	if key==Shift.CLAIM: return "[ E ] 问司机刚才是不是他在喊" if at_ticket(c.game.local_player) else "走到条纹篷下，看司机的取车联"
	if key==Shift.DESK: return "派工单 · 补胎铺 "+Shift.crew(f)+"　对准下方按键"
	if key==Shift.CLOCK_FACE: return "补胎师傅 2 人　分别拉开下方两张工卡"
	var on_clock=key in Shift.CARDS
	var index=Shift.CARDS.find(key) if on_clock else Shift.KEYS.find(key)
	if index<0: return ""
	var p=c.game.local_player
	if not at_button(p,key): return "靠近工卡下方的拉环" if on_clock else "靠近派工单下方的内线按键"
	if on_clock:
		var badge=Shift.BADGES[index]
		if Shift.checked(f).has(badge): return badge+" 号  ·  13:40 已签退"
		return "[ E ] 抽看 "+badge+" 号工卡"
	var number=Shift.dial(f,index)
	if number==Shift.DECOY and f.world.fuel.has("echo_at"): return "101 不是补胎铺　按 "+Shift.crew(f)
	return "[ E ] 呼叫 "+number

func press(key: String) -> bool:
	if key in ["five_fuel_cart","five_fuel_gate"] and not grip_hint(key,c.game.local_player).is_empty(): return true
	if key=="five_fuel_counter" and not counter_hint(c.game.local_player,c.public.five_day.done.has("isolate")).is_empty(): return true
	if not Shift.calling(c.public.five_day): return false
	if key==Shift.CLAIM:
		if at_ticket(c.game.local_player): c.request("five_act","D2-03/rollcall/claim","fuel_owner")
		return true
	# The marker and the document share a station, never a default answer.
	if key in [Shift.DESK,Shift.CLOCK_FACE]: return true
	var on_clock=key in Shift.CARDS
	var index=Shift.CARDS.find(key) if on_clock else Shift.KEYS.find(key)
	if index<0: return false
	if on_clock and Shift.checked(c.public.five_day).has(Shift.BADGES[index]): return true
	if at_button(c.game.local_player,key):
		c.request("five_act","D2-03/rollcall/"+str(index),"fuel_clock" if on_clock else "fuel_call")
	return true

func at_ticket(p) -> bool:
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.get("focus_blocked")==true: return false
	var ticket=c.targets.get(Shift.CLAIM)
	if not is_instance_valid(ticket): return false
	var delta=p.global_position-ticket.global_position
	return delta.z>.24 and delta.z<=2.36 and absf(delta.x)<1.55 and absf(delta.y+1.2)<.6 and c.Reach.accessible(p,ticket,2.5)

func at_button(p,key: String) -> bool:
	var button=c.targets.get(key)
	if not is_instance_valid(p) or not is_instance_valid(button) or p.downed or p.hidden or p.traversing or p.get("focus_blocked")==true: return false
	var to_button=button.global_position-p.global_position
	if to_button.z<.24 or to_button.z>2.45 or absf(to_button.x)>1.65 or to_button.y<.6 or to_button.y>1.7: return false
	return c.Reach.accessible(p,button,2.5)

# Only called after the ordinary host station and task checks. The client
# transmits a contact, never a telephone number, stamp, or success bit.
func count_crew(who: Dictionary,value: String) -> bool:
	var f=c.model.data.five_day
	if not Shift.calling(f): return false
	var p=c.game.players.get(who.id)
	if who.station=="fuel_owner":
		if value!="D2-03/rollcall/claim" or not at_ticket(p): return false
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[Shift.CLAIM],2.9):
			c.send_message(who.id,"看司机桌上的取车联。")
			return false
		who["claim"]=Shift.PLATE
		return true
	if value not in ["D2-03/rollcall/0","D2-03/rollcall/1"]: return false
	var index=int(value.right(1))
	var on_clock=who.station=="fuel_clock"
	var key=Shift.CARDS[index] if on_clock else Shift.KEYS[index]
	if not at_button(p,key) or not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[key],2.9):
		c.send_message(who.id,"站到工卡前，对准拉环。" if on_clock else "站到派工单前，按下方的号码。")
		return false
	var state=f.world.fuel
	if on_clock:
		var badge=Shift.BADGES[index]
		if not state.has("checked"): state["checked"]={}
		if state.checked.has(badge): return false
		state.checked[badge]=float(c.model.data.total_time)
		if Shift.counted(f): return true
		c.model.record_activity("01 岛 · 签退卡",badge+" 号，13:40 签退。还差一张。",who.id,key)
		w.commit()
		return false
	who["extension"]=Shift.dial(f,index)
	if who.extension!=Shift.DECOY: return true
	if not state.has("echo_at"):
		state["echo_at"]=float(c.model.data.total_time)
		var line=Story.door_reply(f.branches) if "D1-03" in f.history else Story.SPOKEN["D2-03/empty"][0]
		c.model.record_dialogue(line[0],line[1],int(who.id),Shift.DESK,"device",Shift.DESK)
		w.Rules.evidence(c.model,"line_101","加油站 · 价牌上的 101","按下 101，听筒里说：「"+str(line[1])+"」")
		w.commit()
	else: c.send_message(who.id,"101 没有签退记录。派工单上写的是 "+Shift.crew(f)+"。")
	return false

func remaining(state: Dictionary) -> float:
	return Vector2(float(state.cart[0])-CART_END.x,float(state.cart[2])-CART_END.z).length()

func cart_arrived(state: Dictionary) -> bool:
	return remaining(state)<=.2

func grip_target(p) -> bool:
	# Give a held grip a wider sight cone than the initial ray. It is
	# possible to look up at the receiving window while walking the cart.
	if w.local_hold!="cart" or w.hold_event!="D2-03" or c.game.ui_block or not Input.is_physical_key_pressed(KEY_E): return false
	if c.public.five_day.done.has("cart") or not is_instance_valid(cart): return false
	if not grip_hint("five_fuel_cart",p).is_empty(): return false
	var sight=-p.camera.global_basis.z
	if sight.z>-.32 or absf(sight.x)>.58 or sight.y>.4: return false
	return c.Reach.accessible(p,c.targets.five_fuel_cart,2.35)

func follow_grip(p,input: Vector2) -> Vector2:
	if input.y>.05 or absf(input.x)>.1 or not grip_target(p): return Vector2.INF
	var state=c.public.five_day.world.fuel
	if int(state.cart_owner)!=int(p.peer_id): return Vector2.INF
	# Normal collision-resolved walking, driven by the actual trolley rather
	# than its nominal speed. A blocked wheel cannot tow the operator.
	var at=p.global_position-cart.global_position
	return Vector2(-at.x,(1.18-at.z)).limit_length(.21)*7.

func travel_feedback(data: Dictionary,p):
	var s=c.public.five_day.world.fuel
	data.seconds=0.
	if data.id=="cart":
		var metres=remaining(s)
		data.progress=clampf(1.-metres/CART_START.distance_to(CART_END),0,1)
		data.status_text="按住推行"
		if data.status=="active": data.status_text="前方受阻" if s.get("cart_blocked",false) else "到白框 %.1f 米"%metres
		elif data.progress>0.: data.status="paused"
		var at=p.global_position-cart.global_position
		if at.z<.42 or at.z>1.9 or absf(at.x)>.9: data.status_text="绕到黄把手后面"
	else:
		data.progress=float(s.gate)
		if Shift.attendant(c.public.five_day):
			data.title="值班员在关闸"
			data.tip=""
			data.status="paused" if s.get("obstructed",false) else "active"
			data.status_text="车道有人" if s.get("obstructed",false) else "正在落闸"
		elif data.status=="active": data.status_text="车道有人" if s.get("obstructed",false) else "正在落闸"
		elif data.progress>0.: data.status="paused"

func effect(event: String,task: String,who: Dictionary):
	if event!="D2-03": return
	var state=c.model.data.five_day.world.fuel
	match task:
		"register": state.registered=true
		"cart":
			state.cart_owner=0
			w.spawn_actor("fuel_shadow",Shift.DRIVER,Space.point(c,"B02",Vector3(Shift.BAY.x,.01,Shift.BAY.z)),"watching")
			c.model.data.five_day.world.actors.fuel_shadow.yaw=-1.77
		"empty":
			c.game.sound.spatial("radio",radio.global_position,-25)
		"rollcall":
			if who.station=="fuel_call": state["receipt_at"]=float(c.model.data.total_time)
		"power": state.collected=true
		"charge": state.charged=true
	if task in ["tag","empty"] and not state.has("echo_started"):
		state["echo_started"]=float(c.model.data.five_day.event_seconds)

func owns_actor(key: String) -> bool: return key in ["fuel_shadow","fuel_staff"]

func observing_empty(id: int) -> bool:
	var p=c.game.players.get(id); var window=w.station_target("fuel_window")
	if not is_instance_valid(p) or not is_instance_valid(window) or p.downed or p.hidden or p.traversing: return false
	if p.get("focus_blocked")==true: return false
	if p.local and c.game.ui_block: return false
	if not c.Reach.accessible(p,window,Sight.SCENE_RANGE): return false
	# The window is the observation position, not the thing being observed.
	# The player must actually look out toward the now-empty inspection bay.
	var eye=p.global_position+Vector3.UP*1.5
	var bay=inspection_point()
	var direction=bay-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return forward.dot(direction.normalized())>Sight.SCENE_DOT and c.game.clear_line(eye,bay)

func inspection_point() -> Vector3:
	return c.ORIGIN+Space.point(c,"B02",Shift.BAY)

func observing_plug(p) -> bool:
	var target=w.station_target("fuel_panel")
	return w.interaction.looking(p,target) and c.Reach.accessible(p,target,3.25)

func route_waypoints(key: String,start: Vector3) -> Array:
	# The baked street map predates this movable crate and descending grid.
	# Keep guidance on the public side while preserving their real collisions.
	if c.public.five_day.event!="D2-03" or not is_instance_valid(cart): return []
	var state=c.public.five_day.world.get("fuel",{})
	if state.is_empty(): return []
	var at=start-c.ORIGIN; var crate=cart.position; var points=[]
	if key=="five_fuel_cart" and at.z<crate.z+.7:
		var side=-1. if at.x<crate.x and crate.z-at.z<5. else 1.
		points.append(cart.global_position+Vector3(side*1.35,0,1.3))
	elif key in ["five_fuel_panel","five_fuel_window"] and at.z>crate.z+.61:
		# On release the operator is on the centre line of the trolley.
		# Lead around the nearer strap, not through the parked crate.
		var side=1. if key=="five_fuel_panel" else -1.
		if (at.x-crate.x)*side<.83:
			points.append(cart.global_position+Vector3(side*1.18,0,1.13))
	elif key=="five_fuel_counter" and float(state.get("gate",0))>.99:
		if at.z>GATE_AT.z+.2 and at.x>GATE_AT.x-2.1:
			points.append(c.ORIGIN+GATE_AT+Vector3(-2.5,0,1.5))
		if not state.get("collected",false) and at.z>crate.z+.45 and at.x>crate.x-1.1:
			points.append(cart.global_position+Vector3(-1.5,0,1.5))
	elif key==charge_panel.KEY and state.get("collected",false) and not state.get("charged",false):
		var entry=w.approach("home_door")
		# Cross the doorway centre before turning into the room. Otherwise the
		# navmesh's inside corner can cut through the open, still-solid leaf.
		if absf(start.y-entry.y)<1 and start.z>entry.z-.65:
			if start.z>entry.z+.3: points.append(entry)
			points.append(entry+Vector3(0,0,-1.3))
	var local_key=key in BINDINGS.values()
	if not local_key and (key!=charge_panel.KEY or at.distance_squared_to(GATE_AT)>=28.*28.): return points
	var offset=c.ORIGIN+Space.offset(c,"B02")
	var goal=w.approach(BINDINGS.find_key(key) if local_key else charge_panel.STATION)
	var last=start-offset
	var closing=c.public.five_day.done.has("rollcall") or Shift.precleared(c.public.five_day)
	var turns=[]
	for next in points+[goal]:
		var end=next-offset
		for foot in Shift.apron_turns(last,end)+[end]:
			for corner in Shift.lane_turns(last,foot,float(state.gate),closing)+[foot]:
				for bend in Shift.trolley_turns(last,corner,cart.global_position-offset): turns.append(offset+bend)
				if corner!=end or next!=goal: turns.append(offset+corner)
				last=corner
	return turns

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	if key=="fuel_staff":
		body.moving=false
		var f=c.model.data.five_day
		var look=0.
		if f.event=="D2-03" and f.done.has("cart") and not f.done.has("isolate"):
			look=.67 if f.done.has("empty") else 1.23
			if Shift.attendant(f):
				var t=float(c.model.data.total_time)-float(f.world.fuel.claim_at)
				look=lerpf(-.32,.59,smoothstep(1.24,1.72,t))
		body.rotation.y=rotate_toward(body.rotation.y,look,delta*3.6)
		return
	if state.phase=="watching":
		body.moving=false
		# Movement starts in the player's field of view, not on a hidden
		# countdown while the player is still pushing or checking the plug.
		if not c.game.players.keys().any(observing_empty):
			state["seen_for"]=0.; return
		state["seen_for"]=float(state.get("seen_for",0))+delta
		if state.seen_for>=.52: state.phase="crossing"
		return
	if state.phase in ["crossing","behind"]:
		var goal=c.ORIGIN+Space.point(c,"B02",Vector3(Shift.BAY.x,0,17. if state.phase=="crossing" else 7.))
		body.travel_speed=2.0; body.move_direct(goal,delta)
		if body.global_position.distance_to(goal)<.4: state.phase="behind" if state.phase=="crossing" else "bypassed"
	elif state.phase=="bypassed":
		# Don't leave a silent pedestrian parked in the patrol bay. Round
		# the solid, windowless back of the shop before retiring the actor.
		var street=Space.legacy(c,"B02",body.position)
		var end=Vector3(-115.,0,-1.41) if street.z< -1.25 else Vector3(-105.7,0,-1.41)
		var goal=c.ORIGIN+Space.point(c,"B02",end)
		body.travel_speed=2.; body.move_direct(goal,delta)
		if street.x> -114.6: return
		var f=c.model.data.five_day
		if f.event=="D2-03" and not f.done.has("rollcall") and not Shift.precleared(f): return
		for p in c.game.players.values():
			if is_instance_valid(p) and c.game.clear_line(p.global_position+Vector3.UP*1.5,body.global_position+Vector3.UP*1.2): return
		state.phase="left"

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D2-03" or not f.world.has("fuel"): return
	if drawer and f.done.has("isolate"): drawer.offer(w.actors.get("fuel_staff"),c.model.data,c.game.players)
	var state=f.world.fuel; var pushers=[]; var gate_held=false
	for id in held.keys():
		if held[id].task not in ["cart","isolate"]: continue
		var p=c.game.players.get(id)
		if not is_instance_valid(p): held.erase(id); continue
		# Only the public-facing handle drives this shared trolley. Releasing
		# E or walking away stops it; another member can take over its pose.
		if not grip_hint("five_fuel_cart" if held[id].task=="cart" else "five_fuel_gate",p).is_empty():
			held.erase(id); continue
		if held[id].task=="cart":
			pushers.append(id)
		elif held[id].task=="isolate":
			gate_held=true
	# These holds own moving objects rather than elapsed labour. Drop the
	# released actor claim while retaining the authoritative object transform.
	for key in ["cart","isolate"]:
		var hold=f.holds.get(key,{})
		if not hold.is_empty() and held.get(int(hold.actor),{}).get("task","")!=key: f.holds.erase(key)
	var cart_hold=f.holds.get("cart",{})
	state.cart_owner=int(cart_hold.get("actor",0)) if int(cart_hold.get("actor",0)) in pushers else 0
	state["cart_blocked"]=false
	if int(state.cart_owner)>0:
		var toward=c.ORIGIN+CART_END-cart.global_position; toward.y=0
		cart.velocity=toward.normalized()*minf(1.35,toward.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if cart.is_on_floor() else 6.0)
		cart.move_and_slide(); state.cart=[cart.position.x,cart.position.y,cart.position.z]
		state.cart_blocked=not cart_arrived(state) and toward.length()-remaining(state)<.1*delta
		if not state.cart_blocked: state["moved"]=true
	else: cart.velocity=Vector3.ZERO
	# Warn both residents before the first pull. Keep that information
	# when the operator releases E; the person inside needs an exit, not
	# a second instruction to operate the other side of the gate.
	var occupant=0
	if not f.done.has("isolate") and (f.done.has("rollcall") or Shift.precleared(f)):
		for id in c.game.players:
			var player=c.game.players[id]
			if is_instance_valid(player) and Shift.in_lane(Space.legacy(c,"B02",player.global_position-c.ORIGIN)):
				occupant=int(id); break
	state["inside"]=occupant
	state["obstructed"]=occupant!=0
	# The customer and the clerk can see the same ticket. The warning
	# light gives anyone in the lane a moment before the shop motor starts.
	var from_shop=Shift.attendant(f) and not f.done.has("isolate")
	var motor=from_shop and float(c.model.data.total_time)-float(state.claim_at)>=Shift.SWITCH_TIME
	if (gate_held or motor) and occupant==0 and float(state.gate)<1:
		var next=minf(1,float(state.gate)+delta/3.0)
		var next_position=c.ORIGIN+GATE_AT+Vector3(0,1.1+(1-next)*2.35,0)
		gate_query.transform=Transform3D(Basis.IDENTITY,next_position)
		state.obstructed=not gate.get_world_3d().direct_space_state.intersect_shape(gate_query,1).is_empty()
		if not state.obstructed: state.gate=next
	if from_shop and float(state.gate)>=1.:
		var response=w.Rules.settle_forecourt(c.model)
		if not response.is_empty():
			w.publish_finished_task("D2-03","isolate",{"id":0,"station":"fuel_counter"},response)
			return
	# The common hold tick runs next. Its bar must follow actual travel and
	# stop if a player blocks the trolley or the descending isolation grid.
	for key in ["cart","isolate"]:
		var hold=f.holds.get(key,{})
		if hold.is_empty(): continue
		var seconds=float(w.Rules.find_task(c.model.data,key).get("seconds",1))
		# CharacterBody motion can settle a fraction of a millimetre from the
		# goal. Use the same physical arrival tolerance as the completion guard,
		# rather than requiring an exactly representable destination coordinate.
		var fraction=float(state.gate) if key=="isolate" else 1.0 if cart_arrived(state) else clampf(1.-remaining(state)/CART_START.distance_to(CART_END),0,1)
		hold.progress=maxf(0,fraction*seconds-clampf(delta,0,.25))

func contacts(f: Dictionary):
	# Inactive narrative volumes must not eat the door, counter or another
	# player's pickup. In particular, don't promote a near miss to a call.
	var mask=0
	if f.event=="D2-03":
		var d=f.done
		if not d.has("register") or d.has("isolate") and not d.has("power"): mask|=1
		if d.has("register") and not d.has("cart"): mask|=2
		if d.has("cart") and not d.has("tag"): mask|=4
		if d.has("cart") and not d.has("empty"): mask|=8
		if Shift.calling(f): mask|=16
		if (d.has("rollcall") or Shift.precleared(f)) and not d.has("isolate") and not Shift.attendant(f): mask|=32
	if active_contacts==mask: return
	active_contacts=mask
	var targets=["five_fuel_counter","five_fuel_cart","five_fuel_panel","five_fuel_window",Shift.DESK,"five_fuel_gate"]
	for i in targets.size():
		c.targets[targets[i]].collision_layer=4 if mask & (1<<i) else 0
	c.targets[Shift.CLOCK_FACE].collision_layer=4 if mask & 16 else 0
	c.targets[Shift.CLAIM].collision_layer=4 if mask & 16 else 0
	for key in Shift.KEYS+Shift.CARDS: c.targets[key].collision_layer=4 if mask & 16 else 0
	if mask & 2: cart.set_meta("campaign_target","five_fuel_cart")
	elif cart.has_meta("campaign_target"): cart.remove_meta("campaign_target")

func visuals():
	charge_panel.visuals(c.public)
	if not is_instance_valid(props): return
	var f=c.public.five_day
	contacts(f)
	var state=f.world.get("fuel",{})
	if is_instance_valid(original_staff): original_staff.visible=state.is_empty()
	# The sealed returns stay by the window when the separate kit changes
	# hands. Station staff clear them during the cut to the evening shift.
	cart.visible=not state.is_empty() and f.event=="D2-03"
	cart.collision_layer=1 if cart.visible else 0
	if cart.visible:
		cart.position=Vector3(state.cart[0],state.cart[1],state.cart[2])
		var target=c.targets.five_fuel_cart; target.position=cart.position+Vector3(0,.8,.35); target.set_meta("approach",cart.position+Vector3(0,0,1.2))
	var closure=float(state.get("gate",0.))
	gate.position=GATE_AT+Vector3(0,1.1+(1-closure)*2.35,0)
	if previous_gate>=0 and previous_gate<.99 and closure>=.99: c.game.sound.spatial("door",gate.global_position,-22)
	previous_gate=closure
	var p=c.game.local_player
	var near=is_instance_valid(p) and p.global_position.distance_squared_to(c.ORIGIN+GATE_AT)<60.*60.
	props.visible=near
	drawer.sync(w.actors.get("fuel_staff"),c.public,c.game.players,near,c.dialogue_audio,c.game.sound)
	stage.life.present(self,near,float(c.public.total_time))
	if near: stage.refresh(self,state,float(c.public.total_time))

func dialogue(task: String) -> String:
	match task:
		"register": return "员工核对社区预约：应急电源给你们留着。先帮我把外头那箱移到窗口旁。价牌屏坏了，那上面的数不对。"
		"cart": return "黄出租旁边：这儿漏了！来个人！\n员工抬头：等会儿，那边谁在？"
		"tag": return "三号对讲机的插头垂在窗外，指示灯没亮。值班员说：电都拔了啊。"
		"empty": return "黄车边只剩千斤顶。窗台上的对讲机又喊了一遍。"
		"rollcall":
			if Shift.attendant(c.model.data.five_day): return "司机碰翻了茶杯。「是我喊的。可那会儿才一点半。你看，我那轮子早拆了。」取车联上写着 13:40。"
			if Shift.counted(c.model.data.five_day): return "17 号和 24 号卡片上，同一排红字：13:40，签退。"
			return "补胎铺回执：两人已于 13:40 带走前胎。"
		"isolate": return "闸底碰到地面的一刹那，价牌上的 101 灭了。"
		"power": return "值班员递出便携电源。周师傅的测电笔、固定带、备用线路模块和两块橡胶门楔也在托盘里。"
		"charge": return "便携电源充电指示稳定，已装入家庭应急储备。"
	return ""

## Restage the original countertop display, not the glass or story props.
const COUNTER_DISPLAY_PATH="Buildings/B02/Gadgets_01"
const COUNTER_DISPLAY_AT=Vector3(-0.0075473785,1.5739312,-7.3375607)
const COUNTER_DISPLAY_INSET=Vector3(0,0,-1.90)
const COUNTER_DISPLAY_ATLAS="res://huaiyin_v6/assets/gas/Sweets_others.jpg"

static func _counter_display(map: Node3D) -> MeshInstance3D:
	if map==null or map.get_meta("layout_revision","") not in ["huaiyin-v6",preload("res://scripts/campaign/compact_v8_layout.gd").REVISION]: return null
	var display=map.get_node_or_null(COUNTER_DISPLAY_PATH) as MeshInstance3D
	if display==null or display.get_meta("source_node","")!="Gadgets_01" or not display.mesh is ArrayMesh: return null
	if display.mesh.get_surface_count()!=1 or display.mesh.surface_get_array_len(0)!=24: return null
	var material=display.get_active_material(0) as BaseMaterial3D
	if material==null or not material.albedo_texture or material.albedo_texture.resource_path!=COUNTER_DISPLAY_ATLAS: return null
	var collider=display.get_node_or_null("AssetCollision") as StaticBody3D
	if collider==null: return null
	if collider.get_child_count()!=1 or not collider.get_child(0) is CollisionShape3D or not collider.get_child(0).shape is ConcavePolygonShape3D: return null
	return display

static func _stage_counter_display(map: Node3D) -> bool:
	var display=_counter_display(map)
	if not display: return false
	# Only replace a surveyed pose (+ exact chosen new pose for idempotence).
	if not display.position.is_equal_approx(COUNTER_DISPLAY_AT) and not display.position.is_equal_approx(COUNTER_DISPLAY_AT+COUNTER_DISPLAY_INSET): return false
	# A single local translation keeps the display's atlas, orientation,
	# countertop height, and original child collision together.
	display.position=COUNTER_DISPLAY_AT+COUNTER_DISPLAY_INSET
	return true
