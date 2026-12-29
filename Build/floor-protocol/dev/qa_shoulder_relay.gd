extends "res://dev/qa_kit_relay.gd"
## Two real ENet players on the same street. Only placement and starting
## endurance are fixtures. Input, gait, camera, exhaustion and release run live.
var other
var lift
var low=INF

func shot(tag: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.resize(1024,640,Image.INTERPOLATE_LANCZOS)
	var file=dir.path_join(side+"-"+tag+".webp")
	images.append(WorkerThreadPool.add_task(func(): frame.save_webp(file,true,.9)))

func watch():
	low=minf(low,p.stamina)

func press(code: int):
	key(code); key(code,false)

func ready_target() -> bool:
	return lift.target(c)==other.peer_id

func face():
	var direction=other.position-p.position
	p.yaw=atan2(-direction.x,-direction.z)
	p.pitch=-.15; p.face_yaw(p.yaw)

func inspect_pair():
	print("PAIR ",side," at=",p.position-c.ORIGIN," other=",other.position-c.ORIGIN," grounded=",p.grounded,"/",other.grounded," available=",lift.available(c,p),"/",lift.available(c,other)," safe=",c.slap.exploring(c)," high=",lift.headroom(p,p.position)," offers=",lift.offers," pairs=",lift.pairs," e=",p.stamina," rev=",p.trail_revision," notice=",c.notice.text)

func mount(label: String,rider: bool) -> bool:
	if not await join_at(label+"-free"): return false
	if rider:
		face()
		if not await wait_for(ready_target,"lit shortcut "+label,7.):
			inspect_pair(); return false
		await step(6)
		await shot(label+"-ask")
		press(KEY_K)
	if not await wait_for(func():return lift.invitation(p.peer_id)!=0,"invitation "+label,7.):
		inspect_pair(); return false
	check(not p.perch.active(),"no mount before consent")
	if not await join_at(label+"-offer"): return false
	if not rider:
		await step(10)
		await shot(label+"-receive")
		press(KEY_K)
	if label=="walk":
		if not await wait_for(func():return p.perch.active(),"mount started",6.): return false
		await step(15)
		await shot("rise")
	if not await wait_for(func():return p.perch.active() and p.perch.amount>=.98,"on shoulders "+label,8.):
		inspect_pair(); return false
	check(p.perch.rider==rider and other.perch.rider!=rider,"same roles "+label)
	check(p.collision_layer==(0 if rider else 2),"one contact body")
	if not await join_at(label+"-up"): return false
	return true

func released(label: String) -> bool:
	if not await wait_for(func():return not p.perch.active() and p.perch.amount==0.,"back on foot "+label,24.):
		inspect_pair(); return false
	await step(12)
	check(p.collision_layer==2 and p.collision_mask==9 and p.grounded,"collision and footing restored")
	check(p.position.distance_to(other.position)>.52 and p.position.distance_to(other.position)<1.7,"safe neighbouring landing")
	check(p.camera.cull_mask==1048571 and absf(p.camera.position.y-1.64)<.10,"normal eye restored")
	inspect_pair()
	return await join_at(label+"-off")

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",20.): return
	p=game.local_player; game.pointer.engaged=true; lift=c.shoulders
	other=game.players.values().filter(func(q):return q!=p)[0]
	await step(22)
	if not await join_at("room"): return
	var at=c.ORIGIN+Vector3(0,.22,48)
	if host:
		c.rehouse_player(other.peer_id,at+Vector3.BACK*1.08)
		c.rehouse_player(p.peer_id,at)
		c.sync_state(); write("placed")
	if not await wait_for(func():return marked("placed") and p.position.distance_to(at)<1.6 and other.position.distance_to(at)<1.6,"street placement",12.): return
	await step(48)
	inspect_pair()
	var gear=p.inventory.equipped
	var initial=p.stamina
	if not await mount("walk",not host): return
	var before=p.position
	if not host:
		p.yaw+=1.16
		key(KEY_W); key(KEY_CTRL); press(KEY_B)
		await step(14)
		check(p.position.distance_to(before)<.12 and not p.crouching and not c.panel.visible,"passenger cannot steer, duck or open bag")
		key(KEY_W,false); key(KEY_CTRL,false)
	await shot("seated")
	if not await join_at("walk-together"): return
	if host: key(KEY_W)
	await step(38)
	await shot("stride")
	if host: key(KEY_W,false)
	await step(24)
	check(p.stamina<initial-5.,"both players spend stamina")
	check(p.position.distance_to(before)>.6 and p.position.distance_to(other.position)<.35,"single moving seat")
	check(lift.shortcut.visible and lift.shortcut.text.contains("同伴体力"),"peer energy shown")
	if not await join_at("walked"): return
	if host: press(KEY_SPACE)
	if not await released("walk"): return
	check(gear==p.inventory.equipped,"hands restored")
	for test in ["rider","bearer"]:
		var rider=host
		if not await wait_for(func():return p.stamina>110. and not p.sprint_exhausted,"recovered",10.): return
		if not await join_at(test+"-reset"): return
		var first=(test=="rider")==rider
		if first: p.stamina=35.
		low=INF
		physics_frame.connect(watch)
		if not await mount(test,rider):
			physics_frame.disconnect(watch); return
		if not host and test=="bearer": key(KEY_SHIFT); key(KEY_W)
		await shot(test+"-up")
		if not await wait_for(func():return not p.perch.active(),"automatic release "+test,18.):
			inspect_pair(); physics_frame.disconnect(watch); return
		# physics_frame is emitted before the debit. wait_for resumes at
		# process_frame, before the next physics_frame callback.
		watch()
		physics_frame.disconnect(watch)
		key(KEY_W,false); key(KEY_SHIFT,false)
		print("MIN ",side," ",test," ",low," bill=",lift.reserve[p.peer_id].y," exhausted=",p.sprint_exhausted)
		check((lift.reserve[p.peer_id].y==0.)==first and (low<.01)==first and p.sprint_exhausted==first,"only "+test+" exhausted")
		if not await released(test): return
	await shot("after")
	await join_at("done")
