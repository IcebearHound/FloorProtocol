extends "res://dev/qa_bedside_relay.gd"
## A guest cannot join a frozen D4-03 attendance record. Start the lobby
## at D4-02 and stage the next sleep and both standing marks. The original
## purchased torch, pulse, cell, pickup, bag and replication are all live.
const Palm=preload("res://scripts/campaign/cinder_hand.gd")
const Chapters=preload("res://scripts/campaign/five_day_rules.gd")

func expected_event(): return "D4-02"

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file) and c.model.data.five_day.event==expected_event() and c.model.save_game(),"pre-night checkpoint"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"guest connected"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both at home",450.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest enters before the nightmare",450.): return
	await play_scene()

func current_palm() -> Dictionary:
	return c.public.five_day.world.get("intrusion",{}).get("palm",{})

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	var guest=int(game.players.keys().filter(func(n):return int(n)!=1)[0])
	await step(30)
	if c.panel.visible: c.close_panel()
	if not await join_at("inside"): return
	if host:
		var home=c.Layout.house_node(c)
		c.rehouse_player(1,home.to_global(Vector3(-4.13,3.805,.855)))
		c.rehouse_player(guest,home.to_global(Vector3(-4.14,3.805,-.54)))
		c.model.data.five_day.history.append("D4-02")
		Chapters.enter(c.model,"D4-03")
		c.five_day.initialize_event()
		c.five_day.commit()
	if not await wait_for(func():return c.public.five_day.event=="D4-03" and c.public.five_day.world.intrusion.wake_ready,"bedside ready",32.): return
	if not await wait_for(func():return c.public.five_day.done.has("wake") and not c.life_view.sleeping,"automatic wake on both peers",30.): return
	if not await wait_for(func():return not current_palm().is_empty(),"the same roll",30.): return
	var spot=Palm.spot(c,int(current_palm().place))
	var old=int(game.ground.ledger().get("ground_serial",0))
	var total=int(c.public.supplies.battery)
	var catalog=c.campaign_inventory.Catalog
	var before=int(catalog.amount(c.public,guest,"battery"))
	var original=int(catalog.amount(c.public,1,"battery"))
	if not await join_at("counted"): return
	if host:
		if not await take_out_owned("flashlight"): return
		if not p.flashlight: await take(KEY_F)
	for i in 4:
		var d=spot+Vector3.UP*.08-p.camera.global_position
		p.yaw=atan2(-d.x,-d.z)
		p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
		await step(3)
	if not await wait_for(func():return current_palm().get("released",-1.)>=0,"the beam frees one cell",14.): return
	if not await wait_for(func():return not game.ground.target(p).is_empty(),"both can see the drop",6.): return
	check(int(game.ground.ledger().ground_serial)==old+1 and int(c.public.supplies.battery)==total,"one recorded object, no grant")
	if not await join_at("on_plank"): return
	if not host: await take(KEY_E)
	if not await wait_for(func():return int(catalog.amount(c.public,guest,"battery"))==before+1,"guest has the cell",8.): return
	await step(120)
	check(game.ground.target(p).is_empty() and int(catalog.amount(c.public,1,"battery"))==original and int(c.public.supplies.battery)==total+1,"no duplicate after holding the light")
	await join_at("done")
	await step(20 if host else 4)
