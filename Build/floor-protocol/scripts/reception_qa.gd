extends "res://scripts/field_devices_qa.gd"
var reception_acks={}
var peers_expected=2

# Preserve the original gameplay scenarios, selecting their named Galgame
# choices and confirming via the real Enter input path instead of old hotkeys.
func press(code: int,echo: bool=false):
	var verb={KEY_E:"talk",KEY_Q:"check",KEY_C:"record",KEY_V:"admit",KEY_X:"reject"}.get(code,"")
	if game.reception.talking and not verb.is_empty():
		var menu=game.reception.textbox.choices
		game.reception.refresh_choices()
		for i in menu.rows.size():
			if menu.rows[i].id==verb:
				if not menu.buttons[i].disabled:
					menu.select(i); await super.press(KEY_ENTER,echo)
				return
	await super.press(code,echo)

func new_visitor(number: int=246,claim: int=1,expected: int=1):
	game.reception.finish(false); game.director.roll_visitor()
	var s=game.state; s.reception_done=false; s.visitor_required=99; s.visitor_number=number; s.visitor_claim=claim; s.visitor_expected=expected; s.parity=0
	pose(Vector3(-9.,0.,12.54),game.world.targets.reception.position)
	await wait(.1)

func _ready():
	output_dir="res://qa/v088-reception"; DirAccess.make_dir_recursive_absolute(output_dir)
	if game.boot_args.has("--reception-net-host") or game.boot_args.has("--reception-net-client"):
		await reception_network(); return
	game.campaign.model.save_path="user://qa-reception-v088.json"
	await wait(.3); game.start_campaign(); game.set_physics_process(false)
	game.campaign.model.data.stage="facility"; game.campaign.public=game.campaign.model.public_view(); game.campaign.enter_facility()
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	var s=game.state; var r=game.reception
	await new_visitor(); check(p.aim_target()=="reception" and r.reachable(p),"actual queue counter and face reachable")
	var eye=p.camera.global_position; var at=p.position
	await press(KEY_E)
	check(r.talking and r.camera.current and game.ui_block and game.hud.modal.is_empty(),"E opens real conversation without modal")
	check(r.camera.global_position.distance_to(eye)<.001 and p.position==at,"conversation preserves actual eye and body position")
	check((r.camera.cull_mask & 2)==0,"dialogue camera excludes held equipment")
	check(not p.arm_motion.overlay.visible,"separate equipment viewport is concealed during conversation")
	check(r.textbox.choices.buttons.size()==6,"conversation exposes six selectable Galgame choices")
	check(r.facts.text.contains("待紫外核验") and r.facts.text.contains("待查询"),"unperformed checks do not reveal results")
	check(s.dialogue_log.size()==2 and s.dialogue_log[-1].text.contains("072"),"greeting records both speakers")
	var serial=s.visitor_serial; var count=s.dialogue_log.size()
	await press(KEY_V); check(s.visitor_index==0 and s.visitor_serial==serial,"decision requires both checks")
	await press(KEY_Q); check(s.visitor_checked and r.facts.text.contains("246"),"Q actual ultraviolet result")
	await press(KEY_Q,true); await press(KEY_Q); check(s.dialogue_log.size()==count+2,"repeat ultraviolet cannot spam transcript")
	await press(KEY_C); check(s.visitor_crosschecked and r.facts.text.contains("原始预约：072"),"C actual appointment result")
	game.campaign.phone_facility.tick(.1); game.campaign.survival.tick(.1); game.hud.notice_until=0
	await wait(.1); await shot("face-to-face-checks")
	count=s.dialogue_log.size(); var errors=s.visitor_errors
	await press(KEY_V)
	check(s.visitor_index==1 and s.visitor_errors==errors and s.visitor_serial==serial+1,"V admits matching visitor once")
	check(not r.talking and p.camera.current and not game.ui_block and r.ending_until>0,"decision restores player view and leaves reply subtitle")
	await wait(.1); check(p.arm_motion.overlay.visible,"held equipment returns after conversation")
	game.request_action("visit",str(serial)+":check"); game.request_action("visit",str(serial)+":record"); game.request_action("visit",str(serial)+":admit")
	check(not s.visitor_checked and not s.visitor_crosschecked and s.visitor_index==1 and s.dialogue_log.size()==count+2,"stale concurrent requests cannot touch next visitor")
	for specimen in [[247,1,1],[246,1,2],[247,1,2]]:
		await new_visitor(specimen[0],specimen[1],specimen[2]); await press(KEY_E); await press(KEY_Q); await press(KEY_C)
		var before=s.visitor_index; errors=s.visitor_errors; await press(KEY_X)
		check(s.visitor_index==before+1 and s.visitor_errors==errors,"X correctly rejects invalid stamp or appointment "+str(specimen))
	await new_visitor(247,1,1); await press(KEY_E); await press(KEY_Q); await press(KEY_C)
	var remaining=s.remaining; errors=s.visitor_errors; var before=s.visitor_index
	await press(KEY_V); check(s.visitor_errors==errors+1 and s.visitor_index==before and s.remaining==remaining-12,"wrong admission retains time and exposure penalty")
	await new_visitor(); await press(KEY_E); await press(KEY_Q); await press(KEY_C)
	remaining=s.remaining; errors=s.visitor_errors; await press(KEY_X)
	check(s.visitor_errors==errors+1 and s.remaining==remaining-12,"wrong refusal retains penalty")
	await new_visitor(); serial=s.visitor_serial
	pose(Vector3(0,0,12),Vector3.ZERO); count=s.dialogue_log.size(); game.request_action("visit",str(serial)+":check")
	check(not s.visitor_checked and s.dialogue_log.size()==count,"remote request has no effect or transcript")
	pose(Vector3(-9.,0.,12.54),game.world.targets.reception.position)
	var blocker=game.world.box((p.position+Vector3.UP*1.45+game.world.reception_npc.position+Vector3.UP*1.5)*.5,Vector3(.5,1,.3),game.world.mats.black,true)
	await get_tree().physics_frame; await get_tree().physics_frame; await press(KEY_E)
	game.request_action("visit",str(serial)+":check"); check(not r.talking and not s.visitor_checked,"wall blocks view and server interaction")
	blocker.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	p.hidden=true; game.request_action("visit",str(serial)+":check"); p.hidden=false; check(not s.visitor_checked,"hidden caller rejected")
	await press(KEY_E); var flashlight=p.flashlight; await press(KEY_F); check(p.flashlight==flashlight,"conversation keys do not leak to flashlight")
	await press(KEY_ESCAPE); check(not r.talking and not game.ui_block and p.camera.current,"Escape closes conversation and restores camera")
	await press(KEY_E); game.pointer.lose_focus(); await wait(.1); check(not r.talking and not game.ui_block and not game.pointer.engaged,"lost focus releases conversation without mouse capture")
	game.pointer.focused=true; await press(KEY_E); game.hud.open_modal("settings"); check(not r.talking and game.ui_block and game.hud.modal=="settings","settings closes dialogue without clearing its own UI lock"); game.hud.close_modal()
	await press(KEY_E); p.death_until=s.elapsed+4; await wait(.1); check(not r.talking and not game.ui_block,"death releases conversation camera"); p.death_until=0
	await press(KEY_E); game.capture_player(p); await wait(.1); check(not r.talking,"capture closes conversation"); game.release_player(p)
	# Actual act-two phone and checkpoint keep the authoritative conversation.
	await new_visitor(); await press(KEY_E); await press(KEY_Q); await press(KEY_C); await press(KEY_TAB)
	check(not r.talking and game.campaign.modal_key=="handbook" and game.campaign.handbook.page=="dialogue" and game.ui_block,"Tab opens phone transcript from conversation")
	var texts=[]
	for n in game.campaign.panel_body.find_children("*","Label",true,false): texts.append(n.text)
	for n in game.campaign.panel_body.find_children("*","RichTextLabel",true,false): texts.append(n.get_parsed_text())
	check("\n".join(texts).contains("签章号码是 246") and "\n".join(texts).contains("登记册记载"),"phone shows both actual check responses")
	game.campaign.phone_facility.tick(.1); game.campaign.survival.tick(.1); await shot("phone-transcript"); game.campaign.close_panel()
	game.campaign.facility_story.checkpoint(); var restored=game.campaign.State.new(); var loaded=restored.load_game(game.campaign.model.save_path)
	var snapshot=bytes_to_var(Marshalls.base64_to_raw(restored.data.get("facility_snapshot",""))) if loaded else {}
	check(loaded and snapshot.dialogue_log.size()==s.dialogue_log.size() and snapshot.visitor_serial==s.visitor_serial,"dialogue and visitor batch persist in actual checkpoint")
	game.hud.open_modal("reception"); check(game.hud.modal.is_empty(),"old reception panel is unavailable")
	game.return_menu(); await wait(.1); check(not r.talking and not r.overlay.visible,"menu clears dialogue presentation")
	finish("reception-report")

func reception_network():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	peers_expected=int(OS.get_environment("FLOOR_CAMPAIGN_PEERS")) if OS.has_environment("FLOOR_CAMPAIGN_PEERS") else 2
	if game.boot_args.has("--reception-net-client"):
		game.display_name="接待测试员"; game.join_game("127.0.0.1")
		var deadline=Time.get_ticks_msec()+90000
		while not net_done and Time.get_ticks_msec()<deadline: await wait(.1)
		check(net_done,"all network conversation stages finished"); finish("reception-client-"+str(OS.get_process_id())); return
	game.host_game(); var deadline=Time.get_ticks_msec()+25000
	while game.roster.size()<peers_expected and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==peers_expected,"actual peer count "+str(peers_expected))
	if game.roster.size()!=peers_expected: finish("reception-host"); return
	game.start_round(8817); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]; game.state.stun_until=1000
	game.local_player.set_physics_process(false); var s=game.state
	s.parity=0; s.visitor_number=246; s.visitor_claim=1; s.visitor_expected=1; s.visitor_required=2
	var serial=s.visitor_serial; var ids=game.players.keys().filter(func(id): return id!=1)
	await wait(.8)
	for id in ids: game.players[id].position=Vector3(-9.,0.,12.54); game.players[id].target_pos=Vector3(-9.,0.,12.54); game.players[id].last_safe=Vector3(-9.,0.,12.54)
	for stage in [0,1,2]:
		reception_acks.clear()
		for id in ids: reception_probe.rpc_id(id,stage,serial)
		deadline=Time.get_ticks_msec()+12000
		while reception_acks.size()<ids.size() and Time.get_ticks_msec()<deadline: await wait(.05)
		check(reception_acks.size()==ids.size() and reception_acks.values().all(func(v): return v),"all clients pass conversation stage "+str(stage))
		if stage==0: check(s.visitor_checked and s.visitor_crosschecked and s.visitor_index==0,"concurrent checks share results")
		if stage==1: check(s.visitor_index==1 and s.visitor_serial==serial+1 and not s.visitor_checked and not s.visitor_crosschecked,"simultaneous decisions advance only one visitor")
		if stage==2: check(s.visitor_index==1 and not s.visitor_checked and not s.visitor_crosschecked,"late packets cannot check or decide next visitor")
	check(s.dialogue_log.any(func(e): return e.text.contains("签章号码是 246")) and s.dialogue_log.any(func(e): return e.text.contains("登记册记载")),"authoritative network dialogue recorded")
	for id in ids: stop_client.rpc_id(id)
	await wait(.6); finish("reception-host")

@rpc("authority","call_remote","reliable")
func reception_probe(stage: int,serial: int):
	game.local_player.set_physics_process(false); pose(Vector3(-9.,0.,12.54),game.world.targets.reception.position)
	await wait(.3)
	if stage==0:
		await press(KEY_E); await wait(.4); await press(KEY_Q); await wait(.35); await press(KEY_C); await wait(.5)
		check(game.reception.talking and game.reception.camera.current and game.hud.modal.is_empty(),"client has real conversation camera")
		check(game.state.visitor_checked and game.state.visitor_crosschecked and game.reception.facts.text.contains("246"),"client sees synchronized factual checks")
	elif stage==1:
		await press(KEY_V); await wait(.6)
		check(game.state.visitor_index==1 and not game.reception.talking and game.local_player.camera.current and not game.ui_block,"client restores camera after one concurrent decision")
	else:
		for verb in ["check","record","admit"]: game.request_action("visit",str(serial)+":"+verb)
		await wait(.5)
		check(not game.state.visitor_checked and not game.state.visitor_crosschecked and game.state.visitor_index==1,"client sees stale visitor commands rejected")
	reception_ack.rpc_id(1,failed==0)

@rpc("any_peer","call_remote","reliable")
func reception_ack(passed: bool):
	if game.authority: reception_acks[multiplayer.get_remote_sender_id()]=passed
