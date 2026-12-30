extends RefCounted
## One hydraulic car, three permanent landing gates. The manifest is
## taken with both optical curtains clear, never when the button is pressed.
## Calls, car keys and motor progress are host time, including during a join.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Guard=preload("res://scripts/player_motion_guard.gd")
const Hands=preload("res://scripts/campaign/physical_items.gd")
const Sheet=preload("res://scripts/campaign/section_sheet.gd")
const CLOSE=.998
const TRAVEL=2.867
const OPEN=1.097
const HOLD=.277
const CALL="haul_call_"
const STOP="haul_stop_"
const BASE=L.FREIGHT
const CLEAR=2.721
const LED=[0x06,0x5b,0x4f,0x66]
var cabin: Node3D
var leaves=[]
var gates=[]
var beams=[]
var selectors=[]
var contacts=[]
var cages=[]
var stops=[]
var glass=[]
var lanterns=[]
var supply
var clock=-INF
var indicated=-1
var light
var dull

static func parked(side:=0,after:=.0) -> Dictionary:
	return {"dock":side,"goal":side,"depart":-1.,"riders":{},"ready":-1.,"after":after,"calls":[]}

static func aboard(state: Dictionary,peer: int) -> bool:
	for car in state.get("shafts",[]):
		if car.riders.has(peer): return true
	return false

static func safe_landing(at: Vector3) -> Vector3:
	if not L.in_freight(at,.244): return at
	return Vector3(BASE.x,L.datum(mini(L.number(at),3)),BASE.z+CLEAR+1.36)

static func arrival(car: Dictionary) -> float:
	return CLOSE+TRAVEL+1.63*maxi(0,absi(car.goal-car.dock)-1)

static func progress(car: Dictionary,t: float) -> float:
	if car.depart<0.: return float(car.dock)
	return lerpf(car.dock,car.goal,smoothstep(CLOSE,arrival(car),t-car.depart))

static func ride(p) -> bool:
	if p.captured or p.hidden: return false
	var game=p.game
	for car in game.state.get("shafts",[]):
		if not car.riders.has(p.peer_id): continue
		var pin=car.riders[p.peer_id]
		var y=BASE.y-progress(car,game.state.elapsed)*L.RISE
		p.position=Vector3(pin.x,y+.016,pin.y)
		p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		p.remote_walk.reset(); p.grounded=true
		if p.local:
			p.consume_jump()
			p.face_yaw(p.yaw)
			p.camera.rotation=Vector3(p.pitch,0.,0.)
			p.camera.position=Vector3(0.,1.04 if p.crouching else 1.64,0.)
		return true
	return false

static func make(parent: Node3D,world):
	var lift=new()
	lift.cabin=Node3D.new()
	lift.cabin.name="F1"
	parent.add_child(lift.cabin)
	lift.cabin.position=BASE
	lift.bind(world)
	return lift

func bind(world):
	supply=world.display
	var layout=world.layout
	var source=layout.floors[0]
	source.get_node("Details/f1_car").reparent(cabin)
	for lamp in source.get_node("Circuit").get_children():
		if lamp.get_meta("circuit")=="cab":
			lamp.reparent(cabin)
			lamp.light_cull_mask&=~Passage.VIEW
			lanterns.append(lamp)
	light=world.mat("ff923d",.21,.22,2.431)
	dull=world.mat("342127",.17,.431)
	for i in 3:
		var sheet=layout.floors[i]
		var root=layout.booths["door_b%d_01"%(i+1)]
		root.get_node("Interaction").collision_layer=0
		var pair=[]
		for leaf in root.get_children():
			if leaf is StaticBody3D:
				pair.append({"node":leaf,"rest":leaf.position.x,"travel":leaf.get_meta("slide")})
		leaves.append(pair)
		gates.append(Sheet.strike(root))
		var call=world.targets[CALL+str(i+1)]
		call["front"]=Vector3.BACK
		contacts.append(cap(sheet.get_node("Details/hall_call")))
		digit(world,root,Vector3(1.22,1.697,.298),.0,.085)
		var key=source.get_node("Details/f1_cap_%d"%i)
		key.reparent(cabin)
		selectors.append(cap(key))
		var pick=world.targets[STOP+str(i+1)]
		pick["front"]=Vector3.BACK
		pick.area.reparent(cabin)
		stops.append(pick)
		world.depth.notices.pin("monthly",layout.mount("monthly")-Vector3.UP*(i*L.RISE),Vector3.BACK)
	# The gate on the cab collapses inboard. On the landings both door
	# halves disappear into pockets, not through the floor above.
	slab(Vector3(0,-.086,0),Vector3(3.501,.192,5.443))
	slab(Vector3(0,2.647,0),Vector3(3.501,.178,5.268))
	slab(Vector3(0,1.29,-2.462),Vector3(3.419,2.587,.183))
	slab(Vector3(.564,1.444,-2.29),Vector3(1.187,1.43,.137))
	for i in 2:
		var side=i*2.-1.
		slab(Vector3(1.609*side,1.291,0),Vector3(.203,2.594,5.211))
		slab(Vector3(1.338*side,1.254,2.509),Vector3(.659,2.487,.23))
		var cage=source.get_node("Details/f1_grate_%d"%i)
		cage.reparent(cabin)
		cages.append(cage)
		beams.append(slab(Vector3(side*1.554,1.184,2.345),Vector3(1.184,2.364,.111)))
	digit(world,cabin,Vector3(.567,2.467,2.309),PI,.132)
	present(parked(),0.)

func slab(at: Vector3,extent: Vector3) -> StaticBody3D:
	var body=StaticBody3D.new()
	cabin.add_child(body)
	body.collision_layer=1
	body.collision_mask=2
	body.position=at
	var hit=CollisionShape3D.new()
	var bounds=BoxShape3D.new()
	bounds.size=extent
	hit.shape=bounds
	body.add_child(hit)
	return body

func cap(node: Node3D) -> Dictionary:
	var face=node.find_child("LS_Beacon",true,false)
	var mat=face.material_override.duplicate()
	face.material_override=mat
	return {"node":node,"paint":mat,"home":node.position.z,"level":-1.}

func glow(item: Dictionary,level: float,pressed: bool):
	if item.level!=level:
		item.level=level
		item.paint.set_shader_parameter("light_output",level)
	item.node.position.z=item.home-(.012 if pressed else 0.)

# Seven recessed segments behind the black glass, not a floating prompt.
func digit(world,parent: Node3D,at: Vector3,yaw: float,h: float):
	var window=Node3D.new()
	window.position=at
	window.rotation.y=yaw
	parent.add_child(window)
	if parent==cabin:
		world.box(Vector3(0,0,-.009),Vector3(.319,.169,.055),dull,false,window)
	var bars=[]
	for i in 7:
		var p=[Vector2(0,.448),Vector2(.245,.222),Vector2(.245,-.222),Vector2(0,-.448),
			Vector2(-.245,-.222),Vector2(-.245,.222),Vector2.ZERO][i]
		var dim=Vector3(.414,.078,.036) if p.x==0 else Vector3(.078,.356,.036)
		for j in 2:
			var part=world.box(Vector3((p.x+.361*(j*2-1))*h,p.y*h,.021),dim*h,dull,false,window)
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end=8.
			if j==1: bars.append(part)
			elif 0x7c&(1<<i): part.material_override=light
	glass.append(bars)

func present(car: Dictionary,now: float):
	var t=now-car.depart
	var moving=car.depart>=0.
	var due=arrival(car)
	var k=progress(car,now)
	var y=BASE.y-L.RISE*k
	if cabin.position.y!=y:
		cabin.position.y=y
		for target in stops: target.position=target.area.global_position
	var extra=moving and car.has("below") and t>=.433 and t<1.329
	var code=3 if extra else clampi(roundi(k),0,2)
	if indicated!=code:
		indicated=code
		for bars in glass:
			for j in 7: bars[j].material_override=light if LED[code]&(1<<j) else dull
	for lamp in lanterns:
		lamp.light_energy=(.18 if t<.641 or t>1.193 else .467) if extra else lerpf(.092,1.584,supply.feed)
	for i in 3:
		var gap=1. if i==car.dock else 0.
		if moving:
			gap=1.-smoothstep(.204,CLOSE,t) if i==car.dock else smoothstep(due,due+OPEN-.198,t) if i==car.goal else 0.
		for leaf in leaves[i]: leaf.node.position.x=leaf.rest+leaf.travel*gap
		Sheet.signal_lens(gates[i],false,gap>.97,moving and (i==car.goal or i==car.dock))
		var pending=car.calls.has(i) or (moving and i==car.goal)
		glow(contacts[i],1.82 if pending else .156,gap<.01 and pending)
		glow(selectors[i],2.33 if pending else .549 if code==i else .019,pending)
	var fold=1.-smoothstep(.0,CLOSE-.205,t)+smoothstep(due+.217,due+OPEN,t) if moving else 1.
	for i in 2:
		var side=i*2.-1.
		cages[i].position.x=side*lerpf(.584,1.061,fold)
		cages[i].scale.x=lerpf(1.,.221,fold)
		beams[i].position.x=side*lerpf(.592,1.554,fold)
	clock=now

static func status(s: Dictionary,key: String) -> String:
	if not s.has("shafts"): return ""
	var car=s.shafts[0]
	var floor_index=int(key.right(1))-1
	if car.depart<0. and car.dock==floor_index: return "已停靠 B%d"%(floor_index+1)
	if car.calls.has(floor_index) or (car.depart>=0. and car.goal==floor_index): return "已登记 · B%d"%(floor_index+1)
	if car.depart>=0. and key.begins_with(STOP): return "运行中"
	return ""

func hold(game,p,key: String,delta: float) -> bool:
	if not key.begins_with("haul_"): return false
	var s=game.state
	var endpoint=int(key.right(1))-1
	var inside=key.begins_with(STOP)
	if endpoint<0 or endpoint>2 or (not inside and not key.begins_with(CALL)) or not s.has("shafts"): return true
	var car=s.shafts[0]
	if p.station_latched or p.monitor or p.focus_blocked or not status(s,key).is_empty() or Passage.lane(s,p)>=0:
		p.hold_progress=.0
		return true
	if inside and (not L.in_freight(p.position) or L.number(p.position)!=car.dock+1):
		p.hold_progress=.0
		return true
	if not game._near(p,key) or not Hands.aimed(p,game.world.targets[key].area):
		p.hold_progress=.0
		return true
	p.hold_progress+=delta
	if p.hold_progress<HOLD: return true
	p.hold_progress=.0
	p.station_latched=true
	if inside: car.calls.push_front(endpoint)
	else: car.calls.append(endpoint)
	game.broadcast_sound("switch",game.world.targets[key].position)
	game.notify_player(p.peer_id,"F1 · "+("前往 B%d" if inside else "已呼叫至 B%d")%(endpoint+1),1.94)
	return true

func blocked(s: Dictionary,p,side: int) -> bool:
	if p.captured or p.hidden or p.dev_flying or p.dev_noclip or Passage.lane(s,p)>=0: return false
	if absf(p.position.x-BASE.x)>1.34 or absf(p.position.y-L.datum(side+1))>1.89: return false
	var v=p.position.z-BASE.z
	return v>1.949 and v<CLEAR+.477

func release(game,car: Dictionary,side: int):
	var s=game.state
	for id in car.riders:
		var p=game.players.get(id)
		if not is_instance_valid(p) or p.captured or p.hidden: continue
		var pin=car.riders[id]
		Guard.place(p,Vector3(pin.x,L.datum(side+1)+.016,pin.y),p.yaw)
		p.position_revision+=1
	var next=parked(side,s.elapsed+(1.15 if side==car.dock else 3.47))
	next.calls=car.calls
	next.calls.erase(side)
	s.shafts[0]=next
	present(next,s.elapsed)

func tick(game):
	var s=game.state
	var car=s.shafts[0]
	var now=s.elapsed
	if car.depart>=0.:
		var age=now-car.depart
		if age<CLOSE:
			for p in game.players.values():
				if blocked(s,p,car.dock):
					release(game,car,car.dock)
					return
		if age>=arrival(car)+OPEN:
			release(game,car,car.goal)
			return
		present(car,now)
		return
	if now<car.after or car.calls.is_empty(): return
	var manifest={}
	for id in game.players:
		var p=game.players[id]
		if p.captured or p.hidden or p.dev_flying or p.dev_noclip or Passage.lane(s,p)>=0: continue
		if blocked(s,p,car.dock):
			car.ready=-1.
			return
		if not L.in_freight(p.position) or absf(p.position.y-L.datum(car.dock+1))>1.82: continue
		if not p.grounded or p.downed or p.death_until>now or p.traversing:
			car.ready=-1.
			return
		manifest[id]=Vector2(p.position.x,p.position.z)
	if car.ready<0.: car.ready=now
	if now-car.ready<.63: return
	car.goal=car.calls[0]
	car.depart=now
	car.riders=manifest
	if car.dock==2 and not manifest.is_empty():
		var file=s.get("section_file",{})
		if file.has("opened") and not file.has("fourth_lamp"):
			car["below"]=true
			file["fourth_lamp"]=now
			game.log_event("F1 · 返程","栅门合上时，楼层灯先跳到了 B4。轿厢从头到尾都在往上走。")
	for id in manifest:
		var p=game.players[id]
		p.safe_until=maxf(p.safe_until,now+arrival(car)+OPEN+1.1)
		p.monitor=false
		p.task_hold=false; p.hold_progress=0.; p.task_target=""
		p.position_revision+=1
	game.broadcast_sound("lift_seal",cabin.position+Vector3(0,1.44,2.332))
	present(car,now)

func display(game):
	var s=game.state
	if not s.has("shafts"):
		if clock!=-INF:
			present(parked(),.0)
			clock=-INF
		return
	var car=s.shafts[0]
	if car.depart>=0.:
		var audio=game.world.imprint
		if car.has("below"): audio.play(game,car.depart+.458,"desk_knock",cabin.position+Vector3.DOWN*.57,-3.)
		audio.play(game,car.depart+CLOSE,"lift_drive",cabin.position+Vector3.UP*1.29,-7.)
		audio.play(game,car.depart+arrival(car),"case_clasp",cabin.position+Vector3.UP*1.55,-5.)
		audio.play(game,car.depart+arrival(car)+.211,"bell",cabin.position+Vector3(0,2.41,2.31),-9.)
	if clock!=s.elapsed: present(car,s.elapsed)
