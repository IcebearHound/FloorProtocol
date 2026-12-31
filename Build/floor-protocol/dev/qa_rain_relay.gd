extends "res://dev/qa_bedside_relay.gd"
## Two native ENet clients. Start with the actual pause save made just after
## taking the map. Only the two starting poses are staged. Do not set a
## chase state, visibility, inventory, target or simulation clock.
const Walk=preload("res://scripts/campaign/rain_walk.gd")
const Street=Walk.Ground
const COLLECTOR=Vector3(5.65,.15,-59.41)
const WITNESS=Vector3(-10.55,.15,-57.25)
const FINISH=Vector3(-10.55,.15,-59.41)

func expected_event(): return "D1-05"

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file),"the saved walk from rainwalk"): return
	var f=c.model.data.five_day
	var rain=f.world.get("rain",{})
	if not check(f.event==expected_event() and f.done.has("paper_map") and rain.get("mode","")=="track" and int(rain.peer)==1,"map collected by this host, still inside shop"): return
	if not check(c.model.save_game(),"make an isolated lobby copy"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"second resident joined"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both on the same street",480.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest reaches the saved street",480.): return
	await play_scene()
	key(KEY_ALT,false)

func walk_state() -> Dictionary:
	return c.public.five_day.world.get("rain",{})

func street_start() -> bool:
	if host:
		for id in game.players:
			var at=Street.road(c,c.ORIGIN+(COLLECTOR if id==1 else WITNESS))
			if not check(at.is_finite(),"start on a walkable street"): return false
			var pawn=game.players[id]
			pawn.global_position=at; pawn.target_pos=at; pawn.last_safe=at; pawn.velocity=Vector3.ZERO
			pawn.campaign_pose_history.clear()
			if id!=1: c._restore_pose.rpc_id(id,at)
	var mark=c.ORIGIN+(COLLECTOR if host else WITNESS)
	if not await wait_for(func():return p.global_position.distance_to(mark)<.45,"both on their marks",12.): return false
	p.yaw=PI*.5; p.pitch=0.; p.face_yaw(p.yaw)
	await step(21)
	return await join_at("westbound")

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(12)
	if not await join_at("loaded"): return
	if not check(walk_state().get("mode","")=="track" and c.public.five_day.done.has("paper_map"),"the live ticket survived lobby Continue"): return
	if not check(p.camera.get_children().all(func(child):return child.get_script()!=Walk.Stage.Keeper),"no fitting sample on the playable camera"): return
	if not await street_start(): return
	var health=p.health
	var turned=0
	if host:
		if not await walk_line("walking home, face west",c.ORIGIN+FINISH): return
	else:
		if not await wait_for(func():return walk_state().get("mode","")=="closing","keeper follows the other resident",60.): return
		if not check(not p.shoulder.applied and not game.ui_block,"guest can turn their head"): return
		turned=Time.get_ticks_msec()
		key(KEY_ALT)
	if not await wait_for(func():return walk_state().get("mode","")=="held","remote eye contact stops the real pursuer",30.): return
	var rain=walk_state()
	var prior=Street.read(rain.at)
	check(int(rain.peer)==1 and not p.downed,"the map, not the observer, is the target")
	check(p.shoulder.applied!=host,"only the guest is looking over a shoulder")
	if host:
		check(not Street.watching(c,p,c.ORIGIN+prior+Vector3.UP*1.47,Walk.GAZE),"the host never looked back")
	else:
		print("RAIN_RELAY guest turn to hold: ",Time.get_ticks_msec()-turned," ms")
		var stage=c.five_day.rain.scene
		if not check(is_instance_valid(stage) and stage.coat.is_visible_in_tree(),"guest sees the same keeper"): return
		await shot("held")
	if not await wait_for(func():return walk_state().get("mode","")=="held" and walk_state().time>.78,"the held pose lasts",25.): return
	var witness=game.multiplayer.get_peers()[0] if host else p.peer_id
	if not await wait_for(func():return walk_state().get("witnesses",[])==[witness],"only the guest who looked earns the sighting",8.): return
	print("RAIN_RELAY ",side," held for ",walk_state().time,"s drift=",prior.distance_to(Street.read(walk_state().at)),"m")
	check(prior.distance_to(Street.read(walk_state().at))<.03,"neither boot advances on either peer")
	if not host:
		var mantle=c.five_day.rain.scene.coat
		check(mantle.position.distance_to(prior)<.03,"the visible boots line up with the host")
	if not await join_at("witnessed"): return
	if not host: key(KEY_ALT,false)
	if not await wait_for(func():return walk_state().get("mode","")=="closing" and prior.distance_to(Street.read(walk_state().at))>1.,"both see it moving after the guest turns away",30.): return
	check(p.health==health and not p.captured and c.public.five_day.done.has("paper_map"),"no premature damage or lost kit")
	await join_at("resumed")
