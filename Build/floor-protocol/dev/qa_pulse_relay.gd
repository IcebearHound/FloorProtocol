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
	var args=OS.get_cmdline_user_args()
	if "--stamp-return" in args:
		await stamp_return()
		return
	if "--sealed-bag" in args or "--timeout-bag" in args:
		await departure_disconnect("--timeout-bag" in args)
		return
	await step(28 if host else 3)

# --stamp-return on both peers: leave the running train and rejoin with
# the original local profile. No second E press or manually restored seal.
func stamp_return():
	if host:
		var prior=game.players.keys().filter(func(id):return id!=1)[0]
		var token=c.member_tokens[prior]
		write("stamp-ready")
		if not await wait_for(func():return not game.players.has(prior),"guest leaves the platform",30.): return
		var disk=c.State.new()
		if not check(disk.load_game(c.model.save_path),"read the offline platform checkpoint"): return
		check(disk.data.facility_players[token].get("platform_signed")==true,"save the stamp with the absent guest")
		check(not game.state.metro.verified.has("p"+str(prior)) and not game.subway.pulse.gaze.has(prior),"release old registration and partial views")
		write("stamp-parked")
		if not await wait_for(func():return game.players.size()==2,"guest returns to a running transfer",90.): return
	else:
		if not await wait_for(func():return marked("stamp-ready"),"the host noted the original seat",10.): return
		game.return_menu()
		if not await wait_for(func():return marked("stamp-parked"),"host parked the guest",30.): return
		game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(func():return ready() and game.subway.active() and game.players.size()==2,"rejoin on the same platform",120.): return
	var guest=game.players.keys().filter(func(id):return id!=1)[0]
	if not await wait_for(func():return game.state.metro.verified.get("p"+str(guest),false),"stamp follows returning guest",8.): return
	check(game.state.metro.verified.size()==1 and game.state.metro.escort==1 and game.state.metro.inspected.has("metro_lights"),"no extra stamp or lost shared checks")
	await join_at("stamp-returned")

# Add --sealed-bag or --timeout-bag on both peers. Spend one battery after
# the last playable save, then actually disconnect from the closed service.
func departure_disconnect(timeout: bool):
	if not host:
		if await wait_for(func():return marked("exit-seat"),"doors closed or shift over",12.): game.return_menu()
		return
	var id=game.players.keys().filter(func(peer):return peer!=1)[0]
	var guest=game.players[id]
	var token=c.member_tokens[id]
	guest.supplies.battery=1; guest.battery=20.; guest.inventory.action_until=0.
	var spent=game.state.supplies_used
	if not check(c.facility_story.checkpoint(),"playable station checkpoint"): return
	game.expedition.action(guest,"use_supply","battery")
	if not check(guest.supplies.battery==0 and game.state.supplies_used==spent+1,"guest spends a cell after the save"): return
	var m=game.state.metro
	if timeout:
		game.state.remaining=.01
		if not await wait_for(func():return game.phase=="result","station timeout",4.): return
	else:
		m.facts.destination="回收站"
		for k in game.subway.FACTS: m.inspected[k]=true
		for actor in game.players.values():
			m.verified["p"+str(actor.peer_id)]=true
			game.subway.move_player(actor,Vector3(3,0,53 if actor==p else 55))
		m.actors[m.escort].mode="boarded"
		game.subway.request_depart(p)
		if not check(m.stage=="ambush","committed wrong train"): return
	write("exit-seat")
	if not await wait_for(func():return not game.players.has(id),"passenger left",12.): return
	var disk=c.State.new()
	if not check(disk.load_game(c.model.save_path),"load the pre-loss checkpoint"): return
	var world=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
	var bag=disk.data.facility_players[token]
	check(world.metro.stage=="docked" and world.supplies_used==spent and bag.counts.battery==1 and bag.battery==20.,"bag, charge and supply history roll back together")
	check(c.model.data.facility_players[token].counts.battery==1,"the next result save cannot reapply the later debit")
