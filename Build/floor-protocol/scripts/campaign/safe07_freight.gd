extends "res://scripts/campaign/safe07_stairs.gd"
## Two short, through-loading hydraulic cars. A call can move an empty
## car; only the host can commit a manifest after the light curtain clears.
## The emergency feeder is independent of the lift to the surface.
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Guard=preload("res://scripts/player_motion_guard.gd")
const CLOSE=.61
const TRAVEL=2.92
const OPEN=.73
const ARRIVE=CLOSE+TRAVEL
const STOP=ARRIVE+OPEN
const RAISED=2.456
const CLEAR=1.28
var cabin: Node3D
var gates=[]
var lenses=[]
var base: Vector3
var car_id: int
var clock=-INF

static func make(parent: Node3D,world,id: int,materials: Dictionary):
	var shaft=new()
	shaft.begin(parent,"Hydraulic%02d"%(id+1),materials)
	shaft.stock=world.checkpoint.stock
	shaft.car_id=id
	shaft.build_car(L.CARS[id])
	shaft.finish()
	return shaft

static func parked(side:=0,after:=.0) -> Dictionary:
	return {"dock":side,"depart":-1.,"riders":{},"ready":-1.,"after":after,"unload":false}

static func aboard(state: Dictionary,peer: int) -> bool:
	for car in state.get("shafts",[]):
		if car.riders.has(peer): return true
	return false

static func safe_landing(at: Vector3) -> Vector3:
	# Mid-journey saves rejoin at the nearest real stop, never inside a
	# moving shaft. No transient network ID is a durable passenger token.
	var id=L.in_car(Vector2(at.x,at.z),.244)
	if id<0: return at
	var run=L.CARS[id]
	var low=at.y<L.datum(run.upper)-L.HALF
	if id==0: return L.ground(-17.,-25.99 if low else -21.35)
	return L.ground(18.68,-50.63 if low else -46.37)

static func progress(car: Dictionary,t: float) -> float:
	var u=smoothstep(CLOSE,ARRIVE,t-car.depart) if car.depart>=0. else 0.
	return 1.-u if car.dock else u

static func ride(p) -> bool:
	if p.captured or p.hidden: return false
	var game=p.game
	var cars=game.state.get("shafts",[])
	for i in cars.size():
		var car=cars[i]
		if not car.riders.has(p.peer_id): continue
		var crossing=L.CARS[i]
		var pin=car.riders[p.peer_id]
		var y=L.datum(crossing.upper)-progress(car,game.state.elapsed)*L.RISE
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

func slab_collider(parent: Node3D,at: Vector3,extent: Vector3):
	var body=StaticBody3D.new()
	body.collision_layer=1; body.collision_mask=2
	var hit=CollisionShape3D.new()
	var bounds=BoxShape3D.new()
	bounds.size=extent; hit.shape=bounds
	body.add_child(hit); parent.add_child(body)
	body.position=at

func build_car(mark: Dictionary):
	base=Vector3(mark.x,L.datum(mark.upper),mark.z)
	# End baffles leave only the top south and bottom north openings.
	for s in [-1,1]:
		var stop=base-Vector3.UP*(L.RISE if s<0 else 0.)
		var yaw=.0 if s>0 else PI
		var face=stop+Vector3.BACK*(CLEAR*s)
		partition(face+Vector3.UP*(-L.HALF if s>0 else 2.366+L.HALF),Vector3(2.61,L.RISE,.125),SAGE)
		partition(base+Vector3(1.269*s,-.642,0.),Vector3(.117,7.57,2.587),OXIDE)
		for dx in [-1,1]:
			var edge=face+Vector3.RIGHT*(1.151*dx)
			partition(edge+Vector3.UP*1.306,Vector3(.178,2.612,.183),ALLOY)
			box(edge+Vector3(0,1.227,.097*s),Vector3(.081,2.372,.023),GOLD,GLAZED)
			for j in range(12):
				box(edge+Vector3(0,.119+.201*j,.113*s),Vector3(.081,.085,.013),INK)
			rod(base+Vector3(1.187*dx,-4.18,.85*s),base+Vector3(1.187*dx,2.827,.85*s),.041,ALLOY,BRUSH)
		partition(face+Vector3.UP*2.683,Vector3(2.63,.613,.294),OXIDE,"")
		plaque_at(face+Vector3(0,2.613,.187*s),yaw,1,mark.tag,.482)
		plaque_at(face+Vector3(-.611*s,2.613,.188*s),yaw,0,mark.upper-1 if s>0 else mark.upper,.346)
		box(face+Vector3(0,.006,0),Vector3(2.112,.013,.222),ALLOY,BRUSH)
		var gate=stock.piece("check_shutter",room,face)
		slab_collider(gate,Vector3.UP*1.188,Vector3(2.172,2.376,.099))
		plaque_in_gate(gate,s)
		var lens=MeshInstance3D.new()
		var housing=BoxMesh.new(); housing.size=Vector3(.236,.066,.041)
		var bulb=StandardMaterial3D.new()
		bulb.emission_enabled=true; bulb.emission_energy_multiplier=1.52
		lens.mesh=housing; lens.material_override=bulb
		lens.position=face+Vector3(.611*s,2.613,.171*s)
		room.add_child(lens)
		if s>0:
			gates.push_front(gate); lenses.push_front(bulb)
		else:
			gates.append(gate); lenses.append(bulb)
	cabin=stock.piece("check_freight",room,base)
	slab_collider(cabin,Vector3(0,-.072,0),Vector3(2.49,.165,2.625))
	slab_collider(cabin,Vector3(0,2.541,0),Vector3(2.49,.152,2.55))
	for s in [-1,1]:
		slab_collider(cabin,Vector3(1.176*s,1.218,0),Vector3(.147,2.464,2.448))
		Press.face(cabin,Vector3(1.054*s,1.618,0.),Vector2(.84,.213),"landing",crop(2,0),Basis(Vector3.UP,-PI*.5*s),.37)
	task_light(cabin,Vector3(0,2.211,0.),3.54,1.57)
	box(base+Vector3.UP*3.147,Vector3(2.69,.106,2.737),OXIDE,BRUSH)
	present(parked(),0.)

func plaque_in_gate(gate: Node3D,side: int):
	Press.face(gate,Vector3(0,1.,.078*side),Vector2(.796,.203),"landing",crop(2,1),Basis(Vector3.UP,0. if side>0 else PI),.23)

func present(car: Dictionary,now: float):
	var t=now-car.depart
	var traveling=car.depart>=0.
	cabin.position.y=base.y-L.RISE*progress(car,now)
	for i in 2:
		var openness=1. if i==car.dock else 0.
		if traveling:
			openness=1.-smoothstep(.0,CLOSE,t) if i==car.dock else smoothstep(ARRIVE,STOP,t)
		gates[i].position.y=base.y-i*L.RISE+RAISED*openness
		var tint=Color("fff3d9") if openness>.935 else Color("ff942e") if traveling else Color("d83324")
		lenses[i].albedo_color=tint; lenses[i].emission=tint

func beam(game,side: int) -> bool:
	var floor_y=base.y-L.RISE*side
	var gate_z=base.z+CLEAR*(1. if not side else -1.)
	for p in game.players.values():
		if p.captured or p.hidden or Passage.lane(game.state,p)>=0: continue
		if absf(p.position.x-base.x)>1.363 or absf(p.position.y-floor_y)>1.94: continue
		if absf(p.position.z-gate_z)<.437: return true
	return false

func release(game,car: Dictionary,arrival: int):
	var s=game.state
	for id in car.riders:
		var p=game.players.get(id)
		if not is_instance_valid(p) or p.captured or p.hidden: continue
		var at=car.riders[id]
		Guard.place(p,Vector3(at.x,base.y-arrival*L.RISE+.016,at.y),p.yaw)
		p.position_revision+=1
	var next=parked(arrival,s.elapsed+1.16)
	next.unload=not car.riders.is_empty()
	# Car 1 lands on a short sill. Open the adjacent office door before
	# discharging; never defeat its lock. A rider can always reverse.
	if next.unload and car_id==0 and arrival==1:
		var door=game.world.doors.get("door_office",{})
		if not door.is_empty() and not door.locked:
			door.opened=true
			s.doors["door_office"]=true
	s.shafts[car_id]=next

func tick(game):
	var s=game.state
	var car=s.shafts[car_id]
	if car.depart>=0.:
		var t=s.elapsed-car.depart
		if t<CLOSE and beam(game,car.dock):
			release(game,car,car.dock)
			return
		if t>=STOP: release(game,car,1-car.dock)
		return
	if s.elapsed<car.after: return
	var riders={}
	var call=false
	var occupied=false
	for id in game.players:
		var p=game.players[id]
		if p.captured or p.hidden or p.dev_flying or p.dev_noclip or Passage.lane(s,p)>=0: continue
		var delta=p.position-base
		if absf(delta.x)>1.32 or absf(delta.z)>2.861: continue
		var here=absf(delta.y+car.dock*L.RISE)<1.95
		if not here:
			var target=1-car.dock
			if absf(delta.y+target*L.RISE)<.46 and delta.z*(1-2*target)>CLEAR and not p.downed: call=true
			continue
		if absf(delta.z)>CLEAR: continue
		occupied=true
		if absf(delta.z)>.759 or absf(delta.x)>.941 or absf(delta.y+car.dock*L.RISE)>.12 or not p.grounded or p.downed or p.monitor or p.death_until>s.elapsed or p.traversing:
			car.ready=-1.
			return
		riders[id]=Vector2(p.position.x,p.position.z)
	# Clear the unload latch even when another person boards before the
	# last rider steps off. Riders remaining on the pad get a return trip.
	if not occupied or s.elapsed>car.after+2.8: car.unload=false
	if car.unload or beam(game,car.dock) or (riders.is_empty() and not call):
		car.ready=-1.
		return
	if car.ready<0.: car.ready=s.elapsed
	if s.elapsed-car.ready<(.55 if occupied else .18): return
	car.riders=riders; car.depart=s.elapsed
	for id in riders:
		var p=game.players[id]
		p.safe_until=maxf(p.safe_until,s.elapsed+STOP+.94)
		p.task_hold=false; p.hold_progress=0.; p.task_target=""
		p.position_revision+=1
	game.broadcast_sound("lift_seal",cabin.position+Vector3.UP*1.6)

func display(game):
	var s=game.state
	if not s.has("shafts"):
		if clock!=-INF: present(parked(),.0); clock=-INF
		return
	var car=s.shafts[car_id]
	if car.depart>=0.:
		game.world.imprint.play(game,car.depart+CLOSE,"lift_drive",cabin.position+Vector3.UP*1.29,-10.)
		game.world.imprint.play(game,car.depart+ARRIVE,"case_clasp",cabin.position+Vector3.UP*1.55,-8.)
	if clock!=s.elapsed:
		clock=s.elapsed
		present(car,clock)
