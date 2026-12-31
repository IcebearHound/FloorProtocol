extends "res://dev/qa_bedside_relay.gd"
## Delay only the registration callback on a real ENet connection. A roster
## refresh, gameplay notice or round transition can beat a slow registration.
func open_room() -> bool:
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.host_game()
	game.boot_args.remove_at(game.boot_args.size()-1)
	return check(game.phase=="lobby","loopback room created")

func owner_route():
	if not open_room(): return
	if preload("res://scripts/campaign/road_models.gd").installed_mask()!=0: write("fleet-installed")
	write("open")
	if not await wait_for(func():return marked("stalled") and game.network_session.registration_deadlines.size()==1,"host waits for registration",15.): return
	var stalled=game.network_session.registration_deadlines.keys()[0]
	game.network_session.registration_deadlines[stalled]=Time.get_ticks_msec()-1
	if not await wait_for(func():return game.multiplayer.get_peers().is_empty(),"idle transport released without a registration",8.): return
	check(game.roster.size()==1 and game.network_session.registration_deadlines.is_empty(),"registration deadline frees only the pending socket")
	write("released")
	if not await wait_for(func():return marked("denials") and game.multiplayer.get_peers().is_empty(),"all rejected connections released",25.): return
	check(game.roster.size()==1 and game.connection_tokens.is_empty(),"no denied version, fleet or identity reserves a seat")
	write("denials-cleared")
	for event in ["roster","notice","start"]:
		if not await wait_for(func():return marked(event) and game.multiplayer.get_peers().size()==1,"pending: "+event,25.): return
		check(game.roster.size()==1,"transport does not reserve a seat")
		match event:
			"roster":
				game._sync_lobby()
				game.network_session.refresh()
			"notice": game.broadcast("应急供电。")
			"start": game.start_round(1947)
		game.multiplayer.multiplayer_peer.host.flush()
		write(event+"-sent")
		if event!="start":
			if not await wait_for(func():return game.multiplayer.get_peers().is_empty(),"pending connection released",10.): return
			write(event+"-left")
	if not await wait_for(func():return marked("playing") and game.players.size()==2,"late arrival has a seat",25.): return
	check(game.network_session.registration_deadlines.is_empty(),"accepted guest is not on the registration clock")
	game.network_session.refresh()
	game.broadcast("应急供电。")
	if not await join_at("received"): return
	if not await check_walk_stream(): return
	if not await wait_for(func():return game.roster.size()==1,"visitor left",15.): return
	write("vacant")
	if not await wait_for(func():return marked("pending-lock") and game.multiplayer.get_peers().size()==1,"transport opened before boarding locked",10.): return
	game.multiplayer.multiplayer_peer.refuse_new_connections=true
	write("locked")
	if not await wait_for(func():return marked("refused") and game.multiplayer.get_peers().is_empty(),"pending guest refused",10.): return
	check(game.roster.size()==1,"boarding list unchanged")
	game.multiplayer.multiplayer_peer.refuse_new_connections=false
	write("unlocked")
	if not await join_at("readmitted"): return
	game.finish(false,"夜班结束")
	if not await wait_for(func():return game.roster.size()==1,"departed after result",15.): return
	write("settled")
	if not await wait_for(func():return marked("retry"),"guest received result refusal",10.): return
	check(game.roster.size()==1 and game.connection_tokens.is_empty(),"no ghost seat during results")
	game.return_menu()
	if not open_room(): return
	write("reopened")
	if not await wait_for(func():return game.roster.size()==2,"same guest can join the next room",10.): return
	await join_at("retried")

func guest_route():
	if not await wait_for(func():return marked("open"),"listening",45.): return
	var address="127.0.0.1:"+str(port)
	game.multiplayer.connected_to_server.disconnect(game._connected)
	game.join_game(address)
	if not await wait_for(func():return 1 in game.multiplayer.get_peers(),"connected without registering",8.): return
	write("stalled")
	if not await wait_for(func():return game.phase=="menu" and "登记超时" in game.network_error,"receive host registration timeout",8.): return
	if not await wait_for(func():return marked("released"),"redial after stalled registration",8.): return
	# Send the same registration RPC as an incompatible build. Redial from
	# the returned form immediately, without waiting for a host-side timeout.
	var fleet=preload("res://scripts/campaign/road_models.gd").installed_mask()
	var denials=[[game.NETWORK_PROTOCOL-1,game.reconnect_token,fleet,"协议"],[game.NETWORK_PROTOCOL,"",fleet,"身份"]]
	if marked("fleet-installed"): denials.append([game.NETWORK_PROTOCOL,game.reconnect_token,0,"车型"])
	for attempt in denials:
		game.join_game(address)
		if not await wait_for(func():return 1 in game.multiplayer.get_peers(),"transport ready for "+attempt[3],8.): return
		game._register_employee.rpc_id(1,game.display_name,game.selected_role,attempt[0],game.selected_skin,attempt[1],attempt[2])
		if not await wait_for(func():return game.phase=="menu" and attempt[3] in game.network_error,"immediate refusal: "+attempt[3],5.): return
		check(game.connection_deadline==0 and game.roster.is_empty() and game.hud.ip_field.text==address and game.menu_stage.page=="network_join","same room remains retryable: "+attempt[3])
	write("denials")
	if not await wait_for(func():return marked("denials-cleared"),"host still available",10.): return
	for event in ["roster","notice","start"]:
		game.join_game(address)
		if not await wait_for(func():return 1 in game.multiplayer.get_peers(),"ENet connected: "+event,8.): return
		write(event)
		if not await wait_for(func():return marked(event+"-sent"),"host sent: "+event,30.): return
		await step(20)
		print("PENDING ",event," phase=",game.phase," error=",game.network_error," players=",game.players.size())
		check(game.phase=="connecting" and game.connection_deadline>0 and game.roster.is_empty() and game.state.is_empty(),"still waiting for admission: "+event)
		check(game.network_session.statuses.is_empty(),"no status for a pending guest: "+event)
		if event!="start":
			game.return_menu()
			if not await wait_for(func():return marked(event+"-left"),"can redial",10.): return
	game.multiplayer.connected_to_server.connect(game._connected)
	game.connection_deadline=Time.get_ticks_msec()+1
	game._connected()
	check(game.join_step==game.JoinStep.REGISTER and game.connection_deadline-Time.get_ticks_msec()>game.DIAL_MS,"transport response starts a fresh registration window")
	if not await wait_for(func():return game.phase=="playing" and is_instance_valid(game.local_player) and game.players.size()==2,"admitted mid-round",15.): return
	check(game.connection_deadline==0,"mid-round admission ends the connection timer")
	write("playing")
	if not await wait_for(func():return game.hud.notice=="应急供电。","notice reaches admitted players",8.): return
	if not await wait_for(func():return game.network_session.statuses.size()==2 and game.last_snapshot_sequence>0,"admitted guest receives status and live positions",8.): return
	if not await join_at("received"): return
	if not await check_walk_stream(): return
	game.return_menu()
	if not await wait_for(func():return marked("vacant"),"room vacant",12.): return
	game.multiplayer.connected_to_server.disconnect(game._connected)
	game.join_game(address)
	if not await wait_for(func():return 1 in game.multiplayer.get_peers(),"connected before doors close",8.): return
	write("pending-lock")
	if not await wait_for(func():return marked("locked"),"doors closed",8.): return
	game.multiplayer.connected_to_server.connect(game._connected)
	game._connected()
	if not await wait_for(func():return game.phase=="menu" and "关门" in game.network_error,"boarding lock applies at admission",5.): return
	write("refused")
	if not await wait_for(func():return marked("unlocked"),"admission resumed",10.): return
	game.join_game(address)
	if not await wait_for(func():return game.phase=="playing" and is_instance_valid(game.local_player),"guest reconnects",15.): return
	if not await join_at("readmitted"): return
	if not await wait_for(func():return game.phase=="result","registered guest receives result",10.): return
	game.return_menu()
	if not await wait_for(func():return marked("settled"),"seat released",12.): return
	game.join_game(address)
	if not await wait_for(func():return game.phase=="menu" and "结束" in game.network_error,"ended round refused without a timeout",5.): return
	check(game.join_address==address and game.roster.is_empty(),"address retained for retry")
	write("retry")
	if not await wait_for(func():return marked("reopened"),"room reopened",10.): return
	game.join_game(game.join_address)
	if not await wait_for(func():return game.phase=="lobby" and game.roster.size()==2,"join next lobby",10.): return
	await join_at("retried")

func check_walk_stream() -> bool:
	var remote=game.players[game.multiplayer.get_peers()[0]]
	if not await wait_for(func():return remote.remote_walk.tick>=0,"facility walk stream reaches admitted player",5.): return false
	var tick=remote.remote_walk.tick
	var guest=remote if host else game.local_player
	var revision=guest.position_revision
	var at=guest.position
	if not await join_at("walking"): return false
	if not host:
		guest.set_physics_process(false)
		guest.position+=Vector3.RIGHT*8.
	if not await wait_for(func():return guest.position_revision>revision and guest.position.distance_to(at)<.15,"broken facility trail corrected",5.): return false
	if not host: guest.set_physics_process(true)
	await step(32)
	check(remote.remote_walk.tick>tick and guest.position_revision==revision+1,"walk stream resumes without repeated corrections")
	return await join_at("recovered")
