extends "res://dev/qa_custody_relay.gd"
## Real lobby and restore. Place the guest at reception and hold patrols
## back so the two inspections and a late packet can be tested in isolation.

func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"both peers in facility",30.): return
	var guest=game.players[game.players.keys().filter(func(id):return id!=1)[0]]
	if not check(game.state.has("double_entry") and game.state.visitor_index==0,"same new shift"): return
	if not check(game.field_devices.seal.folder.serial.text==c.facility_story.custody.stamp,"seal and deposit box share the original registration"): return
	var original=game.state.visitor_skin
	var serial=game.state.visitor_serial
	if not await join_at("start"): return
	if host:
		game.monsters.automatic=false; game.director.automatic=false
		var at=Vector3(-.45,.01,6.65)
		guest.position=at; guest.target_pos=at; guest.last_safe=at; guest.position_revision+=1
	if not await wait_for(func():return game.reception.reachable(guest),"guest reaches counter",10.): return
	if not host:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.position=root.size*.5
		for down in [true,false]:
			event.pressed=down; Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
		await point_at(game.world.targets.reception.area)
		if not check(p.aim_target()=="reception" and game.pointer.gameplay(),"guest sees badge prompt"): return
	for i in 2:
		if not host: await take()
		if not await wait_for(func():return game.reception.talking==(not host),"only guest is in dialogue",6.): return
		if not await join_at("desk"+str(i)): return
		if not host: await take(KEY_1)
		if not await wait_for(func():return game.state.visitor_checked,"guest switched UV on",6.): return
		if not host: await take(KEY_1)
		if not await wait_for(func():return game.state.visitor_crosschecked,"record visible on both peers",6.): return
		if not check(not game.state.orders[5].seen and game.state.visitor_skin==original,"same face, order remains locked"): return
		await step(23)
		await shot("check-"+str(i))
		if not await join_at("checked"+str(i)): return
		if not host:
			var s=game.state
			await take(KEY_2 if s.visitor_number%2==s.parity and s.visitor_expected==s.visitor_claim else KEY_3)
		if not await wait_for(func():return game.state.visitor_index==i+1 and not game.reception.talking,"decision "+str(i),8.): return
		if i==0:
			if not host: game.request_action("visit",str(serial)+":record")
			await step(17)
			if not check(not game.state.visitor_crosschecked and not game.state.visitor_checked and not game.state.orders[5].seen,"stale choice does not touch second arrival"): return
			if not await join_at("late"): return
	if not await wait_for(func():return game.state.reception_done and game.state.orders[5].seen,"both own the same order",6.): return
	check(game.state.visitor_errors==0 and game.state.orders_done==0 and not game.objectives_done(),"no free seal, lift or visitor error")
	if host:
		var disk=c.State.new()
		if not check(disk.load_game(c.model.save_path),"read host checkpoint"): return
		var saved=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
		check(saved.reception_done and saved.orders[5].seen and saved.visitor_serial==serial+2,"both decisions on disk")
	await join_at("done")
