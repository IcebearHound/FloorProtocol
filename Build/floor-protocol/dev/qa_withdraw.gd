extends "res://dev/qa_five_day_continuous.gd"
## No actor or player placements. From the undecided parcel event, wait for
## the rendered tell at 101 and step back. Keep the real parcel all the way home.
var escaped=false
func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id!="excuse" or current_endpoint()!="D1-02":
		var done=await super.physical(task_id,move_to_station)
		if task_id=="store" and escaped:
			check(done and current_endpoint()=="D1-03" and c.public.five_day.world.cargo.get("stored",false),"one actual parcel reaches the shelf after evading the visitor")
		return done
	if not await super.physical("accuse"): return false
	game.pointer.engaged=true
	var hp=p.health; var cue=c.survival.close_call
	for i in 900:
		if cue.visible and cue.caption.visible or p.health<hp or p.downed: break
		await step()
	if not check(cue.visible and cue.caption.visible and p.health==hp and not game.ui_block,"the player sees a warning while free to act"): return false
	if not check(c.handbook.destination()=="home_door","the live route points home, not back to 101"): return false
	if not check(not c.five_day.conversation("five_aunt") and not c.five_day.conversation("door_302") and not c.prompt.text.contains("交谈"),"no talk prompt over an attacking visitor"): return false
	if c.aim()=="five_aunt":
		key(KEY_E); key(KEY_E,false)
		if not check(not game.ui_block and c.actions.talking.is_empty(),"pressing E cannot lock the runner back into conversation"): return false
	var first=p.global_position; var actor=c.five_day.actors.aunt
	var initial=first.distance_to(actor.global_position)
	var mark=float(c.public.total_time)
	# Take a short reaction interval, not a zero-latency response.
	await step(9)
	capture_endpoint("react")
	Input.action_press("back")
	for i in 45:
		await step()
		if p.health<hp or c.public.five_day.world.actors.aunt.get("tell",{}).get("phase","")=="miss": break
	Input.action_release("back")
	print("RESPONSE initial=",initial," final=",p.global_position.distance_to(actor.global_position)," time=",float(c.public.total_time)-mark," moved=",first.distance_to(p.global_position)," hp=",p.health)
	if not check(p.health==hp and p.global_position.distance_to(actor.global_position)>1.6 and c.public.five_day.world.actors.aunt.get("tell",{}).get("phase","")=="miss","normal backward movement makes the visitor miss"): return false
	if not check(c.five_day.carrying(c.public,p.peer_id) and c.public.five_day.world.get("community_call",{}).get("hits",{}).is_empty(),"no drop or false injury after a real miss"): return false
	Input.action_press("sprint")
	escaped=true
	return true
