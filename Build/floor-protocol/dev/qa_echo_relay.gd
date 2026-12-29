extends "res://dev/qa_kit_relay.gd"
## Two native players. Set the starting separation, initial damage and the
## number of shared devices. No fabricated inputs on the host for its guest.
var guest:int
var vit
var resident
var strip

func info(label: String):
	var partner=game.players.get(guest if host else 1)
	print("TETHER ",label," local=",p.position," hp=",p.health," peer=",partner.position," hp=",partner.health,
		" mode=",strip.mode if is_instance_valid(strip) else "-"," target=",p.revive_target," progress=",p.revive_progress,
		" facing=",p.yaw," peer yaw=",partner.target_yaw," engaged=",game.pointer.gameplay()," modal=",c.modal_key," blocked=",game.ui_block,
		" reach=",vit.can_reach(p,partner)," item=",p.held_item.current," clock=",c.survival.clock())

func face(ally,low: bool):
	var dir=ally.position-p.position
	p.yaw=atan2(-dir.x,-dir.z); p.pitch=.47 if low else -.68
	p.face_yaw(p.yaw)

func check_body(ally):
	var rig=ally.avatar.skeleton
	var checked=0
	var clipped=0
	for i in rig.get_bone_count():
		var tag=preload("res://scripts/actor_motion.gd").tag(rig.get_bone_name(i))
		if tag not in ["head","left_foot","right_foot","chest"]: continue
		var pt=rig.global_transform*rig.get_bone_global_pose(i).origin
		var clear=game.clear_line(ally.global_position+Vector3.UP*.31,pt)
		print("TETHER ",tag," turn=",ally.fall_angle," pose=",ally.to_local(pt)," clear=",clear)
		if not clear: clipped+=1
		checked+=1
	check(checked>=3 and not clipped,"downed body clear of door and bed")

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two players"): return
	guest=game.players.keys().filter(func(id):return id!=1)[0]
	p=game.local_player; resident=game.players[guest]; vit=c.vitals
	game.pointer.engaged=true
	if "--prepared" in OS.get_cmdline_user_args():
		check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared street")
	await step(15)
	if not await join_at("room"): return
	if host:
		# Use the walked path across the guest's bedroom, clear of the TV.
		var point=resident.position+Vector3(-.83,0,1.32)
		p.position=point; p.target_pos=point; p.last_safe=point; p.velocity=Vector3.ZERO
		# Keep both players below passive recovery to isolate the exact HP loan.
		for id in game.players: c.Nutrition.state(c.model.data,id).hunger=40.0
		c.model.data.supplies.defibrillator=0
		c.sync_state()
		write("placed")
	if not await wait_for(func():return marked("placed") and p.position.distance_to(game.players[guest if host else 1].position)<2.25,"together in guest bedroom",12.): return
	await step(32)
	face(game.players[guest if host else 1],not host)
	await step(30)
	strip=vit.view.strip
	info("pair")
	if not await join_at("facing"): return
	if host:
		vit.damage(resident,200)
		var needs=c.Nutrition.state(c.model.data,guest)
		needs.hunger=0.; needs.hydration=0.
		await step(36)
	if not await wait_for(func():return resident.downed and strip.mode==("choice" if host else "down"),"patient and helper have separate controls",8.): info("down"); return
	await step(25)
	await shot("down")
	if host:
		check_body(resident)
		var front=p.yaw
		p.yaw=wrapf(front+PI,-PI,PI); p.face_yaw(p.yaw)
		await step(15)
		check(strip.mode=="find" and strip.distance>0 and not vit.target(p),"turning away replaces the offer with a bearing")
		await shot("bearing")
		p.yaw=front; p.face_yaw(front); await step(12)
		check(strip.mode=="choice","offer returns on facing the patient")
		check(strip.stock==0 and strip.can_offer,"show only affordable actions")
		key(KEY_E); await step(24); key(KEY_E,false)
		check(p.revive_target==0,"E cannot spend health or a missing device")
		key(KEY_H)
		if not await wait_for(func():return p.revive_progress>.12,"offer started",5.): info("holding");return
		await shot("holding")
		key(KEY_H,false)
		await step(22)
		check(p.revive_target==0 and resident.downed and p.health==100,"releasing H cancels without cost")
		write("released")
	else:
		if not await wait_for(func():return strip.mode=="active","patient sees first call",10.): info("first");return
		await shot("invited")
		if not await wait_for(func():return marked("released") and strip.mode=="down","both see cancellation",10.): return
	if not await join_at("restart"): return
	var at=c.survival.clock()
	if host: key(KEY_H)
	var source=game.players[1]
	for i in range(1,4):
		if not await wait_for(func():return source.revive_echo==i-1 and vit.beat(source)==i and source.revive_progress>0. and source.held_item.shows("revival"),"pulse "+str(i),5.): info("miss"); return
		if i==2: await shot("second")
		if i==3 and not host:
			# A received pulse precedes the avatar's final hand pose. In
			# headless mode shot() contributes no frame-post-draw barrier.
			await process_frame
			await shot("thirteen")
			var tag=source.equipment.items.get("revival")
			if is_instance_valid(tag): print("TETHER tag ",tag.get_node("Extension").text," visible=",tag.is_visible_in_tree()," facing=",tag.global_basis.y.normalized().dot(tag.global_position.direction_to(p.camera.global_position)))
			check(is_instance_valid(tag) and tag.is_visible_in_tree() and tag.get_node("Extension").text=="13" and tag.global_basis.y.normalized().dot(tag.global_position.direction_to(p.camera.global_position))>.66,"patient can see the changed number from below")
		if i==3 and host:
			var fob=p.arm_motion.item_models.get("revival")
			check(is_instance_valid(fob) and fob.visible and p.held_arms.visible,"a hand holds the red cord")
			await step(4); await shot("last")
		if not host:
			key(KEY_E); key(KEY_E,false)
			key(KEY_E); key(KEY_E,false)
		if not await wait_for(func():return source.revive_echo==i or i==3 and not resident.downed,"one reply per pulse "+str(i),4.): info("reply"); return
	if not await wait_for(func():return not resident.downed and source.revive_target==0,"returned",6.): return
	if host:
		key(KEY_H,false)
		var duration=c.survival.clock()-at
		print("TETHER duration ",duration)
		check(duration>=2.95 and duration<5.8,"answer shortens exposure without skipping all risk")
	await shot("recovered")
	check(source.health==80 and resident.health==40 and c.public.supplies.defibrillator==0,"one twenty-point debit; patient has the revival floor")
	var recovered=c.Nutrition.state(c.public,guest)
	check(recovered.hunger>29. and recovered.hydration>29. and recovered.hydration<=30.,"both peers see enough food and water to move")
	if host:
		var loaded=game.campaign_loading.resume_reader()
		check(loaded.load_game() and loaded.data.vitals_profiles[c.member_tokens[1]].health==80 and loaded.data.vitals_profiles[c.member_tokens[guest]].health==40 and loaded.data.nutrition_profiles[c.member_tokens[guest]].hydration>29.,"single save holds both ends of exchange and the patient's water")
	if not await join_at("alive"): return
	if not host: key(KEY_E)
	if not await join_at("already_holding"): return
	face(game.players[guest if host else 1],host)
	await step(35)
	if host:
		c.model.data.supplies.defibrillator=1; c.sync_state()
		await step(12); await take(KEY_B)
		var slots=c.campaign_inventory.bag_buttons.filter(func(b):return b.item=="defibrillator")
		if not check(slots.size()==1,"device in owner bag"): return
		if not await opening_click(slots[0],"inspect device"): return
		check(c.handbook.phone.inventory_inspection.current=="defibrillator" and is_instance_valid(c.handbook.phone.inventory_inspection.rig),"real pocket unit on inspection mat")
		check(c.handbook.phone.field_benefit.rescue and c.handbook.phone.field_benefit.visible,"device preview carries the rescue control")
		await shot("pack")
		c.close_panel(); game.pointer.engaged=true
		await step(14)
		vit.damage(p,200)
		c.Nutrition.state(c.model.data,1).hydration=0.
	if not await wait_for(func():return source.downed and strip.mode==("down" if host else "choice"),"reverse roles",8.): info("reverse");return
	await step(28)
	await shot("reverse")
	if not host:
		check_body(source)
		check(strip.stock==1 and strip.theirs and strip.can_offer,"patient's device and the recovered resident's health are separate options")
		check(p.revive_target==0,"E held before the fall never spends a device")
		key(KEY_E,false); await step(3)
		key(KEY_E)
		if not await wait_for(func():return p.revive_progress>.15,"begin device hold",4.): return
		key(KEY_E,false)
		if not await wait_for(func():return p.revive_target==0,"release cancels before debit",3.): return
		check(source.downed and c.public.supplies.defibrillator==1,"device retained on interruption")
		key(KEY_E)
	if not await wait_for(func():return resident.revive_progress>.34 and resident.held_item.shows("defibrillator"),"patient sees real rescue in progress",10.): info("device");return
	await shot("device")
	if not host:
		check(not c.notice.visible,"no second receipt behind the pulses")
		check(p.arm_motion.item_models.has("defibrillator") and p.arm_motion.item_models.defibrillator.visible and p.held_arms.visible,"device and actual hand visible")
		await step(12); await shot("sweep")
	if not await wait_for(func():return not source.downed and resident.revive_target==0,"device completes",6.): return
	if not host: key(KEY_E,false)
	check(source.health==50 and resident.health==40 and c.public.supplies.defibrillator==0,"one device; no second health debit")
	check(c.Nutrition.state(c.public,1).hydration>29. and c.Nutrition.state(c.public,1).hunger>35.,"device restores low water without reducing food")
	await step(20)
	await shot("home")
	if host:
		var saved=game.campaign_loading.resume_reader()
		check(saved.load_game() and saved.data.supplies.defibrillator==0 and Stock.owned(saved.data,1).get("defibrillator",0)==0,"patient stack and aggregate debited in same save")
	if not await join_at("both_saved"): return
	if host:
		if not await wait_for(func():return source.hurt_until<=c.survival.clock(),"recover before next injury",8.): return
		vit.damage(source,200)
	if not await wait_for(func():return source.downed and not source.fully_dead(),"second down",10.): return
	check(source.rescue_left>104 and source.rescue_left<=120,"fresh rescue window on both peers")
	if host:
		key(KEY_X); await step(20); key(KEY_X,false)
		await step(10)
		check(not p.fully_dead() and p.release_progress==0.,"release X before consent")
		key(KEY_X)
		if not await wait_for(func():return p.fully_dead() and game.spectator.active and game.spectator.target_id==guest,"watch survivor",10.): return
		key(KEY_X,false)
		check(game.spectator.camera.current and not p.camera.current,"real camera switched")
		await shot("relay")
	else:
		face(source,true)
		if not await wait_for(func():return source.fully_dead() and strip.mode=="recall","a task instead of ordinary aid",10.): return
		await shot("departed")
	if not await join_at("recall"): return
	if not host:
		await take()
		if not await wait_for(func():return not p.recall_dials.is_empty() and strip.mode=="tune","operator sees three dials",6.): return
		await shot("tuner")
		await take()
		if not await wait_for(func():return not p.recall_dials.is_empty() and p.recall_dials[4]>0,"misaligned pulse rejected",6.): return
		for ring in 3:
			var start=p.recall_dials[ring]
			var clockwise=start>4
			for n in (8-start if clockwise else start): await take(KEY_D if clockwise else KEY_A)
			if not await wait_for(func():return p.recall_dials[ring]==0,"turned native dial",6.): return
			await take()
			if not await wait_for(func():return p.recall_dials.is_empty() or p.recall_dials[3]==ring+1,"locked one contact",6.): return
	else:
		if not await wait_for(func():return game.spectator.active and not resident.recall_dials.is_empty(),"spectator sees operator",10.): return
		await step(10); await shot("link")
	if not await wait_for(func():return not source.downed and not game.spectator.active and p.camera.current and resident.recall_dials.is_empty(),"own eyes after the task",25.): return
	check(source.health==40 and resident.health==40,"no loan or device charge for recall")
	if not await join_at("recalled"): return
	var generation=c.boot_generation
	if host:
		if not await wait_for(func():return source.hurt_until<=c.survival.clock() and resident.hurt_until<=c.survival.clock(),"protection expires",8.): return
		vit.damage(source,200); vit.damage(resident,200)
	if not await wait_for(func():return strip.mode=="wipe" and not c.failure,"last call",8.): return
	await step(35)
	await shot("silence")
	if not await join_at("wipe"): return
	key(KEY_X)
	if not await wait_for(func():return p.fully_dead(),"both peers give up",10.): return
	key(KEY_X,false)
	if not await wait_for(func():return c.failure and c.modal_key=="failure" and c.panel.visible,"team retry",10.): return
	await step(14)
	await shot("retry")
	var line=c.panel_body.find_child("LastRing",true,false)
	if not check(is_instance_valid(line) and line.is_visible_in_tree(),"lost connection on 07"): return
	if not await wait_for(func():return line.beats==3,"three knocks from extension 13",5.): return
	await step(28)
	await shot("return-call")
	check(not strip.visible and not vit.held_target,"no stray rescue at retry")
	if not host:
		await take(KEY_ENTER)
		check(c.failure and c.boot_generation==generation,"guest cannot roll back the checkpoint")
	if not await join_at("ready_for_retry"): return
	if host: await take(KEY_ENTER)
	if not await wait_for(func():return c.boot_generation>generation and ready() and not c.failure and game.players.size()==2 and game.players.values().all(func(actor):return not actor.downed and actor.health>0),"both awake",75.): return
	await step(25)
	check(not c.panel.visible and not vit.held_target and vit.attempts.is_empty() and not strip.visible,"clear hands and prompts at checkpoint")
	await shot("restored")
	await join_at("done")
