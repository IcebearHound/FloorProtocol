extends "./qa_v6_door_network.gd"
## Two actual campaigns on loopback, isolated profiles. Place both players
## at B05; transport, trade, authority, physical custody and reconnect are live.
func run():
	var room=Room.new()
	room.name="StoreRoom"
	root.add_child(room)

class Room extends Probe:
	const Till=preload("res://scripts/campaign/neighborhood_till.gd")
	const Hands=preload("res://scripts/campaign/physical_items.gd")
	var dir=""
	var port=0
	var identity=""
	var first=0
	var initial_wallet=0
	var initial_stock=0
	var initial_personal=0
	var initial_local=0

	func _ready():
		dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		port=int(OS.get_environment("FLOOR_PROTOCOL_QA_PORT"))
		if dir.is_empty() or port<=1024 or port>=65536:get_tree().quit(2);return
		host="--till-host" in OS.get_cmdline_user_args()
		game=preload("res://dev/qa_isolated_game.gd").new()
		game.name="FloorProtocol"; get_tree().root.add_child(game)
		await get_tree().process_frame; await get_tree().process_frame
		c=game.campaign; c.model.save_path="user://qa-counter.json"
		if host:
			game.listen_port=port
			game.boot_args.append("--host-test") # bind to loopback only
			game.host_game()
			game.boot_args.resize(game.boot_args.size()-1)
			if game.phase!="lobby":check(false,"room available");finish();return
			FileAccess.open(dir.path_join("listening"),FileAccess.WRITE).store_string("ready")
			if not await wait_for(func():return game.roster.size()==2,80):
				check(false,"client joins lobby")
				finish();return
			await game.campaign_loading.begin(false)
			if not await wait_for(pair_ready,225):
				check(false,"two live maps")
				finish();return
			await exercise()
		else:
			if not await join():finish();return
			if not await wait_for(func():return done,380):
				check(false,"host completes")
				finish()

	func pair_ready() -> bool:
		return other>1 and c.ready_peers.has(other) and c.active and is_instance_valid(game.local_player)

	func join() -> bool:
		game.join_game("127.0.0.1:"+str(port))
		var loaded=await wait_for(func():return c.active and is_instance_valid(game.local_player) and not c.receiving_boot and not game.campaign_loading.busy,240)
		check(loaded,"connected to active campaign")
		if not loaded:return false
		freeze()
		ready_peer.rpc_id(1)
		return true

	@rpc("any_peer","call_remote","reliable")
	func report(label: String,ok: bool):
		if multiplayer.get_remote_sender_id()==other:acknowledgments[label]=ok

	func exercise():
		freeze()
		first=other
		check(not game.practice and first!=1,"second player online")
		identity=c.member_tokens[other]
		var target=c.targets.shop
		var at=target.get_parent().to_global(target.get_meta("approach"))
		game.players[other].global_position=at
		game.players[other].target_pos=at
		game.local_player.global_position=at+Vector3(.68,0,0)
		await get_tree().physics_frame
		check(c.Reach.accessible(game.players[other],target),"host sees buyer within reach")
		initial_wallet=int(c.social.account(other).cents)
		var host_wallet=c.social.cents()
		initial_stock=int(c.model.data.supplies.water)
		initial_personal=int(Hands.owned(c.model.data,other).get("water",0))
		initial_local=int(Hands.owned(c.model.data,1).get("water",0))
		c.sync_state()
		use_till.rpc_id(other,at,initial_personal,initial_wallet)
		var passed=await wait_for(func():return acknowledgments.has("paid"),32)
		check(passed and acknowledgments.get("paid",false),"two-way register acknowledgment")
		check(int(c.social.account(other).cents)==initial_wallet-200 and host_wallet==c.social.cents(),"only the buyer pays")
		check(int(c.model.data.supplies.water)==initial_stock+1 and int(Hands.owned(c.model.data,1).get("water",0))==initial_local and int(Hands.owned(c.model.data,other).get("water",0))==initial_personal+1,"one bottle only in guest custody")
		check(c.public.evidence.has("carbon:shop"),"host can review print")
		if passed:
			leave_and_return.rpc_id(other)
			other=0
			check(await wait_for(func():return not game.players.has(first)),"buyer left with inventory retained")
			if await wait_for(pair_ready,180):
				freeze()
				check(c.member_tokens[other]==identity and game.players.size()==2,"same buyer rejoins")
				check(int(c.social.account(other).cents)==initial_wallet-200 and int(Hands.owned(c.model.data,other).get("water",0))==initial_personal+1,"host restores bill and stack by membership")
				c.sync_state()
				verify_return.rpc_id(other)
				check(await wait_for(func():return acknowledgments.has("restored"),14) and acknowledgments.get("restored",false),"guest agrees after reconnect")
			else:check(false,"buyer rejoins")
		if other in multiplayer.get_peers():finish_remote.rpc_id(other)
		await get_tree().create_timer(.75).timeout
		finish()

	@rpc("authority","call_remote","reliable")
	func use_till(at: Vector3,stack: int,cents: int):
		initial_personal=stack; initial_wallet=cents
		game.local_player.global_position=at; game.local_player.target_pos=at
		await get_tree().physics_frame
		check(c.Reach.accessible(game.local_player,c.targets.shop),"customer reaches real counter")
		c.open_panel("shop")
		var till=c.counter
		if not is_instance_valid(till):
			check(false,"guest register opens"); report.rpc_id(1,"paid",false);return
		till.select_item(till.items.find("water"))
		check(till.balance==cents and till.in_bag==stack,"live starting amount")
		till.turn_ticket()
		check(await wait_for(func():return till.stored,6),"print traveled both ways")
		till.turn_ticket()
		await get_tree().create_timer(.5).timeout
		till.purchase(); till.purchase()
		check(await wait_for(func():return till.waiting.is_empty(),6),"receipt returned")
		check(till.mark=="已收款" and till.balance==cents-200 and till.in_bag==stack+1,"one charge after rapid second input")
		check(not c.public.has("personal_wallets"),"wallet stays private")
		c.close_panel()
		report.rpc_id(1,"paid",failures.is_empty())

	@rpc("authority","call_remote","reliable")
	func leave_and_return():
		game.return_menu()
		game.set_process(true); game.set_physics_process(true)
		c.set_process(true)
		await get_tree().create_timer(1.4).timeout
		await join()

	@rpc("authority","call_remote","reliable")
	func verify_return():
		await get_tree().physics_frame
		check(c.social.cents()==initial_wallet-200,"personal change survives disconnect")
		check(c.public.evidence.has("carbon:shop") and int(c.campaign_inventory.contents().get("water",0))==initial_personal+1,"no erased print or duplicated bottle")
		report.rpc_id(1,"restored",failures.is_empty())

	func finish():
		if done:return
		done=true
		var role="host" if host else "guest"
		var result=FileAccess.open(dir.path_join(role+".json"),FileAccess.WRITE)
		result.store_string(JSON.stringify({"checks":checks,"failures":failures}))
		result.close()
		print("TILL_ENET ",role," ",checks.size()," checks; ",failures.size()," failures")
		game.request_quit()
