extends "res://dev/qa_bedside_relay.gd"
## Two independent title rooms. Only the loopback binding and isolated
## identities come from fixtures. Drive real controls right into day one.
func expected_event(): return "D1-01"

func panel():
	return game.hud.menu_controls.get_node_or_null("NetworkPanel")

func click_key(id: String) -> bool:
	var control=panel().find_child(id,true,false)
	if not check(is_instance_valid(control) and control.is_visible_in_tree() and not control.disabled,"accessible key: "+id): return false
	var at=control.get_global_transform_with_canvas()*(control.size*.5)
	var motion=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=at; event.global_position=at; event.pressed=down; event.button_index=MOUSE_BUTTON_LEFT
		root.push_input(event,true)
	await process_frame; await process_frame
	return true

func dial():
	game.menu_stage.present_network(game.hud,"join")
	await process_frame; await process_frame
	var field=panel().address_field
	field.text="127.0.0.1:"+str(port); field.text_changed.emit(field.text)
	if not await click_key("NetworkJoin"): return false
	return await wait_for(func():return game.phase=="lobby" and game.roster.size()==2,"admitted",15.)

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.menu_stage.present_network(game.hud,"host")
	await process_frame; await process_frame
	if not await click_key("NetworkHost"): return
	if not check(game.phase=="lobby","host created local room"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"client joined",20.): return
	if not await roll_call(): return
	if not await wait_for(func():return game.roster.size()==1 and panel().total==1,"departure removes only guest lamp",12.): return
	write("empty")
	if not await wait_for(func():return game.roster.size()==2,"new socket",12.): return
	if not await join_at("again"): return
	if not check(game.network_session.has_reported(1) and panel().total==1 and not panel().echo,"stale guest report not inherited"): return
	if not await click_key("NetworkStartCampaign"): return
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both residents reach D1",180.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server",40.): return
	game.selected_skin=game.cast.pool("staff")[17].key
	game.selected_role=2
	if not await dial(): return
	if not await roll_call(): return
	if not await click_key("NetworkBack"): return
	if not await wait_for(func():return marked("empty"),"previous seat cleared",15.): return
	if not await dial(): return
	if not await wait_for(func():return panel().total==1 and not panel().led,"only host checked in",12.): return
	if not await join_at("again"): return
	if not await wait_for(ready,"guest can play without reporting",180.): return
	await play_scene()

func roll_call() -> bool:
	if not await join_at("connected"): return false
	if not host and not await click_key("NetworkReady"): return false
	if not await wait_for(func():return panel().total==1 and panel().led==not host and not game.network_session.has_reported(1),"guest operates own lamp only",8.): return false
	if not await join_at("single"): return false
	if not host and not await click_key("Handset"): return false
	if not await wait_for(func():return panel().total==0,"both see cancellation",8.): return false
	if not await join_at("cancelled"): return false
	if not await click_key("NetworkReady"): return false
	if not await wait_for(func():return panel().total==2 and panel().led and panel().echo and panel().beats==3 and panel().ringing>0,"extra line answers three times",8.): return false
	check(game.roster.size()==2 and panel().sockets.size()==2,"no phantom resident")
	await shot("all")
	return await join_at("answered")

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",15.): return
	if not host:
		check(c.arrival_epoch==c.session_clock_epoch,"arrival acknowledged")
		check("已恢复原角色" not in c.notice.text,"new guest is not a returning resident")
	if "--prepared" in OS.get_cmdline_user_args():
		check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared street")
	if not await join_at("spawn"): return
	await step(18)
	await shot("arrival")
	c.handbook.phone.open("network",false)
	await step(45)
	if not check(c.panel.visible and c.handbook.page=="network","in-game group on handset"): return
	await shot("roster")
	var strip=c.panel_body.find_child("NetworkRosterTitle",true,false)
	check(strip.size.y<60 and strip.get_child(0).size.x>65,"horizontal roster heading")
	var network=c.handbook.phone.network
	if not check(network.provisions.size()==2 and network.provisions.water.goal==4 and network.provisions.bread.goal==4,"stock for two on both phones"): return
	check(network.stat_labels.size()==2 and c.panel_body.find_children("ContactAvatar","PanelContainer",true,false).size()==2,"two portraits and connections")
	var other=game.roster.keys().filter(func(id):return id!=1)[0]
	if not await wait_for(func():return "ms" in network.stat_labels[other].text,"peer telemetry",10.): return
	var kick=c.panel_body.find_child("NetworkKick_"+str(other),true,false)
	if host:
		var field=network.invite_field
		field.grab_focus(); field.text="unfinished.example"
		await step(76)
		check(field.has_focus() and field.text=="unfinished.example","heartbeat keeps remote invitation draft")
		field.text="https://localhost"
		if not await opening_click(c.panel_body.find_child("NetworkCopyPublicInvite",true,false),"invalid mapping"): return
		if not check("UDP" in network.remote_hint.text and game.network_session.invitation_address.is_empty(),"invalid mapping rejected inline"): return
		if not await opening_click(kick,"review removal"): return
		if not check(is_instance_valid(c.panel_body.find_child("NetworkModerationConfirm",true,false)) and game.roster.size()==2,"review before removal"): return
		await shot("review")
		var cancel=c.panel_body.find_child("NetworkCancelAction",true,false)
		if not await opening_click(cancel,"keep teammate"): return
		if not check(network.pending_id==0 and game.roster.size()==2,"review cancelled"): return
	else:
		check(kick==null and not is_instance_valid(network.invite_field),"guest has no moderation or mapping action")
	if not await join_at("phone"): return
	if host:
		if not await wait_for(func():return game.players.size()==1 and network.provisions.water.goal==2,"departure halves requirement",22.): return
		await step(16)
		await shot("alone")
		write("return")
		if not await wait_for(func():return game.players.size()==2 and c.ready_peers.size()==1 and network.provisions.water.goal==4,"resident returns with own place",180.): return
	else:
		c.close_panel(); game.pointer.engaged=true
		await step(9)
		var start_pos=game.local_player.position
		key(KEY_A); await step(31); key(KEY_A,false)
		await step(30)
		var before=game.local_player.position
		print("EXCHANGE start ",start_pos," before ",before)
		check(start_pos.distance_to(before)>.7,"walked away from initial arrival")
		await shot("away")
		game.return_menu()
		if not await wait_for(func():return marked("return"),"departure logged",26.): return
		game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(ready,"guest reconnects to running campaign",180.): return
		print("EXCHANGE restored ",game.local_player.position," epoch ",c.arrival_epoch," / ",c.session_clock_epoch)
		check(c.arrival_epoch==c.session_clock_epoch,"acknowledged before room becomes playable")
		check(game.local_player.position.distance_to(before)<.6,"guest restores position")
		await shot("back")
	await join_at("done")
