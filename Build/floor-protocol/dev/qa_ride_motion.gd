extends SceneTree
const Motion=preload("res://scripts/campaign/ride_motion.gd")
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
var failures=0

func check(ok: bool,label: String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func simulation(hz: int,motor: bool,loaded: bool) -> float:
	var ride=Motion.new(); ride.motor=motor
	var dt=1./hz
	for i in hz*5: ride.integrate(dt,Vector2(1,1),false,false,loaded)
	check(absf(ride.tilt)<.56 and ride.cut==0.,"ordinary corners are assisted at %d Hz"%hz)
	for i in hz*2: ride.integrate(dt,Vector2(0,1),true,false,loaded)
	check(absf(ride.tilt)<.01 and ride.speed>=8.,"straight sprint is stable")
	var warning=false
	var started=-1.
	for i in hz*3:
		ride.integrate(dt,Vector2(-1,1),true,false,loaded)
		if ride.tilt<-ride.WARNING: warning=true
		if ride.cut>0.: started=(i+1)*dt; break
	check(warning and started>.75 and started<2.25,"warning before speed limiter %.2f s"%started)
	var before=ride.speed
	for i in int(hz*.45): ride.integrate(dt,Vector2(1,1),false,true,loaded)
	check(absf(ride.tilt)<.28 and before-ride.speed>=4.,"braking with countersteer restores balance")
	var distance=0.
	for i in hz*3: distance+=ride.integrate(dt,Vector2.ZERO,false,true,loaded)
	check(ride.speed==0. and absf(ride.tilt)<.001,"fully supported at rest")
	return started

func _initialize():
	var kit=load(Vehicle.kit_path()).instantiate()
	check(kit.get_node("Motorcycle/Steering/GripL")!=null and kit.get_node("Board/Right")!=null,"compiled dual saddle set")
	kit.free()
	for config in [[false,false],[true,false],[true,true]]:
		var start=simulation(30,config[0],config[1])
		for hz in [60,120]:
			check(absf(simulation(hz,config[0],config[1])-start)<.06,"comparable challenge across tick rates")
		var ride=Motion.new(); ride.motor=config[0]
		for i in 180: ride.integrate(1./60,Vector2(0,1),true,false,config[1])
		var braking=0.
		for i in 180: braking+=ride.integrate(1./60,Vector2.ZERO,false,true,config[1])
		print("BRAKING ",config," ",braking)
	var data={"day":1,"five_day":{"event":"D1-05","done":{},"history":[],"order":{"status":"paid"}}}
	check(Round.valid(data) and Round.available(data,"board") and Round.available(data,"motorcycle"),"legacy saves and chapter gating")
	check(Round.due(data,"board",4.)==899 and Round.due(data,"board",2.)==899,"fixed quote even with low funds")
	data.watch_round={"board":{"park":[2.,.01,1.,0.],"advance":1,"paid":false}}
	check(Round.valid(data) and Round.payout(data,"board")==239,"advance comes out of first pay")
	data.watch_round.board.park[2]=NAN
	check(not Round.valid(data),"reject invalid parked coordinates")
	for key in Round.KEYS:
		var item=Round.INFO[key]
		var route=Round.ROUTES[key]
		var origin=Vector3(3000,0,0)
		var street=Round.street_route(key+"_2",origin)
		check(street.path.size()==route.size()+1 and street.path[0]==origin+item.bay and street.path[-1]==origin+item.goal and street.title==item.to,"same road and stop for duplicate "+key)
		var first=Round.guide(key,item.bay).offset
		check(first.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,Round.YAW))>.9,"guidance starts along the exit, not through the garage")
		for i in route.size()-1:
			var at=Vector3(route[i].x,.15,route[i].y)
			var turn=Round.guide(key,at)
			check(turn.text==Round.TURNS[key][i+1] and turn.offset.length()>1.,"arrow advances at "+str(at))
			var aim=street.path[turn.index]-origin
			check(Vector2(aim.x,aim.z).distance_to(route[i+1])<.001,"AR advances to the next street without resetting the path")
		check(Round.guide(key,item.goal).offset.length()<.01,"guidance ends at the receipt stop")
	quit(1 if failures else 0)
