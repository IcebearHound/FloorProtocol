extends SceneTree
## Launch, brake-to-reverse interlock, steering authority, drift recovery.
const Axes=preload("res://scripts/pad_motion.gd")
const Motion=preload("res://scripts/campaign/car_motion.gd")
var failures=0

func test(ok: bool,label: String):
	if not ok:
		failures+=1
		push_error(label)

func drive(m,rate: int,seconds: float,command: Vector2,sport=false,brake=false) -> Vector3:
	var where=Vector3.ZERO
	for i in roundi(rate*seconds):
		where+=m.advance(1./rate,command,sport,brake)
	return where

func lap(model: String,rate: int) -> Vector3:
	var m=Motion.new(); m.tune(model)
	var gas=Vector2(0.,1.)
	var delta=drive(m,rate,.5,Vector2.RIGHT)
	test(delta==Vector3.ZERO and m.yaw==0.,"no rotation parked: "+model)
	m.stop()
	var at=drive(m,rate,2.,gas,true)
	var peak=m.speed
	test(peak>6. and peak<m.drive.x and at.z<-6.,"launch: "+model)
	m.forced=true
	var braking=drive(m,rate,1.5,Vector2.ZERO)
	m.forced=false
	test(m.speed==0. and braking.z<0.,"brake: "+model)
	m.stop()
	drive(m,rate,1.,gas)
	var target=m.speed
	m.stop()
	drive(m,rate,1.,gas,true)
	test(m.speed>target*1.1,"sport delivers more power at city speed: "+model)
	m.stop()
	drive(m,rate,1.,gas*.18)
	test(m.speed>0. and m.speed<target*.44,"shallow trigger for parking: "+model)
	m.stop(); m.mass=1.176
	drive(m,rate,1.,gas)
	test(m.speed>0. and m.speed<target*.92,"passengers affect launch: "+model)
	m.stop(); m.mass=1.
	var dry=m.grip_limit()
	m.speed=10.
	var brakes=-drive(m,rate,.6,-gas).z
	m.stop(); m.speed=10.; m.wet=1.
	var rain=-drive(m,rate,.6,-gas).z
	test(rain>brakes*1.07 and m.grip_limit()<dry,"wet street increases stopping distance: "+model)
	m.stop(); m.wet=0.
	drive(m,rate,1.,gas)
	var coast=drive(m,rate,.5,Vector2.ZERO)
	var trail=m.speed
	m.stop()
	drive(m,rate,1.,gas)
	var foot=drive(m,rate,.5,-gas)
	test(coast.z<foot.z and trail>0. and m.speed>=0.,"S stops before reversing: "+model)
	drive(m,rate,1.,-gas)
	test(m.speed<0. and m.speed>=-4.91,"held reverse: "+model)
	m.stop(); m.yaw=0.
	drive(m,rate,1.,Vector2.ONE,true)
	test(m.yaw<-.095,"right lock under throttle: "+model)
	m.stop(); m.yaw=0.
	drive(m,rate,6.,gas,true)
	var sprint=m.speed
	test(m.gear>=3 and sprint>m.drive.x*.70 and sprint<=m.drive.x,"sport gears: "+model)
	var drift=drive(m,rate,.5,Vector2.ONE,true,true)
	var slip=m.skid
	test(absf(m.rack)<=.637 and m.yaw<0. and drift.x>0. and m.skid>.33,"controlled rear slip: "+model)
	drive(m,rate,.25,Vector2.LEFT)
	drive(m,rate,1.,Vector2.ZERO)
	test(absf(m.tilt)<.02 and absf(m.turn.rate)<.05,"straight recovery: "+model)
	m.stop(); m.yaw=0.
	drive(m,rate,2.,gas,true)
	drive(m,rate,1.5,Vector2.ZERO,false,true)
	test(m.speed==0. and m.drift==0. and m.yaw==0.,"hands-off handbrake stop: "+model)
	if rate==60:
		print("CAR ",model," 1s %.2f m/s, 2s %.2f m/s, 6s %.2f m/s, brake %.2f m, skid %.2f"%[target,peak,sprint,-braking.z,slip])
	return Vector3(peak,braking.z,sprint)

func triggers():
	var state={}
	Axes.active=true
	Axes.stride=Vector2(.5,-.86)
	Axes.pedals=Vector2.RIGHT
	for i in 12: test(Axes.car_axis(state,0.,1./60.).y==0.,"mounting RT cannot launch")
	Axes.pedals=Vector2.ZERO
	for i in 4: test(Axes.car_axis(state,0.,1./60.).y==0.,"steering without pedal is neutral")
	Axes.pedals=Vector2(.34,0.)
	var creep=Axes.car_axis(state,0.,1./60.)
	test(creep.x>0. and creep.x<.5 and is_equal_approx(creep.y,.34),"independent throttle and shaped steering")
	Axes.pedals=Vector2.ONE
	for v in [-3.,0.,5.]:
		test(Axes.car_axis(state,v,1./60.).y==-signf(v),"pedal overlap always slows: "+str(v))
	state.neutral=0.
	test(Axes.car_axis(state,0.,1./60.).y==0. and state.neutral==0.,"re-arm after phone requires both triggers up")
	Axes.clear(); Axes.active=false

func _initialize():
	triggers()
	for model in Motion.Cars.MODELS:
		var a=lap(model,60)
		for rate in [30,120]:
			var other=lap(model,rate)
			test(a.distance_to(other)<.64,"frame dependence %s at %sHz: %s vs %s"%[model,rate,a,other])
	print("HANDLING failed ",failures)
	quit(int(failures!=0))
