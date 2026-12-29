extends "res://dev/qa_kit_relay.gd"
## Fresh two-person home. Only the initial bedroom placement is a fixture.
## Both sides use real focus, phone, keyboard, pad and ENet packets.
var slap
var guest_id=0

func both_available() -> bool:
	return slap.reported and (slap.ready if host else c.public.get("team_slap",{}).get("peers",{})).size()==2

func toggle_button():
	return c.panel_body.find_child("SlapToggle",true,false)

func face_along(direction: Vector3):
	p.yaw=atan2(-direction.x,-direction.z)
	p.pitch=-.09; p.face_yaw(p.yaw)

func press_pad(code: int):
	for down in [true,false]:
		var event=InputEventJoypadButton.new()
		event.device=11; event.button_index=code; event.pressed=down
		root.push_input(event,true)

# Put the controller on the right key before the second player starts
# waiting for a swing. Opening View can load the selector for the first time.
func select_slap() -> bool:
	press_pad(JOY_BUTTON_BACK)
	if not check(is_instance_valid(game.field_pad) and game.field_pad.receiver.opened,"View opened"): return false
	await process_frame
	if not check(game.pointer.gameplay() and not game.pointer.engaged,"pad owns gameplay without capturing the mouse"): return false
	var selector=game.field_pad.receiver
	if not check(selector.name_at(selector.choice)=="扇巴掌" and selector.current()==KEY_Z,"View selects Z in reach"): return false
	await shot("remote")
	return await wait_for(func():return slap.target(c)!=0 and (not host or slap.participant(c,game.players[guest_id])),"target still in reach with View open",4.)

func preferences():
	if not host:
		c.handbook.open("network"); await step(32)
		await shot("network")
		if not await opening_click(toggle_button(),"leave the prank",toggle_button): return
		check(not game.team_slaps,"phone disabled pranks")
		var cfg=ConfigFile.new()
		check(cfg.load(game.qa_settings_path)==OK and not cfg.get_value("network","team_slaps",true),"preference saved privately")
		c.close_panel()
		write("out")
		if not await wait_for(func():return marked("not-targetable"),"server noticed opt-out",14.): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(22)
		if not check(c.modal_key=="pause" and toggle_button().text=="参加互坑","pause reflects phone preference"): return
		if not await opening_click(c.panel_body.find_child("PauseSettings",true,false),"game settings"): return
		if not await opening_click(c.panel_body.find_child("SettingsTab2",true,false),"controls page"): return
		var deck=c.panel_body.find_child("KeyDeck",true,false)
		check(deck.accessibility_name.contains("Z 互坑已关"),"disabled shortcut marked")
		if not await opening_click(toggle_button(),"rejoin without opening the phone",toggle_button): return
		check(game.team_slaps and deck.accessibility_name.contains("Z 扇巴掌"),"voluntarily rejoined the action")
		await shot("controls")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	else:
		if not await wait_for(func():return marked("out") and not slap.ready.has(guest_id),"opt-out propagated",30.): return
		key(KEY_Z); key(KEY_Z,false); await step(12)
		check(slap.play.is_empty() and slap.limits.is_empty(),"cannot tap a guest who opted out")
		write("not-targetable")
	if not await wait_for(both_available,"both in gameplay again",22.): return
	if not await join_at("start"): return
	# Closing a phone can restore a held item on a subsequent snapshot.
	# Wait for the inventory's real action to finish on both machines.
	await step(60)
	if not await wait_for(both_available,"both players still ready",12.): return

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
	return slap.current(c).get("actor",0)==by and is_instance_valid(slap.palm) and slap.palm.visible

func landed(result: String) -> bool:
	return slap.current(c).get("result")==result and is_instance_valid(slap.palm) and slap.palm.release>=slap.palm.STRIKE

func retire() -> bool:
	if not await wait_for(func():return slap.current(c).is_empty(),"the swing ended",6.): return false
	await process_frame
	check(not slap.palm.visible,"the overlay retired")
	return true

func play_scene():
	if not await wait_for(func(): return game.players.size()==2,"both residents",20.): return
	p=game.local_player; game.pointer.engaged=true; slap=c.slap
	guest_id=game.players.keys().filter(func(id): return id!=1)[0]
	await step(20)
	if not await join_at("room"): return
	if host:
		p.position=game.players[guest_id].position+Vector3(-.57,0,.92)
		p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		c.sync_state(); write("placed")
	var other=game.players[guest_id if host else 1]
	if not await wait_for(func():return marked("placed") and p.position.distance_to(other.position)<1.2,"face distance",14.): return
	await step(36)
	face_along(other.position-p.position)
	await preferences()
	if not failures.is_empty(): return
	face_along(other.position-p.position)
	p.yaw+=.34; p.pitch=-.35
	if not await wait_for(func():return both_available() and slap.target(c)==other.peer_id,"a clear cheek",18.): return
	if not await join_at("face-to-face"): return
	await step(8)
	check(slap.shortcut.is_visible_in_tree() and slap.shortcut.binding=="Z" and slap.shortcut.text.contains("扇巴掌") and slap.shortcut.text.contains("30"),"Z and stamina cost exposed")
	var equipped=p.inventory.equipped; var hp=p.health; var at=p.position
	var reserve=p.stamina
	var before=int(p.get_meta(&"slap_contact",0))
	physics_frame.connect(watch_stamina)
	# Sample just after ChapterDirector._process starts the cue. Sampling
	# before that tick can miss a whole 235 ms clip on a slow first draw.
	process_frame.connect(watch_palm,CONNECT_DEFERRED)
	await exchange(reserve)
	process_frame.disconnect(watch_palm)
	physics_frame.disconnect(watch_stamina)
	check(int(p.get_meta(&"slap_contact",0))==before+2,"one pulse per hit, none on miss")
	check(p.inventory.equipped==equipped and p.health==hp and not p.downed and at.distance_to(p.position)<.10,"loadout, hp and footing intact")

func verify_hit(victim: bool):
	check(p.slap_stunned()==victim,"hard control only on victim")
	if not victim: return
	var start_pose=Vector2(p.yaw,p.pitch)
	var origin=p.position
	if not await wait_for(func():return absf(p.camera.rotation.y)>.24,"camera snaps sideways",1.): return
	check(slap.palm.accessibility_name.contains("扇了你"),"victim identified the hit")
	p.screen_look(Vector2(180.,-130.))
	for code in [KEY_W,KEY_SPACE,KEY_CTRL,KEY_TAB,KEY_B,KEY_E]: key(code)
	await step(7)
	for code in [KEY_W,KEY_SPACE,KEY_CTRL,KEY_TAB,KEY_B,KEY_E]: key(code,false)
	check(p.slap_stunned() and not p.crouching and not c.panel.visible and p.position.distance_to(origin)<.02,"movement, jump, crouch and interactions locked")
	check(Vector2(p.yaw,p.pitch).is_equal_approx(start_pose),"no accumulated mouse or stick movement")
	if DisplayServer.get_name()!="headless": check(p.arm_motion.driver_hand.visible(),"victim raises a hand in first person")
	await shot("guard")
	if not await wait_for(func():return not p.slap_stunned(),"control returned",2.): return
	await step(3)
	check(absf(p.camera.rotation.y)<.001 and absf(p.camera.rotation.z)<.001 and absf(p.camera.rotation.x-p.pitch)<.001,"view restored")
	p.screen_look(Vector2(10,0))
	check(not is_equal_approx(p.yaw,start_pose.x),"look active after recovery")
	p.yaw=start_pose.x

func exchange(reserve: float):
	if not host:
		await shot("close")
		key(KEY_X); key(KEY_X,false); await step(4)
		check(slap.current(c).is_empty(),"unrelated shortcut leaves the room alone")
		key(KEY_Z); key(KEY_Z,false)
	if not await wait_for(func():return raised(guest_id),"guest raised the free hand",4.): return
	if not await wait_for(func():return slap.palm.wind>=.26,"windup shown",3.): return
	if not host and DisplayServer.get_name()!="headless":
		check(p.arm_motion.driver_hand.visible(),"left skin visible in first person")
	await shot("wind")
	if not await wait_for(func():return landed("slapped"),"unanswered slap connects",4.): return
	await shot("contact")
	check(slap.palm.hit and slap.palm.mine!=host,"same outcome, opposite roles")
	await verify_hit(host)
	if not await retire(): return
	check(got_swipe,"first swing heard")
	check(heard_contact,"first contact heard")
	check(p.has_meta(&"slap_contact"),"impact generated a controller cue")
	print("SLAP_COST side=",side," hit=",reserve-floor_stamina)
	check(is_equal_approx(reserve,floor_stamina) if host else absf(reserve-floor_stamina-30.)<1.5,"only guest paid once")
	if not host:
		c.request("team_slap","swing","1"); await step(20)
		check(slap.current(c).is_empty(),"replay refused")
	if not await join_at("reply"): return
	if not await wait_for(func():return is_equal_approx(p.stamina,reserve),"natural recovery",6.): return
	floor_stamina=p.stamina; heard_contact=false; got_swipe=false
	if host and not await select_slap(): return
	if not await join_at("retort"): return
	if host: press_pad(JOY_BUTTON_A)
	if not await wait_for(func():return raised(1),"host can answer",4.): return
	if not await wait_for(func():return landed("slapped"),"guest receives the slap",4.): return
	await verify_hit(not host)
	if not await retire(): return
	check(got_swipe,"reply swing heard")
	check(heard_contact,"reply contact heard")
	check(slap.shortcut.visible and not slap.suggested and slap.shortcut.text.contains("冷却"),"cooldown is visible on both sides")
	# Wait for real immunity to elapse and verify another full swing.
	if not await wait_for(func():return slap.suggested,"protection expired",55.): return
	if not await join_at("dodge"): return
	floor_stamina=p.stamina; heard_contact=false; got_swipe=false
	if host:
		check(slap.shortcut.text.contains("View → A"),"controller shortcut shows the confirmation button")
		key(KEY_Z); key(KEY_Z,false)
		check(game.pointer.gameplay() and not game.pointer.engaged,"physical Z still works while the pad owns the view")
	if not await wait_for(func():return raised(1),"new attack after protection",4.): return
	if not host:
		key(KEY_CTRL)
		if not await wait_for(func():return p.crouching,"Ctrl duck",1.5): return
		await shot("duck")
	if not await wait_for(func():return landed("miss"),"crouching beats a live slap",4.): return
	check(not p.slap_stunned(),"no control loss on dodge")
	if not host: key(KEY_CTRL,false)
	await shot("miss")
	if not await retire(): return
	check(got_swipe and not heard_contact,"a miss swishes but never cracks")
	print("SLAP_COST side=",side," miss=",reserve-floor_stamina)
	check(absf(reserve-floor_stamina-30.)<1.5 if host else is_equal_approx(reserve,floor_stamina),"only host paid for the miss")
	await join_at("done")
