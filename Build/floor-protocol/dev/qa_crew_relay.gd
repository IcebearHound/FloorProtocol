extends "res://dev/qa_bedside_relay.gd"
## One host and two independently controlled residents, each with its own
## preferences. Files are barriers and observations, never gameplay input.
const SIDES=["host","guest","third"]

func expected_event(): return "D1-01"

func owner_route():
	var used=[]
	for i in 8:
		var skin=game.cast.seat_skin(3,game.cast.uniform(3),used)
		check(game.cast.allowed(skin) and skin not in used,"distinct clothes for eight identical preferences")
		used.append(skin)
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.host_game()
	game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","loopback room created"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==3,"two guests registered",60.): return
	if not await join_at("admitted"): return
	await game.campaign_loading.begin()
	if not await wait_for(func():return ready() and c.ready_peers.size()==2,"all three on the same map",240.): return
	await play_scene()

func guest_route():
	if "--relay-third" in OS.get_cmdline_user_args():
		side="third"
		game.reconnect_token="floor-protocol-independent-third-resident"
		game.display_name="小满"
		game.select_post(2)
		check(game.selected_skin==game.cast.uniform(2),"choosing a different post changes the uniform")
	if not await wait_for(func():return marked("lobby"),"room is open",60.): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(func():return game.phase=="lobby" and game.roster.size()==3,"three visible seats",30.): return
	if not await join_at("admitted"): return
	if not await wait_for(ready,"local arrival",240.): return
	await play_scene()

func join_at(label: String) -> bool:
	write(side+"-"+label)
	return await wait_for(func():return SIDES.all(func(s):return marked(s+"-"+label)),"together: "+label,140.)

class WalkCapture extends Node:
	var tracks={}
	func _process(_delta):
		for body in tracks: tracks[body].append(body.avatar.global_position)

func check_walk(id: int,track: Array):
	# Measure the visible rig, not the authoritative capsule or just the
	# destination. Discard the stationary lead-in and tail of the walk.
	var moving=0
	var still=0
	var largest=0.
	for i in range(1,track.size()):
		var d=track[i].distance_to(track[i-1])
		largest=maxf(largest,d)
		if track[i].distance_to(track[0])<.06 or track[i].distance_to(track[-1])<.06: continue
		moving+=1
		if d<.001: still+=1
	print("CREW_WALK ",side," peer=",id," frames=",moving," still=",still," peak_m=",largest)
	check(moving>=4 and still*4<=moving and largest<.23,"continuous remote steps: "+str(id))

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(24)
	if not await join_at("spawn"): return
	var skins=[]
	var starts={}
	if side=="third": check(p.avatar.appearance==game.cast.uniform(2),"the actual crew wears the selected post")
	if DisplayServer.get_name()!="headless":
		var portraits=[]
		for body in game.players.values():
			portraits.append(preload("res://scripts/campaign/phone_avatar.gd").player_texture(c,body))
		await RenderingServer.frame_post_draw
		for i in portraits.size(): portraits[i].get_image().save_png(dir.path_join(side+"-crew-"+str(i)+".png"))
	for id in game.players:
		var body=game.players[id]
		starts[id]=body.position
		skins.append(body.avatar.appearance)
		print("CREW_SPAWN ",id," slot=",c.Layout.assignment(c,id).slot," at=",body.position-c.ORIGIN," skin=",body.avatar.appearance)
		check(body.avatar.appearance==game.roster[id].skin,"spawned the assigned costume")
	check(skins.size()==3 and skins.count(skins[0])==1 and skins[1]!=skins[2],"three distinct costumes")
	if not await join_at("walk"): return
	# Sample after Player (0) and StaffAvatar (100). The tree's process_frame
	# signal still sees the previous render's offset on the new physics pose.
	var capture=WalkCapture.new()
	capture.process_priority=200
	for body in game.players.values():
		if not body.local: capture.tracks[body]=[]
	root.add_child(capture)
	var revision=p.trail_revision
	key(KEY_W); await step(68); key(KEY_W,false)
	await step(30)
	for body in capture.tracks: check_walk(body.peer_id,capture.tracks[body])
	capture.free()
	check(p.trail_revision==revision,"ordinary walk needs no correction")
	print("CREW_LOCAL ",p.peer_id," travel=",p.position.distance_to(starts[p.peer_id])," at=",p.position-c.ORIGIN)
	FileAccess.open(dir.path_join(str(p.peer_id)+".pos"),FileAccess.WRITE).store_var(p.position)
	if not await join_at("walked"): return
	await step(32)
	for id in game.players:
		var body=game.players[id]
		var destination=FileAccess.open(dir.path_join(str(id)+".pos"),FileAccess.READ).get_var()
		print("CREW_OBSERVED ",id," travel=",body.position.distance_to(starts[id])," error=",body.position.distance_to(destination)," at=",body.position-c.ORIGIN)
		check(body.position.distance_to(starts[id])>.45 and body.position.distance_to(destination)<.18,"other screens agree on movement: "+str(id))
	if not await join_at("checked"): return
	# Stress a lost trail: a rejected movement must not leave the client
	# walking permanently out of sync with both other screens.
	var anchor=p.position
	if side=="third":
		p.set_physics_process(false)
		p.position+=Vector3(8.,0,0)
		p.campaign_pose_history.clear()
		await wait_for(func():return p.position.distance_to(anchor)<.18,"bad trail reconciled to host",3.)
		p.set_physics_process(true)
	if not await join_at("correction"): return
	var before={}
	for id in game.players: before[id]=game.players[id].position
	key(KEY_S); await step(32); key(KEY_S,false)
	await step(24)
	FileAccess.open(dir.path_join(str(p.peer_id)+".return"),FileAccess.WRITE).store_var(p.position)
	if not await join_at("back"): return
	await step(20)
	for id in game.players:
		var body=game.players[id]
		var destination=FileAccess.open(dir.path_join(str(id)+".return"),FileAccess.READ).get_var()
		print("CREW_RETURN ",id," at=",body.position-c.ORIGIN," error=",body.position.distance_to(destination))
		check(body.position.distance_to(before[id])>.35 and body.position.distance_to(destination)<.18,"movement resumed: "+str(id))
	await join_at("done")
