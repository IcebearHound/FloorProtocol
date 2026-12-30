extends "res://dev/qa_maintenance.gd"

## A rolling save made mid-grab must support two different actions: an
## exact Continue and, after a real wipe, a safe retry with the same bag.
const Retry=preload("res://scripts/campaign/facility_retry.gd")

func check_landings():
	var layout=game.world.layout
	var state={"wing_relays":{}}
	check(Retry.destination(layout,state,8).title=="电梯前厅","no milestone uses the entrance")
	for key in ["power_done","relay_pump","relay_ward","relay_office","archive_done","case_delivered"]:
		if key.begins_with("relay_"): state.wing_relays[key]=true
		else: state[key]=true
		var landing=Retry.destination(layout,state,8)
		var room={"power_done":"power","relay_pump":"pump","relay_ward":"ward","relay_office":"office","archive_done":"archive","case_delivered":"elevator"}[key]
		check(landing.title==layout.named(room).title and landing.slots.size()==8,"latest completed milestone: "+key)
		for i in landing.slots.size():
			var at=landing.slots[i]
			check(layout.at(at).id==room and not landing.slots.slice(0,i).any(func(other):return other.distance_to(at)<.64),"distinct footing "+key+" / "+str(i))

func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	await floor_test.wait(.5)
	check_landings()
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
	var guard=s.monsters[0]
	guard.mode="charge"; guard.target=p.peer_id
	guard.pos=game.world.layout.SPAWN
	print("RETRY save ",at," grip=",s.grip," health=",p.health)
	if not check(c.facility_story.checkpoint(),"saved mid-grab"): return
	p.position=game.world.layout.SPAWN
	if not check(c.facility_story.restore(),"ordinary rolling restore"): return
	s=game.state
	if not check(s.mimic_active and s.mimic.is_equal_approx(threat) and p.position.distance_to(stance)<.1 and p.supplies==kit and s.grip.is_empty(),"Continue keeps threat, position and bag but releases contact"): return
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
	if not check(is_instance_valid(button) and button.text=="从最近安全点恢复","death result offers safe retry"): return
	await click(button)
	if not check(game.phase=="playing","returned"): return
	p=game.local_player; s=game.state
	print("RETRY play ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	if not check(not s.mimic_active and not s.mimic_target and s.grip.is_empty() and not s.blackout and s.monsters.all(func(m):return m.target==0),"all pursuits released"): return
	check(s.monsters[0].mode=="recover" and s.monsters[0].pos.distance_to(p.position)>=9.,"charging patrol moved clear of the entrance")
	if not check(p.position.distance_to(stance)>3. and game.world.layout.at(p.position).id=="elevator" and p.supplies==kit,"entry fallback, same bag"): return
	check(p.safe_until-s.elapsed>6. and p.hurt_until==p.safe_until and not game.monsters.eligible(p),"protection applies to contact and damage")
	await floor_test.wait(.46)
	await floor_test.shot("return")
	print("RETRY act ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	if not check(p.can_pivot() and s.grip.is_empty() and p.health>=40 and not p.restrained(),"can act during protection"): return
	await tap(KEY_C); await floor_test.wait(.48)
	await floor_test.shot("turn")
	print("RETRY face ",s.elapsed-at," grip=",s.grip," health=",p.health," ready=",p.can_pivot())
	check(not p.downed and p.health>0 and not s.mimic_active and not s.grip.has(p.peer_id),"can turn without restarting the grab")
	await floor_test.wait(maxf(0.,p.safe_until-s.elapsed)+.2)
	check(game.monsters.eligible(p),"protection expires on the shift clock")
