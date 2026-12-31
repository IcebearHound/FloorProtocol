extends "res://dev/qa_guest_enet.gd"
## Real ENet observers in a small fixture. The actual carriage, casing,
## lift and footbridge are exercised separately in qa_guest_street.

func bridge():
	prepare("E-01")
	f.done.steps=true
	var e=w.evacuation
	e.bridge=Vector3(0.,-10.,-45.)
	var mark=host.ORIGIN+e.bridge
	walker.position=mark+Vector3(.26,.11,.16)
	local_body.position=mark+Vector3(-.24,.11,-.11)
	walker.yaw=PI*.5
	local_body.yaw=-PI*.5
	local_body.velocity=Vector3(.8,0.,0.)
	advance(44)
	await sync(true)
	var row=guest.public.inbreath.guest.view
	check(row.stop<0. and row.side==0,"one resident walking keeps both doors shut")
	local_body.velocity=Vector3.ZERO
	advance(53)
	await sync()
	row=guest.public.inbreath.guest.view
	check(row.stop>0. and row.side==0,"the train stops but nobody looked yet")
	Places.aim(walker,mark+Vector3(row.center,1.33,e.route.half_width-.025)-w.air.other.stage.eye(walker))
	advance(3)
	await sync()
	row=guest.public.inbreath.guest.view
	check(row.side==1 and row.tap>row.stop and host.model.has_fact("five_tram"),"the client chose which side to open")
	Places.aim(local_body,mark+Vector3(row.center,1.33,.025-e.route.half_width)-w.air.other.stage.eye(local_body))
	advance(18)
	await sync()
	check(guest.public.inbreath.guest.view.side==1,"another resident cannot overwrite a stop")
	advance(160)
	await sync()
	check(not guest.public.inbreath.has("guest") and not f.done.has("bridge"),"no counterfeit crossing")

func freight(refuse: bool):
	prepare("E-02")
	var e=w.evacuation
	e.entry=Vector3(.0,-10.,-80.)
	e.interior=AABB(Vector3(-10.,-10.1,-83.),Vector3(20.,2.52,2.9))
	var cargo={"mode":"ground","holder":"","position":[.27,-9.79,-79.3],"crossed":true}
	var s={"boarded":false,"arrived":false,"ride_seconds":0.,"route":{"cargo":cargo},"manifest":{}}
	f.world.evacuation=s
	f.done={"train":true}
	walker.position=host.ORIGIN+Vector3(.217,-10.,-78.41)
	local_body.position=host.ORIGIN+Vector3(.87,-10.,-81.4)
	local_body.yaw=PI*.5
	walker.yaw=0.
	walker.pitch=-.23
	advance(38)
	check(w.air.other.snapshot().is_empty(),"the porter cannot precede the real checks")
	f.done.medical=true
	advance(69)
	await sync(true)
	if not check(guest.public.inbreath.get("guest",{}).has("view"),"both residents have a view of the carton"): return
	var row=guest.public.inbreath.guest.view
	check(row.seen>=0. and row.tag<0. and cargo.mode=="ground","read the label from the platform before automatic departure")
	if refuse:
		walker.yaw=.31
		advance(8)
		walker.yaw=-PI*.5
		advance(4)
		walker.yaw=-.31
		advance(9)
		walker.yaw=0.
		advance(8)
		check(not host.model.has_fact("five_returned"),"an interrupted gaze cannot reject the shipment")
		walker.yaw=.31
		advance(7)
		local_body.position=walker.position+Vector3.LEFT*.22
		local_body.yaw=-.35
		advance(9)
		walker.yaw=0.
		advance(6)
		check(not host.model.has_fact("five_returned"),"two observers cannot combine half a gesture")
		walker.yaw=-.31
		advance(6)
		walker.yaw=0.
		advance(6)
		await sync()
		row=guest.public.inbreath.guest.view
		check(row.tag>=0. and host.model.has_fact("five_returned"),"the guest can shake their head at the waybill")
		check(not f.done.has("board") and cargo.mode=="ground" and s.manifest.is_empty(),"a refusal cannot board, allocate seats or move cargo")
	f.done.board=true
	s.boarded=true
	s.manifest[host.member_tokens[1]]=true
	s.manifest[host.member_tokens[remote]]=true
	cargo.mode="packed"
	for elapsed in [0.,5.6,11.9,29.45]:
		s.ride_seconds=elapsed
		advance(2)
		check(w.air.other.snapshot().is_empty(),"the authored ride is uninterrupted at %.2f"%elapsed)
	s.ride_seconds=32.8
	advance(1)
	await sync(true)
	row=guest.public.inbreath.guest.view
	check(row.late and row.count==2 and row.refused==refuse,"the carbon copy reflects the actual pair and the decision")
	check(s.manifest.size()==2 and not str(row).contains(host.member_tokens[remote]),"no third manifest entry or identity on the copy")
	if refuse: check(row.proof=="101 第二联   /   加座单","the receipt finds both earlier sightings")
	s.ride_seconds=35.
	advance(1)
	await sync()
	check(not s.arrived and not guest.public.inbreath.has("guest"),"put away the copy before choosing a station, not after the exit")
	s.arrived=true
	advance(1)
	await sync()
	check(not guest.public.inbreath.has("guest"),"arrival removes the slip")

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	w.evacuation.c=host
	w.evacuation.w=w
	w.evacuation.route._evac=weakref(w.evacuation)
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=431.
	for c in [host,guest]:
		c.five_day.root=Node3D.new()
		c.map.add_child(c.five_day.root)
		c.five_day.root.position=c.ORIGIN
		c.member_tokens[1]="a".repeat(64)
		c.member_tokens[remote]="b".repeat(64)
	walker=host.game.players[remote]
	local_body=host.game.local_player
	await bridge()
	await freight(false)
	for key in ["box_guest","hungry_table"]: w.Rules.evidence(host.model,key,"earlier stop","checked")
	await freight(true)
	w.air.reset()
	print("PLUS_DAWN ",checks," failures=",failed)
	if failed.is_empty(): print("PLUS_OK")
	finish()
