extends SceneTree
var checks=[]
var failures=[]
var samples=[]
var p
var fixtures: Node3D
var rate=60
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label})
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func box(label: String,size: Vector3,at: Vector3,angle=0.0):
	var body=StaticBody3D.new(); body.name=label; fixtures.add_child(body)
	body.position=at; body.rotation.x=angle; body.collision_layer=1
	var collision=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=size
	collision.shape=shape; body.add_child(collision)
func setup():
	if is_instance_valid(fixtures): fixtures.free()
	fixtures=Node3D.new(); root.add_child(fixtures)
	box("Floor",Vector3(20,.2,20),Vector3(0,-.1,0))
	p=load("res://scripts/player.gd").new(); fixtures.add_child(p)
	p.set_process(false); p.set_physics_process(false); p.set_process_unhandled_input(false)
	p.collision_layer=2; p.collision_mask=9; p.floor_snap_length=.3
	var collision=CollisionShape3D.new(); var shape=CapsuleShape3D.new()
	shape.radius=.27; shape.height=1.72; collision.shape=shape; collision.position.y=.88; p.add_child(collision)
	p.position=Vector3(0,.03,2)
	await physics_frame
	for tick in 12:
		p.step_vertical(1.0/rate,true,false); p.move_with_steps(1.0/rate); await physics_frame
func traverse(label: String,seconds: float,speed: float,jump=false) -> Dictionary:
	var guard=preload("res://scripts/player_motion_guard.gd").new()
	var max_y=p.position.y; var max_speed=0.0; var rejected=0; var start=p.position; var angle=p.floor_max_angle
	for tick in int(rate*seconds):
		var before=p.global_position
		p.velocity.x=0; p.velocity.z=-speed
		p.step_vertical(1.0/rate,true,jump and tick==0)
		p.move_with_steps(1.0/rate)
		var d=p.global_position-before
		max_y=maxf(max_y,p.position.y); max_speed=maxf(max_speed,Vector2(d.x,d.z).length()*rate)
		if not guard.accept(p,before,p.global_position,1.0/rate,5.6,float(tick)/rate): rejected+=1
		if p.floor_max_angle!=angle: check(false,label+": floor angle restored")
		await physics_frame
	var row={"label":label,"max_y":max_y,"rise":max_y-start.y,"max_speed":max_speed,"end":str(p.position),"rejected":rejected,"grounded":p.has_floor_support()}
	samples.append(row); print("CONSTRAINT_SAMPLE ",JSON.stringify(row))
	return row
func run():
	root.unfocusable=true
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	if not OS.get_environment("FLOOR_PROTOCOL_PHYSICS_RATE").is_empty(): rate=int(OS.get_environment("FLOOR_PROTOCOL_PHYSICS_RATE"))
	Engine.physics_ticks_per_second=rate*5; Engine.time_scale=5
	await setup()
	for i in 4: box("Step"+str(i),Vector3(3,.3*(i+1),1),Vector3(0,.15*(i+1),-.5-i))
	await physics_frame
	var stairs=await traverse("ordinary 30cm stairs",2.1,2.85)
	check(p.position.z< -3.5 and p.position.y>1.15,"stairs climb to fourth tread")
	check(stairs.max_speed<2.95 and stairs.rejected==0,"stairs retain speed and server acceptance")
	# Stop and jump while the capsule is supported by the very first nosing.
	p.position=Vector3(0,.03,.34); p.step_supported=false; p.velocity=Vector3.DOWN
	for tick in 12:
		p.step_vertical(1.0/rate,true,false); p.move_with_steps(1.0/rate); await physics_frame
	for tick in rate:
		p.velocity.z=-1.45; p.step_vertical(1.0/rate,true,false); p.move_with_steps(1.0/rate); await physics_frame
		if p.step_supported and p.step_floor_normal.y<.65: break
	check(p.step_supported and p.step_floor_normal.y<.65,"fixture reaches rounded nosing contact")
	var stopped=p.position
	var pause=await traverse("pause on nosing",.5,0)
	check(p.position.distance_to(stopped)<.005 and pause.grounded,"releasing movement on a stair does not slide")
	var nose_jump=await traverse("jump from nosing",1.3,0,true)
	check(nose_jump.rise>.65 and nose_jump.grounded and nose_jump.rejected==0,"can jump and land from stair edge")
	await setup(); box("Curb",Vector3(3,.18,3),Vector3(0,.09,-1.5)); await physics_frame
	p.position=Vector3(0,-.018,.255); p.velocity=Vector3.ZERO; p.step_supported=false
	for tick in rate:
		p.velocity.z=move_toward(p.velocity.z,-2.85,17.0/rate)
		p.step_vertical(1.0/rate,true,false); p.move_with_steps(1.0/rate); await physics_frame
	check(p.position.z<-.5 and p.position.y>.13,"accelerating from rest beside an 18cm curb climbs without a running start")
	# Match the map's open triangle-ribbon curb, including world-coordinate
	# precision and a short slow-motion step at its vertical edge.
	await setup(); fixtures.position=Vector3(3000,0,3000)
	var curb=StaticBody3D.new(); curb.name="TriangleCurb"; fixtures.add_child(curb)
	var curb_collision=CollisionShape3D.new(); var curb_shape=ConcavePolygonShape3D.new()
	var a=Vector3(-1.5,.31,0); var b=Vector3(1.5,.31,0); var d=Vector3(1.5,.31,-3); var e=Vector3(-1.5,.31,-3)
	curb_shape.set_faces(PackedVector3Array([a,d,b,a,e,d,a,b-Vector3.UP*.31,a-Vector3.UP*.31,a,b,b-Vector3.UP*.31]))
	curb_collision.shape=curb_shape; curb.add_child(curb_collision)
	p.position=Vector3(0,-.018,.272); p.step_supported=false; p.velocity=Vector3.ZERO; await physics_frame
	var triangle_curb=await traverse("slow triangle curb at district origin",2,.35)
	check(p.position.z<-.2 and p.position.y>.28 and triangle_curb.rejected==0,"slow movement climbs a 31cm triangle curb with authoritative support")
	await setup(); box("TallWall",Vector3(4,1.2,.5),Vector3(0,.6,0)); await physics_frame
	var wall=await traverse("tall wall",2,2.85)
	check(p.position.z>.48 and wall.rise<.05,"cannot walk up 1.2m wall")
	await setup(); box("SteepSlope",Vector3(3,.2,4),Vector3(0,1.81,0),deg_to_rad(65)); await physics_frame
	var slope=await traverse("65 degree slope",2,2.85)
	check(slope.rise<.38,"step solver cannot climb a continuous steep slope")
	await setup(); box("Step",Vector3(3,.3,3),Vector3(0,.15,-1.5)); box("Ceiling",Vector3(5,.2,7),Vector3(0,1.95,-.5)); await physics_frame
	var ceiling=await traverse("low ceiling",2,2.85)
	check(p.position.z>0 and ceiling.rise<.2,"insufficient headroom prevents stepping through ceiling")
	await setup()
	var jumping=await traverse("ordinary jump",1.3,0,true)
	check(jumping.rise>.65 and jumping.rise<1.4 and jumping.grounded,"normal jump rises and lands within current takeoff window")
	check(jumping.rejected==0,"normal jump passes server validation")
	var guard=preload("res://scripts/player_motion_guard.gd").new(); var at=p.position
	check(not guard.accept(p,at,at+Vector3(0,2,0),.1,5.6,1),"flight rejected")
	check(not guard.accept(p,at,at+Vector3(5,0,0),.1,5.6,1),"teleport rejected")
	guard.accept(p,at,at+Vector3(0,.6,0),.1,5.6,1)
	check(not guard.accept(p,at+Vector3(0,.6,0),at+Vector3(0,.6,0),.1,5.6,3.5),"sustained hovering rejected")
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"constraints never capture native cursor")
	FileAccess.open(output.path_join("stair-constraints.json"),FileAccess.WRITE).store_string(JSON.stringify({"rate":rate,"checks":checks,"failures":failures,"samples":samples},"\t"))
	fixtures.free(); quit(0 if failures.is_empty() else 1)
