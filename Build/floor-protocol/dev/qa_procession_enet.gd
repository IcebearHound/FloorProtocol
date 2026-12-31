extends "res://dev/qa_close_call_enet.gd"
## One street, two clients, ordinary campaign live and reliable packets.
## Include solid ground and a wall; no navigation, visuals or path mocks.
var w
var a
var b
var wake

func box(at: Vector3,size: Vector3) -> StaticBody3D:
	var body=StaticBody3D.new()
	body.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(body)
	body.global_position=at
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=size
	body.add_child(col)
	return body

func move(d: Vector3=Vector3.ZERO,other: Vector3=Vector3.ZERO):
	host.model.data.total_time+=.071
	a.position+=d
	b.position+=other
	w.air.tick(w,.071)

func march(dir: Vector3):
	for i in 128:
		move(dir*.197)
		if not wake.wave.is_empty(): break

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	wake=w.air.wake
	var mirror=guest.five_day.air
	a=host.game.local_player
	b=host.game.players[remote]
	var owner="b".repeat(64)
	host.member_tokens[remote]=owner
	var g=guest.game.local_player
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=400.
	w.Rules.enter(host.model,"D4-02")
	var f=host.model.data.five_day
	host.map.set_meta("layout_revision","single-villa-compact-v8-bathroom-1f")
	box(host.ORIGIN+Vector3.DOWN*.06,Vector3(142,.12,142))
	a.position=host.ORIGIN+Vector3(24,.014,-18)
	b.position=a.position+Vector3.LEFT*2.1+Vector3.FORWARD*1.65
	g.position=b.position
	await physics_frame
	await physics_frame
	for i in 26: move(Vector3.LEFT*.22)
	check(wake.wave.is_empty(),"requires the patrol reply")
	f.done.route=true
	for i in 150:
		a.yaw+=.27
		move()
	check(wake.wave.is_empty(),"camera yaw and idling do not call a row")
	move(Vector3.RIGHT*4.68)
	check(wake.wave.is_empty(),"a position correction is not a run")
	var desk=Node3D.new()
	host.map.add_child(desk)
	host.targets.parcel_desk=desk
	desk.global_position=a.global_position+Vector3.LEFT*10.
	check(wake.row_ahead(host,a.global_position,Vector3.LEFT).is_empty(),"a clear road cannot put the line on the pickup counter")
	desk.global_position=a.global_position
	for i in 18: move(Vector3.LEFT*.197)
	check(wake.wave.is_empty(),"walking at the counter cannot spend the crossing")
	host.targets.erase("parcel_desk")
	desk.free()
	march(Vector3.LEFT)
	if not check(not wake.wave.is_empty(),"one shared row"): finish(); return
	var row=wake.wave
	check(host.model.hand_writer!=null,"the reveal dispatches a background save")
	await sync(true)
	var replica=mirror.procession(guest)
	check(replica.n==1 and replica.line.size()==5 and replica.way==Vector3.LEFT,"guest gets precise formation and heading")
	check(replica.line[0][0].distance_to(row.line[0][0])<.01,"state is shared, not another RNG roll")
	var start=row.line[0][0]
	for i in 24: move()
	await sync()
	check(row.line[0][0].distance_to(start)>1. and row.quiet.size()==2 and mirror.procession(guest).quiet.has(remote),"live motion and both players at rest")
	for i in 48:
		move(Vector3.ZERO,Vector3.LEFT*.21)
		if b.restrained(): break
	await sync(true)
	check(row.taken==[remote] and not a.restrained() and a.health==100 and b.health==88 and g.health==88 and g.impact.kind=="procession","the walking peer is grabbed, the stationary one is not")
	check(f.world.procession.claimed and not f.world.procession.has("line"),"save record has outcome but no moving stage")
	check(wake.marked.has(owner) and mirror.procession(guest).taken==[remote],"contact belongs to the member, not the connection")
	# The same resident returns with a different peer ID during this line.
	# Change the host's lookup for one step without moving the ENet socket.
	var replacement=3 if remote==2 else 2
	host.game.players.erase(remote)
	host.game.players[replacement]=b
	host.member_tokens[replacement]=owner
	host.ready_peers[replacement]=true
	b.peer_id=replacement
	wake.measure(host,.071)
	wake.advance(host,.071)
	check(row.taken==[replacement],"a new peer ID cannot reopen the grab")
	b.peer_id=remote
	host.game.players.erase(replacement)
	host.member_tokens.erase(replacement)
	host.ready_peers.erase(replacement)
	host.game.players[remote]=b
	for actor in [b,g]: actor.impact.tick(actor,1.35)
	var barrier=box(a.position+Vector3.RIGHT*4.2+Vector3.UP*1.4,Vector3(.28,3.15,30))
	await physics_frame
	await physics_frame
	for i in 125: move()
	await sync()
	check(not a.restrained() and not g.restrained() and b.health==88 and wake.wave.is_empty() and mirror.procession(guest).is_empty(),"rest clears the row and the hold on both peers")
	check(row.line.all(func(mark): return mark[0].x<barrier.global_position.x),"a new obstruction folds every approaching body before crossing")
	check(wake.row_ahead(host,a.position,Vector3.RIGHT).is_empty(),"nothing spawns through the barrier")
	march(Vector3.FORWARD)
	check(wake.wave.is_empty(),"turning onto a clear road does not summon a second group")
	for i in 90: move(Vector3.ZERO,Vector3.FORWARD*.21)
	march(Vector3.BACK)
	await sync(true)
	check(f.world.procession.seen==1 and wake.wave.is_empty() and mirror.procession(guest).is_empty() and guest.public.five_day.world.procession.claimed,"neither walker rearms the crossing")
	check(host.model.has_fact("five_queue_ends") and guest.public.evidence.has("five_queue_ends"),"the first passing closes the story for both peers")
	for bad in [[],3,{"seen":0,"claimed":false},{"seen":1.5,"claimed":true},{"seen":5,"claimed":false},{"seen":2,"claimed":1}]:
		check(not wake.valid(bad),"reject malformed progress "+str(bad))
	host.model.finish_hand()
	for count in [1,2,3,4]:
		w.air.reset()
		f.world.procession={"seen":count,"claimed":false}
		check(wake.valid(f.world.procession),"accept existing save at row %d"%count)
		for i in 85: move(Vector3.FORWARD*.215 if count%2 else Vector3.BACK*.215)
		check(wake.wave.is_empty() and wake.strides.is_empty(),"even an unclaimed row %d is spent on resume"%count)
	print("PROCESSION_ENET ",checks," checks, failures=",failed)
	finish()
