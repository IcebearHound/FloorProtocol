extends SceneTree
## A visitor holding a position still needs live collision and gate pressure.
var checks=0
var failures=0

class Visitor extends "res://scripts/campaign/five_day_actor.gd":
	var slides=0
	func physical_motion(delta: float):
		slides+=1
		super.physical_motion(delta)

class Planner:
	var calls=0
	var route=[]
	func waypoint(_c,_key,_start,goal):
		calls+=1
		return goal-Vector3.UP if route.is_empty() else route[0]

class World:
	var chase_lanes={}
	func enabled(): return true
	func chase_door_waypoint(_body,_waypoint): return Vector3.INF

class Gates extends "res://scripts/campaign/compound_gates.gd":
	var calls=0
	func contact(body: CharacterBody3D):
		calls+=1
		super.contact(body)

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func run():
	var room=Node3D.new(); root.add_child(room)
	var floor_body=StaticBody3D.new()
	var floor_box=CollisionShape3D.new(); floor_box.shape=BoxShape3D.new()
	floor_box.shape.size=Vector3(6,.2,6); floor_box.position.y=-.1
	floor_body.add_child(floor_box); room.add_child(floor_body)
	var body=Visitor.new(); body.can_jump=false; body.floor_snap_length=.3
	var capsule=CollisionShape3D.new(); capsule.shape=CapsuleShape3D.new()
	capsule.shape.radius=.26; capsule.shape.height=1.68; capsule.position.y=.87
	body.add_child(capsule); body.position.y=.01; room.add_child(body)
	var planner=Planner.new(); body.navigator=planner
	var c={"ORIGIN":Vector3.ZERO,"five_day":World.new(),"compound_gates":Gates.new()}
	var dt=1./Engine.physics_ticks_per_second
	await physics_frame
	body.velocity=Vector3.DOWN*4; body.move_and_slide()
	await physics_frame
	check(body.is_on_floor(),"land on the real floor")
	var start=body.global_position
	# Reject the idle shortcut deliberately; recovery must still slide each tick.
	body.floor_stop_on_slope=false
	body.hop_cooldown=1.
	for tick in 12:
		body.travel(c,body.global_position,dt)
		await physics_frame
	check(planner.calls==0,"no route back to the current position")
	check(body.slides==12 and body.is_on_floor() and body.global_position.distance_to(start)<=body.safe_margin and not body.moving,"physical support is checked every tick")
	check(c.compound_gates.calls==12 and is_equal_approx(body.hop_cooldown,1.-12*dt),"cooldown and pressure checks continue")
	var lane=body.get_instance_id()
	c.five_day.chase_lanes[lane]={"goal":body.global_position}
	body.travel(c,body.global_position,dt)
	check(planner.calls>0 and not c.five_day.chase_lanes.has(lane),"an active doorway detour is retired normally")
	await physics_frame
	planner.calls=0; planner.route=[body.global_position+Vector3.RIGHT]
	body.travel(c,body.global_position,dt)
	check(planner.calls>0 and body.moving and body.global_position.x>start.x,"finish an outstanding approach")
	await physics_frame
	planner.route.clear(); planner.calls=0
	body.travel(c,body.global_position,dt)
	check(planner.calls>0 and not body.moving,"settle the previous stride before holding")
	await physics_frame
	planner.calls=0
	body.travel(c,body.global_position+Vector3.BACK,dt)
	check(planner.calls>0 and body.moving and body.global_position.z>start.z,"resume walking as soon as the goal changes")
	await physics_frame
	body.travel(c,body.global_position,dt)
	body.floor_stop_on_slope=true
	await physics_frame
	floor_box.disabled=true
	await physics_frame
	var height=body.global_position.y
	body.travel(c,body.global_position,dt)
	check(not body.is_on_floor() and body.global_position.y<height,"a removed floor drops the visitor immediately")
	room.free()
	print("VISITOR_STOP ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
