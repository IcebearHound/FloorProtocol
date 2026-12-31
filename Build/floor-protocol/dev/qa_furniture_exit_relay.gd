extends "res://dev/qa_water_relay.gd"
## FLOOR_RELAY_SAVE: D1-01 resting checkpoint from qa_furniture_exit.
func expected_event(): return "D1-01"
func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(20)
	if not await join_at("begin"):return
	var guest=game.multiplayer.get_peers()[0] if host else p.peer_id
	var home=c.map.get_node("Buildings/HouseA")
	var spot=home.to_global(Vector3(3.52,.49,3.704))
	var target="furniture_a02_Armchair_15_001"
	if host:
		c.rehouse_player(guest,spot)
		c.sync_state()
	if not await wait_for(func():return game.players[guest].position.distance_to(spot)<.09,"guest ready in aisle",10.):return
	if not await join_at("arrived"):return
	if not host:
		await point_at(c.targets[target])
		if not check(c.aim()==target,"guest aims at sofa"):return
		await take()
	if not await wait_for(func():return c.furniture.session(guest).get("key")==target,"guest seated by authority",8.):return
	await step(75)
	if host: c.rehouse_player(1,spot)
	if not await wait_for(func():return game.players[1].position.distance_to(spot)<.1,"host fills guest's old spot",8.):return
	if not await join_at("blocked"):return
	if not host: await take(KEY_SPACE)
	if not await wait_for(func():return c.furniture.session(guest).is_empty(),"guest released",8.):return
	await step(30)
	var g=game.players[guest]
	print("EXIT_PEER ",side," at=",home.to_local(g.position)," mask=",g.collision_mask)
	if not check(g.collision_mask==9 and g.position.distance_to(spot)>.54 and g.position.distance_to(spot)<1.1 and absf(g.position.y-.46)<.05 and c.residential_space.clear_position(c,g.position),"guest is next to host, not on sofa or inside host"):return
	var start=g.position
	if not await join_at("standing"):return
	if not host:
		for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			if not c.residential_space.valid_motion(c,start,start+dir*.32): continue
			p.yaw=atan2(-dir.x,-dir.z); p.pitch=0.
			Input.action_press("forward");await step(11);Input.action_release("forward")
			break
	if not await wait_for(func():return g.position.distance_to(start)>.2,"remote controller moves in both worlds",8.):return
	await step(30)
	var before=g.position
	var revision=g.trail_revision
	if not await join_at("walking"):return
	if not host: c.request("unstuck")
	if not await wait_for(func():return g.trail_revision>revision and g.position.distance_to(before)>.65,"guest receives authoritative recovery",8.):return
	var landed=g.position
	print("GUEST_RECOVERY ",side," at=",home.to_local(landed)," revision=",g.trail_revision)
	if not host: c.request("unstuck")
	await step(60)
	check(g.trail_revision==revision+1 and g.position.distance_to(landed)<.05 and c.residential_space.clear_position(c,g.position),"no repeated move or stale packet snapback")
	check(game.players[1].position.distance_to(spot)<.1,"guest cannot move the host")
	if not await join_at("street"):return
	if not await boundary_recovery(g):return
	# The facility uses Game snapshots rather than street motion trails.
	if host:
		g.remove_meta("unstuck_until")
		c.model.data.stage="facility"
		c.sync_state()
		c.enter_facility()
	if not await wait_for(func():return not c.active and c.phone_facility.active(),"facility handoff",25.):return
	await step(40)
	before=g.position; revision=g.position_revision
	if not await join_at("facility"):return
	if not host: c.request("unstuck")
	if not await wait_for(func():return g.position_revision>revision and g.position.distance_to(before)>.65,"facility guest receives the new position",8.):return
	landed=g.position
	await step(40)
	check(g.position.distance_to(landed)<.05 and g.grounded,"facility recovery remains on the ground")
	await join_at("done")

func boundary_recovery(g) -> bool:
	var below=c.Layout.home_point(c,"Visitor")
	below.y=c.ORIGIN.y+c.residential_space.bounds(c).position.y-1.
	var anchor=c.boundary.nearest(below)
	var revision=g.trail_revision
	var before=g.position
	if host:
		p.position=below; p.jump_buffer=.08; p.motion_guard.air_since=0.
		c.boundary.tick()
		if not check(p.position.distance_to(anchor)<.01 and p.jump_buffer==0. and p.motion_guard.air_since<0.,"host returns to a free anchor without jumping again"):return false
		await step(8)
	if not await join_at("edge"):return false
	if host:
		g.position=below; g.jump_buffer=.08; g.motion_guard.air_since=0.
		g.motion_guard.travel_credit=.1; g.campaign_pose_history.append(below)
		c.boundary.tick()
		if not check(g.trail_revision==revision+1 and g.jump_buffer==0. and g.motion_guard.travel_credit==0. and g.campaign_pose_history.is_empty(),"guest fall retires the previous walk before the next packet"):return false
	if not await wait_for(func():return g.trail_revision==revision+1 and g.position.distance_to(anchor)<1.55,"guest receives the same boundary recovery",8.):return false
	var landed=g.position
	if not host:
		c._pose.rpc_id(1,c.session_clock_epoch,revision,before,g.yaw,g.pitch,g.flashlight,g.crouching,PackedVector3Array(),Engine.get_physics_frames(),false)
	await step(40)
	if not check(g.position.distance_to(anchor)>.54 and absf(g.position.y-anchor.y)<.2 and c.residential_space.clear_position(c,g.position),"second arrival is beside the host on the same landing"):return false
	if not check(g.trail_revision==revision+1 and g.position.distance_to(landed)<.08 and game.players[1].position.distance_to(anchor)<.08,"late pre-fall pose causes neither rollback nor a second correction"):return false
	return await join_at("returned")
