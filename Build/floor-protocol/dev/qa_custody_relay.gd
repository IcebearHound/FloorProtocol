extends "res://dev/qa_bedside_relay.gd"
## Two genuine facility peers. Walking is covered by qa_facility_dispatch;
## these two marks isolate the replicated lid, contents and owner of stock.
const BOX="supply_campaign"

func owner_route():
	var path=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(path) and c.model.data.stage=="facility" and c.model.save_game(),"isolated facility save"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"two players"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(ready,"host through the handoff"): return
	await play_scene()

func ready() -> bool:
	return game.phase=="playing" and not game.campaign_loading.busy and game.guidance.campaign_facility() and is_instance_valid(c.facility_story) and game.state.containers.has(BOX)

func play_scene():
	p=game.local_player
	var chest=c.facility_story.custody
	var roof=c.facility_story.landing
	if not await wait_for(func():return game.state.elapsed>2.95 and roof.status=="电梯断电","locked and in sync",18.): return
	if not check(roof.visitor.is_empty() and is_instance_valid(roof.placard) and not game.hud.notice.contains("交接完成"),"no stale visitor or shift greeting"): return
	await shot("landing")
	if not await join_at("landing"): return
	if host:
		for peer in game.players:
			var where=Vector3(19.7,.01,5.43 if peer==1 else 6.57)
			var actor=game.players[peer]
			actor.position=where; actor.target_pos=where; actor.last_safe=where
			actor.position_revision+=1
	if not await wait_for(func():return p.position.distance_to(chest.position)<2.,"standing before B-07",8.): return
	# The authoritative correction releases pointer capture on the guest.
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true; click.position=root.size*.5
	Input.parse_input_event(click); Input.flush_buffered_events()
	var release=click.duplicate(); release.pressed=false
	Input.parse_input_event(release); Input.flush_buffered_events()
	if not check(game.pointer.gameplay(),"click after arrival restores controls"): return
	await point_at(game.world.targets[BOX].area)
	if not check(p.aim_target()==BOX,"B-07 is within reach"): return
	var count=p.inventory.amount("battery",p)
	var stock=game.state.containers[BOX].items.battery
	if not await join_at("at-box"): return
	if not host: key(KEY_E)
	if not await wait_for(func():return chest.amount>.31 and chest.amount<.86,"guest lifts the catch on both screens",6.): return
	await shot("opening")
	if not await wait_for(func():return chest.amount>=.99 and game.state.searched.has(BOX),"opened once on the server",5.): return
	if not host:
		key(KEY_E,false)
		if not await wait_for(func():return game.hud.backpack.visible and p.storage_key==BOX,"guest is browsing actual stock",5.): return
		await take()
		if not await wait_for(func():return p.has_meta("physical_container") and not p.inventory.bag_open,"guest selected one battery",4.): return
		await take()
	if not await wait_for(func():return int(game.state.containers[BOX].items.battery)==stock-1,"one and only one battery taken",5.): return
	await step(22)
	check(p.inventory.amount("battery",p)==count+(0 if host else 1) and p.storage_key=="" and chest.displays.battery.visible,"battery belongs only to the guest; remaining stock still visible")
	await shot("taken")
	if not await join_at("paid"): return
	await step(24 if host else 3)
