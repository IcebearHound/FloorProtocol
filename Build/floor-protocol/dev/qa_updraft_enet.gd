extends "res://dev/qa_close_call_enet.gd"
## Same ENet stream as the campaign. One sheltered host, one crouching
## guest and real walking capsules, with no automatic player steering.
var w
var row

func until(age: float):
	for i in 400:
		host.model.data.total_time+=.05
		w.air.tick(w,.05)
		if row.t>=age or w.air.storm.front.is_empty(): break

func slab(at: Vector3,size: Vector3):
	var block=StaticBody3D.new()
	block.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(block)
	block.global_position=at
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	block.add_child(shape)

func capsule(p):
	p.process_mode=Node.PROCESS_MODE_ALWAYS
	p.set_process(false)
	p.set_physics_process(false)
	p.collision_layer=2
	p.collision_mask=9
	p.collider=CollisionShape3D.new()
	p.collider.shape=CapsuleShape3D.new()
	p.collider.shape.radius=.27
	p.collider.shape.height=1.72
	p.collider.position.y=.88
	p.add_child(p.collider)

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	var mirror=guest.five_day.air
	var a=host.game.local_player
	var b=host.game.players[remote]
	var g=guest.game.local_player
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=309.
	w.Rules.enter(host.model,"D3-02")
	a.position=host.ORIGIN+Vector3(28,.03,4)
	b.position=host.ORIGIN+Vector3(23,.03,7)
	var floor_y=host.ORIGIN.y
	b.health=8.
	b.crouching=true
	g.position=b.position
	for p in [a,b]: capsule(p)
	slab(host.ORIGIN+Vector3(25,-.1,6),Vector3(18,.2,16))
	slab(a.position+Vector3.UP*2.6,Vector3(4,.14,4))
	await physics_frame
	await physics_frame
	host.ready_peers.erase(remote)
	for i in 32: w.air.storm.tick(w,.05)
	check(w.air.storm.front.is_empty() and w.air.storm.waiting==0.,"a restored outdoor position cannot call the storm during loading")
	host.ready_peers[remote]=true
	for i in 32:
		w.air.tick(w,.05)
		if not w.air.storm.front.is_empty(): break
	row=w.air.storm.front
	if not check(not row.is_empty(),"one exposed peer starts the weather"): finish(); return
	until(1.7)
	await sync(true)
	check(mirror.weather(guest).eye.distance_to(b.position)<.03 and mirror.weather(guest).open==[remote],"roof masks rain only")
	check(mirror.guide(guest)[2].contains("龙卷") and w.air.guide(host)[2].contains("龙卷"),"the same warning reaches both players")
	until(2.68)
	await sync(true)
	var climbing=g.position.y
	mirror.storm.guest_tick(mirror.weather(guest),.05)
	check(g.position.y>climbing and g.health==8.,"the guest keeps rising between snapshots")
	w.air.storm.reset()
	await sync(true)
	check(not a.restrained() and not b.restrained() and not g.restrained() and absf(g.position.y-floor_y)<.04 and g.health==8.,"interruption returns both peers without a phantom landing")
	for i in 32:
		w.air.tick(w,.05)
		if not w.air.storm.front.is_empty(): break
	row=w.air.storm.front
	if not check(not row.is_empty(),"restart the unfinished encounter"): finish(); return
	until(3.4)
	await sync(true)
	var peak=b.position
	print("UPDRAFT_PEAK ",row," a/b=",a.position,b.position," g=",g.position)
	check(a.position.y-floor_y>.42 and a.position.y-floor_y<.86 and peak.y-floor_y>5.,"real headroom limits the host but not the guest")
	check(a.restrained() and b.restrained() and g.restrained() and not g.grounded and not b.free_remote_walk(),"wind owns the capsules and the walk channel yields")
	check(g.position.distance_to(peak)<.025 and guest.game.players[1].position.distance_to(a.position)<.025,"guest sees both bodies airborne")
	host.paused=true
	for i in 10: w.air.storm.tick(w,.1)
	check(b.position==peak and b.health==8.,"pause freezes the fall without a hit")
	host.paused=false
	until(4.04)
	await sync()
	check(b.position.y<peak.y-.6 and b.position.y-floor_y>2. and a.health==100. and g.health==8. and row.taken.is_empty(),"descent costs nothing until contact")
	until(4.55)
	await sync(true)
	check(a.health==89. and g.health==1. and b.health==1. and not g.downed,"one non-lethal landing per body")
	check(absf(g.position.y-floor_y)<.04 and g.position.distance_to(b.position)<.025 and g.grounded and not g.restrained() and not a.restrained(),"floor pose and controls return together")
	check(mirror.weather(guest).taken.size()==2 and guest.game.effects.count("step_heavy")==1,"one local thump, not two")
	until(14.4)
	await sync()
	check(row.gust==3 and a.health==89. and b.health==1. and row.taken.size()==2 and not b.restrained(),"no repeat lift on the next two breaths")
	until(17.)
	await sync()
	check(w.air.snapshot().is_empty() and mirror.weather(guest).is_empty(),"both ends clear the front")
	check(guest.public.five_day.world.get("updraft")=="taken","written evidence crosses without stage effects")
	for i in 39: w.air.tick(w,.1)
	check(w.air.snapshot().is_empty(),"there is no repeat storm after recovery")
	print("UPDRAFT_ENET ",checks," checks, failures=",failed)
	finish()
