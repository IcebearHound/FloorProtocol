extends "res://dev/qa_inbreath_street.gd"
const Places=preload("res://dev/guest_cases.gd")

func carton():
	var box=w.parcel
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and w.carrying(c.public,p.peer_id) and p.inventory.equipped=="parcel","101 handoff"): return
	await step(49)
	await take("hand")
	p.pitch=-.78
	await step(139)
	await take("open")
	if visual: check(stage.fingers.size()==2 and stage.opened>.65 and not stage.chit.visible,"fingertips but no second waybill")
	check(not c.model.has_fact("five_box_guest") and box.visible and box.has_node("AuntWaybill"),"original label stays on the same parcel")
	p.pitch=0.
	key(KEY_G)
	await step(14)
	if not check(not w.carrying(c.public,1) and stage.shared.carrier==0,"ordinary G releases the prop"): return
	await step(129)
	check(not c.model.has_fact("five_box_guest"),"looking level does not reveal an unseen page")
	p.pitch=-1.44
	await step(4)
	await step(49)
	print("PLUS_BOX held=",p.inventory.equipped," pitch=",p.pitch," aim=",c.aim()," seen=",stage.reading)
	await take("receipt")
	check(c.model.has_fact("five_box_guest") and c.aim()=="five_cargo","look down to read it, unobstructed host ray")
	if visual:
		check(stage.chit.visible and stage.chit.global_position.distance_to(box.global_position)<.28,"paper rises from the dropped prop")
		await step(43)
		await take("finger")
	key(KEY_E)
	await step(54)
	check(box==w.parcel and w.carrying(c.public,1) and p.inventory.equipped=="parcel" and stage.shared.carrier==1,"E takes the one original back")
	if visual:
		p.pitch=-.74
		await step(6)
		await take("copy")
		check(stage.chit.visible,"the returned parcel carries the second copy")
		await step(91)
		check(not stage.chit.visible,"withdraw extra paper")
	var f=c.model.data.five_day
	f.world.cargo.holder=0
	f.world.cargo.stored=true
	c.public=c.model.public_view()
	await step(7)
	check(not is_instance_valid(w.air.other.stage) and not w.air.snapshot().has("guest") and w.parcel==box and box.visible,"stored parcel is quiet, even before changing event")

func extension():
	var pivot=c.door_pivot("home_door")
	var stage=w.air.other.stage
	var at=stage.doorway(w)
	var aim_at=at.origin+Vector3.UP*.26
	await face(aim_at)
	await step(78)
	print("PLUS_ROOM ",p.global_position-c.ORIGIN," door=",at.origin-c.ORIGIN," rel=",at.affine_inverse()*p.global_position," assigned=",stage.shared," open=",c.model.flag("home_door_open")," yaw=",pivot.rotation.y," aim=",c.aim()," live=",stage.present_body(p)," look=",stage.look(p)," sight=",stage.sees(c,p,aim_at+at.basis.z*.14,5.95,.785))
	if not check(stage.shared.get("depth",-1)==0 and c.aim()=="home_door","straight sight through the lobby, handle still usable"): return
	await take("hall")
	for i in range(1,4):
		await face(p.camera.global_position+at.basis.x*3.)
		await step(30)
		check(stage.shared.depth==i-1,"nothing advances while unobserved")
		await face(aim_at)
		await step(41)
		await take("return"+str(i))
		check(stage.shared.depth==i,"returns one landing closer")
	check(c.model.has_fact("five_extension"),"final approach leaves a record")
	key(KEY_E)
	await step(57)
	check(c.model.flag("home_door_open") and stage.shared.is_empty() and not stage.visible,"a real open cuts the line")
	await take("outside")
	if c.model.flag("home_door_open"): w.set_door("home_door",false)

func convoy():
	var stage=w.air.other.stage
	var at=w.fuel.inspection_point()
	await face(at+Vector3.UP*1.76)
	await step(59)
	if not check(is_instance_valid(stage),"cart reached window before the lights"): return
	print("PLUS_BAY feet=",p.global_position-c.ORIGIN," position=",at-c.ORIGIN," gaze=",stage.witness)
	check(w.fuel.observing_empty(1),"real inspection remains available under vehicles")
	check(c.model.has_fact("five_highway"),"real window sightline sees the traffic")
	if visual:
		check(stage.traffic.size()==3 and stage.traffic[0].tires.size()==4 and stage.tide>.94,"wheels, roof and rain all present")
	await take("window")
	c.rehouse_player(1,w.approach("fuel_gate")+Vector3(-1.08,.03,3.73))
	await step(12)
	await face(at+Vector3.UP*1.95)
	await take("gate")
	var f=c.model.data.five_day
	for i in range(1,81):
		f.world.fuel.gate=i/80.
		if i==39: await take("sink")
		await step(2)
	if visual: check(stage.tide<.001 and not stage.visible,"rising water stops with the real gate")
	f.done.isolate=true
	await step(12)
	check(not is_instance_valid(stage) and w.fuel.gate.collision_layer!=0,"invisible procession gone, sliding barrier stays physical")

func run():
	root.unfocusable=true
	visual=DisplayServer.get_name()!="headless"
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await step(2)
	game.pointer=Pointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.campaign_loading.select_save_path("user://extra-street.json")
	await game.campaign_loading.begin(false)
	while game.campaign_loading.busy: await process_frame
	c=game.campaign
	p=game.local_player
	w=c.five_day
	if check(c.active and is_instance_valid(p) and game.phase=="playing","campaign boot"):
		var route=Places.STOPS.keys() if episode=="Laundry" else episode.split(",")
		for at in route:
			episode=at
			Places.place(c,episode)
			await step(14)
			match episode:
				"Carton": await carton()
				"Extension": await extension()
				"Convoy": await convoy()
				_: check(false,"unknown episode")
			print("PLUS_STREET ",episode," checks=",checks," failures=",failed)
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("PLUS_OK" if failed.is_empty() else "PLUS_FAILED")
	quit(0 if failed.is_empty() else 1)
