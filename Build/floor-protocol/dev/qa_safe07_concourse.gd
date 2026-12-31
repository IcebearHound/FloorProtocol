extends "res://dev/qa_five_day_continuous.gd"
## Check the new front / back separation, both sensor-controlled clinical
## entries, the opposed car and the actual west and east dormitory aisles.
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const Paths=preload("res://scripts/campaign/safe07_route.gd")
const Plan=preload("res://scripts/campaign/safe07_facility_drawing.gd")

func survey():
	var space=c.residential_space
	var nav=c.handbook.navigation
	nav.build(c)
	var deck=c.map.get_node("P")
	var sheet=Plan.reception(c.map)
	check(sheet.shell.size()+sheet.partitions.size()>=100 and not sheet.fittings.is_empty() and sheet.rooms.size()==23 and deck.get_node("Index").get_child_count()==23,"floor plan reads the installed structure")
	var cabin=c.map.to_local(c.targets.transfer_lift.global_position)
	cabin.y=0.
	nav.plan(c,Paths.APPROACH.alarm,cabin)
	check(not nav.route.is_empty() and Hall.LOBBY in nav.route and nav.route.back().distance_to(cabin)<.04,"the route ends INSIDE the car via its own landing")
	check(not space.valid_motion(c,c.map.to_global(Hall.LOBBY),c.map.to_global(cabin)),"shut lift blocks the approach")
	var arrival=c.map.to_global(Hall.SPAWN)
	var locked=space.restore_position(c,c.map.to_global(cabin),arrival)
	check(locked.distance_to(c.map.to_global(Hall.LOBBY))<.01,"an old arrival is not stranded behind the shutter")
	var inside_wall=c.map.to_global(Vector3(-11.795,0,1.51))
	var recovered=c.map.to_local(space.restore_position(c,inside_wall,arrival))
	check(recovered.z>1.957 and Hall.safe_return(recovered)==recovered,"a wall retry stays on the public side of the baggage office")
	var claim=c.map.to_local(c.targets.register.global_position)
	check(nav.waypoint(c,"register",Vector3(-12,0,2.69),claim)==claim,"the handoff does not point back to the waiting line")
	check(not space.contains(c,c.map.to_global(Vector3(7,0,10))) and not space.contains(c,c.map.to_global(Vector3(-17,0,11))),"controller rejects both cut-outs of the apron")
	var blocked=[]
	var count=0
	for i in nav.points.size():
		var a=nav.points[i]
		for j in nav.links[i]:
			if i>j: continue
			var b=nav.points[j]
			if a.distance_to(cabin)<.04 or b.distance_to(cabin)<.04: continue
			count+=1
			# The doors are not all open at one time, by design. Check static
			# furniture and walls along EVERY link; exercise leaves on foot below.
			for dir in [[a,b],[b,a]]:
				var probe=space.query(c.map.to_global(dir[0]))
				probe.collision_mask=1; probe.motion=dir[1]-dir[0]
				var physics=game.get_world_3d().direct_space_state
				var clear=physics.cast_motion(probe)
				probe.motion=Vector3.ZERO
				if clear.size()!=2 or clear[0]<.995 or not physics.intersect_shape(probe,1).is_empty(): blocked.append(dir)
	check(blocked.is_empty(),"both directions of %d structural edges pass the host capsule sweep: %s"%[count,blocked])
	for i in 8:
		var berth=c.targets[c.safe07.BED_KEYS[i]]
		var foot=berth.global_position+Vector3.BACK*1.63
		foot.y=c.ORIGIN.y
		var bed=c.safe07.BED_POINTS[i]
		check(absf(c.map.to_local(foot).z-bed.z-1.63)<.01 and space.clear_position(c,foot),"clear physical approach to assigned bed "+str(i+1))
		var landing=Hall.SPAWN+Vector3((i%4)*.65,0,floorf(i/4.)*.85)
		check(space.clear_position(c,c.map.to_global(landing)),"arrival clear for peer "+str(i+1))
	for protected in [Vector3(-7,0,1.4),Vector3(-25,0,.47),Vector3(-3,0,-15),Vector3(25,0,-18),Vector3(27,0,-10),Vector3(-16,0,10)]:
		var safe=Hall.safe_return(protected)
		check(safe!=protected and space.clear_position(c,c.map.to_global(safe)),"restore a legacy position outside staff rooms "+str(protected))
	for valid in [Hall.SPAWN,Hall.LOBBY,cabin,Vector3(-11.45,0,-7.5),Vector3(12.15,0,5.21),Vector3(0,0,-3.15)]:
		check(Hall.safe_return(valid)==valid,"no displacement of a valid return "+str(valid))
	for point in [Vector3(-12,0,2.83),Vector3(12.2,0,3.95)]:
		check(not space.valid_motion(c,c.map.to_global(point),c.map.to_global(Vector3(point.x,0,-4.6))),"cannot cut through the two service counters")
	for x in [-26.,-10.]:
		var mid=Vector3(x,0,-16.19)
		var aim=nav.waypoint(c,"register",mid,claim)
		check(aim!=mid and Paths.clear(c,mid,aim),"bearing finds the headboard aisle before turning")
	var sensors=c.safe07.hall
	for id in [Hall.WING,Hall.SOUTH]:
		check(not sensors.permits(c,p.peer_id,id,1.) and sensors.permits(c,p.peer_id,id,-1.),"no entry without clearance, egress free: "+str(id))

	# A crossing does not flip the leaf. A fresh visit after it parks does.
	var start=p.global_position
	for id in [2,23]:
		var gate=sensors.gates[id]
		for side in [-1.,1.]:
			p.global_position=gate.root.to_global(Vector3(0,0,side))
			sensors.update(c,1.)
			p.global_position=gate.root.to_global(Vector3(0,0,-side))
			sensors.update(c,1.)
			for leaf in gate.leaves:
				var panel=gate.root.to_local(leaf[0].get_node("Contact").global_position)
				check(panel.z*side<-.01,"detector keeps approach side "+str(id)+" "+str(side))
			p.global_position=start
			sensors.update(c,1.)
			check(gate.amount==0.,"detector resets after passage "+str(id))

func detour():
	if not await walk_line("south detector",c.map.to_global(Vector3(0,0,1.14))): return
	await step(66)
	check(not c.safe07.hall.gates[Hall.SOUTH].goal,"outer sensor waits for examination")
	if not await safe07_walk_anchor("treatment room",Vector3(24,0,-.19)): return
	if not await safe07_walk_anchor("medical passage",Vector3(19,0,-2.25)): return
	if not await safe07_walk_anchor("clinical desk",Paths.APPROACH.medical): return
	if not await safe07_walk_anchor("baggage handoff",Paths.APPROACH.register): return
	check(not c.model.flag("register") and not c.model.flag("medical"),"opening a ward threshold never grants clinical progress")

func run():
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"
	game.qa_settings_path="user://concourse-preferences.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.reconnect_token="07".repeat(32)
	game.display_name="转运核验"
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://qa-safe07-concourse.json"
	c.model.begin_five_day(26141001); c.model.transition("intake")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	if not check(c.active and c.map_kind=="intake" and is_instance_valid(game.local_player),"entered SAFE-07"): quit(1); return
	game.set_process(false); game.set_physics_process(false)
	game.set_process_input(false); game.set_process_unhandled_input(false)
	p=game.local_player
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.paused=false
	Engine.physics_ticks_per_second=240; Engine.time_scale=4.
	await step(44)
	if c.panel.visible and c.handbook.page in ["setup","lock"]:
		if not await ready_phone(): quit(1); return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	survey()
	await detour()
	Engine.time_scale=1.; Engine.physics_ticks_per_second=60
	print("SAFE07_CONCOURSE checks=",checks," walks=",journeys.size()," failures=",failures)
	game.return_menu(); game.queue_free()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
