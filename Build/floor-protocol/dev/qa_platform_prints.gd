extends "res://dev/qa_five_day_continuous.gd"
## Run on a real E-02 checkpoint before the first conversation. This is an
## art and registration check. The ordinary route tests the working line.
func route():
	var host=c.map.get_node_or_null("B10Concourse")
	if not check(is_instance_valid(host) and host.is_visible_in_tree(),"native station furniture installed"): return
	var station=c.map.get_node("Underground/B10")
	var machine=host.get_node("Vendor")
	var original=station.get_node("Vending_machine")
	var before=original.global_transform*original.mesh.get_aabb()
	var after=machine.global_transform*machine.mesh.get_aabb()
	var total=0
	for flavour in ["Water","Citrus","Plum"]:
		var batch=machine.get_node(flavour)
		for i in batch.multimesh.instance_count:
			var drink=batch.global_transform*batch.multimesh.get_instance_transform(i)*batch.multimesh.mesh.get_aabb()
			if not check(before.grow(.001).encloses(drink),"bottle clears the passage %s %d"%[flavour,i]): return
			total+=1
	print("MACHINE ",before," rebuilt ",after," stock=",total)
	if not check(total>23 and before.grow(.0015).encloses(after) and absf(after.position.y-before.position.y)<.002,"steel fits the original dispenser down to its feet"): return
	if not check(not original.visible and host.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra collision or prompt across the handover bypass"): return
	var local=c.five_day.evacuation
	var tracks=local.transfer.tracks
	var phone=host.get_node("Handset")
	var event=c.public.five_day
	if not check(not phone.visible and not event.world.evacuation.get("line",{}).get("invited",false),"the landing first shows the empty reed bed"): return
	for invite in [true,false]:
		var detail=event.world.evacuation.duplicate(true)
		if invite: detail.line={"invited":true,"dial_at":-1.}
		tracks.sync(local,event,detail,c.public.total_time)
		if not check(phone.visible==invite,"print reflects the replicated invitation: "+str(invite)): return
	var prior=p.camera.global_transform
	p.set_physics_process(false); p.set_process(false)
	for shot in [["kiosk","Vending_machine",-.63,2.4],["map","metro_map",0.,1.56],["orange","Poster_08",-.62,2.18],["pair","Poster_05",1.14,3.74],["silence","Poster_03",.39,2.38]]:
		var source=station.get_node(shot[1])
		var target=(source.global_transform*source.mesh.get_aabb()).get_center()
		p.camera.global_position=Vector3(target.x+shot[2],c.ORIGIN.y-8.49,target.z-shot[3])
		p.camera.look_at(target)
		await step(16); await capture_endpoint(shot[0])
	p.camera.global_transform=prior
	p.set_process(true); p.set_physics_process(true)
