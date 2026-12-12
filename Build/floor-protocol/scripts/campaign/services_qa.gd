extends "res://scripts/campaign/home_upgrade_qa.gd"
func walk(to: Vector3,label: String):
	var end=c.ORIGIN+to; var network_ok=true; var reported=false
	for i in 12:
		await get_tree().physics_frame
		p.velocity=Vector3(0,-.5,0); p.move_and_slide()
	p.motion_guard.air_since=-1
	for frame in range(650):
		await get_tree().physics_frame
		var d=end-p.position; d.y=0
		if d.length()<.12: break
		var dt=p.get_physics_process_delta_time(); var before=p.position
		p.velocity=d.normalized()*minf(2.5,d.length()/dt); p.velocity.y=-.5 if p.is_on_floor() else -4.5
		p.try_step(dt); p.move_and_slide()
		if frame%6==0 and not p.motion_guard.accept(p,before,p.position,dt,5.6,float(frame)*dt):
			network_ok=false
			if not reported:
				reported=true; print("GUARD_DIAG ",label," from=",before-c.ORIGIN," to=",p.position-c.ORIGIN," supported=",p.motion_guard.supported(p,before),"/",p.motion_guard.supported(p,p.position))
				for hit in p.get_world_3d().direct_space_state.intersect_shape(p.motion_guard.query(p.position),16): print("OVERLAP ",hit.collider.get_path())
				var q=p.motion_guard.query(before); q.motion=p.position-before; print("SWEEP ",p.get_world_3d().direct_space_state.cast_motion(q))
				var ray=PhysicsRayQueryParameters3D.create(p.position+Vector3(0,.08,0),p.position-Vector3(0,.14,0),9); var rh=p.get_world_3d().direct_space_state.intersect_ray(ray); print("SUPPORT_RAY ",rh)
	check(Vector2(p.position.x,p.position.z).distance_to(Vector2(end.x,end.z))<.2 and absf(p.position.y-end.y)<.25,label+" capsule reaches destination "+str(p.position-c.ORIGIN))
	check(network_ok,label+" server validates collision movement")
func run():
	output="res://qa/v088-services"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-services-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true; p.camera.cull_mask=1048571
	await settle()
	var district=c.map.get_node("District")
	for key in ["LaundryService","NeighborhoodDiner","GasStation","TrailerHomeA","TrailerHomeB"]:
		var n=district.get_node_or_null(key); check(is_instance_valid(n),"authored building "+key)
		check(n.get_meta("asset_source","").begins_with("res://assets/library/services/"),key+" uses indexed pack")
	check(not district.find_children("*","Node3D",true,false).any(func(n): return str(n.get_meta("asset_key",""))=="district/brick_fence"),"all perimeter brick fences removed")
	check(c.residential_space.contains(c,c.ORIGIN+Vector3(0,-6.4,-42)),"mobile homes inside expanded district")
	p.position=c.ORIGIN+Vector3(-28,-6.4,23.5); await settle()
	for at in [Vector3(-52,-6.4,23.5),Vector3(-52,-6.4,20.5),Vector3(-52,-6.4,16),Vector3(-46,-6.4,16)]: await walk(at,"laundry task route "+str(at))
	check(c.Reach.accessible(p,c.targets.job_laundry_1),"laundry route ends at reachable washer across clear aisle")
	await shot("laundry-front",Vector3(-49,-6.4,24),Vector3(-53,-4,16))
	await shot("laundry-interior",Vector3(-52,-6.4,16),Vector3(-55,-4.8,10))
	p.position=c.ORIGIN+Vector3(57,-6.4,20.5); await settle(); await walk(Vector3(57,-6.4,10),"walk from sidewalk into gas canopy")
	await shot("gas-front",Vector3(40,-6.4,23),Vector3(58,-1,0))
	p.position=c.ORIGIN+Vector3(55.2,-6.4,-12); await settle(); await walk(Vector3(55.2,-6.27,-17),"gas shop entrance")
	p.position=c.ORIGIN+Vector3(-43,-6.4,41); await settle()
	for at in [Vector3(-43,-6.4,44.3),Vector3(-45.75,-6.4,44.3),Vector3(-45.75,-6.4,47)]: await walk(at,"diner vestibule "+str(at))
	p.position=c.ORIGIN+Vector3(-4.9,-6.4,-38.5); await settle()
	for at in [Vector3(-4.9,-6.4,-41.92),Vector3(-3,-6.4,-41.92)]: await walk(at,"trailer porch entrance "+str(at))
	p.position=c.ORIGIN+Vector3(12.9,-6.4,-45.5); await settle()
	for at in [Vector3(12.9,-6.4,-42.08),Vector3(11,-6.4,-42.08)]: await walk(at,"second trailer porch "+str(at))
	await shot("diner-front",Vector3(-37,-6.4,32),Vector3(-46,-3,47))
	await shot("trailer-court",Vector3(18,-6.4,-30),Vector3(2,-4,-42))
	# Physical geometry, not just an in-bounds coordinate, defines a safe point.
	c.paused=false
	for at in [Vector3(-71,-6.4,20),Vector3(87,-6.4,20),Vector3(12,-6.4,-55),Vector3(30,-6.4,93)]:
		p.position=c.ORIGIN+at; c.boundary.tick()
		check(c.boundary.warning.visible,"visible advance boundary warning "+str(at))
		var safe=c.boundary.nearest(p.position); check(c.residential_space.clear_position(c,safe),"nearest return anchor is supported and clear "+str(at))
		if at.x== -71: await shot("boundary-warning",at,Vector3(-40,-4,20))
		var outward=Vector3(-20,2,0) if at.x== -71 else Vector3(20,2,0) if at.x==87 else Vector3(0,2,-20) if at.z== -55 else Vector3(0,2,20)
		await shot("boundary-outward-"+str(int(at.x))+"-"+str(int(at.z)),at,at+outward)
	for at in [Vector3(-73,-6.4,20),Vector3(89,-6.4,20),Vector3(12,-6.4,-57),Vector3(30,-6.4,95)]:
		p.position=c.ORIGIN+at; var expected=c.boundary.nearest(p.position); c.boundary.tick()
		check(p.position.distance_to(expected)<.02 and p.velocity==Vector3.ZERO,"outward travel returns to nearest safe anchor "+str(at))
	c.paused=true
	var report={"checks":checks.size(),"failures":failures,"details":checks}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("SERVICES_QA ",JSON.stringify({"checks":checks.size(),"failures":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)
