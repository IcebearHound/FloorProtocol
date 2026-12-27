extends "res://dev/qa_maintenance.gd"
## A transfer save, authored walls and direct server input. One final
## live hold goes through the normal InputMap and 20 Hz packet dispatch.
const Clock=preload("res://scripts/campaign/ninth_shift.gd")
const Note=preload("res://scripts/campaign/ninth_notice.gd")

func stand(key: String,dist:=1.26) -> bool:
	var at=game.world.targets[key].position
	var pos=at+game.orders.labels[key].global_basis.z.normalized()*dist
	pos.y=0.
	floor_test.pose(pos,at)
	return check(p.aim_target()==key and Clock.facing(game,p,key),"ray from the aisle: "+key+" got "+p.aim_target())

func press(key: String,down: bool,ticks: int,busy:=false):
	var packet={"yaw":p.yaw,"pitch":p.pitch,"pos":p.position,"hold":down,"target":key,"busy":busy,"grasp":down}
	for i in ticks:
		game.state.elapsed+=.05
		game._accept_input(p.peer_id,packet)
		game._tick_players(.05)

func capture(frame: String):
	if DisplayServer.get_name()=="headless": return
	for i in 5: await process_frame
	await floor_test.shot(frame)

func save_row() -> Dictionary:
	return bytes_to_var(Marshalls.base64_to_raw(c.model.data.facility_snapshot))

func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	await floor_test.wait(.5)
	game.set_physics_process(false); p.set_physics_process(false)
	var s=game.state
	var bench=game.field_devices.spare
	var k=Clock.PRESS[4]
	if not check(bench.visible and bench.pages.size()==6 and bench.clocks.size()==5 and not bench.clocks.has(Clock.Pair.STATION),"eleven existing faces, archive viewer untouched"): return
	for note in Clock.NOTES:
		stand(note)
		if note!=Clock.NOTES[1]: continue
		await capture("register")
		await key_event(KEY_E,true)
		await capture("reading")
		await key_event(KEY_E,false)
	check(not s.orders[1].seen and not s.has("spare_09"),"handling a note never files a legacy order")
	check(Note.memory({},Clock.NOTES[3]).is_empty() and Note.memory({"evidence":{"morning_bowl":true}},Clock.NOTES[3]).contains("圈"),"the bowl comes back only for those who saw it")
	for station in Clock.PRESS: stand(station)
	if not stand(k): return
	await capture("unpowered")
	press(k,true,72); press(k,false,1)
	check(not s.has("spare_09") and p.hold_progress==0. and Clock.nearest(game,p,k).is_empty(),"power interlock")
	s.power_done=true
	check(Clock.nearest(game,p,"")==k and Clock.nearest(game,p,Clock.PRESS[0])==Clock.PRESS[0],"closest bench or selected route")
	press(k,true,41); press(k,false,1)
	check(not s.has("spare_09") and p.hold_key=="","early release")
	press(k,true,72); press(k,false,1,true)
	check(not s.has("spare_09") and p.hold_key=="","loss of focus cannot sign")
	press(k,true,72); p.yaw+=PI; press(k,false,1)
	check(not s.has("spare_09") and p.hold_key=="","forged target never signs")
	stand(k)
	press(k,true,101)
	check(Clock.cooling(s)>0. and p.station_latched and p.hold_progress==0. and not s.has("spare_09"),"overrun jams and latches")
	press(k,true,88)
	check(Clock.cooling(s)==0. and p.station_latched and p.hold_progress==0.,"holding through cooldown never restarts")
	press(k,false,1)
	if not check(Clock.permitted(game,p,k),"ready to sign"): return
	await capture("ready")
	game.set_physics_process(true)
	await key_event(KEY_E,true)
	var limit=s.elapsed+6.
	while p.hold_progress<2. and s.elapsed<limit: await physics_frame
	if not check(p.hold_key==k and p.hold_progress>=2.,"real E hold on the spring"): return
	await capture("winding")
	while p.hold_progress<Clock.NINTH+.11 and s.elapsed<limit: await physics_frame
	if not check(p.hold_progress>=Clock.NINTH and p.hold_progress<Clock.LIMIT,"ninth lamp is lit"): return
	await capture("release")
	await key_event(KEY_E,false)
	await floor_test.wait(.5)
	game.set_physics_process(false)
	if not check(Clock.armed(s) and bench.clocks[k].card.visible and bench.clocks[k].signature.text==p.name_tag.left(9),"named duplicate feeds out of the chosen clock"): return
	await capture("signed")
	var receipt=s.spare_09.duplicate(true)
	check(Clock.armed(save_row()) and save_row().spare_09==receipt and Clock.nearest(game,p,k)=="","shared receipt persisted, pin retired")
	stand(Clock.PRESS[1]); press(Clock.PRESS[1],true,71); press(Clock.PRESS[1],false,1)
	check(receipt==s.spare_09 and p.hold_progress==0.,"other clocks cannot issue copies")
	s.elapsed=ceilf(s.elapsed/48.)*48.+8.
	floor_test.pose(Vector3(20.3,0,6.6),game.world.targets.hide_supply.position)
	p.safe_until=0.
	if not check(game.director.spawn_mimic(),"spawn"): return
	var threat=Vector3(20.3,0,5.05)
	s.mimic=threat
	s.mimic_attack_after=0.
	s.mimic_reveal_until=s.elapsed+16.
	attack(18)
	check(s.grip.get(p.peer_id,0.)>.5 and Clock.armed(s),"a partial grip does not spend the token")
	floor_test.pose(p.position,threat+Vector3.UP*1.5)
	attack(3)
	check(s.grip.is_empty() and s.mimic_watched and Clock.armed(s),"eye contact saves the extra life")
	floor_test.pose(p.position,game.world.targets.hide_supply.position)
	attack(32)
	if not check(Clock.used(s) and not p.downed and not s.mimic_active and s.grip.is_empty(),"only an uninterrupted lethal grip takes the replacement"): return
	check(Clock.used(save_row()) and s.mimic_repel_until>s.elapsed+8.,"departure persisted and opens an escape window")
	await capture("spent")
	s.elapsed+=10.
	if not check(game.director.spawn_mimic(),"second encounter"): return
	s.mimic=threat; s.mimic_attack_after=0.; s.mimic_reveal_until=s.elapsed+16.
	attack(32)
	check(p.downed and not Clock.substitute(game,p),"one rescue only")

func attack(ticks: int):
	for i in ticks:
		game.state.elapsed+=.05
		game.director.tick_mimic(.05)
