extends "res://dev/qa_custody_relay.gd"
## Two real input streams. Stage only the shift records and ownership.
## Both peers start at their natural spawns; neither walks for the other.
func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"two on the floor",30.): return
	if not await join_at("inside"): return
	if host:
		game.director.automatic=false; game.monsters.automatic=false
		var s=game.state
		s.power_done=true; s.fuses_installed=true
		s.reception_done=true; s.orders_done=s.orders_required; s.archive_done=true
		for order in s.orders: order.done=true
		for k in s.wing_relays: s.wing_relays[k]=true
		s.case_carrier=game.players.keys().filter(func(id):return id!=1)[0]
	if not await wait_for(func():return game.director.lift_step(p)==("escort" if host else "equip"),"guest has file",5.): return
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT; event.position=root.size*.5
	for down in [true,false]:
		event.pressed=down; Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
	if not host:
		if not await walk_line("reader",Vector3(1.26,0,17.24)): return
		await point_at(game.world.targets.exit.area)
		if not check(game.pointer.gameplay() and p.aim_target()=="exit","guest aims at reader"): return
		key(KEY_E)
	var reader=c.facility_story.landing.intake
	if not await wait_for(func():return reader.sheet.visible and reader.pressure>.4,"guest inserts the original folder",9.): return
	if not check((host and p.camera.current and not reader.live) or (not host and reader.framing() and reader.live),"only the carrier looks into the reader"): return
	await shot("insert")
	if not host:
		await step(12)
		key(KEY_E,false)
	if not await wait_for(func():return not reader.sheet.visible and p.camera.current and game.director.lift_step(p)==("escort" if host else "file"),"withdrawal leaves guest holding the folder",5.): return
	if not check(not game.state.elevator_called and not game.state.case_delivered,"no premature call"): return
	if not await join_at("returned"): return
	if not host: key(KEY_E)
	if not await wait_for(func():return game.state.elevator_called and game.state.case_delivered,"one hold from guest calls lift",9.): return
	if not host:
		key(KEY_E,false)
		if not await walk_line("in front",Vector3(.5,0,16.8)): return
	await point_at(c.facility_story.landing.cabin.channel)
	await shot("up")
	if not await wait_for(func():return game.director.lift_step(p)=="enter" and c.facility_story.landing.stop.collision_layer==0,"open threshold",18.): return
	if not host:
		if not await walk_line("guest crosses",Vector3(.48,0,21.05)): return
	if not await wait_for(func():return game.director.Car.passengers(game)==Vector2i(1,2),"one inside and one outside",7.): return
	if host:
		var id=game.players.keys().filter(func(peer):return peer!=1)[0]
		var passenger=game.players[id]
		var link=game.network_session
		if not await wait_for(func():return link.statuses.get(id,{}).get("state","加载中")!="加载中","accepted floor input releases the load indicator",4.): return
		# The same saved pose can be restored before the first input. A
		# stale but previously admitted packet is different from no packet.
		var accepted=passenger.last_packet
		passenger.last_packet=0.
		check(accepted>0. and link.waiting_for_play(id) and game.director.Car.passengers(game)==Vector2i(0,2),"an unconfirmed restored pose cannot fill the car")
		passenger.last_packet=.001
		check(not link.waiting_for_play(id) and game.director.Car.passengers(game)==Vector2i(1,2),"an idle passenger keeps their place")
		passenger.last_packet=accepted
	var until=game.state.elapsed+3.1
	if not await wait_for(func():return game.state.elapsed>=until,"wait more than one closure",8.): return
	if not check(not game.subway.active() and not game.state.has("lift_full_at") and game.director.lift_step(p)==("enter" if host else "gather"),"one in the lobby keeps doors open"): return
	await point_at(c.facility_story.landing.cabin.channel); await shot("one")
	if not await join_at("counted"): return
	if host and not await walk_line("host crosses",Vector3(-.5,0,21.15)): return
	if not await wait_for(func():return game.state.has("lift_full_at") and game.director.Car.passengers(game)==Vector2i(2,2),"both physically aboard",6.): return
	var car=c.facility_story.landing.cabin
	await point_at(car.channel); await shot("two")
	if c.public.evidence.has("morning_return"):
		if not await wait_for(func():return car.reflection,"duplicate at the same stop",6.): return
		check(car.count_text.text.ends_with("03  /  02") and game.director.Car.passengers(game)==Vector2i(2,2),"a third light but no third player")
		await shot("echo")
	if not await wait_for(func():return game.subway.active() and p.position.z>30.,"both arrive at B1",10.): return
	if not await join_at("arrived"): return
	await step(28 if host else 3)
