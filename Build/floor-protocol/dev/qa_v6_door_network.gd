extends SceneTree
func _initialize():
	root.unfocusable=true
	call_deferred("run")
func run():
	var probe=Probe.new(); probe.name="DoorNetworkProbe"; root.add_child(probe)
class Probe extends Node:
	var game
	var c
	var host=false
	var other=0
	var acknowledgments={}
	var checks=[]
	var failures=[]
	var done=false
	func check(ok: bool,label: String):
		checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
		if not ok: failures.append(label)
	func wait_for(condition: Callable,seconds=12.0) -> bool:
		var until=Time.get_ticks_msec()+int(seconds*1000)
		while not condition.call() and Time.get_ticks_msec()<until: await get_tree().create_timer(.05).timeout
		return condition.call()
	func _ready():
		host="--door-host" in OS.get_cmdline_user_args()
		game=load("res://scenes/main.tscn").instantiate(); get_tree().root.add_child(game); await get_tree().process_frame; await get_tree().process_frame
		c=game.campaign; c.model.save_path="user://qa-v6-door-network-"+("host" if host else "client")+".json"
		game.reconnect_token=("door-network-"+str(OS.get_process_id())).sha256_text()
		if host:
			game._reset_network(); var peer=ENetMultiplayerPeer.new(); peer.set_bind_ip("127.0.0.1")
			if peer.create_server(34573,1)!=OK: check(false,"test port available"); await finish(); return
			multiplayer.multiplayer_peer=peer; game.authority=true; game.practice=false; game.phase="lobby"
			game.roster={1:{"name":game.display_name,"role":game.selected_role,"skin":game.selected_skin}}
			if not await wait_for(func():return game.roster.size()==2,30): check(false,"client joins host"); await finish(); return
			game.start_campaign(false)
			if not await wait_for(func():return other!=0 and c.ready_peers.has(other),180): check(false,"both campaign maps ready"); await finish(); return
			await exercise()
		else:
			game.join_game("127.0.0.1:34573")
			if not await wait_for(func():return c.active and is_instance_valid(game.local_player),180): check(false,"campaign ready"); await finish(); return
			freeze(); ready_peer.rpc_id(1)
			if not await wait_for(func():return done,120): check(false,"host completes network exercise"); await finish()
	func freeze():
		game.set_process(false); game.set_physics_process(false); c.set_process(false)
		for p in game.players.values(): p.set_physics_process(false); p.set_process_unhandled_input(false)
	@rpc("any_peer","call_remote","reliable")
	func ready_peer(): other=multiplayer.get_remote_sender_id()
	@rpc("authority","call_remote","reliable")
	func request_action(key: String,at: Vector3):
		game.local_player.global_position=at; game.local_player.target_pos=at
		await get_tree().physics_frame; await get_tree().physics_frame
		c.request_door(key)
	@rpc("authority","call_remote","reliable")
	func inspect(sequence: String,key: String,opened: bool,angle: float):
		await get_tree().physics_frame; c.update_doors(10)
		var pivot=c.door_pivot(key); var actual=float(pivot.get_meta("opening",0.0)) if pivot.get_meta("door_motion","") in ["shutter","sliding"] else pivot.rotation.y
		var ok=c.public.flags.get(key+"_open",false)==opened and absf(actual-angle)<.001
		ok=ok and pivot.get_meta("passage_link").enabled==opened
		check(ok,sequence+": client receives matching state, physical pose and navigation link")
		ack.rpc_id(1,sequence,ok)
	@rpc("any_peer","call_remote","reliable")
	func ack(sequence: String,ok: bool):
		if multiplayer.get_remote_sender_id()==other: acknowledgments[sequence]=ok
	func exercise():
		freeze()
		for house in c.Layout.HOUSES:
			for base in ["garden_door_left","garden_door_right","garage_front","garage_rear"]:
				var key=c.Layout.scoped(house,base); var target=c.targets[key]; var pivot=c.door_pivot(key)
				var center=target.global_position; var overhead=base.begins_with("garage_")
				for side in [-1,1]:
					for opened in [true,false]:
						var normal=Vector3.BACK
						# Sliding leaves park beside a wall; operate from the real
						# doorway, not an impossible standing point inside that wall.
						var at=center+normal*side*(3.4 if overhead else .5); at.y=c.ORIGIN.y+(.5 if not overhead else .02)
						game.players[other].global_position=at; game.players[other].target_pos=at
						await get_tree().physics_frame; request_action.rpc_id(other,key,at)
						var label=key+" side "+str(side)+(" open" if opened else " close")
						check(await wait_for(func():return c.model.flag(key+"_open")==opened,3),label+": client RPC accepted by authority")
						c.update_doors(10)
						var angle=float(pivot.get_meta("opening",0.0)) if pivot.get_meta("door_motion","") in ["shutter","sliding"] else pivot.rotation.y
						inspect.rpc_id(other,label,key,opened,angle)
						check(await wait_for(func():return acknowledgments.has(label),3) and acknowledgments.get(label,false),label+": remote state and pose agree")
		check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"host never captures native cursor")
		finish_remote.rpc_id(other); await get_tree().create_timer(.4).timeout; await finish()
	@rpc("authority","call_remote","reliable")
	func finish_remote(): await finish()
	func finish():
		if done: return
		done=true
		var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
		FileAccess.open(output.path_join("v6-door-network-"+("host" if host else "client")+".json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
		game.return_menu(); game.free()
		for i in 4: await get_tree().process_frame
		get_tree().quit(0 if failures.is_empty() else 1)
