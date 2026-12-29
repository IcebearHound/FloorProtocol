extends SceneTree
const Motion=preload("res://scripts/campaign/ride_motion.gd")
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
var failures=0

func check(ok: bool,label: String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func handling(hz: int,motor: bool,loaded: bool) -> Vector3:
	var ride=Motion.new(); ride.motor=motor
	var dt=1./hz
	var gas=Vector2(0,1)
	for i in int(hz*.1): ride.integrate(dt,gas,true,false,loaded)
	var pickup=ride.speed
	for i in int(hz*.1): ride.integrate(dt,gas,true,false,loaded)
	check(pickup>0. and ride.speed>2.*pickup,"immediate take-up, stronger second tenth at %d Hz"%hz)
	for i in hz*3: ride.integrate(dt,gas,true,false,loaded)
	var peak=ride.speed
	var penalty=.8 if loaded else 0.
	check(is_equal_approx(peak,Motion.SPRINT[int(motor)]-penalty),"unchanged boost limit")
	ride.integrate(dt,gas,false,false,loaded)
	check(not ride.brake and ride.speed<peak and ride.speed>peak-.25,"releasing boost rolls down, not a brake or a speed cut")
	for i in hz*2: ride.integrate(dt,gas,false,false,loaded)
	check(is_equal_approx(ride.speed,Motion.CRUISE[int(motor)]-penalty),"settles at cruise")
	# Use the same entry speed, not different cruise limits, to compare inertia.
	var travel=Vector2.ZERO
	for mode in 2:
		ride.stop(); ride.speed=5.
		for i in hz*3: travel[mode]+=ride.integrate(dt,Vector2.ZERO,false,mode==1,loaded)
		check(ride.speed==0. and ride.acceleration==0.,"stops without creep")
	check(travel.x>1.8*travel.y,"coast %.2f m versus brake %.2f m"%[travel.x,travel.y])
	ride.speed=3.
	var stopped=false
	for i in hz:
		ride.integrate(dt,-gas,false,false,loaded)
		if ride.speed==0. and ride.brake: stopped=true
		if ride.speed<0.: break
	check(stopped and ride.speed<0.,"reverse must pass through a braked stop")
	ride.stop()
	for i in int(hz*.1): ride.integrate(dt,gas,true,false,loaded)
	check(is_equal_approx(ride.speed,pickup),"no residual effort after a hard stop")
	return Vector3(pickup,travel.x,travel.y)

func corner(hz: int,motor: bool,loaded: bool) -> Vector3:
	var ride=Motion.new(); ride.motor=motor
	var dt=1./hz
	var throttle=.18
	var penalty=.8 if loaded else 0.
	ride.speed=throttle*(Motion.CRUISE[int(motor)]-penalty)
	for i in int(hz*.2): ride.integrate(dt,Vector2(1,throttle),false,false,loaded)
	var tight=-ride.yaw
	for i in int(hz*.3): ride.integrate(dt,Vector2(0,throttle),false,false,loaded)
	var slow_tail=-ride.yaw-tight
	ride.stop()
	ride.speed=Motion.SPRINT[int(motor)]-penalty
	var heading=-PI+.01
	ride.yaw=heading
	for i in int(hz*.2): ride.integrate(dt,Vector2(1,1),true,false,loaded)
	var entry=-angle_difference(heading,ride.yaw)
	for i in int(hz*.2): ride.integrate(dt,Vector2(1,1),true,false,loaded)
	heading=ride.yaw
	for i in int(hz*.3): ride.integrate(dt,Vector2(0,1),true,false,loaded)
	var tail=-angle_difference(heading,ride.yaw)
	check(entry>0. and tight>entry*2. and tail>slow_tail+.03 and tail<.28,
		"%d Hz: parking %.3f rad, fast entry %.3f, release carries %.3f"%[hz,tight,entry,tail])
	for i in int(hz*.2): ride.integrate(dt,Vector2(1,1),true,false,loaded)
	for i in int(hz*.3): ride.integrate(dt,Vector2(-1,1),true,false,loaded)
	check(ride.turn.rate>0.,"countersteer catches the fast turn")
	ride.stop(); heading=ride.yaw
	ride.integrate(dt,Vector2.ZERO,false,true,loaded)
	check(absf(angle_difference(ride.yaw,heading))<.000001 and ride.turn.rate==0.,"hard stop clears angular momentum")
	return Vector3(tight,entry,tail)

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
	var profiles=[]
	for config in [[false,false],[true,false],[true,true]]:
		var profile=handling(30,config[0],config[1])
		profiles.append(profile)
		var arc=corner(30,config[0],config[1])
		var start=simulation(30,config[0],config[1])
		for hz in [60,120]:
			check(corner(hz,config[0],config[1]).distance_to(arc)<.06,"comparable turns at %d Hz"%hz)
			check(handling(hz,config[0],config[1]).distance_to(profile)<.1,"comparable take-up and stopping distances at %d Hz"%hz)
			check(absf(simulation(hz,config[0],config[1])-start)<.06,"comparable challenge across tick rates")
		var ride=Motion.new(); ride.motor=config[0]
		for i in 180: ride.integrate(1./60,Vector2(0,1),true,false,config[1])
		var braking=0.
		for i in 180: braking+=ride.integrate(1./60,Vector2.ZERO,false,true,config[1])
		print("BRAKING ",config," ",braking)
	check(profiles[0].x>profiles[1].x and profiles[1].x>profiles[2].x,"board picks up first, passenger adds inertia")
	check(profiles[0].y<profiles[1].y and profiles[1].y<profiles[2].y,"bike rolls farther, two-up bike farthest")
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
