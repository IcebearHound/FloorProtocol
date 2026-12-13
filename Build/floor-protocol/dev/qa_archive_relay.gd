extends "res://dev/qa_counter_relay.gd"
## Actual two-person desk decisions, then isolate the shared negative.
## A visitor is common to the whole party. The final exposure is local.

func guest_route():
	game.selected_skin=game.cast.pool("staff")[8].key
	await super.guest_route()

func play_scene():
	await super.play_scene()
	if not failures.is_empty(): return
	if host:
		game.state.power_done=true
		game.state.orders[5].code=[1,2,3]
		for peer in game.players:
			var at=Vector3(-13.8,.01,-13.56 if peer==1 else -14.44)
			var actor=game.players[peer]
			actor.position=at; actor.target_pos=at; actor.last_safe=at; actor.position_revision+=1
	var gate=game.world.targets.order_console_5
	if not await wait_for(func():return p.position.distance_to(gate.position)<2.3 and game.state.power_done,"both at lit gate",9.): return
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT; click.position=root.size*.5
	for down in [true,false]:
		click.pressed=down; Input.parse_input_event(click.duplicate()); Input.flush_buffered_events()
	await point_at(gate.area)
	if not check(game.pointer.gameplay() and p.aim_target()=="order_console_5","aimed at the glass"): return
	if not await join_at("glass"): return
	var rig=game.field_devices.seal
	if not check(rig.projection.faces==[game.state.double_entry.face,p.avatar.appearance],"same visitor, own print"): return
	await shot("scrambled")
	if not host: game.request_action("order_submit","5")
	await step(23)
	if not check(not game.state.orders[5].done and game.state.order_errors==0,"invalid submission ignored"): return
	var moves=[[KEY_1,[1,0,0]],[KEY_2,[1,1,0]],[KEY_2,[1,2,0]]]
	for i in moves.size():
		if not await join_at("turn"+str(i)): return
		if host==(i==0): await take(moves[i][0])
		var expected=moves[i][1]
		if not await wait_for(func():return game.state.orders[5].values==expected,"shared strip "+str(i),6.): return
		await step(23)
	if not host:
		await point_at(rig.knobs[2])
		if not check(p.aim_target()=="order_console_5" and rig.strip(p)==2,"guest aims straight at right roller"): return
		click.button_index=MOUSE_BUTTON_WHEEL_UP
		for down in [true,false]:
			click.pressed=down; Input.parse_input_event(click.duplicate()); Input.flush_buffered_events()
	if not await wait_for(func():return game.state.orders[5].values==[1,2,3],"reverse synced",6.): return
	await step(23)
	await shot("aligned")
	if not await join_at("ready"): return
	if not host: await take()
	if not await wait_for(func():return game.state.orders[5].done and rig.projection.exposed>=1.,"guest releases drawer for both",6.): return
	if not check(game.state.orders_done==1 and rig.projection.faces[1]==p.avatar.appearance,"same one release; personal exposure"): return
	if not check(not game.reception.overlay.visible and (not is_instance_valid(game.speech.echo_box) or not game.speech.echo_box.visible),"no stale spoken choice over the print"): return
	await shot("print")
	await return_to_lens()

func return_to_lens():
	var member=game.players.keys().filter(func(id):return id!=1)[0]
	var cast=game.field_devices.seal.projection.faces.duplicate()
	var receipt=game.state.double_entry.stamp
	# Both sides must remember the original peer before the guest leaves.
	if not await join_at("print"): return
	if host:
		if not await wait_for(func():return not game.players.has(member),"guest has left",12.): return
		if not check(game.state.orders_done==1,"drawer stays unlocked while alone"): return
		if not await wait_for(func():return game.players.size()==2 and not game.players.has(member),"guest readmitted with new peer id",165.): return
	else:
		game.return_menu()
		await game.campaign_loading.drain_requests()
		await step(60)
		if not check(game.field_devices.seal.projection.faces.is_empty(),"no portraits retained on menu"): return
		game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(ready,"return to live shift",155.): return
		p=game.local_player; game.pointer.engaged=true
	var lens=game.field_devices.seal.projection
	if not await wait_for(func():return lens.faces==cast and lens.exposed==1.,"original faces reappear",9.): return
	if not check(game.state.orders[5].done and game.state.orders_done==1 and game.state.double_entry.stamp==receipt,"no second release or rerolled registration"): return
	await step(22)
	var phone=c.handbook.phone
	phone.apps.record_target="fact:order:5"
	phone.open("evidence")
	await step(34)
	var copy=c.panel.find_child("RecordMedia",true,false)
	if not check(is_instance_valid(copy) and copy.negative==lens.source.texture and copy.still==lens.get_texture(),"both original prints on handset after reconnect"): return
	await shot("returned")
	c.close_panel()
	if not await join_at("returned"): return
	await step(28 if host else 3)
