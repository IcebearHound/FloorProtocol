extends "res://dev/qa_bedside_relay.gd"
## A real running room, not a second copy of the lobby. The first arrival
## is cancelled with Esc. On the second connection delay the server poll
## across a cold shader stall. Never write a roster, ready bit or spawn.
func expected_event(): return "D1-01"

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.host_game()
	game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","isolated room listening"): return
	await game.campaign_loading.begin()
	if not check(ready(),"host started before either join"): return
	write("running")
	if not await wait_for(func():return game.players.size()==2,"first seat occupied"): return
	if not await wait_for(func():return marked("back") and game.players.size()==1,"joining guest can back out",38.): return
	if not check(ready() and game.roster.size()==1 and c.ready_peers.is_empty(),"the resident and save stay in place"): return
	write("available")
	if not await wait_for(func():return game.players.size()==2,"same guest gets a second attempt"): return
	# Deliver the round, then make the actual acknowledgement wait. ENet
	# processes the original client request when polling resumes.
	game.multiplayer.multiplayer_peer.host.flush()
	multiplayer_poll=false
	var at_door=await wait_for(func():return marked("waiting"),"second attempt reached spawn barrier",86.)
	if at_door: await create_timer(16.75).timeout
	multiplayer_poll=true
	if not at_door: return
	if not await wait_for(func():return c.ready_peers.size()==1 and game.players.size()==2,"the original registration resumes",15.): return
	await join_at("arrived")

func guest_route():
	if not await wait_for(func():return marked("running"),"the shift is running",240.): return
	var address="127.0.0.1:"+str(port)
	var loader=game.campaign_loading
	game.join_game(address)
	if not await wait_for(func():return game.phase=="playing" and loader.busy and c.receiving_boot,"authoritative room and curtain"): return
	var first=c.boot_generation
	if not check(loader.plate.cancel_label=="离开房间","the incoming room still offers an exit"): return
	await shot("cancel")
	if "--pointer-exit" in OS.get_cmdline_user_args():
		# The handset has not been constructed while the street is loading.
		# Hit the loading control itself in viewport coordinates.
		await process_frame
		var button=loader.plate.cancel_button
		if not check(button.is_visible_in_tree() and button.size.y>16.,"leave via printed key"): return
		var at=button.get_global_transform_with_canvas()*(button.size*.5)
		var move=InputEventMouseMotion.new(); move.position=at; move.global_position=at
		root.push_input(move,true)
		mouse(root,at,true); mouse(root,at,false)
	else:
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	if not await wait_for(func():return game.phase=="menu" and not loader.busy and not loader.visible,"back to the dial pad",10.): return
	await step(8)
	if not check(c.boot_generation!=first and not c.active and game.players.is_empty() and not game.ui_block and not is_instance_valid(loader.prepared_map),"no old character or curtain left alive"): return
	if not check(not FileAccess.file_exists(c.model.save_path),"aborted guest did not create a local campaign"): return
	write("back")
	if not await wait_for(func():return marked("available"),"room released"): return
	game.join_game(address)
	if not await wait_for(func():return game.phase=="playing" and c.active and not c.receiving_boot and loader.busy,"ready sent behind curtain",90.): return
	var began=Time.get_ticks_msec()
	write("waiting")
	if not await wait_for(func():return loader.caption.text=="等待房主确认位置","wait state named on the plate",12.): return
	await shot("waiting")
	if not check(game.ui_block and loader.visible and c.arrival_epoch!=c.session_clock_epoch,"no controls or early acknowledgement"): return
	if not await wait_for(ready,"the server acknowledges without redial",42.): return
	var elapsed=Time.get_ticks_msec()-began
	print("DELAYED_ARRIVAL waited_ms=",elapsed)
	if not check(elapsed>=16000 and c.arrival_epoch==c.session_clock_epoch and not loader.visible and not game.ui_block,"received a real pose beyond the former 15 s limit"): return
	await join_at("arrived")
