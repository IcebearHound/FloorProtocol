extends "res://dev/qa_paper_ghost_relay.gd"
## Real lobby, real Z, View and Ctrl, fresh user profiles. Only the bedroom
## placement is staged. No server clock jump or network state injection.
var floor_stamina=INF
var got_swipe=false
var heard_contact=false

# A slow draw can contain several recovery ticks, especially when View
# has just opened. Measure the debit at physics cadence, not at render FPS.
func watch_stamina():
	floor_stamina=minf(floor_stamina,p.stamina)

func watch_palm():
	for channel in game.sound.effect_pool:
		if not channel.playing: continue
		if channel.stream==game.sound.samples.get("sleeve_swish"): got_swipe=true
		if channel.stream==game.sound.samples.get("cheek_slap"): heard_contact=true

func raised(by: int) -> bool:
	return mask.current(c).get("actor",0)==by and is_instance_valid(mask.palm) and mask.palm.visible

func landed(result: String) -> bool:
	return mask.current(c).get("result")==result and is_instance_valid(mask.palm) and mask.palm.release>=mask.palm.STRIKE

func retire() -> bool:
	if not await wait_for(func():return mask.current(c).is_empty(),"the swing ended",6.): return false
	await process_frame
	check(not mask.palm.visible,"the overlay retired")
	return true

func play_scene():
	if not await wait_for(func(): return game.players.size()==2,"both residents",20.): return
	p=game.local_player; game.pointer.engaged=true; mask=c.paper_ghost
	guest_id=game.players.keys().filter(func(id): return id!=1)[0]
	await step(20)
	if not await join_at("room"): return
	if host:
		p.position=game.players[guest_id].position+Vector3(-.37,0,.59)
		p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		c.sync_state(); write("placed")
	var other=game.players[guest_id if host else 1]
	if not await wait_for(func():return marked("placed") and p.position.distance_to(other.position)<.78,"face distance",14.): return
	await step(36)
	face_along(other.position-p.position)
	if not await wait_for(func():return both_available() and mask.target(c,true)==other.peer_id,"a clear cheek",18.): return
	if not await join_at("face-to-face"): return
	await step(8)
	check(c.prompt.text.contains("扇巴掌") and c.prompt.text.contains("30"),"Z and stamina cost exposed")
	var equipped=p.inventory.equipped; var hp=p.health; var at=p.position
	var reserve=p.stamina
	var before=int(p.get_meta(&"slap_contact",0))
	physics_frame.connect(watch_stamina)
	process_frame.connect(watch_palm)
	await exchange(reserve)
	process_frame.disconnect(watch_palm)
	physics_frame.disconnect(watch_stamina)
	check(int(p.get_meta(&"slap_contact",0))==before+1,"one local feedback pulse across hit and miss")
	check(p.inventory.equipped==equipped and p.health==hp and not p.downed and at.distance_to(p.position)<.10,"loadout, hp and footing intact")

func exchange(reserve: float):
	if not host:
		await shot("close")
		key(KEY_X); key(KEY_X,false); await step(4)
		check(mask.current(c).is_empty(),"mask not substituted at the front")
		key(KEY_Z); key(KEY_Z,false)
	if not await wait_for(func():return raised(guest_id),"guest raised the free hand",4.): return
	if not await wait_for(func():return mask.palm.wind>=.26,"windup shown",3.): return
	if not host and DisplayServer.get_name()!="headless":
		check(p.arm_motion.driver_hand.visible(),"left skin visible in first person")
	await shot("wind")
	if not await wait_for(func():return landed("slapped"),"unanswered slap connects",4.): return
	await shot("contact")
	check(mask.palm.hit and mask.palm.mine!=host,"same outcome, opposite roles")
	if not await retire(): return
	check(heard_contact and got_swipe,"both movement and impact heard")
	check(p.has_meta(&"slap_contact"),"impact generated a controller cue")
	print("SLAP_COST side=",side," hit=",reserve-floor_stamina)
	check(is_equal_approx(reserve,floor_stamina) if host else absf(reserve-floor_stamina-30.)<1.5,"only guest paid once")
	if not host:
		c.request("paper_ghost","slap","1"); await step(20)
		check(mask.current(c).is_empty(),"replay refused")
	if not await join_at("reply"): return
	if not await wait_for(func():return is_equal_approx(p.stamina,reserve),"natural recovery",6.): return
	floor_stamina=p.stamina; heard_contact=false; got_swipe=false
	if host and not await select_prank(true): return
	if not await join_at("retort"): return
	if host: press_pad(JOY_BUTTON_A)
	if not await wait_for(func():return raised(1),"host can answer",4.): return
	if not host:
		key(KEY_CTRL)
		if not await wait_for(func():return p.crouching,"Ctrl duck",1.5): return
		await shot("duck")
	if not await wait_for(func():return landed("miss"),"crouching beats a live slap",4.): return
	if not host: key(KEY_CTRL,false)
	await shot("miss")
	if not await retire(): return
	check(got_swipe and not heard_contact,"a miss swishes but never cracks")
	print("SLAP_COST side=",side," miss=",reserve-floor_stamina)
	check(absf(reserve-floor_stamina-30.)<1.5 if host else is_equal_approx(reserve,floor_stamina),"only host paid for the miss")
	await join_at("done")
