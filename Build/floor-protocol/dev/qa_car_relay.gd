extends "res://dev/qa_patrol_seats_relay.gd"
## Two ENet processes, default load path and real key bindings. Only the
## initial walk from the apartment to the assigned parking bay is skipped.
const Round=preload("res://scripts/campaign/watch_round.gd")
const TINT={"body":"23847b","finish":"metallic","rim":"b38852","rim_finish":"satin"}

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(14)
	if not await joined("ready"): return
	c.actions.finish(true); c.close_panel(); game.ui_block=false; c.paused=false
	var guest_id=0
	for id in game.players:
		if int(id)!=1: guest_id=int(id)
	if host:
		var d=c.model.data
		d.five_day.branches.network_repaired=true
		for id in game.players:
			var account=c.phone_power.ensure(id)
			account.cellular_seconds=600.
			account.settings.airplane=false; account.settings.cellular=true
		var private_key=Round.add_private(d,c.member_tokens[1],"elva",[],TINT)
		check(private_key=="elva","private delivery before a public loan")
		d.revision+=1; c.sync_state()
	if not await wait_for(func():return c.public.watch_round.has("elva"),"serial received",45.): return
	if not host:
		c.request("ride_order","elva","recall")
		c.request("ride_paint","elva",Round.Paint.encode(TINT)+":...")
		c.request("ride_order","elva","loan")
	if not await wait_for(func():return c.rides.vehicles.has("elva_2"),"separate public car",45.): return
	var v=c.rides.vehicles.elva_2
	check(c.public.watch_round.elva.paint==TINT and not c.rides.vehicles.has("elva"),"stranger cannot recall or respray a personal car")
	if not host:
		c.request("ride_paint",v.key,"...:"+Round.Paint.encode(TINT))
		c.request("ride_paint",v.key,"...:a7001f.matte..")
	if not await wait_for(func():return v.paint_code==Round.Paint.encode(TINT),"one shared repaint replicated",32.): return
	if not await joined("paint"): return
	if host:
		for id in game.players:
			var pickup=v.frame*Vector3(-1.61 if id==1 else 1.61,.054,.075)
			var person=game.players[id]
			person.global_position=pickup; person.last_safe=pickup; person.target_pos=pickup; person.velocity=Vector3.ZERO
			person.campaign_pose_history.clear()
			if id!=1: c._restore_pose.rpc_id(id,pickup)
	if not await wait_for(func():return p.position.distance_to(v.frame.origin)<1.9,"beside correct car",50.): return
	p.yaw=wrapf(v.motion.yaw+(-1. if host else 1.)*PI*.5,-PI,PI); p.face_yaw(p.yaw); p.pitch=-.34
	await step(26)
	if not await joined("aim"): return
	if host: await take()
	if not await wait_for(func():return v.seats[0]==1,"host takes wheel",30.): return
	if not host: await take()
	if not await wait_for(func():return v.seats==[1,guest_id] and v.ready_to_move() and c.rides.riders.has(p.peer_id),"passenger joins host",32.): return
	if not await joined("seated"): return
	var before=v.frame.origin
	var old=v.generation
	if not host:
		c.request("ride_take",v.key,str(old))
		key(KEY_W)
	await step(34)
	if not host: key(KEY_W,false)
	check(v.frame.origin.distance_to(before)<.06 and v.seats==[1,guest_id],"passenger input cannot move occupied car")
	if not await joined("held"): return
	if host: await take()
	if not await wait_for(func():return v.seats==[0,guest_id] and not v.parking,"passenger stays in car",28.): return
	if not host: await take(KEY_F)
	if not await wait_for(func():return v.seats==[guest_id,0] and v.ready_to_move() and v.generation!=old,"remote passenger takes wheel",28.): return
	if not host:
		c.request("ride_park",v.key,str(old))
		c._ride_command.rpc_id(1,c.session_clock_epoch,old,Vector2(0.,1.),true,false)
	await step(19)
	check(not v.parking and v.seats[0]==guest_id and not v.rolling(),"prior trip cannot exit or drive the new one")
	if host:
		var gap=v.frame.origin-p.position
		p.yaw=atan2(-gap.x,-gap.z); p.face_yaw(p.yaw); p.pitch=-.31
		await step(14); await take()
	if not await wait_for(func():return v.seats==[guest_id,1] and v.ready_to_move(),"former driver rides along",30.): return
	if not await joined("swapped"): return
	if not host: key(KEY_W)
	if not await wait_for(func():return v.frame.origin.distance_to(before)>1.,"guest pedals via host",30.): return
	if not host: key(KEY_W,false); key(KEY_SPACE)
	if not await wait_for(func():return not v.rolling() and c.rides.service.level(c,v)<100.,"braking and fuel replicated",24.): return
	if not host: key(KEY_SPACE,false)
	check(p.traversing and p.camera.cull_mask==1048573 and p.global_position.distance_to(v.frame.origin)<.9,"local chase and seat after takeover")
	if not await joined("braked"): return
	if not host:
		game.return_menu()
		if not await wait_for(func():return marked("safe"),"server handed over safely",45.): return
		return
	if not await wait_for(func():return not game.players.has(guest_id),"driver disconnected",36.): return
	check(v.seats==[0,1] and p.traversing and not v.rolling(),"disconnect parks and preserves passenger")
	await take(KEY_F)
	if not await wait_for(func():return v.seats==[1,0] and v.ready_to_move(),"offline pilot can be replaced",24.): return
	await take()
	if not await wait_for(func():return not p.traversing and not v.occupied(),"final exit",24.): return
	check(p.collision_mask==9 and p.camera.cull_mask==1048571,"walking rig restored")
	write("safe")
