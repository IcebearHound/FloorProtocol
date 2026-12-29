extends "res://dev/qa_maintenance.gd"

## A narrow, deliberate save point in an otherwise live grab. Let the real
## wipe timer elapse, click the result button, then react via normal input.
func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	await floor_test.wait(.5)
	floor_test.pose(Vector3(20.3,0,6.6),game.world.targets.hide_supply.position)
	await floor_test.wait(.28)
	var s=game.state
	# A live grab must pull the camera out of a real inventory and deck,
	# with no additional escape key or time granted by the fixture.
	if p.inventory.tape_ids.is_empty():
		p.inventory.tape_ids.append("tape_0")
		if "tape_0" not in s.tapes: s.tapes.append("tape_0")
	await tap(KEY_B)
	if not check(c.panel.visible and c.handbook.page=="inventory","opened the field bag"): return
	c.handbook.phone.selected_item="tapes"; c.handbook.phone.refresh_inventory_detail()
	await click(c.handbook.phone.inventory_use)
	if not check(game.hud.recorder.open and game.hud.recorder.playing,"listening before the threat"): return
	await floor_test.shot("field-tape")
	if not check(game.director.spawn_mimic(),"spawn"): return
	s.mimic=Vector3(20.3,0,5.05)
	var until=s.elapsed+4.
	while s.get("grip",{}).get(p.peer_id,0.)<1.16 and s.elapsed<until:
		await physics_frame
	if not check(not p.downed and s.grip.has(p.peer_id),"danger in progress"): return
	if not check(not c.panel.visible and not game.hud.recorder.open and not game.hud.recorder.playing and p.can_pivot(),"grab interrupts the tape and gives the camera back"): return
	var at=s.elapsed
	var threat=s.mimic
	var kit=p.supplies.duplicate(true)
	var stance=p.position
	print("RETRY save ",at," grip=",s.grip," health=",p.health)
	c.facility_story.checkpoint()
	await floor_test.shot("before")
	# A patrol shares the aisle. Proximity must not change whose hands
	# close over the camera. Restore its mark before testing the retry.
	var patrol=s.monsters[0]
	var prior=patrol.pos
	patrol.pos=s.mimic
	while not p.downed and s.elapsed<at+3: await physics_frame
	patrol.pos=prior
	if not check(p.downed,"first knockdown"): return
	if not check(p.restrained() and p.impact.kind=="gaze","the stare ends in the watchman's glass, not a borrowed employee's chin"): return
	await floor_test.wait(.44)
	if DisplayServer.get_name()!="headless":
		var shot=p.impact.shot
		if not check(is_instance_valid(shot) and is_instance_valid(shot.viewer),"real lens attached on knockdown"): return
		var aim=shot.eye.unproject_position(shot.viewer.global_position)/Vector2(shot.room.size)
		check(aim.distance_to(Vector2(.5,.5))<.17 and shot.viewer.global_position.z<-.26,"reverse viewer stays in frame")
	await floor_test.shot("peephole")
	await floor_test.wait(.26)
	await floor_test.shot("knockdown")
	await floor_test.wait(5.)
	if not check(game.phase=="playing" and p.downed and p.rescue_left>110.,"not cut off at five seconds"): return
	await key_event(KEY_X,true); await floor_test.wait(1.8); await key_event(KEY_X,false)
	await floor_test.wait(1.6)
	if not check(game.phase=="result","loss screen"): return
	await floor_test.shot("result")
	var button=null
	for child in game.hud.menu_controls.get_children():
		if child is Button and "恢复" in child.text: button=child
	if not check(is_instance_valid(button),"recoverable checkpoint"): return
	await click(button)
	if not check(game.phase=="playing","returned"): return
	p=game.local_player; s=game.state
	print("RETRY play ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	if not check(s.mimic_active and s.mimic.is_equal_approx(threat) and p.position.distance_to(stance)<.1 and p.supplies==kit,"same threat, position and bag"): return
	await floor_test.wait(.46)
	await floor_test.shot("return")
	print("RETRY act ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	if not check(p.can_pivot() and s.grip.get(p.peer_id,0.)>0. and p.health>0 and not p.restrained(),"live prompt and actionable window"): return
	await tap(KEY_C); await floor_test.wait(.48)
	await floor_test.shot("turn")
	print("RETRY face ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	check(not p.downed and p.health>0 and s.mimic_watched and not s.grip.has(p.peer_id),"can defend after restore")
