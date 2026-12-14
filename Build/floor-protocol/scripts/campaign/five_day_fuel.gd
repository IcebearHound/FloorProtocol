extends RefCounted
var charge_panel=preload("res://scripts/campaign/five_day_charge_panel.gd").new()
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"fuel_counter":"five_fuel_counter","fuel_cart":"five_fuel_cart","fuel_panel":"five_fuel_panel","fuel_window":"five_fuel_window","fuel_gate":"five_fuel_gate"}
var CART_START:
	get: return Space.point(c,"B02",Vector3(-110,.14,24))
var CART_END:
	get: return Space.point(c,"B02",Vector3(-110,.14,17.7))
var GATE_AT:
	get: return Space.point(c,"B02",Vector3(-102,.1,22))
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
var collection_props=[]
var previous_gate=-1.0


func setup(world):
	w=world; c=w.c; charge_panel.setup(w); props=Node3D.new(); props.name="FuelEmergencyCollection"; w.root.add_child(props)
	original_staff=c.map.get_node("Buildings/GasStation/加油站值班员")
	_stage_counter_display(c.map)
	w.anchor("five_fuel_counter","加油站窗口",Space.point(c,"B02",Vector3(-110.8,1.5,16.05)),Space.point(c,"B02",Vector3(-110.8,.14,17)))
	w.anchor("five_fuel_cart","电源箱",CART_START+Vector3(0,.8,.35),CART_START+Vector3(0,0,1.2))
	w.anchor("five_fuel_panel","三号对讲机",Space.point(c,"B02",Vector3(-109.4,1.65,16.05)),Space.point(c,"B02",Vector3(-109.4,.14,17)))
	w.anchor("five_fuel_window","窗口",Space.point(c,"B02",Vector3(-112,1.55,16.05)),Space.point(c,"B02",Vector3(-112,.14,17)))
	w.anchor("five_fuel_gate","三号位拉闸",GATE_AT+Vector3(1.4,1.2,.3),GATE_AT+Vector3(1.4,0,1.4))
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
	for pair in [["portable_power",Vector3(-110.8,1.234,15.33)],["power_tester",Vector3(-110.46,1.234,15.33)]]:
		var slot=preload("res://scripts/campaign/five_day_assets.gd").instantiate(pair[0]); props.add_child(slot); slot.position=Space.point(c,"B02",pair[1]); slot.rotation.y=PI; collection_props.append(slot)
	stage=preload("res://scripts/campaign/fuel_forecourt.gd").new()
	props.add_child(stage); stage.setup(self)

func initialize(event: String):
	if event!="D2-03": return
	c.model.data.five_day.world["fuel"]={"cart":[CART_START.x,CART_START.y,CART_START.z],"cart_owner":0,"gate":0.0,"registered":false,"collected":false,"charged":false}
	w.spawn_actor("fuel_staff",4,Space.point(c,"B02",Vector3(-110.8,.14,14.7)),"counter")
	c.model.data.five_day.world.actors.fuel_staff.skin="cast/psx/Character_09"; c.model.data.five_day.world.actors.fuel_staff.yaw=0.0

func restore():
	if is_instance_valid(original_staff): original_staff.show()
	original_staff=null; props=null; cart=null; gate=null; radio=null
	collection_props=[]; previous_gate=-1.0; stage=null

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D2-03": return ""
	var state=c.model.data.five_day.world.fuel
	if task=="cart" and not cart_arrived(state): return "跟随箱子向窗口移动；松手或离开把手会停止推送。"
	if task=="isolate" and float(state.gate)<.99: return "保持拉动隔离栅，并让队员离开下方。"
	if task=="empty":
		var shadow=w.actors.get("fuel_shadow")
		if is_instance_valid(shadow) and shadow.position.distance_to(Space.point(c,"B02",Vector3(-102,.14,19.4)))<3.5: return "人影正在绕过检修位，继续从窗口观察它去了哪里。"
	return ""

func remaining(state: Dictionary) -> float:
	return Vector2(float(state.cart[0])-CART_END.x,float(state.cart[2])-CART_END.z).length()

func cart_arrived(state: Dictionary) -> bool:
	return remaining(state)<=.2

func grip_target(p) -> bool:
	# Give a held grip a wider sight cone than the initial ray. It is
	# possible to look up at the receiving window while walking the cart.
	if w.local_hold!="cart" or w.hold_event!="D2-03" or c.game.ui_block or not Input.is_physical_key_pressed(KEY_E): return false
	if c.public.five_day.done.has("cart") or not is_instance_valid(cart): return false
	var at=p.global_position-cart.global_position
	if absf(at.x)>.9 or at.z<.42 or at.z>1.9 or absf(at.y)>.65: return false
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
		if data.status=="active": data.status_text="到窗口 %.1f 米"%metres
		elif data.progress>0.: data.status="paused"
		var at=p.global_position-cart.global_position
		if at.z<.42 or at.z>1.9 or absf(at.x)>.9: data.status_text="绕到黄把手后面"
	else:
		data.progress=float(s.gate)
		if data.status=="active": data.status_text="栅下有人" if s.get("obstructed",false) else "正在落闸"
		elif data.progress>0.: data.status="paused"

func effect(event: String,task: String,_who: Dictionary):
	if event!="D2-03": return
	var state=c.model.data.five_day.world.fuel
	match task:
		"register": state.registered=true
		"cart":
			state.cart_owner=0
			w.spawn_actor("fuel_shadow",1,Space.point(c,"B02",Vector3(-102.5,.14,19.6)),"watching")
			c.model.data.five_day.world.actors.fuel_shadow.yaw=-1.3
		"empty":
			c.game.sound.spatial("radio",radio.global_position,-25)
		"power": state.collected=true
		"charge": state.charged=true

func owns_actor(key: String) -> bool: return key in ["fuel_shadow","fuel_staff"]

func observing_empty(id: int) -> bool:
	var p=c.game.players.get(id); var window=w.station_target("fuel_window")
	if not is_instance_valid(p) or not is_instance_valid(window) or p.downed or p.hidden or p.traversing: return false
	if p.get("focus_blocked")==true: return false
	if p.local and c.game.ui_block: return false
	if not c.Reach.accessible(p,window): return false
	# The window is the observation position, not the thing being observed.
	# The player must actually look out toward the now-empty inspection bay.
	var eye=p.global_position+Vector3.UP*1.5
	var bay=inspection_point()
	var direction=bay-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return forward.dot(direction.normalized())>.94 and c.game.clear_line(eye,bay)

func inspection_point() -> Vector3:
	return c.ORIGIN+Space.point(c,"B02",Vector3(-102,1.3,19.4))

func route_waypoints(key: String,start: Vector3) -> Array:
	# The baked street map predates this movable crate and descending grid.
	# Keep guidance on the public side while preserving their real collisions.
	if c.public.five_day.event!="D2-03" or not is_instance_valid(cart): return []
	var state=c.public.five_day.world.get("fuel",{})
	if state.is_empty(): return []
	var at=start-c.ORIGIN; var crate=cart.position; var points=[]
	if key=="five_fuel_cart" and at.z<crate.z+.7:
		points.append(cart.global_position+Vector3(1.35,0,1.3))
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
	return points

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	if key=="fuel_staff":
		body.moving=false
		var f=c.model.data.five_day
		var look=0.
		if f.event=="D2-03" and f.done.has("cart") and not f.done.has("isolate"):
			look=.67 if f.done.has("empty") else 1.23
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
		var goal=c.ORIGIN+Space.point(c,"B02",Vector3(-101,.14,17 if state.phase=="crossing" else 7))
		body.travel_speed=2.0; body.travel(c,goal,delta)
		if Vector2(Space.legacy(c,"B02",body.position).x,Space.legacy(c,"B02",body.position).z).distance_to(Vector2(-101,17 if state.phase=="crossing" else 7))<.4: state.phase="behind" if state.phase=="crossing" else "bypassed"
	elif state.phase=="bypassed":
		body.moving=false
		if c.game.players.values().all(func(p): return p.global_position.distance_to(body.global_position)>22): state.phase="left"

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D2-03" or not f.world.has("fuel"): return
	var state=f.world.fuel; var pushers=[]; var gate_held=false
	for id in held.keys():
		if held[id].task not in ["cart","isolate"]: continue
		var p=c.game.players.get(id)
		if not is_instance_valid(p): held.erase(id); continue
		var at=p.global_position-cart.global_position
		# Only the public-facing handle drives this shared trolley. Releasing
		# E or walking away stops it; another member can take over its pose.
		if held[id].task=="cart":
			if absf(at.x)>.9 or at.z<.42 or at.z>1.9 or absf(at.y)>.65:
				held.erase(id); continue
			pushers.append(id)
		elif held[id].task=="isolate":
			var grip=p.global_position-c.ORIGIN-GATE_AT
			if grip.z<.35 or grip.z>2.4 or absf(grip.x-1.4)>1.2 or absf(grip.y)>.65:
				held.erase(id); continue
			gate_held=true
	# These holds own moving objects rather than elapsed labour. Drop the
	# released actor claim while retaining the authoritative object transform.
	for key in ["cart","isolate"]:
		var hold=f.holds.get(key,{})
		if not hold.is_empty() and held.get(int(hold.actor),{}).get("task","")!=key: f.holds.erase(key)
	var cart_hold=f.holds.get("cart",{})
	state.cart_owner=int(cart_hold.get("actor",0)) if int(cart_hold.get("actor",0)) in pushers else 0
	if int(state.cart_owner)>0:
		var toward=c.ORIGIN+CART_END-cart.global_position; toward.y=0
		cart.velocity=toward.normalized()*minf(1.0,toward.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if cart.is_on_floor() else 6.0)
		cart.move_and_slide(); state.cart=[cart.position.x,cart.position.y,cart.position.z]
	else: cart.velocity=Vector3.ZERO
	state["obstructed"]=false
	if gate_held and float(state.gate)<1:
		var next=minf(1,float(state.gate)+delta/3.0)
		var next_position=c.ORIGIN+GATE_AT+Vector3(0,1.1+(1-next)*2.35,0)
		gate_query.transform=Transform3D(Basis.IDENTITY,next_position)
		state.obstructed=not gate.get_world_3d().direct_space_state.intersect_shape(gate_query,1).is_empty()
		if not state.obstructed: state.gate=next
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

func visuals():
	charge_panel.visuals(c.public)
	if not is_instance_valid(props): return
	var state=c.public.five_day.world.get("fuel",{})
	if is_instance_valid(original_staff): original_staff.visible=state.is_empty()
	props.visible=not state.is_empty()
	cart.collision_layer=1 if props.visible and not state.get("collected",false) else 0; gate.collision_layer=1 if props.visible else 0
	if state.is_empty(): return
	cart.position=Vector3(state.cart[0],state.cart[1],state.cart[2]); cart.visible=not state.collected
	for node in collection_props: node.visible=not state.collected
	var target=c.targets.five_fuel_cart; target.position=cart.position+Vector3(0,.8,.35); target.set_meta("approach",cart.position+Vector3(0,0,1.2))
	gate.position=GATE_AT+Vector3(0,1.1+(1-float(state.gate))*2.35,0)
	if previous_gate>=0 and previous_gate<.99 and float(state.gate)>=.99: c.game.sound.spatial("door",gate.global_position,-22)
	previous_gate=float(state.gate)
	var p=c.game.local_player
	var near=is_instance_valid(p) and p.global_position.distance_squared_to(cart.global_position)<38.*38.
	stage.visible=near
	if near: stage.refresh(self,state,float(c.public.total_time))

func dialogue(task: String) -> String:
	match task:
		"register": return "员工核对社区预约：应急电源给你们留着。先帮我把外头那箱移到窗口旁。价牌屏坏了，那上面的数不对。"
		"cart": return "检修位方向：这儿漏了！来个人！\n员工抬头：等会儿，那边谁在？"
		"tag": return "玻璃后的支路标签写着：对讲支路已断开。接头断开，指示灯熄灭。员工说：电都拔了啊。"
		"empty": return "从窗口看向检修位，那里没有人。刚才的求助声仍从旧对讲器方向传来。"
		"isolate": return "隔离栅从外侧落到底，检修区与领取路线分开。"
		"power": return "员工交来电源、测试器和备用固定带：回去先充满。带手机、摄像头够了，大电器带不动啊。"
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
