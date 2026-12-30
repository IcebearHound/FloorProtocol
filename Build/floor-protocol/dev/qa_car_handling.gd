extends SceneTree
## Launch, brake-to-reverse interlock, steering authority, drift recovery.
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
	test(m.yaw<0. and drift.x>0. and m.skid>.33,"controlled rear slip: "+model)
	drive(m,rate,.25,Vector2.LEFT)
	drive(m,rate,1.,Vector2.ZERO)
	test(absf(m.tilt)<.02 and absf(m.turn.rate)<.05,"straight recovery: "+model)
	if rate==60:
		print("CAR ",model," 1s %.2f m/s, 2s %.2f m/s, 6s %.2f m/s, brake %.2f m, skid %.2f"%[target,peak,sprint,-braking.z,slip])
	return Vector3(peak,braking.z,sprint)

func _initialize():
	for model in Motion.Cars.MODELS:
		var a=lap(model,60)
		for rate in [30,120]:
			var other=lap(model,rate)
			test(a.distance_to(other)<.64,"frame dependence %s at %sHz: %s vs %s"%[model,rate,a,other])
	print("HANDLING failed ",failures)
	quit(int(failures!=0))
