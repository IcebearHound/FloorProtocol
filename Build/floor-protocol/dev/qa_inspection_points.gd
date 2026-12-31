extends "res://dev/qa_interaction_surfaces.gd"
## D2 porch fixture. Use the actual dialogue picker, pointer and game camera,
## with an isolated user directory and FLOOR_PROTOCOL_QA_DIR.

func capture_pin(title: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(dir.path_join(title+".webp"))

func drill():
	await create_timer(.35).timeout
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	# Unlike the keyboard-only hallway fixture, retain virtual mouse capture
	# when the peephole returns control to the field.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game); game.pointer.engaged=true
	var w=c.five_day; var visits=w.visitors
	var vis=c.Layout.home_point(c,"Visitor")
	var f=c.model.data.five_day
	f.event="D2-01"; f.world.delivery_placed=true
	f.done={"ask":true,"label":true,"station":true,"reject":true}
	f.branches.courier="reject"
	w.spawn_actor("fake_courier",4,vis-c.ORIGIN,"left")
	w.spawn_actor("real_courier",4,vis-c.ORIGIN,"left")
	c.public=c.model.public_view()
	visits.visuals()
	await physics_frame
	var stand=c.Layout.home_point(c,"EntryInside","HouseA")
	p.global_position=stand
	p.camera.global_position=stand+Vector3.UP*1.64
	p.camera.look_at(c.targets.home_door.global_position)
	check(c.aim()=="home_door" and c.near_peephole(),"the closed door offers 左键, not a physical handoff")
	await tap(MOUSE_BUTTON_LEFT)
	var lens=c.actions.lens
	await create_timer(.56).timeout
	if not check(lens.visible and lens.ticket==visits.delivery_label,"左键 uses actual doorstep waybill"): return
	var center=lens.camera.unproject_position(lens.ticket.global_position)
	print("PAPER ",center," PIN ",lens.pin," FOV ",lens.camera.fov)
	await capture_pin("doorstep-point")
	if not check(lens.pin.is_finite() and lens.pin.y<center.y-25.,"point sits above the print"): return
	await click(lens,lens.pin+Vector2(-24,0))
	await create_timer(.48).timeout
	check(lens.zoom and lens.camera.fov<18.,"click near the pin holds a close view after mouse up")
	check(not f.done.has("real_label") and not f.world.get("delivery_received",false),"the click grants neither evidence nor cargo")
	check(visits.peek.camera_visible(lens.camera,p.peer_id),"label stays readable to the actual observation guard")
	await capture_pin("doorstep-close")
	if not check(lens.pin.is_finite(),"close view has a return point"): return
	await click(lens,lens.pin)
	await create_timer(.45).timeout
	check(not lens.zoom and lens.camera.fov>70.,"second click restores the wide view")
	await key_event(KEY_SHIFT,true)
	check(lens.zoom,"hold shortcut still works")
	await click(lens,Vector2(60,90))
	check(lens.zoom,"a stray left release does not cancel Shift")
	await key_event(KEY_SHIFT,false)
	check(not lens.zoom,"hold shortcut releases")
	await click(lens,lens.camera.unproject_position(lens.ticket.global_position))
	check(lens.zoom,"the paper itself also accepts a click")
	visits.delivery.hide()
	lens.follow_paper()
	check(not lens.zoom and not lens.pin.is_finite(),"hidden paper releases focus and removes the target")
	await tap(KEY_ESCAPE)
	check(not lens.visible and p.camera.current,"Esc returns camera control")
	await field_check(vis)

func field_check(vis: Vector3):
	var w=c.five_day; var orders=w.delivery
	var f=c.model.data.five_day
	f.world.delivery_received=true
	var ledger=orders.state(c.model.data)
	ledger.serial=1
	ledger.orders=[{"id":1,"number":"HY-EX-411-001","day":1,"delivery_day":2,"goods":{"battery":1},"paid":5,"status":"door","attempts":1}]
	ledger.visit={"order":1,"mimic":false,"examined":false,"checked":true,"event":"D2-02","box":"灰纸箱"}
	w.spawn_actor(orders.ACTOR,4,vis-c.ORIGIN,"left")
	c.public=c.model.public_view()
	w.visitors.visuals(); orders.visuals()
	await physics_frame; await physics_frame
	look(vis+Vector3(.28,-.1,1.98),orders.label.global_position,orders.PACKAGE)
	var markers=c.handbook.markers
	c.update_interaction_prompt()
	await process_frame; await process_frame
	print("FIELD ",markers.reading," PIN ",markers.paper_pin," READY ",p.study.allowed(p)," VISIBLE ",orders.seeing_label(p.peer_id,orders.PACKAGE,orders.label))
	await capture_pin("field-point")
	if not check(markers.paper_pin.is_finite() and markers.reading==orders.PACKAGE,"the unverified package offers inspection"): return
	check(game.pointer.gameplay() and not game.pointer.blocked(),"camera has the next click")
	await click(markers)
	check(p.study.inspection_time>1.2 and not ledger.visit.examined,"the click starts a look, never an instant claim")
	var wide=p.camera.fov
	for i in 22:
		p.study.unwind(p); p.study.apply(p,.1,false)
		orders.observe(.1)
		if i==4: check(p.camera.fov<wide*.5 and not ledger.visit.examined,"field camera magnifies before evidence is earned")
	check(ledger.visit.examined and ledger.orders[0].status=="door","ordinary gaze time verifies the original package")
	check(is_equal_approx(p.camera.fov,wide),"field magnification automatically winds down")
	c.public=c.model.public_view()
	await process_frame; await process_frame
	check(not markers.paper_pin.is_finite(),"verified package returns to normal pickup")
	await click(markers)
	await physics_frame; await physics_frame
	check(ledger.orders[0].status=="claimed","the next field click collects exactly that order")
