extends "res://dev/qa_custody_relay.gd"
## Two copies, two clocks. The visitor punches on their own keyboard and
## sees the numbered roll rescue the host in another room.
const TimeCard=preload("res://scripts/campaign/ninth_shift.gd")

func mark_peer(actor,where: Vector3):
	actor.position=where; actor.target_pos=where; actor.last_safe=where
	actor.position_revision+=1

func play_scene():
	p=game.local_player
	write(side+"-arrived")
	if not await wait_for(func():return marked(("guest-" if host else "host-")+"arrived"),"second desk online",180.): return
	if not await wait_for(func():return game.players.size()==2 and game.state.elapsed>3.,"both ready",24.): return
	var guest_id=game.players.keys().filter(func(id):return id!=1)[0]
	var subject=TimeCard.PRESS[4]
	var station=TimeCard.PRESS[1] if host else subject
	var face=game.world.targets[station]
	if host:
		game.monsters.automatic=false; game.director.automatic=false
		game.state.power_done=true
		for id in game.players:
			var desk=TimeCard.PRESS[1] if id==1 else subject
			var spot=game.world.targets[desk].position+Vector3.LEFT*1.32
			spot.y=.01
			mark_peer(game.players[id],spot)
	if not await wait_for(func():return p.position.distance_to(face.position)<2.3 and game.state.power_done,"both lit",8.): return
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT; click.position=root.size*.5
	for down in [true,false]:
		click.pressed=down; Input.parse_input_event(click.duplicate()); Input.flush_buffered_events()
	await point_at(face.area)
	if not check(game.pointer.gameplay() and p.aim_target()==station,"facing "+station): return
	if not await join_at("clock"): return
	if not host: key(KEY_E)
	var clock=game.field_devices.spare.clocks[subject]
	if not await wait_for(func():return clock.step>=4 and clock.step<=7,"both see the visitor's spring wind",6.): return
	if not await wait_for(func():return clock.step==9,"same release window",5.): return
	if not host: key(KEY_E,false)
	if not await wait_for(func():return TimeCard.armed(game.state) and clock.card.visible,"both clocks have the one signed copy",5.): return
	if not check(game.state.spare_09.signed==game.players[guest_id].name_tag and game.state.spare_09.station==subject,"visitor signed"): return
	if not await join_at("signed"): return
	if host:
		key(KEY_E); await step(35); key(KEY_E,false)
		if not check(p.hold_progress==0. and game.state.spare_09.station==subject,"cannot punch at the other desk"): return
		mark_peer(p,Vector3(20.3,.01,6.6))
		await point_at(game.world.targets.hide_supply.area)
		p.safe_until=0.
		var s=game.state
		if not check(game.director.spawn_mimic(),"host encounter"): return
		s.mimic_target=1; s.mimic=Vector3(20.3,0,5.05)
		s.mimic_attack_after=0.; s.mimic_reveal_until=s.elapsed+15.
	if not await wait_for(func():return game.state.get("grip",{}).get(1,0.)>.21,"both see the contact",9.): return
	if not await wait_for(func():return TimeCard.used(game.state) and not game.state.mimic_active,"both see the release",7.): return
	await step(16)
	check(game.state.spare_09.taken==game.players[1].name_tag and not game.players[1].downed and clock.stamp.text.contains("签 退"),"rescued the owner, signed out once")
	await join_at("rescued")
