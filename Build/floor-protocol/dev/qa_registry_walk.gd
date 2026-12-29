extends "res://dev/qa_five_day_continuous.gd"
## Resume D1-02 at the player's front door. No teleport, grants or target
## edits. The resident's parcel is already carried for the entire detour.
const Archive=preload("res://scripts/campaign/registry_job.gd")

func keytap(code: int,frames=15):
	key(code); key(code,false)
	await step(frames)

func arrive(key_name: String) -> bool:
	var area=c.targets[key_name]
	var to=area.get_parent().to_global(area.get_meta("approach"))
	print("REGISTRY approach ",key_name," at ",to-c.ORIGIN," part ",area.global_position-c.ORIGIN)
	if "--contact" in OS.get_cmdline_user_args() and key_name!=Archive.KEEP:
		if not await cross_porch(key_name,to): return false
	elif not await walk(key_name,to): return false
	await aim(area)
	print("REGISTRY ray ",key_name," -> ",c.aim()," ",c.prompt.text," pos=",p.position-c.ORIGIN)
	await capture_endpoint(key_name)
	if key_name!=Archive.KEEP: check(c.Layout.job_space(c,key_name,p.position),"room "+key_name)
	return check(c.aim()==key_name,"player sees "+key_name) and check(Archive.Shift.aimed(p,area,4.6),"precise handoff ray: "+key_name) and check(c.Reach.accessible(p,area),"reachable surface: "+key_name)

func cross_porch(key_name: String,to: Vector3) -> bool:
	# The archived navigation graph takes the long way round the house.
	# Walk through the visible door as a player would, in both directions.
	if not await acknowledge_items(): return false
	var sill=c.ORIGIN+Vector3(23.79,.49,33.58)
	var outside=sill+Vector3.BACK*1.14
	var inside=sill+Vector3.FORWARD*.99
	if key_name==Archive.ROOM:
		if p.position.z>outside.z+1.65:
			if not await walk_line("walk round the keeper",sill+Vector3.BACK*3.73): return false
		if not await walk_line("in front of the east jamb",outside,false,.10): return false
		if not await walk_line("through open shutter",inside): return false
	else:
		if not await walk_line("approach open leaf with case",inside,false,.10): return false
		if not await walk_line("out to the lamp",outside): return false
	return await walk_line("reach "+key_name,to)

func keeper() -> bool:
	if not await arrive(Archive.KEEP): return false
	await keytap(KEY_E)
	if not check(c.actions.talking==Archive.KEEP,"keeper conversation"): return false
	var options=c.actions.collect(Archive.KEEP,true)
	print("REGISTRY options ",options)
	if not check(options.size()==1 and options[0].action=="civic_visit","real handoff choice"): return false
	await capture_endpoint("asked" if Archive.state(c.public).is_empty() else "turned")
	c.actions.submit_choice(c.actions.choice_id(options[0]))
	await step(50)
	await exit_dialogue()
	return check(not c.game.ui_block and not Archive.state(c.public).is_empty(),"finish speaking")

func pin_card() -> bool:
	await keytap(KEY_J)
	var page=c.five_day.carbon.page
	if not check(c.modal_key=="five_ledger" and is_instance_valid(page),"ledger in front of the keeper"): return false
	for i in page.jobs.size():
		if page.current().get("side","")==Archive.TITLE: break
		await keytap(KEY_DOWN,3)
	if not check(page.current().route==Archive.ROOM,"accepted work has its own live card"): return false
	await capture_endpoint("card")
	if not await opening_click(page.buttons.track,"track accepted work"): return false
	var trail=c.handbook.navigation_route()
	print("DARKROOM PATH ",trail)
	if not check(c.handbook.destination()==Archive.ROOM and trail.status=="ready" and trail.distance<7.,"guide uses the open front door"): return false
	return check(c.field_heading.text==Archive.TITLE and c.objective.text.contains("07"),"side note replaces the HUD text only when pinned")

func packet_in_bag() -> bool:
	if not await acknowledge_items(): return false
	if not check(c.handbook.destination()==Archive.DESK,"follow the same card to the receiving table"): return false
	await keytap(KEY_J)
	var page=c.five_day.carbon.page
	if not check(page.current().have and page.current().gear==Archive.FILE and page.current().tracked,"job stays selected after taking the negatives"): return false
	if not await opening_click(page.buttons.pack,"inspect sealed box"): return false
	var phone_ui=c.handbook.phone
	if not check(phone_ui.selected_item==Archive.FILE and phone_ui.errand.visible and phone_ui.errand.assignment.route==Archive.DESK,"inside-pocket slip belongs to the case"): return false
	await capture_endpoint("packet")
	await keytap(KEY_B)
	return check(not c.game.ui_block,"back to the door")

func recover_case() -> bool:
	p.yaw=PI*.46; p.pitch=-.63
	await step(9)
	await keytap(KEY_G,38)
	var rows=game.ground.ledger(true).get("ground",{})
	var id=""
	for k in rows:
		if rows[k].item==Archive.FILE: id=k
	if not check(not id.is_empty() and p.inventory.amount(Archive.FILE,p)==0,"G leaves one case, not the 101 parcel, on the paving"): return false
	check(Archive.state(c.public).step==1 and p.inventory.amount("parcel",p)==1,"no work credit for a drop")
	var ticket=c.handbook.navigation_destination()
	if not check(ticket.get("recover","")==id and ticket.goal.distance_to(game.ground.position(rows[id]))<.01,"errand turns back to the dropped case"): return false
	check(c.field_heading.text==Archive.TITLE and c.objective.text.contains("捡回"),"the active errand remains on the clock")
	await keytap(KEY_J)
	var page=c.five_day.carbon.page
	if not check(page.receipt() and not page.current().have and page.current().tracked,"lost case has a slip, not an equip shortcut"): return false
	await capture_endpoint("lost-note")
	await keytap(KEY_J)
	var delta=game.ground.position(rows[id])+Vector3.UP*.09-p.camera.global_position
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	await step(9)
	if not check(game.ground.target(p)==id,"aimed G drop has its own E target"): return false
	await capture_endpoint("dropped")
	await keytap(KEY_E,49)
	if not check(not game.ground.ledger(true).ground.has(id) and p.inventory.amount(Archive.FILE,p)==1,"E recovers the only case"): return false
	if not check(c.handbook.destination()==Archive.DESK and not c.handbook.navigation_destination().has("recover"),"resume delivery on pickup"): return false
	await aim(c.targets[Archive.DESK])
	if p.inventory.equipped!=Archive.FILE: await keytap(KEY_E,51)
	return check(p.inventory.equipped==Archive.FILE and p.held_item.shows(Archive.FILE),"recovered case seats in hand at the desk")

func route():
	if not check(c.public.five_day.event=="D1-02","real D1-02 save"): return
	if not await phone("sms"): return
	if not await physical("parcel"): return
	var order=c.public.five_day.world.cargo.duplicate(true)
	var count=p.inventory.amount("medicine",p)
	var cash=c.public.funds
	if not await keeper(): return
	if not check(Archive.state(c.public).step==0,"no progress until pickup"): return
	c.request("civic_work",Archive.ROOM,Archive.ROOM)
	check(Archive.state(c.public).step==0,"can't take from outside")
	if not await pin_card(): return
	if not await arrive(Archive.ROOM): return
	await keytap(KEY_E,39)
	if not check(Archive.state(c.public).step==1 and p.inventory.amount(Archive.FILE,p)==1,"only one archive in custody"): return
	check(p.inventory.amount("parcel",p)==1,"parcel still owned")
	if not await packet_in_bag(): return
	if not await arrive(Archive.DESK): return
	if p.inventory.equipped!=Archive.FILE: await keytap(KEY_E,50)
	if not check(p.inventory.equipped==Archive.FILE and p.held_item.shows(Archive.FILE),"desk draws the actual case, not the courier parcel"): return
	await capture_endpoint("held")
	if "--recover" in OS.get_cmdline_user_args() and not await recover_case(): return
	await keytap(KEY_E,54)
	if not check(Archive.state(c.public).step==2 and p.inventory.amount(Archive.FILE,p)==0,"shelf to hand to tray"): return
	var saved=c.model.data.members[c.member_tokens[1]].personal_inventory
	check(p.inventory.equipped=="none" and not p.held_item.shows(Archive.FILE) and saved.equipped=="none","no ghost case left in the live or saved hand")
	await capture_endpoint("set-down")
	if "--contact" in OS.get_cmdline_user_args() and not await compare_prints(): return
	if not await keeper(): return
	check(Archive.state(c.public).paid,"reward recorded")
	if Archive.proven(c.public):
		check(c.handbook.destination() not in Archive.PLACES and c.field_heading.text!=Archive.TITLE,"finished detour restores main story")
	else:
		check(c.handbook.destination()==Archive.ROOM,"an unsolved mystery remains after taking the fee")
	check(p.inventory.amount("medicine",p)==count+1 and c.public.funds==cash+120,"one payment to collector")
	c.request("civic_visit",Archive.NAME,Archive.KEEP)
	check(c.public.funds==cash+120 and p.inventory.amount("medicine",p)==count+1,"no repeat payment")
	var carried=c.public.five_day.world.cargo.duplicate(true)
	var pos=carried.position
	var follows=Vector3(pos[0],pos[1],pos[2]).distance_to(p.position-c.ORIGIN+Vector3.UP*.7)<.15
	carried.erase("position"); order.erase("position")
	check(order==carried and follows and p.inventory.amount("parcel",p)==1,"same 101 parcel still travels with its owner")

func hit(sheet,point: Vector2):
	var at=sheet.get_global_transform_with_canvas()*point
	var move=InputEventMouseMotion.new(); move.position=at; move.global_position=at
	root.push_input(move,true)
	for down in [true,false]:
		var mouse=InputEventMouseButton.new()
		mouse.position=at; mouse.global_position=at; mouse.button_index=MOUSE_BUTTON_LEFT; mouse.pressed=down
		root.push_input(mouse,true)
	await step(7)

func compare_prints() -> bool:
	if not await arrive(Archive.ROOM): return false
	await keytap(KEY_E)
	if not check(c.modal_key==Archive.MODAL and not Archive.proven(c.public),"return to the extra box"): return false
	var table=c.panel_body.get_node("PhotoBench")
	await capture_endpoint("loupe")
	await keytap(KEY_E)
	check(table.marks==[false,false] and not table.save.visible,"empty wall proves nothing")
	await keytap(KEY_ESCAPE)
	if not check(not Archive.proven(c.public) and not c.panel.visible,"leaving cannot confirm the proof"): return false
	c.request(Archive.ACTION,"204,235,204,235",Archive.ROOM)
	check(not Archive.proven(c.public),"refuse the same face twice at host")
	await keytap(KEY_E)
	table=c.panel_body.get_node("PhotoBench")
	for i in 9: await keytap(KEY_LEFT,2)
	await keytap(KEY_UP,2)
	await keytap(KEY_E)
	if not check(table.marks==[true,false] and not table.save.visible,"locate first face with keyboard"): return false
	var other=Vector2(724,236)
	var at=table.print_a.get_global_transform_with_canvas()*other
	var move=InputEventMouseMotion.new(); move.position=at; move.global_position=at
	root.push_input(move,true); await step(4)
	if not check(table.match_face()==1,"mouse finds the second face through glass"): return false
	await capture_endpoint("glass")
	key(KEY_SPACE); await step(4)
	check(table.comparing,"hold original for comparison")
	await capture_endpoint("first")
	key(KEY_SPACE,false); await step(4)
	await hit(table.print_a,other)
	if not check(table.marks==[true,true] and table.save.visible and not Archive.proven(c.public),"select two faces; filing is still voluntary"): return false
	await capture_endpoint("marked")
	if not await opening_click(table.save,"file both exposures"): return false
	if not check(not c.panel.visible and Archive.proven(c.public) and c.model.data.evidence[Archive.PROOF].text==Archive.MESSAGE,"save evidence from the real room"): return false
	await keytap(KEY_E)
	table=c.panel_body.get_node("PhotoBench")
	check(table.filed and not table.save.visible,"reopen filed pair without duplicate filing")
	await keytap(KEY_ESCAPE)
	return true
