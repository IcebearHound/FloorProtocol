extends "res://dev/qa_bedside_relay.gd"
## Two real peers visit the same four marks using their own controls.
const SERVICE=[["register","register"],["medical","medical"],["meal","meal_taken"],["safe_meal_table","meal"]]
func expected_event(): return "E-02"

func ready() -> bool:
	# The train and the lobby share the last story event, not the stage.
	return super.ready() and c.public.stage=="intake" and c.map_kind=="intake"

func visit_counters(diner: int) -> bool:
	var safe=c.safe07
	var stops=preload("res://scripts/campaign/safe07_route.gd").APPROACH
	for job in SERVICE:
		var target=job[0]
		var label=("host-" if diner==1 else "guest-")+target
		var stop=c.map.to_global(stops[target]+Vector3.UP*.02)
		if host:
			c.rehouse_player(diner,stop)
			c.public=c.model.public_view(); c.sync_state()
		elif diner==p.peer_id and not await wait_for(func():return p.global_position.distance_to(stop)<.25,"guest at "+target,10.): return false
		if not await join_at(label): return false
		if diner==p.peer_id:
			await point_at(c.targets[target])
			if not check(c.handbook.destination()==target and c.aim()==target,"personal itinerary and ray reach "+label): return false
			var ledger=target=="register" and safe.Roll.pending(c.public)
			await take()
			if ledger:
				if not check(c.panel.visible and c.modal_key==safe.Roll.KEY,"guest sees the two entries after the brake"): return false
				await take(KEY_2)
				if not check(safe.Roll.pending(c.public) and not safe.live_row(diner).register,"the operator keeps her badge"): return false
				await take(KEY_1)
				if not await wait_for(func():return c.public.evidence.has("line_verified") and not c.panel.visible,"guest struck the passenger entry",6.): return false
		if not await wait_for(func():return safe.live_row(diner).get(job[1],false),"completed "+label,15.): return false
		if diner!=1:
			if not check(not safe.live_row(1).get(job[1],false) and safe.live_row(diner).bed!=safe.live_row(1).bed and (not host or c.handbook.destination()=="register"),"separate itineraries at "+target): return false
		if diner!=1 or target!="safe_meal_table":
			if not check(not c.public.flags.meal and not c.public.evidence.has("meal"),"no shared credit after "+label): return false
		if not await join_at("after-"+label): return false
	return true

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if not await wait_for(func():return c.public.stage=="intake" and c.public.get("safe07",{}).get("live",{}).size()==2,"both personal assignments",15.): return
	var safe=c.safe07
	var guest=c.ready_peers.keys()[0] if host else p.peer_id
	if not check(not safe.live_row(1).register and not safe.live_row(guest).register and safe.live_row(1).bed!=safe.live_row(guest).bed,"two distinct beds before either resident signs"): return
	if not await join_at("lobby-floor"): return
	if not await visit_counters(guest): return
	if not host and not check(c.handbook.destination().is_empty() and "1/2" in c.safe_guidance().text,"guest waits instead of being sent to bed"): return
	await step(14)
	var setting=safe.service_view.setting
	if not check(setting.opposite.visible!=host,"only the guest sees a second bowl"): return
	if not host:
		if not check("横放" in c.prompt.text,"左键 at the table"): return
		await take(MOUSE_BUTTON_LEFT)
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
	if not await join_at("receipt"): return
	if host: c.rehouse_player(guest,c.map.to_global(Vector3(14.19,.02,-12.253)))
	if not await visit_counters(1): return
	check(c.public.flags.meal and c.public.evidence.has("meal") and safe.live_row(guest).get("rested_sticks",false) and not safe.live_row(1).has("rested_sticks"),"two meals, one receipt, only the guest marked the setting")
	check(c.handbook.destination()==safe.room_for(int(safe.live_row(p.peer_id).bed)),"both peers now get their own bedroom route")
	await join_at("both-fed")
	await step(20 if host else 3)
