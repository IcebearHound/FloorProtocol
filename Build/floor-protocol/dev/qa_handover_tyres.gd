extends "res://dev/qa_arc_showroom.gd"
## A camera and contact survey, not another sale. Use the staffed street,
## original bay guide, host road solution and live car builder, without an
## order, a charge or a new registration in the isolated save.
const Vehicle=preload("res://scripts/campaign/street_car.gd")
const Blue={"body":"2946c6","finish":"satin","rim":"c68e54","rim_finish":"matte"}

func survey_car(v):
	var receiver=v.visuals.get_node("TyreContacts")
	var coat=receiver.get_active_material(0)
	check(receiver.get_meta(&"optical_only",false) and receiver.mesh.get_surface_count()==1
		and receiver.mesh.get_faces().size()==6 and receiver.visibility_range_end==30.
		and coat.shader==preload("res://shaders/forecourt_contact.gdshader"),"one optical axle-plane receiver")
	var feet: Vector3=coat.get_shader_parameter("feet")
	var space=p.get_world_3d().direct_space_state
	for wheel in v.rubber:
		var axle=receiver.to_local(wheel.global_position)
		var dz=minf(absf(axle.z-feet.y),absf(axle.z-feet.z))
		var road_point=receiver.to_global(Vector3(axle.x,receiver.get_aabb().position.y,axle.z))
		var ray=PhysicsRayQueryParameters3D.create(road_point+Vector3.UP*.12,road_point-Vector3.UP*.16,9,[v.body.get_rid()])
		var hit=space.intersect_ray(ray)
		if not check(not hit.is_empty() and hit.normal.y>.98,"level support under "+str(wheel.name)): continue
		var toe=(wheel.global_transform*wheel.get_aabb()).position.y
		var gap=road_point.y-hit.position.y
		print("HANDOVER_TYRE ",wheel.name," mm toe=",(toe-hit.position.y)*1000.," shade=",gap*1000.,
			" road=",hit.collider.get_path()," position=",hit.position-c.ORIGIN)
		check(absf(wheel.global_position.y-v.spec.axles.y-hit.position.y-.004)<.002,
			"original tyre datum remains 4 mm above the road "+str(wheel.name))
		check(absf(absf(axle.x)-feet.x)<.001 and dz<.001 and absf(gap-.006)<.002,
			"stamp centred on axle and 6 mm above original grade "+str(wheel.name))

func survey_wagon(slot: Node3D):
	var car=slot.get_node("Saloon")
	if car.get_meta(&"stock","")!="bwckoerier":
		check(Vehicle.Cars.path_for("bwckoerier").is_empty(),"local parked body without optional coachwork")
		return
	var proxy=car.get_node("Distant")
	var gap=p.camera.global_position.distance_to(car.global_position)
	print("HANDOVER_WAGON distance=",gap," HLOD=",proxy.visibility_range_begin," at=",slot.global_position-c.ORIGIN)
	if hall.has_node("WestCourt"):
		check(gap<proxy.visibility_range_begin-proxy.visibility_range_begin_margin,"collection view uses the individual wheels")
		var wear=slot.get_node("WheelRun")
		check(wear.get_aabb().position.z> -4.,"rub stops on the rear court")
	var cover=car.get_node("FL").material_override
	for key in Vehicle.TYRES:
		var part=car.get_node(key)
		check(cover and cover.shader==preload("res://shaders/kerb_wheel.gdshader") and part.material_override==cover
			and part.mesh.surface_get_material(0).get_shader_parameter("atlas")==cover.get_shader_parameter("atlas")
			and part.get_node(part.visibility_parent)==proxy,"factory atlas, stamp and original HLOD "+key)
	var other=c.map.get_node("Decoration/FEATURE-2/Saloon/FL")
	check(other.mesh==car.get_node("FL").mesh and not other.material_override,"sister wagon retains the stock finish")

func route():
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	if not check(DisplayServer.get_name()!="headless" and not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(),"graphics and capture directory required"): return
	root.size=Vector2i(1440,900)
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	hall=c.map.get_node("Buildings/ArcMotors")
	var f=c.model.data.five_day
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	c.sync_state()
	await step(12)
	var guide=c.targets[Motors.BAY+"1"]
	var west=hall.has_node("WestCourt")
	var spot=guide.to_global(Vector3(-1.66 if west else -1.37,-1.,-.23))-c.ORIGIN
	var facing=-guide.global_basis.z
	var pose=c.rides.delivery_at("elva",spot,atan2(facing.x,facing.z))
	if not check(pose.origin.is_finite(),"01 free on the original paving"): return
	var v=Vehicle.new()
	v.build(c,"elva",pose,load(Vehicle.Cars.path_for("elva")).instantiate())
	c.rides.repaint(v,Blue)
	var point=hall.to_local(pose.origin)
	await pose_at(point+(Vector3(4.7,.14,-3.55) if west else Vector3(3.73,.04,4.19)),point+Vector3.UP*.83)
	await photo("tyres-delivery",true)
	survey_car(v)
	var slot=c.map.get_node("Decoration/FEATURE-4")
	survey_wagon(slot)
	# Same handover view, without the optical receiver for comparison.
	var shade=v.visuals.get_node("TyreContacts")
	shade.hide()
	await photo("tyres-unshaded",true)
	shade.show()
	await pose_at(hall.to_local(v.frame*Vector3(-2.48,.04,-1.82)),hall.to_local(v.frame*Vector3(-.83,.17,-1.05)))
	await photo("tyres-sill",true)
	await pose_at(hall.to_local(slot.to_global(Vector3(-3.14,.04,-2.61))),hall.to_local(slot.to_global(Vector3(-.6,.32,-.39))))
	await photo("tyres-wagon",true)
	v.body.free()
