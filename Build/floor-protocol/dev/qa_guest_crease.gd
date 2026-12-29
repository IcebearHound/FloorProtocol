extends "res://dev/qa_guest_enet.gd"
## A visit through the real ENet state channel. The host tests motion,
## relative sight and the archive focus session, not a 'solved' request.

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	w.underground.c=host
	w.underground._world=weakref(w)
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=433.
	for c in [host,guest]:
		c.five_day.root=Node3D.new()
		c.map.add_child(c.five_day.root)
		c.five_day.root.position=c.ORIGIN
		c.member_tokens[1]="a".repeat(64)
		c.member_tokens[remote]="b".repeat(64)
	walker=host.game.players[remote]
	local_body=host.game.local_player
	prepare("D5-02")
	f.done.folder=true
	f.items.blueprint=true
	f.world.underground={"route_read":{}}
	var u=w.underground
	var signer=host.member_tokens[1]
	local_body.position=host.ORIGIN+Vector3(0.,.25,-2.32)
	local_body.yaw=PI
	walker.position=host.ORIGIN+Vector3(0.,.25,0.)
	u.request(1,"read")
	u.state().route_read[signer]=.62
	advance(17)
	u.state().route_read[signer]=1.3
	advance()
	check(w.air.other.snapshot().is_empty(),"stale reading pulse cannot produce a dollhouse")
	u.request(1,"read")
	advance(2)
	var house=w.air.other.stage
	if not check(house.shared.get("holder")==1 and house.shared.open<0.,"the reader has not yet put the diagram away"): finish(); return
	host.member_tokens[1]="c".repeat(64)
	advance()
	check(house.shared.is_empty(),"a changed peer identity cannot inherit the model")
	host.member_tokens[1]=signer
	u.request(1,"read")
	advance()
	u.request(1,"stop")
	advance(22)
	await sync(true)
	if not check(guest.public.inbreath.get("guest",{}).has("view"),"the visitor sees a room after the host folds the paper"): finish(); return
	var s=guest.public.inbreath.guest.view
	check(s.holder==1 and s.open>=0. and not str(s).contains(signer),"only the public player id is needed")
	var goal=house.page(local_body)+Vector3.UP*.11
	Places.aim(walker,goal-house.eye(walker))
	advance(2)
	walker.position.z+=.72
	advance(2)
	check(house.shared.step==0.,"jump in pose history does not count as a stride")
	walker.yaw=PI
	for i in 9:
		walker.position.z-=.073
		advance()
	check(house.shared.step==0.,"the observer must watch the room")
	Places.aim(walker,goal-house.eye(walker))
	advance(2)
	for i in 11:
		walker.position.z+=.067
		advance()
	await sync()
	s=guest.public.inbreath.guest.view
	check(s.passer==remote and s.escape>=0. and host.model.has_fact("five_scale_room"),"a real visitor on the outside can release the tenant")
	check(not f.done.has("route") and u.state().route_read[signer]==1.3 and not f.done.has("lock"),"no automatic inspection, no second key")
	advance(84)
	await sync()
	check(not guest.public.inbreath.has("guest") and walker.health==100 and local_body.health==100,"the paper folds away without an attack")
	w.air.reset()
	print("PLUS_CREASE ",checks," failures=",failed)
	if failed.is_empty(): print("PLUS_OK")
	finish()
