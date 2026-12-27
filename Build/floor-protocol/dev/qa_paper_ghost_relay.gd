extends "res://dev/qa_kit_relay.gd"
## Fresh two-person home. Only the initial bedroom placement is a fixture.
## Both sides use real focus, phone, keyboard, pad and ENet packets.
var mask
var guest_id=0

func both_available() -> bool:
	return mask.reported and (mask.ready if host else c.public.get("paper_ghost",{}).get("peers",{})).size()==2

func toggle_button():
	return c.panel_body.find_child("PaperGhostToggle",true,false)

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
func select_prank(slap: bool) -> bool:
	press_pad(JOY_BUTTON_BACK)
	if not check(is_instance_valid(game.field_pad) and game.field_pad.receiver.opened,"View opened"): return false
	await process_frame
	if not check(game.pointer.gameplay() and not game.pointer.engaged,"pad owns gameplay without capturing the mouse"): return false
	var selector=game.field_pad.receiver
	if slap:
		press_pad(JOY_BUTTON_DPAD_DOWN)
		press_pad(JOY_BUTTON_DPAD_RIGHT)
	else:
		press_pad(JOY_BUTTON_RIGHT_SHOULDER)
		press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	press_pad(JOY_BUTTON_DPAD_RIGHT)
	var label=selector.name_at(selector.choice) if slap else selector.extras(selector.choice)
	if not check(label==("扇巴掌" if slap else "扮纸面鬼") and selector.current()==(KEY_Z if slap else KEY_X),"matching prank on View"): return false
	await shot("remote")
	return await wait_for(func():return mask.target(c,slap)!=0 and (not host or mask.participant(c,game.players[guest_id])),"target still in reach with View open",4.)

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"both residents",20.): return
	p=game.local_player; game.pointer.engaged=true; mask=c.paper_ghost
	guest_id=game.players.keys().filter(func(id):return id!=1)[0]
	await step(20)
	if DisplayServer.get_name()!="headless":
		check(is_instance_valid(mask.Cue.ledger) and not p.camera.has_node("FoldedLedger"),"mask prepared behind the loading curtain, no sample in play")
	if not await join_at("room"): return
	# The foot of the guest's bed has a straight aisle to the doorway.
	if host:
		p.position=game.players[guest_id].position+Vector3(-.83,0,1.32)
		p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		c.sync_state()
		write("placed")
	if not await wait_for(func():return marked("placed") and p.position.distance_to(game.players[guest_id if host else 1].position)<2.25,"in reach",14.): return
	await step(25)
	var direction=game.players[guest_id].position-game.players[1].position
	face_along(direction)
	if not await wait_for(both_available,"both opted in",14.): return
	if not await join_at("willing"): return
	if not host:
		c.handbook.open("network"); await step(32)
		await shot("network")
		if not await opening_click(toggle_button(),"leave the prank",toggle_button): return
		check(not game.paper_pranks,"phone disabled pranks")
		var cfg=ConfigFile.new()
		check(cfg.load(game.qa_settings_path)==OK and not cfg.get_value("network","paper_pranks",true),"preference saved privately")
		c.close_panel()
		write("out")
		if not await wait_for(func():return marked("not-targetable"),"server noticed opt-out",14.): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(22)
		if not check(c.modal_key=="pause" and toggle_button().text=="参加互坑","pause reflects phone preference"): return
		if not await opening_click(c.panel_body.find_child("SettingsTab2",true,false),"controls page"): return
		var deck=c.panel_body.find_child("KeyDeck",true,false)
		check(deck.accessibility_name.contains("X / Z 互坑已关"),"both disabled shortcuts marked")
		if not await opening_click(toggle_button(),"rejoin without opening the phone",toggle_button): return
		check(game.paper_pranks and deck.accessibility_name.contains("X 扮纸面鬼，Z 扇巴掌"),"voluntarily rejoined both actions")
		await shot("controls")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	else:
		if not await wait_for(func():return marked("out") and not mask.ready.has(guest_id),"opt-out propagated",30.): return
		key(KEY_X); key(KEY_X,false); await step(12)
		check(mask.play.is_empty() and mask.limits.is_empty(),"cannot tap a guest who opted out")
		write("not-targetable")
	if not await wait_for(both_available,"both in gameplay again",22.): return
	if not await join_at("start"): return
	# Closing a phone can restore a held item on a subsequent snapshot.
	# Wait for the inventory's real action to finish on both machines.
	await step(60)
	if not await wait_for(both_available,"both players still ready",12.): return
	# A player who is already looking back is not a valid victim.
	if not host:
		key(KEY_ALT)
		if not await wait_for(func():return p.shoulder.amount>=.99,"guest checks the room",4.): return
		if not await join_at("looking"): return
		if not await wait_for(func():return marked("spotted"),"host saw the glance",12.): return
		key(KEY_ALT,false)
		if not await wait_for(func():return p.shoulder.amount==0.,"return to walking view",4.): return
	else:
		if not await join_at("looking"): return
		if not await wait_for(func():return not mask.behind(p,game.players[guest_id]),"guest's gaze reached host",8.): return
		check(mask.target(c)==0,"cannot surprise somebody facing you")
		write("spotted")
		if not await wait_for(func():return mask.target(c)==guest_id,"back turned again",10.): return
	if not await join_at("hands-free"): return
	await step(8)
	var hp=p.health; var equipped=p.inventory.equipped; var pos=p.position
	if host:
		check(c.prompt.text.contains("扮纸面鬼"),"real X prompt behind a teammate")
		await shot("behind")
		key(KEY_X); key(KEY_X,false)
	if not await wait_for(func():return mask.current(c).get("actor",0)==1 and is_instance_valid(mask.cue) and mask.cue.visible,"host wore the mask",4.): return
	if not host:
		key(KEY_ALT)
		await shot("ready")
		if not await wait_for(func():return p.shoulder.amount>=.99,"look behind in the game",2.): return
		if DisplayServer.get_name()!="headless":
			check(is_instance_valid(mask.cue.mask) and mask.cue.mask.is_visible_in_tree(),"mask mounted on actual wearer")
		await shot("caught-in-view")
	else: await shot("ready")
	if not await wait_for(func():return not mask.current(c).get("pending",true),"target confirmed the cue",3.): return
	if not await wait_for(func():return mask.current(c).get("result","")=="caught","host and guest agree on reversal",4.): return
	if not host: key(KEY_ALT,false)
	await step(12)
	check(mask.cue.startled==host,"only the original wearer gets the reversal")
	await shot("reversal")
	if not await wait_for(func():return mask.current(c).is_empty(),"first mask gone",5.): return
	# process_frame fires before the chapter presents a newly arrived packet.
	await process_frame
	check(not mask.cue.visible and not is_instance_valid(mask.cue.mask),"no orphan mask")
	if not await join_at("reverse"): return
	face_along(-direction)
	await step(32)
	if not host:
		check(c.prompt.text.contains("扮纸面鬼"),"guest may retaliate with the mask")
		await shot("behind")
		if not await select_prank(false): return
	if not await join_at("retaliate"): return
	if not host: press_pad(JOY_BUTTON_A)
	if not await wait_for(func():return mask.current(c).get("actor",0)==guest_id,"server accepted guest's aim",4.): return
	if not await wait_for(func():return mask.current(c).get("result","")=="boo","unanswered tap lands",5.): return
	await step(12)
	check(mask.cue.startled==host,"only the unresponsive host sees the face")
	await shot("unanswered")
	if not await wait_for(func():return mask.current(c).is_empty(),"second mask gone",5.): return
	await process_frame
	check(not mask.cue.visible,"second cue retired")
	if not host: c.request("paper_ghost","wear","1")
	await step(30)
	check(mask.current(c).is_empty(),"forced replay rejected")
	check(hp==p.health and p.inventory.equipped==equipped and p.global_position.distance_to(pos)<.1 and not p.downed,"no injury, lost item or forced motion")
	await join_at("done")
