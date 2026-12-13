extends "res://dev/qa_custody_relay.gd"
## Run two injured players at the cabinet. One intentional fixture setup;
## after that the stock, poses, controls and disk records are authoritative.
const Care=preload("res://scripts/campaign/facility_care.gd")

func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"two on the floor",30.): return
	var guest=game.players[game.players.keys().filter(func(id):return id!=1)[0]]
	var owner=game.players[1]
	var station=game.world.targets[Care.KEY]
	var slot=c.facility_story.medical
	if not await join_at("floor"): return
	if host:
		game.director.automatic=false; game.monsters.automatic=false
		for member in [guest,owner]:
			var at=station.position+Vector3(.57 if member==guest else -.57,.01-station.position.y,1.58)
			member.position=at; member.target_pos=at; member.last_safe=at; member.position_revision+=1
			c.vitals.damage(member,90 if member==guest else 45)
	if not await wait_for(func():return owner.health==55 and guest.health==10 and game._near(p,Care.KEY),"two patients",8.): return
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT; event.position=root.size*.5
	for down in [true,false]:
		event.pressed=down; Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
	await point_at(station.area)
	if not check(p.aim_target()==Care.KEY and game.pointer.gameplay(),"real focus and reach"): return
	if not host: await take(KEY_H)
	if not await join_at("aim"): return
	check((game.guidance.selected==Care.KEY)==(not host),"only the requesting player takes a detour")
	if not host: key(KEY_E)
	if not await wait_for(func():return slot.slide>.25 and guest.hold_key==Care.KEY,"both see the first draw",6.): return
	await shot("pull")
	if not await wait_for(func():return game.state.medical_uses==1 and guest.health==60 and not slot.packs[0].visible,"treatment on both screens",6.): return
	await step(8)
	check(game.guidance.selected!=Care.KEY and not game.guidance.medical_detour,"guest returns to route even with missing health")
	await step(186)
	check(game.state.medical_uses==1 and guest.station_latched and owner.health==55,"continuous hold cannot take both")
	if not host: key(KEY_E,false)
	if not await wait_for(func():return not guest.station_latched,"real release",6.): return
	if not await join_at("released"): return
	key(KEY_E)
	if not await wait_for(func():return game.state.medical_uses==0 and not slot.packs[1].visible,"last pack taken",7.): return
	await step(18); key(KEY_E,false)
	check((guest.health==60 and owner.health==100) or (guest.health==100 and owner.health==55),"one winner for the last pack")
	await shot("empty")
	if host:
		var disk=c.State.new()
		if not check(disk.load_game(c.model.save_path),"read host checkpoint"): return
		var saved=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
		check(saved.medical_uses==0 and [guest,owner].all(func(m):return disk.data.facility_players[c.member_tokens[m.peer_id]].health==m.health),"both recoveries and exact cabinet on disk")
	await join_at("done")
