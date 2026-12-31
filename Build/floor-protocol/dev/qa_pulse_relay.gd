extends "res://dev/qa_custody_relay.gd"
## Two separate local players and profiles. Only the host positions the
## players; both clients must aim, measure and issue their own commands.
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")

func stand(target: String,at: Vector3) -> bool:
	if host:
		var member=game.players[game.players.keys().filter(func(id):return id!=1)[0]]
		member.position=at; member.target_pos=at; member.last_safe=at; member.position_revision+=1
	if not await wait_for(func():return game.players.values().any(func(other):return other.peer_id!=1 and other.position.distance_to(at)<.2),"guest at "+target,7.): return false
	if not host:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.position=root.size*.5
		for down in [true,false]:
			event.pressed=down; Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
		await point_at(game.world.targets[target].area)
		if not check(game.pointer.gameplay() and p.aim_target()==target,"guest sight "+target): return false
	return await join_at(target)

func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"two on the floor",30.): return
	if not await join_at("inside"): return
	if host: game.subway.begin()
	if not await wait_for(func():return game.state.get("metro",{}).get("stage")=="docked" and game.world.targets.has("person_n1"),"docked",22.): return
	check(game.subway.truth.is_empty()==(not host),"private identity stays with host")
	if not await stand("metro_register",Vector3(-5.91,0,60.5)): return
	if not host: key(KEY_E)
	if not await wait_for(func():return game.state.metro.verified.size()==1 and not game.state.metro.verified.has("p1"),"signature belongs to guest",5.): return
	if not host: key(KEY_E,false)
	if not await stand("metro_lights",Vector3(-.55,0,45.)): return
	if not host:
		if not await wait_for(func():return game.subway.pulse.gaze.has(p.peer_id),"client sees gauge",2.): return
		await shot("sight")
	if not await wait_for(func():return game.state.metro.inspected.has("metro_lights"),"guest sight punched the ticket",5.): return
	for i in 2:
		var k=Pulse.key(i)
		if not await stand(k,game.state.metro.actors[i].pos+Vector3.RIGHT*1.7): return
		if not host: key(KEY_E)
		if not await wait_for(func():return not game.state.metro.actors[i].sample.is_empty(),"guest pulse "+str(i),5.): return
		if not host: key(KEY_E,false)
		check(game.state.metro.escort==-1,"no auto selection")
	if not await join_at("measured"): return
	if not host:
		game.request_action(Pulse.FOLLOW,Pulse.serial(game.state.metro,0)) # facing B
		await step(24)
		if not check(game.state.metro.issued==0,"cannot sign for A while facing B"): return
		await take(MOUSE_BUTTON_LEFT)
	if not await wait_for(func():return game.state.metro.escort==1 and game.state.metro.issued==1,"one shared ticket",6.): return
	if not host:
		await shot("stub")
		await take(KEY_R)
		await shot("ledger")
	else:
		c.facility_story.checkpoint()
		var saved=c.State.new()
		if not check(saved.load_game(c.model.save_path),"read host checkpoint"): return
		var state=bytes_to_var(Marshalls.base64_to_raw(saved.data.facility_snapshot))
		check(state.metro.escort==1 and state.metro.actors[1].sample==game.state.metro.actors[1].sample,"guest choice persists on host")
	if not await join_at("done"): return
	await step(28 if host else 3)
