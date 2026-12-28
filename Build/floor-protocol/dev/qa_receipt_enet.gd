extends "res://dev/qa_close_call_enet.gd"
## A real piece of wall interrupts the thermal paper. The replicated
## target and the one reliable contact must agree at both ends of ENet.
var actor
var state
var address

func play(dt: float):
	host.model.data.total_time+=dt
	address.print_label(host.five_day,actor,state,dt)
	actor.pursuit.resolve(host.five_day,"fake_courier",actor,state)

func run():
	if not await connect_pair(): finish(); return
	var w=host.five_day
	address=w.air.delivery
	w.Rules.enter(host.model,"D2-01")
	var f=host.model.data.five_day
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=40.
	state={"chasing":true,"target":remote,"phase":"waiting","hit_at":-100.,"until":40.84,"skin":host.RESIDENT_SKINS[1]}
	f.world.actors.fake_courier=state
	check(not address.active(f),"old chase saves were not bound at the gate")
	state.printing=true
	actor=Visitor.new()
	host.game.add_child(actor)
	w.actors.fake_courier=actor
	var p=host.game.players[remote]
	var a=host.game.local_player
	var b=guest.game.local_player
	p.position=Vector3(0.,0.,4.35)
	a.position=Vector3(2,0,2)
	b.position=p.position
	host.model.data.flags.home_door_open=true
	for i in 14: play(.05)
	check(address.line.id==remote and is_zero_approx(address.paper),"the receiver, not a closer bystander, owns the label")
	for i in 17: play(.05)
	await sync(true)
	var mirror=guest.public.inbreath.receipt
	check(mirror.id==remote and mirror.paid>1.35 and mirror.paid<3. and actor.position.is_zero_approx(),"one feed, no chase, no teleport")
	for i in 32:
		play(.05)
		if state.has("tell"): break
	check(state.get("tell",{}).get("phase","")=="windup","contact has the full dodge window")
	# A closed leaf blocks that recipient regardless of the door flag.
	var door=StaticBody3D.new()
	door.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(door)
	door.position.z=1.06
	var leaf=CollisionShape3D.new()
	leaf.shape=BoxShape3D.new()
	leaf.shape.size=Vector3(5,5,.18)
	door.add_child(leaf)
	await physics_frame
	await physics_frame
	for i in 26: play(.05)
	await sync()
	check(p.health==100 and a.health==100 and not b.restrained() and not guest.public.inbreath.has("receipt"),"paper cannot hit or jump bodies through a wall")
	door.collision_layer=0
	await physics_frame
	await physics_frame
	for i in 69:
		play(.05)
		if p.restrained(): break
	await sync(true)
	check(guest.game.local_player.impact.kind=="receipt" and p.health==78 and a.health==100 and not a.restrained(),"only the recipient signs with a hit")
	for body in [p,b]: body.impact.tick(body,1.2)
	host.model.data.flags.home_door_open=false
	for i in 72: play(.05)
	check(address.line.is_empty() and p.health==78 and a.health==100 and actor.position==Vector3.ZERO,"closing the entrance breaks the next cast")
	state.chasing=false
	w.air.tick(w,.02)
	await sync(true)
	check(not address.active(f) and not guest.public.inbreath.has("receipt") and w.air.guide(host).is_empty(),"clean retirement")
	print("RECEIPT_ENET ",checks," failures=",failed)
	finish()
