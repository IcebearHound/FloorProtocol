extends "res://dev/qa_custody_relay.gd"
## One real guest under a B3 locker inspection. Pass --shelter-rescue on
## both peers to down the host across the exit after the breath check.
## Reuse the facility lobby/resume handshake, not the crate scenario.
const KEY="hide_supply"
var hidden_id=0

func step_name() -> String:
	return game.lockers.check_for(game.players[hidden_id]).get("stage","")

func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"both peers inside",25.): return
	hidden_id=game.players.keys().filter(func(id):return id!=1)[0]
	var guest=game.players[hidden_id]
	var where=game.world.dressing.lockers[KEY].exit_position()
	var rescue="--shelter-rescue" in OS.get_cmdline_user_args()
	if not await join_at("ready"): return
	if host:
		game.monsters.automatic=false; game.director.automatic=false
		guest.position=where; guest.target_pos=where; guest.last_safe=where; guest.position_revision+=1
	if not await wait_for(func():return guest.position.distance_to(game.world.targets[KEY].position)<2.7,"guest enters aisle",10.): return
	if not host:
		var mouse=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT; mouse.pressed=true; mouse.position=root.size*.5
		Input.parse_input_event(mouse); Input.flush_buffered_events()
		var release=mouse.duplicate(); release.pressed=false
		Input.parse_input_event(release); Input.flush_buffered_events()
		await point_at(game.world.targets[KEY].area)
		if not check(p.aim_target()==KEY and game.pointer.gameplay() and game.expedition.cabinets.available(p,KEY),"guest has a live E prompt"): return
		await shot("front")
	if not await join_at("aimed"): return
	if host:
		var m=game.state.monsters[0]
		var face=game.lockers.exterior(KEY)
		m.pos=game.lockers.Levels.seated(game.world.targets[KEY].position)+face*1.05
		m.yaw=atan2(-face.x,-face.z)
		write("aisle")
	else:
		if not await wait_for(func():return marked("aisle"),"patrol on its mark"): return
		await take()
	if not await wait_for(func():return guest.hidden,"entered via guest key",5.): return
	if host: game.monsters.automatic=true
	check(game.state.hide_spots.get(KEY)==hidden_id and not game.expedition.cabinets.available(guest,KEY),"one guest owns the locker")
	if not await wait_for(func():return step_name()=="look","real inspector reaches guest",10.): return
	check(game.lockers.check_for(p).is_empty()==host,"only the occupant is being checked")
	await shot("listener")
	if not host: key(KEY_SHIFT)
	if not await wait_for(func():return game.lockers.check_for(guest).get("air",0.)>.44,"server and guest see the same held breath",3.): return
	await shot("hold")
	if not await wait_for(func():return step_name()=="" and guest.hide_cabinet.get("calmed",0.)>game.state.elapsed,"successful breath on both peers",4.): return
	if not host: key(KEY_SHIFT,false)
	if not await join_at("safe"): return
	if host: game.monsters.automatic=false
	if rescue:
		if host:
			p.position=guest.hide_return; p.position_revision+=1
			c.vitals.down(p)
		if not await wait_for(func():return game.players[1].downed and game.players[1].position.distance_to(where)<.15,"both see the patient at the only exit",5.): return
		if not await join_at("blocked"): return
	if not host: await take()
	if not await wait_for(func():return not guest.hidden and game.state.hide_spots.is_empty(),"guest exits and clears occupancy",5.): return
	await step(20)
	check(guest.collision_mask==9 and not guest.downed,"both see guest walking again")
	if rescue:
		if not host: await point_at(game.players[1])
		if not await wait_for(func():return c.vitals.can_reach(guest,game.players[1]),"guest can assist the host from the side",5.): return
		check(guest.position.distance_to(where)>.54 and game.players[1].position.distance_to(where)<.15,"patient stays put and the guest clears the body")
	else:
		check(guest.position.distance_to(where)<.15,"the free aisle keeps the original exit")
	await shot("released")
	if not await join_at("done"): return
	await step(30 if host else 3)
