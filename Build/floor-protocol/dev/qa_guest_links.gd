extends "res://dev/qa_guest_enet.gd"
## Contradictory local paperwork and one physical rendezvous, over ENet.
func carbon():
	prepare("D4-01")
	f.done.reject=true
	f.world.group_visit={"slit":false,"frames":[]}
	var target=host.targets.five_side_window
	target.position=Vector3.UP*1.42
	var at=target.global_position
	walker.position=host.ORIGIN+Vector3(-1.83,0.,-.32)
	local_body.position=host.ORIGIN+Vector3(-1.69,0.,.44)
	Places.aim(walker,at-walker.global_position-Vector3.UP*1.62)
	local_body.yaw=PI*.5
	advance(19)
	await sync(true)
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and stage.shared.get("lower")==remote,"first sight of the form earns the bottom copy"): return
	var row=guest.public.inbreath.guest.view
	check(stage.role(1,row)=="upper" and stage.role(remote,row)=="lower","two readings of one object")
	check(stage.page(stage.role(1,row))[1]!=stage.page(stage.role(remote,row))[1],"the witness is not the visitor on this copy")
	walker.crouching=true
	advance(34)
	check(stage.shared.answer<0.,"one person looking away breaks the alignment")
	local_body.crouching=true
	Places.aim(local_body,at-stage.eye(local_body))
	advance(21)
	check(stage.shared.answer<0.,"two people cannot sign by crouching on top of one another")
	local_body.crouching=false
	Places.aim(local_body,at-stage.eye(local_body))
	host.game.ui_block=true
	advance(22)
	check(stage.shared.answer<0. and stage.shared.upper.has(1),"a phone covers the upper copy without turning the pair into a solo visitor")
	host.game.ui_block=false
	walker.focus_blocked=true
	advance(22)
	check(stage.shared.answer<0.,"the guest's old crouch cannot sign behind a menu")
	walker.focus_blocked=false
	advance(22)
	await sync()
	row=guest.public.inbreath.guest.view
	check(stage.role(1,row)=="same" and stage.role(remote,row)=="same" and host.model.has_fact("five_carbon"),"one pen reports only one person")
	check(f.world.group_visit.frames.is_empty() and not f.done.has("slit"),"the real recording and real closure are still separate")
	f.done.slit=true
	advance(1)
	await sync()
	check(not guest.public.inbreath.has("guest"),"the blind hides both copies at once")

func supper_count():
	prepare("D3-03")
	f.world.pizza={"active":true,"eaten":false,"packed":false,"seats":{"1":0,str(remote):1},"elapsed":2.3,"toasts":{"0":.4}}
	advance(2)
	await sync(true)
	var state=guest.public.inbreath.guest.view
	check(state.places==[0,1] and state.count==2 and state.answer,"a real second table is occupied, the other two are still")
	var split=w.air.other.stage
	check(split.witness(f.world.pizza,1,state.places)==0 and split.witness(f.world.pizza,remote,state.places)==1,"each witness sees just one opening, at their own place")
	f.world.pizza.active=false
	f.world.pizza.eaten=true
	f.world.pizza.seats={}
	advance(1)
	await sync()
	check(guest.public.inbreath.guest.view.count==2 and f.world.pizza.covers==2 and host.model.has_fact("five_hungry_table"),"party size remains two after standing")
	var signal_time=preload("res://scripts/campaign/east_signal.gd")
	f.done.pack=true
	signal_time.begin(f,remote)
	advance(120)
	await sync(true)
	var reel=guest.public.five_day
	check(signal_time.running(reel) and is_equal_approx(signal_time.elapsed(reel),6.) and reel.world.pizza.packer==remote,"the distant peer reads the same call without approaching or looking out of the window")
	check(not guest.public.inbreath.has("guest"),"taking the food leaves no extra plate")

func block(at: Vector3,extent: Vector3):
	var room=StaticBody3D.new()
	room.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(room)
	room.global_position=host.ORIGIN+at
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=extent
	room.add_child(shape)
	return room

func rescue():
	prepare("D5-04")
	f.done.delay=true
	local_body.position=host.ORIGIN+Vector3(-10.69,.57,-23.)
	walker.position=host.ORIGIN+Vector3(-6.69,.57,-23.)
	var floor_body=block(Vector3(-9.,.37,-23.),Vector3(7.,.4,3.))
	var wall=block(Vector3(-9.72,1.57,-23.),Vector3(.11,2.6,2.3))
	await physics_frame
	await physics_frame
	advance(19)
	check(w.air.other.stage.shared.is_empty(),"a wall does not grow a rescue cord")
	wall.queue_free()
	await physics_frame
	await physics_frame
	advance(27)
	await sync(true)
	if not check(guest.public.inbreath.has("guest"),"two separated residents have a third coat"): return
	var row=guest.public.inbreath.guest.view
	check([row.a,row.b].has(remote) and row.point.distance_to(host.ORIGIN+Vector3(-8.69,.57,-23.))<.05,"grounded halfway between the two")
	var old=host.member_tokens[remote]
	host.member_tokens[remote]="different"
	advance(1)
	check(not w.air.snapshot().has("guest"),"a reused connection cannot inherit either tether")
	host.member_tokens[remote]=old
	advance(31)
	local_body.position.x+=1.44
	walker.position.x-=1.44
	advance(15)
	await sync()
	check(guest.public.inbreath.guest.view.tied>=0. and host.model.has_fact("five_coat"),"rejoining slackens, then drops the empty slicker")
	check(local_body.health==100 and walker.health==100 and not local_body.restrained() and not walker.restrained(),"nothing grabs or pulls the real players")
	advance(80)
	await sync()
	check(not guest.public.inbreath.has("guest"),"the third coat is gone")
	floor_body.queue_free()

func lens():
	# Public poses only. The rendered phone itself runs in qa_guest_negative.
	const Pair=preload("res://scripts/campaign/contact_pair.gd")
	var view={"game":host.game,"social":{"views":{}}}
	var id=walker.peer_id
	local_body.position=host.ORIGIN+Vector3(-2.,0.,0.)
	walker.position=host.ORIGIN
	local_body.yaw=-PI*.5
	walker.target_yaw=PI*.5
	view.social.views[id]={"pose":"reading"}
	var wall=block(Vector3(-1.,1.,0.),Vector3(.2,2.5,2.))
	await physics_frame
	await physics_frame
	check(Pair.nearest(view,local_body)==null,"no photograph through a wall")
	wall.queue_free()
	await physics_frame
	await physics_frame
	check(Pair.nearest(view,local_body)==walker,"a visible player facing the reader")
	walker.target_yaw=0.
	check(Pair.nearest(view,local_body)==null,"not simply the nearest phone")
	walker.target_yaw=PI*.5
	for value in ["camera","pay","friend","receive"]:
		view.social.views[id].pose=value
		check(Pair.nearest(view,local_body)==null,"other phone modes cannot pose for a print: "+value)
	view.social.views.erase(id)
	check(not Pair.pose(view,id).is_empty(),"absence is not a deliberate stow")

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=121.
	for c in [host,guest]:
		c.five_day.root=Node3D.new()
		c.map.add_child(c.five_day.root)
		c.five_day.root.position=c.ORIGIN
		c.targets.five_side_window=Node3D.new()
		c.five_day.root.add_child(c.targets.five_side_window)
		c.member_tokens[1]="a".repeat(64)
		c.member_tokens[remote]="b".repeat(64)
	walker=host.game.players[remote]
	local_body=host.game.local_player
	await carbon()
	await supper_count()
	await rescue()
	await lens()
	w.air.reset()
	print("PLUS_ENET ",checks," failures=",failed)
	if failed.is_empty(): print("PLUS_OK")
	finish()
