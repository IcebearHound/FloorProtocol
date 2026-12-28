extends "res://dev/qa_return_lane.gd"
## Protect small cues flanking the A02 door. Neither the deep visitor
## trigger nor a switch peer should borrow the sightline through the corner.
func look(tag: String,body: Vector3,point: Vector3):
	p.global_position=home.to_global(body); p.velocity=Vector3.ZERO
	await create_timer(.21).timeout
	var aim=home.to_global(point)-p.camera.global_position
	p.yaw=atan2(-aim.x,-aim.z)
	p.pitch=atan2(aim.y,Vector2(aim.x,aim.z).length())
	await create_timer(.25).timeout
	for t in 8: await process_frame
	var station=c.aim()
	var camera=p.camera
	var eye=camera.global_position
	var ray=PhysicsRayQueryParameters3D.create(eye,eye-camera.global_basis.z*c.Reach.RANGE,13)
	ray.exclude=[p.get_rid()]; ray.collide_with_areas=true
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	var surface="" if hit.is_empty() else str(hit.collider.get_meta("campaign_target",hit.collider.name))
	check(c.presentation_aim()==station,tag+" same target on the HUD and at input")
	print("KEYHOLE ",tag," physical=",surface," key=",station," / ",c.prompt.text.replace("\n"," / ")," position=",home.to_local(eye))
	if DisplayServer.get_name()!="headless" and tag in ["lit","inspection","close","landing","hinges","painting"]: await capture(tag)
	return station

func drill():
	await create_timer(.57).timeout
	home=c.map.get_node("Buildings/HouseA")
	room=home.get_node("FerryLane")
	c.campaign_inventory.equip("none")
	var hall=Vector3(.94,.56,4.905)
	var entry=home.to_local(c.Layout.home_point(c,"EntryInside","HouseA"))
	var door=home.to_local(c.targets.home_door.global_position)
	var paddle=home.to_local(c.targets.home_light_living.global_position)
	var bare=room.HANGER-Vector3.UP*.46
	var at=await look("hinges",entry,door)
	check(at=="home_door" and "猫眼" in c.prompt.text,"door and lens on a real hit")
	at=await look("lit",entry,paddle)
	check(at=="home_light_living" and "客厅灯" in c.prompt.text and "猫眼" not in c.prompt.text,"real switch wins without advertising the lens")
	var old=c.home_lighting.switched(c.public,at)
	await tap(KEY_E)
	await create_timer(.24).timeout
	check(c.home_lighting.switched(c.public,at)!=old,"E throws the switch")
	await arrive("D5-02",5)
	var state=c.home_lighting.switched(c.public,"home_light_living")
	for row in [["inspection",hall,bare],["close",Vector3(.34,.56,5.152),bare],
		["landing",Vector3(1.01,.56,4.291),bare+Vector3(.05,.35,.024)],
		["painting",Vector3(3.9,.56,4.584),room.FRAME]]:
		at=await look(row[0],row[1],row[2])
		check(at not in ["home_light_living","home_door","television"] and "猫眼" not in c.prompt.text and "客厅灯" not in c.prompt.text,row[0]+" no unrelated switches, lens or screen")
		if row[0]=="inspection":
			check(not c.actions.offer_peephole(at),"a glance at the fabric does not give Q to an idle peephole")
			await tap(KEY_E)
			await create_timer(.25).timeout
			check(c.home_lighting.switched(c.public,"home_light_living")==state and not c.model.flag("home_door_open"),"E on the red fabric does not throw the light or open the door")
