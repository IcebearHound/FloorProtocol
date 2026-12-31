extends "res://dev/qa_bedside_relay.gd"
## Two native clients over loopback ENet. The fixture skips to the garage;
## actual phone requests, seat ownership, steering and exits cross the wire.
const Hold=preload("res://scripts/campaign/fleet_load.gd")

func expected_event(): return "D1-01"

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","real host lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"guest admitted",160.): return
	await game.campaign_loading.begin()
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both ready on home map",620.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"room open",160.): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest sees the home map",620.): return
	await play_scene()

func joined(label: String) -> bool:
	write(side+"-"+label)
	return await wait_for(func(): return marked(("guest-" if host else "host-")+label),"both: "+label,105.)

func ahead_of_chapter(track) -> bool:
	return track!=null and not track.samples.is_empty() and track.samples.back().time>c.public.session_clock.elapsed+.001

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(14)
	if not await joined("ready"): return
	c.actions.finish(true); c.close_panel(); game.ui_block=false; c.paused=false
	var guest_id=0
	for id in game.players:
		if int(id)!=1: guest_id=int(id)
	if host:
		var story=c.model.data.five_day
		story.branches.network_repaired=true
		story.order={"number":story.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
		story.history=["D1-01","D1-02","D1-03","D1-04","D1-05","D2-01","D2-02"]
		preload("res://scripts/campaign/five_day_rules.gd").enter(c.model,"D2-03")
		c.social.account(guest_id).cents=800000
		var stock=c.model.data.supplies
		var sender=c.model.data.physical_items.bags[c.member_tokens[guest_id]]
		stock.water=int(stock.get("water",0))+1
		sender.water=int(sender.get("water",0))+1
		c.model.data.revision+=1
		c.phone_power.ensure(guest_id).cellular_seconds=600.
		c.sync_state()
	if not await wait_for(func(): return c.public.five_day.event=="D2-03","west route available",60.): return
	if not host: c.request("ride_order","motorcycle","buy:6899:1")
	if not await wait_for(func(): return c.rides.vehicles.has("motorcycle"),"real guest order delivered",60.): return
	var v=c.rides.vehicles.motorcycle
	if host:
		check(c.social.account(guest_id).cents==110100 and c.social.cents()==380000,"charged only the sender")
		for id in game.players:
			var pickup=v.frame.origin+v.frame.basis.x*(1.45 if id==1 else -1.45)+Vector3.UP*.055
			var peer=game.players[id]
			peer.global_position=pickup; peer.last_safe=pickup; peer.target_pos=pickup; peer.velocity=Vector3.ZERO
			peer.campaign_pose_history.clear()
			if id!=1: c._restore_pose.rpc_id(id,pickup)
	if not await wait_for(func():return p.position.distance_to(v.frame.origin)<1.7,"positioned beside bike",60.): return
	p.yaw=wrapf(v.motion.yaw+(1. if host else -1.)*PI*.5,-PI,PI); p.face_yaw(p.yaw); p.pitch=-.3
	await step(30)
	if not await joined("aim"): return
	var token=c.public.physical_items.members[str(p.peer_id)]
	var water=int(c.public.physical_items.bags[token].get("water",0))
	if not host:
		var command="load:water:"+str(Hold.revision(c.public))
		c.request("fleet",v.key,command)
		c.request("fleet",v.key,command)
	if not await wait_for(func():return Hold.hold(c.public,v.key).size()==1,"a single package is loaded at "+side,34.): return
	check(int(c.public.physical_items.bags[token].get("water",0))==water-(0 if host else 1),"only sender debited at "+side)
	if not await joined("loaded"): return
	if not host: await take()
	if not await wait_for(func(): return v.seats[0]==guest_id,"guest drives",34.): return
	if host: await take()
	if not await wait_for(func(): return v.seats==[guest_id,1],"host is passenger",34.): return
	if not host and not await wait_for(func(): return ahead_of_chapter(v.playback),"fast poses between snapshots with neither player walking",10.): return
	await step(32)
	var trail=c.handbook.markers.trail
	check(trail.badge.is_finite() and "加油站外场" in trail.caption and c.instrument.mode!="walk","driver and passenger share the street route at "+side)
	for id in [guest_id,1]:
		var passenger=game.players[id]
		var role=c.rides.riders[id]
		print("RELAY_RIDE ",side," ",role.seat," feet=",role.foot_error," hands=",passenger.equipment.hand_error)
		check(passenger.traversing and role.bones.has("hips") and role.foot_error<.05 and passenger.equipment.hand_error<.05,"two fitted skeletons at "+side)
	var at=v.frame.origin
	if not await joined("seated"): return
	var local=c.rides.riders[p.peer_id]
	var camera_mode=local.get("cabin")
	if not check(camera_mode!=null and not camera_mode.active,"fresh ride starts in chase at "+side): return
	if host: await take(KEY_C)
	if not await joined("pillion-view"): return
	check(camera_mode.active==host and game.ride_first_person==host,"pillion C leaves pilot in chase at "+side)
	var other=c.rides.riders[guest_id if host else 1]
	check(other.get("cabin")==null,"remote seat owns no local camera at "+side)
	if host:
		c.rides.Rider.look(p,local,Vector2(285,-64))
		if "--photos" in OS.get_cmdline_user_args(): await shot("pillion")
	if host: key(KEY_W)
	await step(32)
	if host: key(KEY_W,false)
	check(v.frame.origin.distance_to(at)<.06,"rear seat cannot drive")
	if not await joined("passive"): return
	if host:
		check(absf(camera_mode.gaze.x)>.1,"passenger can keep looking around")
		await take(KEY_G)
	else:
		await take(KEY_C)
		if "--photos" in OS.get_cmdline_user_args(): await shot("handlebars")
		# Never read the physics tick's temporary chase pose before the
		# rider has composed this frame. Idle timers also work headless.
		key(KEY_ALT); await step(6); await process_frame; await create_timer(0.).timeout
		var eye=v.frame.affine_inverse()*p.camera.global_position
		check(camera_mode.rear and eye.z>.8 and eye.z<1.1,"two-up rear view clears passenger inside bike envelope")
		if "--photos" in OS.get_cmdline_user_args(): await shot("two-up-rear")
		key(KEY_ALT,false); await step(6); await process_frame; await create_timer(0.).timeout
	var skin=p.get_node_or_null("RidingSkin")
	if not check(camera_mode.active and is_instance_valid(skin) and skin.is_visible_in_tree(),"independent local rider skin at "+side): return
	if not await joined("both-eyes"): return
	# Back the bike towards the shutter from its outside pickup bay. Keep
	# the remote input down until both seats see the host's clearance stop.
	check(not c.public.flags.get("garage_front_open",false),"no opening from the parked bike at "+side)
	if not host: key(KEY_S)
	var held=await wait_for(func():return c.public.flags.get("garage_front_open",false) and v.shutter_brake,"guest reverses, shutter and brake reach "+side,12.)
	if not host: key(KEY_S,false)
	if not held: return
	if not await wait_for(func():return not v.rolling() and c.door_pivot("garage_front").get_meta("opening")>=.98,"lift completes at "+side,15.): return
	check(not c.public.flags.get("garage_rear_open",false) and v.clean,"front only, no collision at "+side)
	if not await joined("shutter-clear"): return
	at=v.frame.origin
	if not host: key(KEY_W)
	if not await wait_for(func(): return v.frame.origin.distance_to(at)>1.,"guest input travels via server",30.): return
	if not host: key(KEY_W,false); key(KEY_SPACE)
	if not await wait_for(func(): return v.frame.origin.distance_to(at)>1. and absf(v.motion.speed)<.1,"braking replicated",20.): return
	if not host: key(KEY_SPACE,false)
	if not await joined("arrived"): return
	if not await wait_for(func(): return c.rides.service.level(c,v)<100. and c.rides.service.level(c,v)>0.,"real fuel consumption visible on both seats at "+side,10.): return
	check(p.global_position.distance_to(v.frame.origin)<.91,"local rider attached through movement")
	if host:
		c.request("fleet",v.key,"take:water:"+str(Hold.revision(c.public)))
		check(Hold.weight(Hold.hold(c.public,v.key))==550,"no unloading while seated")
	if host: await take()
	if not await wait_for(func(): return v.seats==[guest_id,0],"host steps off without evicting guest",24.): return
	if not await joined("passenger-off"): return
	if not host: await take()
	if not await wait_for(func(): return v.seats==[0,0] and c.rides.riders.is_empty(),"client steps down",24.): return
	check(not p.traversing and p.collision_mask==9 and p.camera.cull_mask==1048571,"walking view restored")
	check(not camera_mode.active and not skin.visible and is_equal_approx(p.camera.near,camera_mode.saved_near),"remove eye skin and near plane at "+side)
	await process_frame; await process_frame
	check(trail.mode==trail.Mode.WALK,"street guidance clears on dismount at "+side)
	if not await joined("walking"): return
	if host: c.request("fleet",v.key,"take:water:"+str(Hold.revision(c.public)))
	if not await wait_for(func():return Hold.hold(c.public,v.key).is_empty(),"handover at destination visible at "+side,34.): return
	check(int(c.public.physical_items.bags[token].get("water",0))==water+(1 if host else -1),"sender and receiver balance at "+side)
	if not await joined("delivered"): return
	var end=game.players[guest_id].global_position
	if not host: key(KEY_S)
	if not await wait_for(func():return game.players[guest_id].global_position.distance_to(end)>.25,"new post-ride trail accepted",15.): return
	if not host: key(KEY_S,false)
	if not await joined("walked"): return
	# Remount from the real exits. If the remote pilot drops, the local
	# passenger must regain first-person control without a phantom driver.
	var to_bike=v.frame.origin-p.global_position
	p.yaw=atan2(-to_bike.x,-to_bike.z); p.face_yaw(p.yaw); p.pitch=-.42
	await step(24)
	if not await joined("returning"): return
	if not host: await take()
	if not await wait_for(func():return v.seats[0]==guest_id,"remote driver remounts",30.): return
	if host: await take()
	if not await wait_for(func():return v.seats==[guest_id,1],"two-up again",30.): return
	if not await wait_for(func():return c.rides.riders.has(p.peer_id) and c.rides.riders[p.peer_id].cabin.active,"each client remembers eye view after remount",10.): return
	if not await joined("departing"): return
	if not host:
		game.return_menu()
		if not await wait_for(func():return marked("safe"),"server has released seats",40.): return
		return
	if not await wait_for(func(): return not game.players.has(guest_id),"pilot disconnected",30.): return
	check(v.seats==[0,0] and c.rides.riders.is_empty() and v.motion.speed==0. and not p.traversing and p.collision_mask==9 and p.camera.cull_mask==1048571,"disconnect parks bike and releases the remaining rider")
	check(not skin.visible and is_equal_approx(p.camera.near,camera_mode.saved_near),"pilot loss releases mounted lens on host")
	write("safe")
