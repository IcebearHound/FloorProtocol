extends "./qa_stair_constraints.gd"
## Same-position differential checks plus the normal stair, landing and
## authoritative packet suite. Run with FLOOR_PROTOCOL_QA_DIR set.

class Probe extends "res://scripts/player_motion_guard.gd":
	var count=0
	var changed=0
	var prior_us=0
	var actual_us=0
	var rejected=0

	func prior(p,at: Vector3) -> bool:
		var pose=p.global_transform; pose.origin=at
		var hit=KinematicCollision3D.new()
		if p.test_move(pose,Vector3.DOWN*.14,hit) and walkable_contact(p,at,hit): return true
		var ground=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.05,at-Vector3.UP*.14,9))
		return not ground.is_empty() and ground.normal.y>.65

	func supported(p,at: Vector3) -> bool:
		# Alternate order to avoid systematically giving one probe a warm cache.
		count+=1
		var start=Time.get_ticks_usec()
		var ref: bool
		var result: bool
		if count%2:
			ref=prior(p,at)
			var mid=Time.get_ticks_usec()
			result=super.supported(p,at)
			prior_us+=mid-start; actual_us+=Time.get_ticks_usec()-mid
		else:
			result=super.supported(p,at)
			var mid=Time.get_ticks_usec()
			ref=prior(p,at)
			actual_us+=mid-start; prior_us+=Time.get_ticks_usec()-mid
		if result!=ref: changed+=1
		if not result: rejected+=1
		return result

	func report() -> Dictionary:
		return {"queries":count,"changed":changed,"rejected":rejected,"prior_us":prior_us,"actual_us":actual_us}

func edges(body: CharacterBody3D,label: String):
	var probe=Probe.new()
	var initial=body.global_transform
	var floor_before=body.is_on_floor()
	var contacts=body.get_slide_collision_count()
	var velocity=body.velocity
	var rim=0; var tread=0
	# 30 cm riser, 10 m lip and both sides of the open leaf. Include
	# unsupported centers that can still rest on the curved capsule bottom.
	for i in range(-40,41):
		for dy in [-.026,.002,.08,.19]:
			var x=i*.01
			var ledge=Vector3(10+x,dy,2)
			if probe.supported(body,ledge) and x>.01: rim+=1
			var nosing=Vector3(0,.3+dy,x)
			if probe.supported(body,nosing) and x>.01: tread+=1
			probe.supported(body,Vector3(5+x,dy,3))
	check(rim>0 and tread>0,label+": capsule still supports overhanging step and drop edges")
	check(not probe.supported(body,Vector3(10.6,0,2)),label+": unsupported beyond lip")
	check(probe.supported(body,Vector3(5.32,0,3)),label+": grounded while leaving leaf")
	check(body.global_transform==initial and body.is_on_floor()==floor_before and body.velocity==velocity and body.get_slide_collision_count()==contacts,label+": queries leave motion and contacts untouched")
	check(probe.changed==0 and probe.rejected>0,label+": matching support at every sample")
	var row=probe.report()
	row.label=label; row.ledge=rim; row.nosing=tread
	samples.append(row)
	print("SUPPORT_EDGES ",JSON.stringify(row))

func run():
	if OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): quit(2); return
	root.unfocusable=true
	await setup()
	box("FirstTread",Vector3(3,.3,1),Vector3(0,.15,-.5))
	box("Leaf",Vector3(.05,2,1),Vector3(5,1,3))
	box("Landing",Vector3(2,.2,2),Vector3(12,-.1,2))
	var visitor=CharacterBody3D.new()
	visitor.collision_layer=2; visitor.collision_mask=9; fixtures.add_child(visitor)
	visitor.position=Vector3(5.32,-.026,3)
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.26; shape.shape.height=1.68; shape.position.y=.87
	visitor.add_child(shape)
	await physics_frame
	edges(p,"player")
	edges(visitor,"visitor")
	var probe=Probe.new()
	var at=Vector3(12,0,2)
	check(probe.supported(visitor,at),"live landing supports the visitor")
	fixtures.get_node("Landing").collision_layer=0
	await physics_frame
	check(not probe.supported(visitor,at) and not probe.changed,"no stale support after the landing disappears")
	# A travelling jump crosses the height of a plausible step. A clear
	# airborne sample is not a tread: the following samples must still fly.
	for speed in [2.85,5.0]:
		await setup()
		fixtures.position=Vector3(3000,3.8,0)
		await physics_frame
		var jump=await traverse("moving jump "+str(speed),1.1,speed,true)
		check(jump.grounded and jump.rise>1.2 and jump.rejected==0,"moving jump survives authority at "+str(speed))
	var space=preload("res://scripts/campaign/residential_space.gd").new()
	var apex=Vector3.UP*(samples.back().rise+.08)
	for kind in ["intake","home"]:
		var flat={"map_kind":kind,"map":fixtures,"ORIGIN":Vector3.ZERO}
		check(space.contains(flat,apex) and not space.contains(flat,Vector3.UP*2.),kind+": flat bounds admit a real jump, not a flight")
	print("MOVING_JUMP checks=",checks.size()," failures=",failures.size())
	await super.run()
