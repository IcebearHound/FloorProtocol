extends "res://dev/qa_kit_relay.gd"
## One paired bedroom and one spare module are fixtures. Giving, drawing,
## switching equipment and dismissing the phone all use ordinary input.
const PART="alley_module"

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents"): return
	var guest=game.players.keys().filter(func(id):return id!=1)[0]
	p=game.local_player
	game.pointer.engaged=true
	var partner=game.players[guest if host else 1]
	if not await join_at("room"): return
	if host:
		var point=partner.position+Vector3(-.83,0,1.32)
		p.position=point; p.target_pos=point; p.last_safe=point; p.velocity=Vector3.ZERO
		Stock.bag(c.model.data,c.member_tokens[1])[PART]=1
		c.model.data.revision+=1; c.sync_state()
		c.campaign_inventory.equip(PART)
	if not await wait_for(func():return p.position.distance_to(partner.position)<2.25 and Stock.owned(c.public,1).get(PART,0)==1,"one real part in host custody",15.): return
	await step(35)
	var direction=partner.position-p.position
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=-.27; p.face_yaw(p.yaw)
	await step(24)
	if not await join_at("aim"): return
	if host:
		if not check(Stock.give_target(c,p)==guest,"ordinary aim finds guest"): return
		await take()
	if not await wait_for(func():return Stock.owned(c.public,guest).get(PART,0)==1 and Stock.owned(c.public,1).get(PART,0)==0,"E moves, never copies, one original",10.): return
	if host:
		await take(KEY_T)
		check(not is_instance_valid(c.item_intro.grip) and p.inventory.equipped!=PART,"giver has no stale shortcut")
		if not await wait_for(func():return marked("returning"),"guest drew item and used phone",26.): return
	else:
		if not await wait_for(func():return is_instance_valid(c.item_intro.grip) and c.item_intro.grip.visible,"recipient alone sees shortcut",4.): return
		await step(15)
		await shot("received")
		if not check(p.inventory.equipped!=PART and not game.ui_block,"receiving does not force equip or open UI"): return
		await take(KEY_T)
		if not await wait_for(func():return p.inventory.equipped==PART and c.item_intro.grip.raised,"guest receives confirmed equip",4.): return
		await step(35)
		await take(KEY_TAB)
		if not await wait_for(func():return c.panel.visible and p.inventory.equipped=="phone","phone temporarily replaces handheld",5.): return
		await take(KEY_ESCAPE)
		if not await wait_for(func():return not game.ui_block and p.inventory.equipped==PART,"host validates guest redraw",6.): return
		await step(35)
		if not check(Stock.give_target(c,p)==1,"real aim can give original back"): return
		write("returning")
		await take()
	if not await wait_for(func():return Stock.owned(c.public,1).get(PART,0)==1 and Stock.owned(c.public,guest).get(PART,0)==0,"original returns to host",8.): return
	if host:
		if not await wait_for(func():return is_instance_valid(c.item_intro.grip) and c.item_intro.grip.visible,"return offer visible on host",4.): return
		if not await wait_for(func():return c.item_intro.grip.item.is_empty(),"unanswered offer expires",9.): return
		await take(KEY_T)
		check(p.inventory.equipped!=PART and not game.ui_block and p.inventory.available(PART,p),"expired T does nothing; original still in bag")
	else:
		await take(KEY_T)
		check(p.inventory.equipped!=PART and not p.inventory.available(PART,p),"no stale equip on guest after handoff")
	await join_at("finish")
