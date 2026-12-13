extends "res://dev/qa_maintenance.gd"
## Station tests use actual rays and host physics dispatch. Music, threats
## and locomotion are separately covered by the continuous walking route.
func let_go():
	game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":false,"target":""})
	game._tick_players(.0167)
	await floor_test.wait(.14)

func drill():
	p=game.local_player
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var pump=game.facilities
	var s=game.state
	var key="facility_inlet"
	if not reach(key): return
	floor_test.held(key,1.2)
	if not check(p.hold_progress==0 and pump.notch(s,key)==0,"no notches without power"): return
	s.power_done=true
	if not reach("facility_outlet"): return
	floor_test.held("facility_outlet",1.5)
	if not check(pump.notch(s,"facility_outlet")==0 and p.hold_progress==0,"outlet interlocked before inlet"): return
	for job in pump.VALVES:
		if not reach(job): return
		var duration=pump.JOBS[job].duration
		var at=game.world.targets[job].position
		var pose=p.position
		floor_test.pose(Vector3(at.x-1.5,0,at.z),at)
		if not check(not game.within_reach(p.position,job),"no reaching the spindle through the side of the machine"): return
		floor_test.pose(pose,at)
		floor_test.held(job,duration*.18); await let_go()
		if not check(pump.notch(s,job)==0,"less than one click springs back "+job): return
		floor_test.held(job,duration*.576)
		await floor_test.wait(.17); await floor_test.shot(job+"-turn")
		await let_go()
		if not check(p.hold_progress==0 and pump.notch(s,job)==2 and not s.facility_done.has(job),"release keeps exactly two locked teeth "+job): return
		var obj=pump.panel.instruments[job]
		if not check(obj.ticks[1].visible and not obj.ticks[2].visible and absf(obj.needle.rotation.z)<.01,"lit clicks and physical gauge agree after release"): return
		await floor_test.shot(job+"-park")
		if job=="facility_inlet":
			c.facility_story.checkpoint()
			pump.reset()
			if not check(c.model.load_game(c.model.save_path) and c.facility_story.restore(),"reload original rolling checkpoint between turns"): return
			s=game.state
			if not check(pump.notch(s,job)==2 and not s.facility_done.has(job),"two stops, no free completion after reload"): return
		floor_test.pose(Vector3(at.x,0,at.z+3.1),at)
		floor_test.held(job,2.)
		if not check(p.hold_progress==0 and pump.notch(s,job)==2,"retreating cannot operate the wheel across the room"): return
		floor_test.pose(pose,at)
		floor_test.held(job,duration*.51)
		if not check(s.facility_done.get(job,false) and pump.notch(s,job)==4,"resume only remaining half "+job): return
		await let_go(); await floor_test.shot(job+"-done")
	if not check(pump.ready_for("relay_pump"),"both wheels unlock the pump breaker") or not reach("relay_pump"): return
	floor_test.held("relay_pump",.55)
	await floor_test.wait(.18); await floor_test.shot("relay-moving")
	await let_go()
	if not check(not s.wing_relays.relay_pump and pump.panel.lever.position.y<-.2,"half-thrown breaker returns to off"): return
	floor_test.held("relay_pump",1.25)
	await let_go(); await floor_test.shot("relay-done")
	if not check(s.wing_relays.relay_pump and pump.panel.lever.position.y>.26,"full throw latches the actual bypass"): return
	pump.reset()
	check(pump.notch(s,key)==0,"new shift has no retained teeth")
