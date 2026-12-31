extends "res://dev/qa_ride_contacts.gd"
## Real swept bodies and tyre contacts, at the actual chapter's world
## coordinates. The parked door, curb, wall and walker have no save data.
const Car=preload("res://scripts/campaign/street_car.gd")
const Cars=Car.Cars
const PAVING=.155
const CAP=.251623

func wall(v,hz: int,backing: bool):
	var sign_x=-1. if backing else 1.
	var yaw=-sign_x*PI*.5
	var overhang=v.spec.size.z*.5-sign_x*v.spec.hull.y
	var start=ORIGIN+LANE+Vector3(-overhang-.09,.004,0.)
	v.relocate(Transform3D(Basis(Vector3.UP,yaw),start))
	v.motion.speed=-4.9 if backing else v.spec.drive.x
	var hits=0
	var step_m=0.
	var nearest=-INF
	var impact_at=Vector3.INF
	for i in hz:
		v.command(Vector2(0.,sign_x),true,false)
		var hit=v.advance(road,1./hz)
		if hit>0.:
			hits+=1; impact_at=v.frame.origin
			step_m=v.meters
		var panel=(v.frame*v.footprint).end.x
		nearest=maxf(nearest,panel-ORIGIN.x)
		if hits>0 and v.rebound_left<=0.: break
	var kick=impact_at.x-v.frame.origin.x
	check(hits==1 and not v.clean and nearest<.002 and kick>.04 and kick<=.431 and v.meters==step_m and not v.rolling(),
		"%s wall %d Hz reverse=%s hits=%d front=%.3f recoil=%.3f"%[v.code,hz,backing,hits,nearest,kick])
	var stopped=v.frame.origin
	drive(v,Vector2(0.,-sign_x),hz,hz)
	check(stopped.x-v.frame.origin.x>.9 and v.meters>step_m,"can retreat after contact: "+v.code)

func scrape(v):
	v.relocate(Transform3D(Basis(Vector3.UP,-.13),ORIGIN+LANE+Vector3(-1.59,.004,6.)))
	v.motion.speed=9.
	var start=v.frame.origin
	var nearest=-INF
	for i in 47:
		drive(v,Vector2.ZERO,1)
		nearest=maxf(nearest,(v.frame*v.footprint).end.x-ORIGIN.x)
	var along=start.z-v.frame.origin.z
	check(along>4.6 and nearest<.002 and v.clean and v.motion.speed>3.,
		"%s glance along %.3f clearance %.3f speed %.2f"%[v.code,along,-nearest,v.motion.speed])

func curb(v):
	var at=ORIGIN+LANE+Vector3(-8.,.004,7.)
	v.relocate(Transform3D(Basis.IDENTITY,at))
	v.begin(0,at+Vector3.LEFT*1.64)
	v.door_tick(.327)
	drive(v,Vector2(0.,1.),9)
	check(v.frame.origin==at and not v.ready_to_move() and v.locked and v.door_state.DoorL>.65,"brake while door is open: "+v.code)
	v.door_tick(1.4)
	v.motion.speed=5.
	var peak=0.
	for i in 124:
		drive(v,Vector2(0.,.33),1)
		peak=maxf(peak,absf(v.shocks.x))
		if at.z-v.frame.origin.z>9.: break
	check(at.z-v.frame.origin.z>8. and v.clean and peak>.014 and peak<.06 and absf(v.frame.origin.y-.004)<.003,
		"%s left-wheel curb peak compression %.3f end %s"%[v.code,peak,v.frame.origin-ORIGIN-LANE])
	for i in 100:
		drive(v,Vector2(0.,.48),1)
		if v.bump>0.: break
	check(v.bump>0. and (v.frame*v.footprint).position.z>=ORIGIN.z+LANE.z-6.14,"walker blocks front bumper: "+v.code)

func planter_lane():
	# Three wheels start high. The right rear drops onto paving while
	# the opposite diagonal stays up on the concrete.
	fixture(Vector3(8.,PAVING*.5,0.),Vector3(9.,PAVING,27.))
	var y=PAVING+CAP*.5
	fixture(Vector3(8.8,y,7.25),Vector3(.8,CAP,2.5))
	fixture(Vector3(7.2,y,10.6),Vector3(.8,CAP,2.8))
	fixture(Vector3(8.8,y,10.9),Vector3(.8,CAP,2.))
	# Two separate sloping soil bodies reach the bumpers before the tyres.
	var ground=Node3D.new(); ground.name="Ground"; map.add_child(ground)
	var garden=Node3D.new(); garden.name="GardenLandscape"; ground.add_child(garden)
	for side in [-1,1]:
		var bed=MeshInstance3D.new(); bed.name="PlantedTerrain_%02d"%(side+1); garden.add_child(bed)
		var bank=fixture(Vector3(8.,.575,3.23*side),Vector3(8.,.14,3.))
		bank.rotation.x=-side*.21
		bank.reparent(bed)
		fixture(Vector3(8.,y,1.83*side),Vector3(8.,CAP,.14))
	var pole=fixture(Vector3(10.5,1.5,-2.15),Vector3(.24,2.7,.24))
	pole.reparent(garden)

func straddle(v,hz: int):
	var at=ORIGIN+LANE+Vector3(8.,PAVING+.004,9.)
	v.relocate(Transform3D(Basis.IDENTITY,at))
	for i in hz*2:
		drive(v,Vector2(0.,1.),1,hz)
		if at.z-v.frame.origin.z>.78 or v.bump>0.: break
	check(at.z-v.frame.origin.z>.78 and absf(v.frame.origin.y-at.y-CAP*.5)<.004 and v.clean and v.bump==0.,
		"%s diagonal curb descent %d Hz: %s"%[v.code,hz,v.frame.origin-at])
	at.z=ORIGIN.z+LANE.z
	for direction in [-1,1]:
		v.relocate(Transform3D(Basis(Vector3.UP,.245),at))
		for i in hz*2:
			drive(v,Vector2(0.,direction),1,hz)
			if absf(v.frame.origin.z-at.z)>1.2 or v.bump>0.: break
		check((at.z-v.frame.origin.z)*direction>1.2 and v.frame.origin.y>at.y+.095 and v.clean and v.bump==0.,
			"%s leaves opposing banks %d Hz direction=%d: %s"%[v.code,hz,direction,v.frame.origin-at])

func run():
	root.add_child(game)
	map=Node3D.new(); map.position=ORIGIN; game.add_child(map)
	var district=Node3D.new(); district.name="District"; map.add_child(district)
	district.set_meta("street_bounds",AABB(Vector3(-120,-3,-120),Vector3(240,12,240)))
	map.set_meta("layout_revision","huaiyin-v6")
	var c={"game":game,"map":map,"map_kind":"home","ORIGIN":ORIGIN,"residential_space":preload("res://scripts/campaign/residential_space.gd").new()}
	planter_lane()
	road.setup(c)
	fixture(Vector3(0,-.1,0),Vector3(30,.2,28))
	fixture(Vector3(.022,1.,0),Vector3(.044,2,23))
	fixture(Vector3(-8.82,.071,2.2),Vector3(.885,.142,1.87))
	fixture(Vector3(-8.,.86,-6.4),Vector3.ZERO,true)
	await physics_frame
	check(Cars.keys().has("elva"),"base game car present")
	# Exercise the convertible's actual wheelbase even without its optional art.
	var at=ORIGIN+LANE+Vector3(8.,PAVING+.004,0.)
	var model="spagattialfresco"
	check(road.automobile(model,at,.245,road.except(null)).origin.is_finite(),"both bumpers over soil, tyres on paving")
	check(not road.automobile(model,at+Vector3.RIGHT*2.5,0.,road.except(null)).origin.is_finite(),"lamp on the same bank still blocks")
	for key in Cars.keys():
		var v=Car.new()
		v.build(c,key,Transform3D(Basis.IDENTITY,ORIGIN+LANE),load(Cars.path_for(key)).instantiate())
		v.seats[0]=1; v.phases[0]=1.
		for hz in [30,60,120]:
			wall(v,hz,false); wall(v,hz,true)
			straddle(v,hz)
		scrape(v)
		curb(v)
		v.body.free()
	map.free(); game.free()
	print("CAR CONTACTS ",checks," checks ",failures," failures")
	quit(int(failures!=0))
