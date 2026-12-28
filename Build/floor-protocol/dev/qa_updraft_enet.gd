extends "res://dev/qa_close_call_enet.gd"
## Play every pressure peak against two real capsules. The host shares a
## front and a time, not the exposure, grace interval or camera of a peer.
var w
var row

func until(age: float):
	for i in 400:
		host.model.data.total_time+=.05
		w.air.tick(w,.05)
		if row.t>=age or w.air.storm.front.is_empty(): break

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
	b.health=8.
	g.position=b.position
	var roof=StaticBody3D.new()
	roof.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(roof)
	roof.global_position=a.position+Vector3.UP*2.6
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(4,.14,4); roof.add_child(shape)
	await physics_frame
	await physics_frame
	for i in 32:
		w.air.tick(w,.05)
		if not w.air.storm.front.is_empty(): break
	row=w.air.storm.front
	print("UPDRAFT_START ",row," a/b=",a.position,b.position," sky=",w.air.storm.clear_above(host,a),w.air.storm.clear_above(host,b))
	if not check(not row.is_empty(),"one exposed peer starts the weather"): finish(); return
	until(1.7)
	await sync(true)
	check(mirror.weather(guest).eye.distance_to(b.position)<.03 and mirror.weather(guest).open==[remote],"exposed guest sets the shared start; roof protects the host")
	check(mirror.guide(guest)[0].begins_with("倒悬暴雨") and w.air.guide(host)[1].contains("屋檐"),"different guidance on the same tick")
	until(3.46)
	b.crouching=true
	until(3.59)
	b.crouching=false
	until(4.)
	await sync()
	print("UPDRAFT_GUST ",row," a,b,g=",a.health,"/",b.health,"/",g.health)
	check(row.gust==1 and g.health==8. and a.health==100.,"a late crouch covers a short release")
	until(8.7)
	await sync(true)
	check(row.gust==2 and g.health==1. and not g.downed and g.impact.kind=="mist" and b.restrained() and not a.restrained(),"only the exposed peer gets the non-lethal camera hold")
	check(mirror.weather(guest).taken==[remote],"hurt state reaches the guest")
	for actor in [b,g]: actor.impact.tick(actor,1.2)
	until(12.86)
	a.position.x+=4.
	until(13.8)
	await sync()
	check(a.health==100 and not b.restrained() and not g.restrained() and row.taken.size()==1,"leaving shelter at the last moment costs nothing, no repeat seizure")
	until(17.)
	await sync()
	check(w.air.snapshot().is_empty() and mirror.weather(guest).is_empty(),"the ordinary state stream clears the front on both ends")
	check(guest.public.five_day.world.get("updraft")=="taken","written evidence crosses without stage effects")
	for i in 39: w.air.tick(w,.1)
	check(w.air.snapshot().is_empty(),"there is no repeat storm after recovery")
	print("UPDRAFT_ENET ",checks," checks, failures=",failed)
	finish()
