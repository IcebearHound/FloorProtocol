extends "res://dev/qa_five_day_continuous.gd"
## Deterministic full-party coverage in a fresh, isolated campaign. Instantiate
## all eight player rigs on the host. qa_bed_rest_relay drives a second real
## peer and checks live input and replication separately.
var sleep
var ward

func at_bed(id: int):
	var bed=sleep.target(id); var peer=game.players[id]
	peer.global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	peer.target_pos=peer.position

func step_rest(seconds: float):
	c.model.data.total_time+=seconds
	c.public=c.model.public_view()
	for peer in game.players.values(): c.furniture.pose(peer)
	c.furniture.tick()
	if ward: ward.tick(.016)
	else: sleep.tick()
	c.public=c.model.public_view()
	c.life_view.tick(.016)
	for peer in game.players.values(): c.life_view.pose(peer)
	await process_frame
	await process_frame

func route():
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false; game.pointer.engaged=true
	c.set_process(false); c.social.set_process(false)
	var seats=c.furniture
	sleep=c.five_day.preparation.sleep
	for id in range(2,9):
		game.roster[id]=game.roster[1].duplicate(true)
		game.roster[id].skin=preload("res://scripts/cast.gd").uniform(id%4)
		game._spawn_player(id)
		c.member_tokens[id]=str(id).repeat(64)
	for peer in game.players.values():
		peer.set_process(false); peer.set_physics_process(false)
	c.State.FiveDay.enter(c.model,"D1-05")
	c.public=c.model.public_view()
	c.Layout.assign(c); c.public=c.model.public_view()
	c.five_day.initialize_event()
	check("小睡" in seats.hint(seats.assigned(1)),"the journal still has work; the bed only offers a nap")
	for task in c.State.FiveDay.current(c.model.data).tasks:
		if task.id!="rest": c.model.data.five_day.done[task.id]=true
	c.five_day.set_door("home_door",false)
	c.public=c.model.public_view()
	for id in game.players: at_bed(id)
	await physics_frame
	check(not sleep.ready(),"eight players next to their beds are not sleeping")
	for id in range(1,8): seats.transact(id,"rest",seats.assigned(id))
	await step_rest(2.3)
	if not check(not c.life_view.sleeping and "7/8" in seats.hint(""),"seven of eight wait"): return
	var pillows={}
	for id in range(1,8):
		var motion=game.players[id].equipment.rest_motion
		if not check(is_instance_valid(motion) and is_instance_valid(motion.phone),"waiting handset "+str(id)): return
		pillows[id]=motion.pillow
	var power=c.phone_power.state(1)
	var level=power.level
	power.level=0.
	await step_rest(.16)
	check(not is_instance_valid(seats.handset()) and seats.in_bed(1,"D1-05"),"no phantom phone or lost consent at zero charge")
	power.level=level
	await step_rest(.28)
	check(is_instance_valid(seats.handset()),"charged handset available again")
	seats.transact(8,"rest",seats.assigned(8))
	await step_rest(.48)
	check(not c.life_view.sleeping,"last player still sitting down")
	seats.transact(3,"leave","")
	await step_rest(2.)
	check(not c.life_view.sleeping and seats.session(3).is_empty(),"one player got up before everyone settled")
	at_bed(3); seats.transact(3,"rest",seats.assigned(3))
	await step_rest(2.3)
	if not check(c.life_view.sleeping and c.public.sleep_scene.get("beds",{}).size()==8,"one shot, eight people, three bedrooms"): return
	var occupied=[]
	for id in game.players:
		var peer=game.players[id]
		var motion=peer.equipment.rest_motion
		check(peer.avatar.global_basis.z.y>.98 and motion.phone==null,"face up, phone put away")
		if id!=3 and pillows.has(id): check(pillows[id].distance_to(motion.pillow)<.01,"same pillow from waiting through sleep")
		for previous in occupied: check(previous.distance_to(motion.pillow)>.54,"enough room for shoulders on a full bed")
		occupied.append(motion.pillow)
	await step_rest(7.3)
	if not check(not c.life_view.sleeping and c.public.five_day.event=="D2-01","one shared morning"): return
	for id in game.players:
		var peer=game.players[id]
		check(peer.collision_mask==9 and not peer.avatar.top_level and peer.equipment.rest_motion==null,"returned to walking")
		at_bed(id); seats.transact(id,"rest",seats.assigned(id))
		if id==1: check("小睡" in seats.hint("") and "已上床" not in seats.hint(""),"free naps never display a night vote")
	await step_rest(2.3)
	check(c.public.five_day.event=="D2-01" and not c.life_view.sleeping and c.public.furniture_sessions.size()==8,"free rest never skips a task")
	for id in game.players: seats.release(id,false)
	await ward_route()

func ward_bed(id: int):
	var slot=int(ward.profile(id).bed)
	var at=c.map.to_local(c.targets[ward.BED_KEYS[slot]].global_position)
	at.y=0.
	var peer=game.players[id]
	peer.global_position=c.map.to_global(at); peer.target_pos=peer.position
	if id!=1: c.ready_peers[id]=true
	ward.perform(id,"safe07","bed",ward.BED_KEYS[slot])
	c.ready_peers.erase(id)

func ward_route():
	c.model.data.stage="intake"; c.public=c.model.public_view()
	c.update_stage()
	for i in 5: await physics_frame
	ward=c.safe07
	for key in ward.DOORS:
		c.model.data.flags[key+"_open"]=false; c.model.data.flags[key+"_angle"]=0.
		c.door_pivot(key).rotation.y=0.
	for id in game.players:
		var row=ward.profile(id)
		for field in ["register","medical","meal_taken"]: row[field]=true
		row.meal=id!=8
	ward.commit()
	ward_bed(1)
	if not check(ward.ready.is_empty() and c.furniture.session(1).is_empty() and "7/8" in c.safe_guidance().text,"seven dinners and one full bowl cannot open the beds"): return
	if not check(not ward.hall.permits(c,1,ward.Hall.WING,1.) and ward.hall.permits(c,1,ward.Hall.WING,-1.),"ward entrance waits but exit stays free"): return
	var last=game.players[8]
	var mat=preload("res://scripts/campaign/safe07_route.gd").APPROACH.safe_meal_table
	last.global_position=c.map.to_global(mat+Vector3.UP*.02); last.target_pos=last.position
	c.ready_peers[8]=true
	ward.perform(8,"safe07","eat","safe_meal_table")
	if not check(ward.work.has(8) and not c.model.flag("meal"),"the last diner has started but not finished"): return
	c.model.data.total_time+=ward.DURATIONS.eat
	ward.tick(ward.DURATIONS.eat)
	c.ready_peers.erase(8)
	if not check(ward.live_row(8).meal and c.model.flag("meal") and ward.hall.permits(c,1,ward.Hall.WING,1.),"last personal dinner clears the ward entrance"): return
	ward_bed(1)
	await step_rest(2.4)
	if not check(ward.ready.has(1) and c.public.stage=="intake" and is_instance_valid(c.furniture.handset()),"SAFE-07 waits with handset"): return
	var door=ward.room_for(int(ward.profile(1).bed))
	c.model.data.flags[door+"_open"]=true; ward.door_changed(1,door)
	await step_rest(.07)
	check(not ward.ready.has(1) and c.furniture.session(1).is_empty() and p.collision_mask==9,"opening the ward revokes readiness")
	c.model.data.flags[door+"_open"]=false; c.door_pivot(door).rotation.y=0.
	for id in range(1,8): ward_bed(id)
	await step_rest(2.4)
	if not check(c.public.stage=="intake" and ward.ready.size()==7,"nobody can consent on the eighth patient's behalf"): return
	ward_bed(8)
	await step_rest(.51)
	check(c.public.stage=="intake" and not c.life_view.sleeping,"wait until the last patient lies down")
	await step_rest(1.8)
	if not check(c.public.stage=="safe_night" and c.life_view.sleeping and c.public.sleep_scene.beds.size()==8,"all eight asleep in the ward"): return
	for peer in game.players.values(): check(peer.avatar.global_basis.z.y>.98,"ward patient face up")
	await step_rest(7.3)
	check(c.public.stage=="morning" and not c.life_view.sleeping and ward.ready.is_empty() and c.public.furniture_sessions.is_empty(),"no stale bed sessions in the morning")
