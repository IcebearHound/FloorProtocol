extends "res://dev/qa_maintenance.gd"
## Real shifts and input. Use the five cabinet sites as start marks, and
## put one patrol in the aisle for the witnessed-entry test. No time skips,
## direct changes to inspection/pressure, or simulated action results.
const KEY="hide_supply"
var cabinets
var s
var rooms

func report(label: String):
	var m=s.monsters[0]
	print("WALK ",label," ",s.elapsed," pos=",p.position," phase=",p.hide_cabinet," actor=",m.pos," mode=",m.mode," step=",s.locker_checks," held=",cabinets.holding(p)," health=",p.health)
	await floor_test.shot(label)

func until(test: Callable,seconds: float,label: String) -> bool:
	var limit=Time.get_ticks_msec()+int(seconds*1000.)
	while not test.call() and Time.get_ticks_msec()<limit: await process_frame
	if not test.call(): await report("failed")
	return check(test.call(),label)

func check_phase() -> String:
	return game.lockers.check_for(p).get("stage","")

func inside() -> bool:
	return p.hidden and p.hide_cabinet.get("phase","")=="inside"

func free_aisle() -> bool:
	return not p.hidden and s.hide_spots.is_empty() and not cabinets.sessions.has(p.peer_id) and p.collision_mask==9 and s.locker_checks.is_empty()

func save(name: String):
	c.facility_story.checkpoint()
	var out=FileAccess.open(dir.path_join(name+".json"),FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(c.model.save_path)); out.close()

func drill():
	p=game.local_player; cabinets=game.expedition.cabinets; s=game.state
	rooms=game.world.dressing.lockers
	game.pointer=preload("res://dev/pointer_phone_input.gd").new(); game.pointer.setup(game)
	game.pointer.engaged=true
	var args=OS.get_cmdline_user_args()
	if "--resume" in args:
		game.pointer.release()
		await floor_test.wait(.2)
		check(game.hud.facility_recapture_available(),"loaded occupant can see how to regain controls")
		await floor_test.shot("click")
		await click(game.hud.canvas,Vector2(720,450))
		if not check(game.pointer.gameplay(),"real click restores cabinet control"): return
		await report("resumed")
		if not check(inside() and cabinets.sessions.has(p.peer_id) and s.hide_spots[p.hide_key]==p.peer_id and p.collision_mask==0,"restored actor, chamber and controls agree"): return
		var home=p.hide_return; var urgent=not check_phase().is_empty()
		check(not c.campaign_inventory.slots.visible and not c.handbook.quickbar.visible,"unusable inventory and phone shortcuts are gone")
		if "--witness" in args:
			if not check(urgent and check_phase()=="look","the saved inspector is still at this door"): return
		await tap(KEY_E)
		if not await until(free_aisle,3.,"E releases the loaded occupant"): return
		await floor_test.wait(.45)
		check(p.position.distance_to(home)<.15 and (p.camera.global_basis.z.z>.9 if urgent else p.aim_target()==KEY),"returns to original footing with context-appropriate view")
		await report("released")
		return
	game.director.automatic=false; game.monsters.automatic=false
	await floor_test.wait(.45)
	if "--rooms" in args:
		await all_rooms()
		return
	await watched("--miss" in args,"--escape" in args)

func mark():
	floor_test.pose(Vector3(20.3,0,6.6),game.world.targets[KEY].position)
	await floor_test.wait(.32)

func all_rooms():
	if not check(rooms.size()==5,"five fitted cabinets"): return
	await mark()
	await tap(KEY_E)
	if not check(p.hidden and not cabinets.available(p,KEY),"occupied spot is unavailable"): return
	await tap(KEY_E)
	if not await until(free_aisle,1.5,"can cancel while reaching for the door"): return
	await floor_test.wait(.7)
	# Two starting patrols can see the office and pump entrances. Check
	# their early exits, then turn them away for five ordinary returns.
	for key in ["hide_office","hide_pump"]:
		for m in s.monsters:
			m.yaw=0.; m.target=0
		if not await visit(key,true): return
	for m in s.monsters:
		m.yaw=PI; m.target=0
	for key in rooms:
		if not await visit(key,false): return

func visit(key: String,watched_entry: bool) -> bool:
	var rig=rooms[key]
	var at=game.world.targets[key].position
	floor_test.pose(Vector3(at.x,0,at.z-1.9),at)
	await floor_test.wait(.27)
	if p.aim_target()!=key or not cabinets.available(p,key):
		if not check(floor_test.find_approach(key),"alternate approach: "+key): return false
		await floor_test.wait(.22)
	if not check(p.aim_target()==key and cabinets.available(p,key),"real front ray: "+key): return false
	if not watched_entry: await floor_test.shot(key)
	var origin=p.position; var yaw=p.yaw
	await tap(KEY_E)
	if not await until(inside,4.,"door settles: "+key): return false
	check(p.position.distance_to(rig.inside_position())<.03 and s.hide_spots.get(key)==p.peer_id,"inside "+key)
	print("ROOM ",key," from=",origin," yaw=",yaw," search=",game.lockers.check_for(p))
	if not check(check_phase()==("approach" if watched_entry else ""),"sight line at "+key): return false
	if key==KEY:
		save("quiet")
		await report("quiet")
	await tap(KEY_E)
	if not await until(free_aisle,3.5,"one E clears "+key): return false
	await floor_test.wait(.6)
	print("EXIT ",key," to=",p.position," yaw=",p.yaw)
	check(origin.distance_to(p.position)<.15,"back to original footing: "+key)
	if watched_entry:
		return check(p.camera.global_basis.z.z>.9 and p.safe_until<=s.elapsed,"early escape faces aisle without protection: "+key)
	return check(absf(angle_difference(yaw,p.yaw))<.03,"unseen exit preserves view: "+key)

func watched(miss: bool,escape: bool):
	await mark()
	await report("before")
	var m=s.monsters[0]
	m.pos=Vector3(20.35,0,4.85); m.yaw=0.
	game.monsters.automatic=true
	await key_event(KEY_E,true); await key_event(KEY_E,false)
	if not check(p.hidden and check_phase()=="approach","an actual sighting sends the observer to this locker"): return
	await floor_test.wait(.48); await report("entry")
	if not await until(inside,4.,"cabinet settles"): return
	if not await until(func():return check_phase()=="look",8.,"actual patrol reaches the door"): return
	await floor_test.wait(.24)
	await report("listen")
	save("inspection")
	if not miss and not escape:
		await key_event(KEY_SHIFT,true); await floor_test.wait(.46)
		if not check(game.lockers.check_for(p).get("air",0.)>.22,"Shift holds breath"): return
		await key_event(KEY_SHIFT,false); await floor_test.wait(.17)
		if not check(game.lockers.check_for(p).get("air",1.)==0.,"releasing interrupts the breath"): return
		await key_event(KEY_SHIFT,true); await floor_test.wait(.84)
		await report("hold")
		if not await until(func():return check_phase()=="",2.,"a single sustained breath ends the search"): return
		await key_event(KEY_SHIFT,false)
		check(p.hidden and p.hide_cabinet.get("calmed",0.)>s.elapsed and p.hide_pressure>2.,"escaped detection, no pressure reset")
		await floor_test.wait(.42); await report("after")
		return
	if not await until(func():return check_phase()=="opening",5.,"ignored witness starts forcing the latch"): return
	await floor_test.wait(1.5)
	await report("force")
	if escape:
		await tap(KEY_E)
		check(await until(free_aisle,2.,"last moment escape releases the door") and not p.downed,"no delayed catch on exit")
		check(p.camera.global_basis.z.z>.9 and p.safe_until>s.elapsed,"burst faces the aisle and leaves a moment to run")
		await report("escape")
	else:
		if not await until(func():return p.downed,3.,"no response has a real consequence"): return
		check(free_aisle(),"a defeat leaves no occupied cabinet")
		check(p.restrained() and p.impact.kind==m.kind,"the patrol that opened the door gets the close-up")
		await floor_test.wait(.38)
		await report("miss")
