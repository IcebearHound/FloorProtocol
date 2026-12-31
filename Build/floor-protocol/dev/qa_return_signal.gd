extends "res://dev/qa_hallway_hud.gd"
## Real phone from a fresh game. Offscreen mouse input; no pre-filled story
## flags, wallet changes, task advance, or signals from the desktop.
const Trace=preload("res://scripts/campaign/return_signal.gd")
func drill():
	var intro=c.five_day.phone_intro
	var phone=c.handbook.phone
	var settings=phone.settings
	var before=c.social.cents()
	if "--prepaid" in OS.get_cmdline_user_args():
		# A manual launcher request must still let us buy before diagnosis.
		phone.open("home"); await create_timer(.72).timeout
		if not check(c.handbook.page=="home" and is_instance_valid(intro.overlay),"guided action on home"): return
		await prepay(settings,before)
		return
	await tap(KEY_TAB); await create_timer(.72).timeout
	if not check(c.handbook.page=="settings" and settings.section=="network","Tab goes directly to the broken link"): return
	if not check(is_instance_valid(settings.circuit) and intro.current(c.public)=="data_pack","real connection test"): return
	var pad=settings.probe
	check(pad.is_visible_in_tree() and settings.circuit.local and not settings.circuit.online and not settings.circuit.mobile,"fault between access point and ISP")
	check(settings.primary_action=="buy" and settings.primary.text.contains("1.00"),"actual charge disclosed")
	await floor_test.shot("break")
	var scroll=c.panel_body.get_parent()
	check(scroll.get_global_rect().encloses(settings.primary.get_global_rect()) and scroll.get_global_rect().encloses(pad.get_global_rect()),"signal pad and price fully visible without scrolling")
	var dry=c.panel.find_child("PhoneToggle_cellular",true,false)
	await click(dry); await create_timer(.17).timeout
	check(not c.phone_power.preference("cellular") and settings.primary_action=="cellular:1","recovery instead of premature purchase")
	await click(settings.primary); await create_timer(.16).timeout
	check(c.phone_power.preference("cellular") and settings.primary_action=="buy" and before==c.social.cents(),"restoring an option is free")
	for invalid in ["echo:","echo:7","echo:0,110","echo:0,800","echo:0,138,500,670,820,1000","echo:0,no"]:
		intro.request(1,invalid)
	check(not c.model.has_fact(Trace.KEY),"invalid signals ignored")
	await click(pad.pad); await create_timer(.23).timeout
	await click(c.panel.find_child("PhoneToggle_airplane",true,false))
	await create_timer(.12).timeout
	check(c.phone_power.preference("airplane") and not pad.visible and not pad.active and settings.primary_action=="airplane:0","interrupted test loses the connection")
	await click(settings.primary); await create_timer(.45).timeout
	if not check(pad.visible and not c.model.has_fact(Trace.KEY) and before==c.social.cents(),"reconnect without a charge or a phantom reply"): return
	var bus=AudioServer.get_bus_index("SFX")
	var capture=AudioEffectCapture.new(); capture.buffer_length=6.
	AudioServer.add_bus_effect(bus,capture)
	for pause in [.16,.37,.02]:
		await click(pad.pad)
		await create_timer(pause).timeout
	if not check(pad.hits.size()==3 and pad.hits[2]-pad.hits[1]>pad.hits[1],"three uneven taps recorded"): return
	var pattern=pad.hits.duplicate()
	check(pad.rap is AudioStreamPlayer3D and pad.rap.global_position.distance_to(c.targets.home_door.global_position)<.01,"answer originates at front door")
	await create_timer(1.).timeout
	check(pad.heard>0 and not pad.extra,"knocks after a pause")
	await floor_test.shot("reply")
	await create_timer(1.7).timeout
	var frames=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	if not frames.is_empty():
		var recording=AudioStreamWAV.new(); recording.mix_rate=roundi(AudioServer.get_mix_rate()); recording.stereo=true; recording.format=AudioStreamWAV.FORMAT_16_BITS
		var bytes=PackedByteArray(); bytes.resize(frames.size()*4)
		for i in frames.size():
			bytes.encode_s16(i*4,roundi(clampf(frames[i].x,-1.,1.)*32767))
			bytes.encode_s16(i*4+2,roundi(clampf(frames[i].y,-1.,1.)*32767))
		recording.data=bytes; recording.save_to_wav(dir.path_join("reply.wav"))
	print("ECHO ",pattern," / ",pad.heard," extra ",pad.extra," frames ",frames.size())
	if not check(pad.heard==3 and pad.extra and c.model.has_fact(Trace.KEY),"unprompted last note archived"): return
	check(c.public.evidence[Trace.KEY].offsets==pattern,"exact intervals in the shared record")
	intro.request(1,"echo:0")
	check(c.model.data.evidence[Trace.KEY].offsets==pattern,"duplicate request cannot replace the recording")
	check(intro.current(c.public)=="data_pack" and c.social.cents()==before and not c.public.five_day.world.actors.has("repair"),"secret is not a repair, purchase or booking")
	await floor_test.shot("last")
	await click(settings.primary)
	await create_timer(.43).timeout
	c.request("five_phone_intro","starter_pack","phone")
	if not check(c.social.cents()==before-100 and c.phone_power.cellular_remaining()<=120 and settings.circuit.mobile and not settings.circuit.online,"one charge, fallback does not repair Wi-Fi"): return
	await floor_test.shot("reroute")
	await click(settings.primary); await create_timer(.34).timeout
	var send=c.panel.find_child("SendRepairSMS",true,false)
	if not check(is_instance_valid(send) and send.is_visible_in_tree() and not c.public.five_day.done.has("repair_sms"),"opens the real draft, no automatic send"): return
	var question=c.panel.find_child("AskAboutKnock",true,false)
	if not check(is_instance_valid(question) and not question.button_pressed,"the echo unlocks an optional question"): return
	await click(question); await process_frame
	check(question.button_pressed and not c.public.five_day.done.has("repair_sms"),"only the draft changes")
	await floor_test.shot("draft")
	await click(send); await create_timer(.57).timeout
	check(c.public.five_day.done.has("repair_sms") and c.public.five_day.world.actors.has("repair"),"SMS books visit")
	var slip=c.panel.find_child("ServiceTicket",true,false)
	check(is_instance_valid(slip) and slip.code==str(c.public.five_day.codes.repair) and c.public.five_day.branches.get("asked_about_knock",false),"work order matches the visitor, question sent")
	check(c.public.five_day.messages.any(func(row): return row.message_id=="D1-01/repair_reply" and row.text.begins_with("不是我")),"repairer contradicts the knocks")
	var reply=c.public.five_day.messages.filter(func(row): return row.message_id=="D1-01/repair_reply")
	if reply.is_empty(): return
	var lead=preload("res://scripts/campaign/phone_notifications.gd").sms_glance(str(reply.front().text))
	check("路口" in lead and "先别开门" in lead and "尾号" not in lead,"the first line carries the warning, not the work slip")
	await floor_test.shot("booked")
	phone.settings.navigate("network"); await create_timer(.23).timeout
	check(not settings.probe.visible and not settings.primary.visible,"no spurious option once the repairman is on the way")
	var restored=c.State.new()
	if not check(restored.load_game(c.model.save_path) and restored.has_fact(Trace.KEY) and Trace.valid_offsets(restored.data.evidence[Trace.KEY].offsets) and restored.data.evidence[Trace.KEY].offsets==pattern,"saved timing survives disk round trip"): return
	phone.apps.record_target="fact:"+Trace.KEY
	phone.open("evidence"); await create_timer(.33).timeout
	var desk=c.panel.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(desk) and desk.selected=="fact:"+Trace.KEY and desk.samples.has(desk.selected),"record indexed and replayable"): return
	await tap(KEY_R); await create_timer(1.12).timeout
	var reel=desk.samples[desk.selected].media
	check(reel.archive and reel.active and reel.rap is AudioStreamPlayer and reel.hits==pattern,"R replays the original offsets from the handset, not the world")
	await floor_test.shot("replay")
	await tap(KEY_R)
	check(not reel.active and desk.track.is_empty() and not reel.rap.playing and not reel.ping.playing,"R stops both tracks")
	await click(desk.samples[desk.selected].button)
	await create_timer(3.8).timeout
	check(desk.track.is_empty() and reel.extra and reel.heard==3 and c.social.cents()==before-100,"mouse playback ends read-only")
	await floor_test.shot("evidence")
	var before_count=desk.book.reels.facts.size()
	await tap(KEY_Q)
	var index=preload("res://scripts/campaign/record_index.gd")
	if not check(desk.fixed==index.REPAIR_LETTER and desk.selected=="fact:"+Trace.KEY,"the SMS lies beside the playable knock"): return
	var ticket=desk.find_child("ServiceTicket",true,false)
	check(is_instance_valid(ticket) and ticket.code==str(reply.front().text).get_slice("维修单尾号 ",1).get_slice("，",0) and lead in desk.book.rows[desk.fixed].entry.text,"original reply and issued serial")
	check(desk.book.reels.facts.size()==before_count and desk.samples.has(desk.selected),"comparison leaves no duplicate discovery and keeps replay available")
	await floor_test.shot("reply-comparison")
	await tap(KEY_Q)
	check(desk.fixed.is_empty(),"release the SMS comparison")
	await caption_fixture()

# Re-present a saved line as a layout sample, without adding a dialogue entry.
func caption_fixture():
	var phone=c.handbook.phone
	var box=c.actions.textbox
	var text=str(c.public.five_day.messages.filter(func(row): return row.message_id=="D1-01/repair_reply")[0].text)
	var original=box.size.x
	phone.open("home"); await create_timer(.72).timeout
	c.actions.transcript({"id":912345,"speaker":"周师傅","station":"visitor","text":text})
	await create_timer(.51).timeout
	check(box.is_visible_in_tree() and box.identity=="912345" and box.position.x+box.size.x<phone.device.rest.x and box.position.y>=0,"a full sentence has its own lane beside the handset")
	var shown=box.body.visible_characters
	await floor_test.shot("lane")
	# An arriving SMS can legitimately claim Tab. Use the physical side
	# button so this is a stow test even when a notification is on screen.
	var buttons=phone.device.get_children().filter(func(node): return node is Button and node.pressed.is_connected(c.close_panel))
	if not check(buttons.size()==1,"handset has one physical power button"): return
	await click(buttons.front()); await create_timer(.32).timeout
	check(not c.panel.visible and is_equal_approx(original,box.size.x) and box.is_visible_in_tree(),"side button restores the full-width field caption")
	check(box.identity=="912345" and box.source_text==text and (not box.reveal or box.body.visible_characters>=shown),"same line continues without a restart")
	await floor_test.shot("stowed")

func prepay(settings,before: int):
	var intro=c.five_day.phone_intro
	var phone=c.handbook.phone
	intro.navigate(phone,"data_pack")
	await create_timer(.4).timeout
	var pack=c.panel.find_child("BuyDataPack_2",true,false)
	if not check(is_instance_valid(pack),"operator store accessible before checking the line"): return
	await click(pack); await create_timer(.46).timeout
	if not check(intro.current(c.public)=="wifi_check" and c.social.cents()==before-100,"operator purchase still requires a real fault check"): return
	c.phone_power.advance(1,121.)
	settings.navigate("network"); await create_timer(.7).timeout
	check(intro.current(c.public)=="repair_sms" and settings.primary_action=="chat" and not phone.online(),"one paid booking SMS survives an expired plan; no free internet")
	await floor_test.shot("expired")
	for action in ["starter_pack","repair_knock"]:
		c.request("five_phone_intro",action,"phone")
	check(c.social.cents()==before-100 and not c.public.five_day.done.has("repair_sms"),"no second purchase or unearned question")
	await click(settings.primary); await create_timer(.33).timeout
	var b=c.panel.find_child("SendRepairSMS",true,false)
	if not check(is_instance_valid(b) and b.is_visible_in_tree() and not c.panel.find_child("AskAboutKnock",true,false),"plain report is available without the secret"): return
	await floor_test.shot("plain")
	await click(b); await create_timer(.45).timeout
	check(c.public.five_day.done.has("repair_sms") and not c.public.five_day.branches.get("asked_about_knock",false) and not c.phone_power.state().has("repair_text"),"booking consumes its reservation exactly once")
	check(not c.model.has_fact(Trace.KEY) and c.public.five_day.messages.any(func(row): return row.message_id=="D1-01/repair_reply" and not row.text.begins_with("不是我")),"no false scare on the default route")
	await floor_test.shot("normal")
