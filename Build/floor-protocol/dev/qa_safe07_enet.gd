extends "./qa_v6_door_network.gd"
## Two real peers. Start with a reported incident at the intercom.
## Only setup places the players in the hall; boarding and leaving are WASD.
func run():
	var session=Transfer.new()
	session.name="TransferNetworkProbe"
	root.add_child(session)

class Transfer extends Probe:
	const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
	const Car=preload("res://scripts/campaign/dispatch_car.gd")
	const InputView=preload("res://dev/qa_five_day_continuous.gd").ReviewPointer
	var port:int
	var folder:String

	func _ready():
		host="--transfer-host" in OS.get_cmdline_user_args()
		port=int(OS.get_environment("FLOOR_PROTOCOL_QA_PORT"))
		folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		if folder.is_empty() or port<=1024 or port>65535: get_tree().quit(2); return
		game=preload("res://dev/qa_isolated_game.gd").new()
		game.name="FloorProtocol"
		get_tree().root.add_child(game)
		await get_tree().process_frame; await get_tree().process_frame
		c=game.campaign
		c.model.save_path="user://qa-linked-lift.json"
		game.reconnect_token=("qa-lift-host" if host else "qa-lift-guest").sha256_text()
		game.display_name="乘员甲" if host else "乘员乙"
		game.pointer=InputView.new(); game.pointer.game=game; game.pointer.focused=true
		if not host:
			game.join_game("127.0.0.1:"+str(port))
			if not await wait_for(started,245.): check(false,"guest enters hall"); await finish(); return
			ready_peer.rpc_id(1)
			if not await wait_for(func():return done,350.): check(false,"host completes route"); await finish()
			return
		game.listen_port=port
		game.boot_args.append("--host-test")
		game.host_game()
		game.boot_args.remove_at(game.boot_args.size()-1)
		if game.phase!="lobby": check(false,"loopback lobby available"); await finish(); return
		FileAccess.open(folder.path_join("listening"),FileAccess.WRITE).store_string("ready")
		if not await wait_for(func():return game.roster.size()==2,150.): check(false,"guest joins"); await finish(); return
		c.model.begin_five_day(26141001)
		c.model.transition("morning")
		for record in ["list","log","alarm"]: c.model.act("morning",record)
		c.model.save_game()
		await game.campaign_loading.begin(true)
		if not await wait_for(func():return started() and other>1 and c.ready_peers.has(other),260.):
			check(false,"both peers received the same call")
			await finish()
			return
		await exercise()
		finish_remote.rpc_id(other)
		await get_tree().create_timer(.6).timeout
		await finish()

	func started() -> bool:
		return c.active and not c.receiving_boot and not game.campaign_loading.busy and c.public.has("safe07_dispatch") and is_instance_valid(game.local_player) and is_instance_valid(c.safe07.transfer) and c.safe07.transfer.stop.collision_layer==0

	func walk(to: Vector3) -> bool:
		var p=game.local_player
		var end=Time.get_ticks_msec()+12000
		while Time.get_ticks_msec()<end:
			var diff=to-p.global_position; diff.y=0
			if diff.length()<.19: break
			p.yaw=atan2(-diff.x,-diff.z); p.pitch=0.
			Input.action_press("forward")
			await get_tree().physics_frame
		Input.action_release("forward")
		await get_tree().physics_frame
		print("CAR WALK ",p.peer_id," ",p.global_position," -> ",to)
		return p.global_position.distance_to(to)<.42

	func exercise():
		var a=c.ORIGIN+Hall.LIFT
		c.rehouse_player(1,a+Vector3(-.54,0,-1.4))
		c.rehouse_player(other,a+Vector3(.54,0,-1.4))
		await get_tree().create_timer(.58).timeout
		check(await walk(a+Vector3(-.54,0,1.67)),"host walks across the actual sill")
		await get_tree().create_timer(1.87).timeout
		var call=c.public.safe07_dispatch
		check(call.party==2 and call.aboard==1 and not call.has("full_at") and c.safe07.transfer.stop.collision_layer==0,"one body cannot shut the doors on the other player")
		board.rpc_id(other)
		if not await wait_for(func():return game.state.has("intake_arrival") and acknowledgments.get("arrived",false),85.):
			check(false,"both peers change floors"); return
		var s=game.state
		check(s.intake_arrival.count==2 and game.local_player.position.distance_to(Car.LANDING+Vector3(-.54,0,1.67))<.39,"both passenger offsets survive on host")
		check(await walk(Car.LANDING+Vector3(-.54,0,-2.43)),"host steps out on 07")
		await get_tree().create_timer(1.7).timeout
		check(not s.intake_arrival.has("trip_at") and c.facility_story.landing.stop.collision_layer==0,"a guest still in the cabin holds the light curtain")
		leave_car.rpc_id(other)
		if not await wait_for(func():return acknowledgments.has("trip"),55.): check(false,"the guest sees the trip"); return
		check(acknowledgments.trip and s.intake_arrival.has("trip_at") and c.facility_story.landing.stop.collision_layer!=0,"the lobby relocks after both peers have left")
		check(absf(acknowledgments.get("clock",0.)-s.intake_arrival.trip_at)<.01,"the trip has one authoritative clock")

	@rpc("authority","call_remote","reliable")
	func board():
		var a=c.ORIGIN+Hall.LIFT
		check(c.public.safe07_dispatch.aboard==1 and not c.public.safe07_dispatch.has("full_at"),"guest can wait outside the open doors")
		check(await walk(a+Vector3(.54,0,1.67)),"guest walks into the car")
		var ready=await wait_for(func():return not c.active and game.state.has("intake_arrival") and c.facility_story.landing.stop.collision_layer==0,75.)
		check(ready and game.local_player.position.distance_to(Car.LANDING+Vector3(.54,0,1.67))<.39,"guest reaches the lower car at the same offset")
		ack.rpc_id(1,"arrived",ready)

	@rpc("authority","call_remote","reliable")
	func leave_car():
		check(not game.state.intake_arrival.has("trip_at"),"trip waits for the last peer")
		check(await walk(Car.LANDING+Vector3(.54,0,-2.54)),"guest walks out of the car")
		var tripped=await wait_for(func():return game.state.elapsed>game.state.intake_arrival.get("trip_at",INF)+.41,30.)
		check(tripped and c.facility_story.landing.stop.collision_layer==1 and c.facility_story.landing.fault.quiet(game.state),"guest receives the locked-door incident")
		report_clock.rpc_id(1,game.state.intake_arrival.get("trip_at",-10.))
		ack.rpc_id(1,"trip",failures.is_empty())

	@rpc("any_peer","call_remote","reliable")
	func report_clock(at: float):
		if multiplayer.get_remote_sender_id()==other: acknowledgments.clock=at
