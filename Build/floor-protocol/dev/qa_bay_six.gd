extends "res://dev/qa_bedside_arrival.gd"
## Start with the real D3-02 handoff, STOP=D3-03. A second process can
## RESUME=D3-02, STOP=D3-02 from the resulting *-isolated-save.json to
## check that the parked chair, closed leaf and pharmacy exit survive a load.
var bay
var saw_print=false
var gust=0.

func solid_at(body: StaticBody3D) -> bool:
	var at=body.global_position
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.5,at,1)
	return body.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")==body

func inspect_bay() -> bool:
	var room=c.five_day.clinic.fittings.room
	bay=room.bay
	if not check(is_instance_valid(bay) and bay.is_visible_in_tree() and is_instance_valid(bay.cot),"day three on B01 uses a furnished observation bay"): return false
	var upper=c.map.get_node("Buildings/B01/HospitalUpper/Floor3")
	var count=0
	for node in upper.get_children():
		if node.get_meta("hospital_prop","")!="bed_hospital": continue
		var model=node.find_children("*","MeshInstance3D",true,false)[0]
		if model.mesh!=bay.cot.mesh or not model.has_node("Solid"): continue
		for i in model.mesh.get_surface_count():
			if not check(model.get_active_material(i)==bay.cot.get_active_material(i),"original bedding finish "+str(i)): return false
		count+=1
	if not check(count==8 and bay.cot.mesh.get_surface_count()==2,"all eight original upstairs beds retain their meshes and physical bodies"): return false
	var envelope=bay.cot.transform*bay.cot.get_aabb()
	var cost=0
	for node in bay.find_children("*","MeshInstance3D",true,false): cost+=node.mesh.get_surface_count()
	print("BAY_SIX bed=",envelope," surfaces=",cost," picture=",bay.photograph.position)
	if not check(cost<=17 and absf(envelope.position.y)<.005 and absf(envelope.size.x-2.15)<.005,"one ground-level bed and bounded surface batches"): return false
	if not check(bay.find_children("*","CollisionObject3D",true,false).size()==2 and bay.solids.all(solid_at),"only the bed and locker stop the player"): return false
	room.hide()
	var clear=bay.solids.all(func(body):return body.collision_layer==0)
	room.show()
	return check(clear and bay.solids.all(func(body):return body.collision_layer==1),"the two solids disappear and return with the fitted room")

func watch():
	super.watch()
	gust=maxf(gust,absf(bay.curtain.rotation.x))

func push(task_id: String) -> bool:
	if not await super.push(task_id): return false
	if task_id!="wheelchair": return true
	await capture_endpoint("park")
	print("BAY_PARK at=",bay.to_local(p.global_position)," chair=",bay.to_local(bay.chair.global_position)," curtain=",gust)
	return check(gust>0. and gust<=.0221 and p.camera.is_position_in_frustum(bay.photograph.global_position),"cabinet enters view and the cart stirs only the hem at the stop")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	match task_id:
		"wheelchair":
			await aim(bay.cot)
			await capture_endpoint("observation")
		"door":
			await save_checkpoint("isolated")
			if not check(bay.curtain.rotation.x==0. and not game.ui_block,"the linen settles after the chair parks and the door locks"): return false
		"extension":
			if not check(saw_print,"read 06 and pass its empty bed on the way to the phone"): return false
	return true

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	# Pause on the displayed return segment, not on a synthetic shortcut.
	if not saw_print and label.begins_with("actual displayed extension map point"):
		var a=bay.to_local(p.global_position)
		var b=bay.to_local(to)
		if a.x<5.72 and b.x>=5.72:
			var glance=a.lerp(b,(5.72-a.x)/(b.x-a.x))
			if not await super.walk_line("stop opposite the blue cup",bay.to_global(glance),sprint,precision): return false
			await aim(bay.photograph)
			await capture_endpoint("anniversary")
			var to_lens=p.camera.global_position-bay.photograph.global_position
			var facing=bay.photograph.global_basis.z.dot(to_lens.normalized())
			print("BAY_VIEW at=",bay.to_local(p.global_position)," distance=",to_lens.length()," facing=",facing)
			if not check(facing>.7 and to_lens.length()<1.85 and p.camera.current,"the original player camera can see the couple from the open aisle"): return false
			await aim(bay.cot)
			await capture_endpoint("empty-bed")
			saw_print=true
	return await super.walk_line(label,to,sprint,precision)

func route():
	if not inspect_bay(): return
	var f=c.public.five_day
	if not f.done.has("door"):
		await super.route()
		return
	var ward=c.five_day.clinic
	if not check(f.done.has("wheelchair") and not f.done.has("extension") and f.world.clinic.isolated and not c.model.flag(ward.DOOR+"_open"),"restored after the isolation latch, before calling 06"): return
	if not check(bay.chair.global_position.distance_to(c.ORIGIN+ward.CHAIR_ROUTE.back())<.25 and bay.drift==0.,"the parked occupant is still here with no replayed curtain gust"): return
	await aim(bay.cot)
	await capture_endpoint("restored")
	if not await walk("hospital_phone",point("hospital_phone")): return
	await aim(c.targets.five_medical_phone)
	check(saw_print and c.aim()=="five_medical_phone" and not c.model.flag(ward.DOOR+"_open"),"normal side exit still reaches the original telephone on load")
