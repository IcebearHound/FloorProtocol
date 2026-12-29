extends SceneTree
## Real paving, concrete caps and planted soil at the chapter's world offset.
## Place the other fixtures away from the garden, not in the player's save.
const Road=preload("res://scripts/campaign/ride_space.gd")
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const ORIGIN=Vector3(3000,0,0)
const LANE=Vector3(0,0,75)
class Game extends Node3D:
	var players={}

var game=Game.new()
var road=Road.new()
var map: Node3D
var failures=0
var checks=0

func _initialize(): run.call_deferred()

func check(ok: bool,what: String):
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func fixture(at: Vector3,size: Vector3,person=false) -> PhysicsBody3D:
	var body=CharacterBody3D.new() if person else StaticBody3D.new()
	var shape=CollisionShape3D.new()
	if person:
		body.collision_layer=2
		shape.shape=CapsuleShape3D.new()
		shape.shape.radius=.27; shape.shape.height=1.72
	else:
		shape.shape=BoxShape3D.new(); shape.shape.size=size
	body.add_child(shape); map.add_child(body); body.position=LANE+at
	return body

func drive(v,axis: Vector2,ticks: int,hz=60):
	for i in ticks:
		v.command(axis,false,false)
		v.advance(road,1./hz)
		v.display(false)

func cross_banks(v,hz: int,reverse: bool,z=12.):
	var from=Vector3(-13.24,.159,z)
	var yaw=PI*.5 if reverse else -PI*.5
	v.relocate(Transform3D(Basis(Vector3.UP,yaw),ORIGIN+from))
	var peak=0.
	var minimum=INF
	for i in hz*3:
		drive(v,Vector2(0,-1 if reverse else 1),1,hz)
		var at=v.frame.origin-ORIGIN
		peak=maxf(peak,at.y)
		if at.x>=-12.7: minimum=minf(minimum,absf(v.motion.speed))
		if at.x>=-7.44 or v.bump>0.: break
	var end=v.frame.origin-ORIGIN
	check(end.x>=-7.44 and absf(end.y-.159)<.005 and peak>.33 and v.clean and v.bump==0. and minimum>1.,
		"%s garden both curbs %d Hz reverse=%s peak=%.3f end=%s min=%.2f"%[v.key,hz,reverse,peak,end,minimum])

func rebound(v,speed: float,hz: int) -> float:
	var nose=1.15 if v.motor else .29
	var start=ORIGIN+LANE+Vector3(-nose-.06,.004,0)
	v.relocate(Transform3D(Basis(Vector3.UP,-signf(speed)*PI*.5),start))
	v.motion.speed=speed
	var hit=0.
	for i in hz:
		v.command(Vector2(0,signf(speed)),false,false)
		hit=v.advance(road,1./hz)
		if v.bump>0.: break
	var stop=v.frame.origin
	var before=v.meters
	for i in ceili(hz*v.REBOUND_TIME)+1:
		v.command(Vector2.ZERO,false,true)
		v.advance(road,1./hz)
	var shift=stop.x-v.frame.origin.x
	check(hit>0. and shift>0. and shift<=.401 and not v.rolling() and v.meters==before,"%s kick %.3f m at %.1f m/s, %d Hz, no odometer credit"%[v.key,shift,hit,hz])
	return shift

func contacts(v):
	var at=ORIGIN+LANE+Vector3.UP*.004
	var nose=1.13 if v.motor else .28
	var slow=rebound(v,3.,60)
	var fast=rebound(v,8.,60)
	check(fast>slow and rebound(v,-2.4,60)<slow,"speed-scaled response in both directions")
	for hz in [30,120]:
		check(absf(rebound(v,8.,hz)-fast)<.01,"consistent rebound at %d Hz"%hz)
	var hits=0
	for i in 120:
		v.command(Vector2(0,1),false,false)
		if v.advance(road,1./60.)>0.: hits+=1
	check(hits==0 and v.motion.speed==0.,"holding throttle against the wall does not chain impacts")
	# The return sweep must stop short of another wall in a narrow gap.
	var rear=fixture(Vector3(-2.*(1.15 if v.motor else .29)-.19,1.,0),Vector3(.04,2.,2.))
	await physics_frame
	check(rebound(v,8.,60)<.12,"second wall limits recoil without a second impact")
	rear.free()
	# Keep the approach oblique: a running scrape should retain progress,
	# not kill all speed and award a crash on the first wing mirror.
	v.relocate(Transform3D(Basis(Vector3.UP,-.28),at+Vector3.LEFT*1.1))
	var initial_roll=v.motion.roll
	drive(v,Vector2(0,1),82)
	var end=v.frame.origin-at
	check(end.z< -3.9 and end.x<-.29 and v.motion.speed>3. and v.clean and v.bump==0.,
		"%s glancing wall follows tangent, end=%s v=%.2f"%[v.key,end,v.motion.speed])
	var roll=fposmod(v.motion.roll-initial_roll,TAU*10.56)
	check(absf(v.meters-roll)<.01 and v.meters< -end.z+.42,"distance and wheels only count travel")
	v.relocate(Transform3D(Basis(Vector3.UP,-PI*.5),at+Vector3.LEFT*2.5))
	v.motion.speed=v.motion.SPRINT[int(v.motor)]
	v.command(Vector2(0,1),true,false); v.advance(road,.32)
	var stop=v.frame.origin
	check(stop.x<=at.x-nose and stop.x>at.x-nose-.45 and v.motion.speed==0. and not v.clean and v.bump>0.,"%s cannot boost through thin wall"%v.key)
	drive(v,Vector2(0,-1),31)
	check(v.frame.origin.x<stop.x-.65,"reverse immediately after impact")
	var flush=at+Vector3.LEFT*(1.158 if v.motor else .298)
	v.relocate(Transform3D(Basis(Vector3.UP,-PI*.5),flush))
	drive(v,Vector2(1,0),44)
	var drift=v.frame.origin.distance_to(flush)
	check(absf(angle_difference(-PI*.5,v.motion.yaw))>.5 and v.meters==0. and drift<.31 and v.frame.origin.x<=flush.x,
		"%s turns away from flush wall without free mileage: %.3f m"%[v.key,drift])
	v.relocate(Transform3D(Basis.IDENTITY,at+Vector3.LEFT*6.))
	var person=fixture(Vector3(-6,.87,-nose-.12),Vector3.ZERO,true)
	await physics_frame
	drive(v,Vector2(0,1),8)
	check(v.frame.origin.z>=at.z-.001,"intruding pedestrian cannot be driven through")
	drive(v,Vector2(0,-1),37)
	check(v.frame.origin.z>at.z+.95,"%s can reverse away from existing pedestrian overlap"%v.key)
	person.free()
	v.relocate(Transform3D(Basis.IDENTITY,at+Vector3.LEFT*6.))
	person=fixture(Vector3(-6,.87,-3.),Vector3.ZERO,true)
	await physics_frame
	drive(v,Vector2(0,1),74)
	check(v.frame.origin.z>=at.z-3.+nose+.24 and v.motion.speed==0.,"person in path still blocks")
	person.free()
	v.relocate(Transform3D(Basis.IDENTITY,at+Vector3.LEFT*6.+Vector3.FORWARD*8.))
	drive(v,Vector2(0,1),90)
	check(v.frame.origin.z>=at.z-12. and v.motion.speed==0. and v.rebound_left==0.,"no unsupported drop or phantom wall kick")
	if v.motor:
		drive(v,Vector2(1,0),45)
		check(absf(v.motion.yaw)>.36 and v.motion.speed==0.,"walk handlebars around at rest")
		drive(v,Vector2(0,-1),36)
		check(v.frame.origin.z>at.z-11.,"steer away from the edge")

func run():
	root.add_child(game)
	map=load("res://scenes/neighborhood/courtyard_garden.scn").instantiate()
	map.position=ORIGIN; game.add_child(map)
	var district=Node3D.new(); district.name="District"; map.add_child(district)
	district.set_meta("street_bounds",AABB(Vector3(-120,-3,-120),Vector3(240,12,240)))
	map.set_meta("layout_revision","huaiyin-v6")
	var c={"game":game,"map":map,"map_kind":"home","ORIGIN":ORIGIN,"residential_space":preload("res://scripts/campaign/residential_space.gd").new()}
	road.setup(c)
	fixture(Vector3(0,-.1,0),Vector3(25,.2,24))
	fixture(Vector3(.022,1.,0),Vector3(.044,2,23))
	await physics_frame
	for key in ["board","motorcycle"]:
		var v=Vehicle.new()
		var kit=load(Vehicle.kit_path()).instantiate()
		v.build(c,key,Transform3D(Basis.IDENTITY,ORIGIN+LANE),kit)
		kit.free(); v.seats[0]=1
		for hz in [30,60,120]:
			cross_banks(v,hz,false)
			cross_banks(v,hz,true)
		cross_banks(v,60,false,19.)
		cross_banks(v,60,true,19.)
		v.relocate(Transform3D(Basis(Vector3.UP,-PI*.5),ORIGIN+Vector3(-13.24,.159,22)))
		drive(v,Vector2(0,1),80)
		check(v.frame.origin.x<ORIGIN.x-10.5 and v.bump>0.,"lamp post on the same bank still blocks")
		var bank=Vector3(-21.6,1.1444,37.2)
		var high=road.candidate(v.motor,ORIGIN+bank,0.,road.except(v))
		if high.origin.is_finite():
			var park=Road.Round.parking(high.origin-ORIGIN,0.)
			var data={"watch_round":{v.key:{"park":park,"paid":true,"advance":0}}}
			var restored=road.restore(v.key,park)
			check(Road.Round.valid(data) and restored.origin.distance_to(high.origin)<.005,"save and restore on highest planted bank")
		else: check(false,"highest planted bank supports tyres")
		await contacts(v)
		v.body.free()
	game.free()
	print("RIDE_CONTACTS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
