extends "res://scripts/shift_qa.gd"

# Render the same injected presses as the headless run. Never engage the
# desktop pointer, and never apply this to the game or a network session.
class DeviceReviewPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

func press(code: int,echo: bool=false):
	game.pointer.focused=true; game.pointer.engaged=true
	var event=InputEventKey.new(); event.physical_keycode=code; event.keycode=code; event.pressed=true; event.echo=echo
	Input.parse_input_event(event)
	await get_tree().process_frame
	event=InputEventKey.new(); event.physical_keycode=code; event.keycode=code; event.pressed=false; Input.parse_input_event(event)
	await get_tree().process_frame

func _ready():
	output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "res://qa/v088-field-devices"; DirAccess.make_dir_recursive_absolute(output_dir)
	if game.boot_args.has("--field-devices-net-host") or game.boot_args.has("--field-devices-net-client"):
		await device_network(); return
	if OS.get_cmdline_args().has("--unfocusable") and DisplayServer.get_name()!="headless":
		game.pointer=DeviceReviewPointer.new(); game.pointer.game=game
		print("FIELD_DEVICE_QA offscreen input, native desktop capture disabled")
	game.campaign.model.save_path="user://qa-field-devices-v088.json"
	game.campaign.model.begin(1234); game.campaign.public=game.campaign.model.public_view()
	await wait(.3); game.start_solo(); game.set_physics_process(false)
	game.campaign.build_ui(); game.campaign.ui.hide()
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	for key in game.world.doors: game.world.doors[key].opened=true; game.state.doors[key]=true
	await wait(.7); game._build_navigation()
	var s=game.state
	check(find_approach("power"),"actual power control reachable")
	s.sequence=[2,1,3]; s.team_fuses=0; s.fuses_installed=false; s.repair_next=0; s.repair_step=0; s.power_done=false
	await press(KEY_2); check(s.repair_step==0 and not s.fuses_installed,"no fuse bypass from key")
	s.team_fuses=2; game.request_action("repair_digit","bad"); check(s.team_fuses==2 and not s.fuses_installed,"invalid input cannot consume fuses")
	var panel=game.field_devices.cabinet
	await press(KEY_E)
	check(p.camera.current and not panel.inspection.active and not game.ui_block and game.hud.modal.is_empty() and not game.hud.notice.contains("2 → 1 → 3"),"empty panel cannot reveal the answer or capture input")
	check(panel.windows.all(func(pane):return pane.get_shader_parameter("symbol")==0),"windows dark without cartridges")
	p.inventory.counts.fuse=2; p.inventory.action_until=0
	await press(KEY_E)
	check(p.inventory.equipped=="fuse" and p.inventory.amount("fuse",p)==2,"take fuse in hand without spending")
	for i in 2:
		s.elapsed+=1
		await press(KEY_E)
		check(p.inventory.amount("fuse",p)==1-i and int(s.fuses_inserted)==i+1,"fit physical fuse "+str(i+1))
	check(panel.inspection.lens.current and panel.windows.map(func(pane):return pane.get_shader_parameter("symbol"))==s.sequence,"two cartridges light the physical sequence")
	var selected=game.campaign.campaign_inventory.selected
	game.campaign.enabled=true; game.campaign.active=false
	await press(KEY_2)
	game.campaign.enabled=false
	check(s.repair_step==1 and game.campaign.campaign_inventory.selected==selected,"device digit wins over campaign quickbar")
	check(s.fuses_installed and s.team_fuses==0,"two fuses installed once")
	await press(KEY_1); check(s.repair_step==1,"cooldown rejects immediate next key")
	s.elapsed=s.repair_next+.1; await press(KEY_1,true); check(s.repair_step==1,"held key repeat does not operate device")
	game.ui_block=true; await press(KEY_1); game.ui_block=false; check(s.repair_step==1,"phone or menu blocks world device")
	p.hidden=true; await press(KEY_1); p.hidden=false; check(s.repair_step==1,"hiding blocks device")
	var pos=p.position; pose(Vector3(0,0,12),Vector3.ZERO); game.request_action("repair_digit","1"); check(s.repair_step==1,"remote power request refused")
	pose(pos,game.world.targets.power.position)
	var blocker=game.world.box((p.position+Vector3.UP*1.45+game.world.targets.power.position)*.5,Vector3(.4,.6,.4),game.world.mats.black,true)
	await get_tree().physics_frame; await get_tree().physics_frame
	game.request_action("repair_digit","1"); check(s.repair_step==1,"wall blocks authoritative device operation")
	blocker.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	await press(KEY_1); s.elapsed=s.repair_next+.1
	await press(KEY_3); check(s.power_done and s.repair_step==3,"three real keys complete power")
	await wait(.1); await shot("power-completed")
	s.elapsed+=1.7; await wait(.1)
	check(p.camera.current and not panel.inspection.active,"finished panel releases input")
	for i in range(6):
		var job=s.orders[i]; job.active=true; job.seen=false; job.done=false; job.step=0; job.values=[0,0,0]; job.next=0
		job.code=[2,1,3] if i%2==0 else [1,2,3]
		var console_key="order_console_"+str(i); var note_key="order_note_"+str(i)
		check(find_approach(console_key),"reachable console "+str(i))
		await press(KEY_1); check(job.step==0 and job.values==[0,0,0],"record required "+str(i))
		pose(Vector3(0,0,12),Vector3.ZERO); game.request_action("read_order",str(i)); check(not job.seen,"remote record refused "+str(i))
		check(find_approach(note_key),"reachable physical note "+str(i))
		await press(KEY_E); check(job.seen and game.hud.modal.is_empty() and not game.ui_block,"E copies record without panel "+str(i))
		await wait(.1); check(game.orders.labels[note_key].text.contains("→" if i%2==0 else "A+B"),"physical note displays acquired clue "+str(i))
		if i==1: await shot("physical-record")
		check(find_approach(console_key),"return to console "+str(i))
		if i==0:
			var errors=s.order_errors; await press(KEY_1); check(s.order_errors==errors+1 and job.step==0,"wrong sequence triggers actual alarm")
			await press(KEY_2); check(job.step==0,"alarm lockout prevents next key")
			s.elapsed=job.next+.1
		if i%2==0:
			for digit in job.code:
				await press(KEY_1+digit-1); s.elapsed=job.next+.1
		else:
			for digit in range(3):
				for turn in range(job.code[digit]): await press(KEY_1+digit); s.elapsed=job.next+.1
			check(not job.done and job.values==job.code,"dials do not auto-submit "+str(i))
			if i==1: await wait(.1); await shot("physical-dials")
			await press(KEY_E)
		check(job.done and game.hud.modal.is_empty(),"keys complete console "+str(i))
		var count=s.orders_done; game.request_action("order_submit",str(i)); check(s.orders_done==count,"completed console cannot duplicate "+str(i))
	check(s.orders_done==6,"all six variants complete")
	# Acquired clues remain readable from the actual phone in act two.
	game.campaign.enabled=true; game.campaign.active=false
	game.campaign.handbook.open("evidence",false); await wait(.1)
	game.campaign.phone_facility.tick(.1); game.campaign.survival.tick(.1)
	var texts=[]
	for n in game.campaign.panel_body.find_children("*","Label",true,false): texts.append(n.text)
	check("\n".join(texts).contains("A+B = 3") and "\n".join(texts).contains("2 → 1 → 3"),"phone retains both clue types")
	s.orders[0].code=[3,3,2]; game.campaign.handbook.phone.tick(); await wait(.1)
	texts=[]
	for n in game.campaign.panel_body.find_children("*","Label",true,false): texts.append(n.text)
	check("\n".join(texts).contains("3 → 3 → 2"),"open phone refreshes synchronized clue changes")
	s.orders[0].code=[2,1,3]; game.campaign.phone_facility.tick(.1)
	game.campaign.handbook.phone.tick()
	await wait(.12)
	var copies=game.campaign.panel_body.find_children("ConsoleCopy*","Button",true,false)
	var screen=game.campaign.panel_body.get_parent().get_global_rect().grow(1)
	check(copies.size()==6 and copies.all(func(b):return screen.encloses(b.get_global_rect())),"six physical readouts fit together without scrolling")
	await shot("phone-records"); game.campaign.close_panel(); game.campaign.enabled=false
	game.hud.open_modal("power"); check(game.hud.modal.is_empty(),"obsolete power panel unavailable")
	game.hud.open_modal("order_console_1"); check(game.hud.modal.is_empty(),"obsolete order panel unavailable")
	finish("field-devices-report")

func device_network():
	if game.boot_args.has("--field-devices-net-client"):
		game.display_name="现场按键测试员"; game.join_game("127.0.0.1")
		var deadline=Time.get_ticks_msec()+90000
		while not net_done and Time.get_ticks_msec()<deadline: await wait(.1)
		check(net_done,"network device sequence completed"); finish("devices-client"); return
	game.host_game(); var deadline=Time.get_ticks_msec()+20000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two actual device peers")
	if game.roster.size()!=2: finish("devices-host"); return
	game.start_round(7707); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	game.local_player.set_physics_process(false)
	for key in game.world.doors: game.world.doors[key].opened=true; game.state.doors[key]=true
	await wait(.7); game._build_navigation()
	var id=game.players.keys().filter(func(peer): return peer!=1)[0]; var ally=game.players[id]
	game.state.sequence=[2,1,3]; game.state.team_fuses=2; ally.inventory.counts.fuse=2
	for i in [0,1]:
		var job=game.state.orders[i]; job.active=true; job.code=[2,1,3] if i==0 else [1,2,1]
	for key in ["power","order_note_0","order_console_0","order_note_1","order_console_1"]:
		check(find_approach(key),"network scene approach "+key)
		var at=game.local_player.position; ally.position=at; ally.target_pos=at; ally.last_safe=at
		device_keys.rpc_id(id,at,key); await until_ack(key,15)
		check(game.state.power_done if key=="power" else game.state.orders[int(key.get_slice("_",2))]["seen" if key.begins_with("order_note_") else "done"],"host authoritative result "+key)
	check(game.state.team_fuses==0 and game.state.orders_done==2,"network exact resources and completion")
	stop_client.rpc_id(id); await wait(.6); finish("devices-host")

@rpc("authority","call_remote","reliable")
func device_keys(at: Vector3,key: String):
	game.local_player.set_physics_process(false); pose(at,game.world.targets[key].position)
	await wait(.35)
	check(game.local_player.aim_target()==key,"client scene aim "+key)
	var codes=[KEY_E,KEY_E,KEY_E,KEY_2,KEY_1,KEY_3] if key=="power" else [KEY_2,KEY_1,KEY_3] if key=="order_console_0" else [KEY_1,KEY_2,KEY_2,KEY_3,KEY_E] if key=="order_console_1" else [KEY_E]
	for code in codes: await press(code); await wait(1.05 if key=="power" else .65)
	await wait(.4)
	var complete=game.state.power_done if key=="power" else game.state.orders[int(key.get_slice("_",2))]["seen" if key.begins_with("order_note_") else "done"]
	check(complete and game.hud.modal.is_empty() and not game.ui_block,"remote keyboard result without panel "+key)
	acknowledge.rpc_id(1,key)
