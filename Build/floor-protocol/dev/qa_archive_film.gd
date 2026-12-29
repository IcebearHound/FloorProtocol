extends "res://dev/qa_facility_walk.gd"
## Targeted camera, input, save and evidence checks. The walk from a real
## shift including live pursuit and both interviews is in qa_front_walk.

func focus_strip(which: int) -> bool:
	var rig=game.field_devices.seal
	for tick in 10:
		face(rig.face.to_global(Vector3((which-1)*.174,.041,.111)))
		await advance()
	return check(p.aim_target()=="order_console_5" and rig.strip(p)==which,"optical gate "+str(which))

func wheel(button):
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=button; ev.position=root.size*.5; ev.pressed=down
		Input.parse_input_event(ev); Input.flush_buffered_events()
		await process_frame
	await floor_test.wait(.32)

func compare_prints(done: bool) -> bool:
	var phone=c.handbook.phone
	phone.apps.record_target="fact:order:5"
	phone.open("evidence"); await floor_test.wait(.46)
	var desk=c.panel.find_child("RecordDesk",true,false)
	await floor_test.shot("proof" if done else "before")
	if not check(is_instance_valid(desk) and desk.selected=="fact:order:5" and desk.find_child("RecordMedia",true,false)!=null,"06 in evidence"): return false
	var copy=desk.find_child("RecordMedia",true,false)
	var optics=game.field_devices.seal.projection
	if not check(copy.negative!=null and copy.negative==optics.source.texture and (copy.still==optics.get_texture() if done else copy.still==null),"second print visible only after exposure"): return false
	var paired=done and c.public.evidence.has("morning_list") and game.state.double_entry.stamp=="S-"+str(c.public.code)
	if not check(desk.find_child("PinRecord",true,false).text.contains("早餐名单")==paired,"wait for two exposed faces before suggesting the breakfast list"): return false
	if done:
		await tap(KEY_F); await floor_test.wait(.3)
		desk=c.panel.find_child("RecordDesk",true,false)
		if not check(desk.zoom==desk.selected and desk.find_child("FoldPhoto",true,false)!=null,"enlarge without a separate scene capture"): return false
		await floor_test.shot("zoom")
		await tap(KEY_F)
	if paired:
		await tap(KEY_Q); await floor_test.wait(.3)
		desk=c.panel.find_child("RecordDesk",true,false)
		if not check(desk.fixed=="fact:order:5" and desk.selected=="fact:morning_list","Q follows the number on both photographs"): return false
		var film=desk.find_child("PinnedRecord",true,false).find_child("RecordMedia",true,false)
		var ticket=desk.find_child("CurrentRecord",true,false).find_child("RecordMedia",true,false)
		if not check(film.still==optics.get_texture() and "S-"+ticket.serial==game.state.double_entry.stamp,"the glass and the ticket show the same live registration"): return false
		await floor_test.shot("number")
		await tap(KEY_Q)
	c.close_panel(); await floor_test.wait(.45)
	return true

func drill():
	p=game.local_player; guide=game.guidance; previous=p.position; start=game.state.elapsed
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.director.automatic=false; game.monsters.automatic=false
	var s=game.state; var job=s.orders[5]
	var resume="--resume-print" in OS.get_cmdline_user_args()
	if not resume:
		s.power_done=true; s.reception_done=true; s.visitor_index=2; job.seen=true; job.code=[1,2,3]
		game.request_action("order_digit","5:0")
		if not check(job.values==[0,0,0],"remote command ignored"): return
		p.position=Vector3(-13.86,.01,-14); p.target_pos=p.position; p.last_safe=p.position
		for i in 9: face(Vector3(-17.,1.,-14)); await advance()
		game.request_action("order_digit","5:0")
		if not check(job.values==[0,0,0],"blind command ignored"): return
		if not await focus_strip(1): return
		await tap(KEY_E)
		if not check(not job.done and s.order_errors==0,"E before alignment is harmless"): return
		if not await compare_prints(false): return
		if not await focus_strip(0): return
		var held=p.inventory.equipped
		await wheel(MOUSE_BUTTON_WHEEL_DOWN)
		if not check(job.values==[1,0,0] and p.inventory.equipped==held,"wheel turns one strip, never equipment"): return
		await tap(KEY_2); await floor_test.wait(.31)
		c.facility_story.checkpoint()
		FileAccess.open(dir.path_join("partial.json"),FileAccess.WRITE).store_string(FileAccess.get_file_as_string(c.model.save_path))
	if not check(job.values==[1,1,0] and job.code==[1,2,3] and not job.done,"partial exposure preserved"): return
	if not await focus_strip(2): return
	await floor_test.shot("partial")
	await floor_test.wait(.45)
	await wheel(MOUSE_BUTTON_WHEEL_UP)
	if not check(job.values==[1,1,3],"reverse rolls back across the seam"): return
	await tap(KEY_2); await floor_test.wait(.32)
	if not check(job.values==job.code and not job.done,"ready but unexposed"): return
	await floor_test.shot("ready")
	await tap(KEY_E); await floor_test.wait(.72)
	if not check(job.done and s.orders_done==1 and s.order_errors==0,"exposed exactly once"): return
	await floor_test.shot("after")
	await compare_prints(true)
