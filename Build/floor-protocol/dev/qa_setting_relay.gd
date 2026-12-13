extends "res://dev/qa_bedside_relay.gd"
## Two real peers. Position the guest at the four service marks; all work,
## receipts and the optional Q are triggered by that guest's own controls.
func expected_event(): return "E-02"

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if not await wait_for(func():return c.public.stage=="intake" and c.public.get("safe07",{}).get("live",{}).size()==2,"both personal assignments",15.): return
	var safe=c.safe07
	var guest=c.ready_peers.keys()[0] if host else p.peer_id
	if not await join_at("lobby-floor"): return
	for job in [["register","register",Vector3(-7,.02,5.25)],["medical","medical",Vector3(7,.02,5.25)],["meal","meal_taken",Vector3(0,.02,-3.76)],["safe_meal_table","meal",Vector3(.12,.02,-3.11)]]:
		var target=job[0]
		if host:
			c.rehouse_player(guest,c.map.to_global(job[2]))
			c.public=c.model.public_view(); c.sync_state()
		elif not await wait_for(func():return p.global_position.distance_to(c.map.to_global(job[2]))<.25,"guest at "+target,10.): return
		if not await join_at(target): return
		if not host:
			await point_at(c.targets[target])
			if not check(c.aim()==target,"ray reaches "+target): return
			await take()
		if not await wait_for(func():return safe.live_row(guest).get(job[1],false),"guest receives "+target,15.): return
		if not check(not safe.live_row(1).get(job[1],false) and c.handbook.destination()=="register" if host else safe.live_row(guest).bed!=safe.live_row(1).bed,"separate itineraries at "+target): return
		if not await join_at("after-"+target): return
	await step(14)
	var setting=safe.service_view.setting
	if not check(setting.opposite.visible!=host,"only the guest sees a second bowl"): return
	if not host:
		if not check("横放" in c.prompt.text,"Q at the table"): return
		await take(KEY_Q)
	if not await wait_for(func():return safe.live_row(guest).get("rested_sticks",false),"mark reaches both views",6.): return
	await step(51)
	check(not safe.live_row(1).has("rested_sticks") and setting.mode==("idle" if host else "marked"),"only the guest's setting is marked")
	if host:
		var before=c.model.data.revision
		safe.perform(1,"safe07","rest_sticks","safe_meal_table")
		check(before==c.model.data.revision and not safe.profile(1).has("rested_sticks"),"no remote control from across the hall")
		var record=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		check(record.safe07.profiles[safe.token(guest)].get("rested_sticks",false) and not record.safe07.profiles[safe.token(1)].has("rested_sticks"),"saved mark belongs to guest identity")
	await shot("setting")
	await join_at("receipt")
	await step(20 if host else 3)
