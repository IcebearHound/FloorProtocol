extends "res://dev/qa_close_call_enet.gd"
## Actual campaign snapshot channel; the host is standing next to a guest.
const Score=preload("res://scripts/campaign/rain_score.gd")
const Yard=preload("res://dev/qa_rain_rules.gd").Yard

func run():
	if not await connect_pair(): finish(); return
	var w=host.five_day
	var mirror=guest.five_day.air
	var a=host.game.local_player
	var b=host.game.players[remote]
	var g=guest.game.local_player
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=92.
	host.residential_space=Yard.new()
	var floor_body=StaticBody3D.new()
	floor_body.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(floor_body)
	floor_body.global_position=host.ORIGIN+Vector3(0,-.1,24)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(40.,.2,42.)
	floor_body.add_child(shape)
	b.position=host.ORIGIN+Vector3(0,0,28)
	b.yaw=.0
	g.position=b.position
	a.position=b.position+Vector3.RIGHT*1.6
	a.pitch=-1.4 # Only the guest is looking down the open street.
	await physics_frame
	await physics_frame
	w.Rules.enter(host.model,"D1-02")
	var f=host.model.data.five_day
	f.world.actors.visitor.chasing=false
	var seed_value=int(host.model.data.seed)
	var index=1
	while not Score.linked(seed_value,index) or Score.Rules.random_stream(seed_value,11197+17*index).randf()>=.2: index+=1
	f.event_seconds=8.
	f.elapsed=index*Score.PERIOD
	var hunt=w.air.stalker
	hunt.tick(w,.05)
	f.elapsed+=Score.window(seed_value,index).x+.1
	host.ready_peers.erase(remote)
	hunt.tick(w,.05)
	w.air.wake.measure(host,.071)
	check(hunt.row.is_empty() and not hunt.spent and not w.air.wake.strides.has(remote),"loading poses cannot start the umbrella or count as street crossings")
	host.ready_peers[remote]=true
	for i in 8:
		hunt.tick(w,.05)
		if not hunt.row.is_empty(): break
	if not check(hunt.row.get("peer")==remote,"the guest owns the trail"): finish(); return
	await sync(true)
	var view=mirror.trail(guest)
	if not check(view.get("phase")=="watch" and view.origin.is_equal_approx(hunt.row.origin),"one street position on both ends"): finish(); return
	for i in 300:
		hunt.tick(w,.05)
		if hunt.row.get("phase")=="draw": break
	await sync()
	view=mirror.trail(guest)
	if not check(view.get("phase")=="draw" and view.steps.size()==4,"live stream carries the final pair"): finish(); return
	check(not view.has("danger") and not view.has("lock"),"the verdict and hit target stay on the host")
	check(mirror.guide(guest).size()==3 and w.air.guide(host).is_empty(),"only the runner gets the warning")
	check(g.health==100. and not g.restrained(),"no early hit")
	for i in 28: hunt.tick(w,.05)
	await sync()
	check(g.health==91. and b.health==91. and a.health==100.,"one confirmed contact, no bystander damage")
	for i in 60: hunt.tick(w,.05)
	await sync()
	check(mirror.trail(guest).is_empty() and mirror.guide(guest).is_empty() and g.health==91.,"no stale trail, prompt or second strike")
	finish()
