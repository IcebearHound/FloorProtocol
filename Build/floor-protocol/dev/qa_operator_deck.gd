extends "res://dev/qa_five_day_continuous.gd"
## Real handset, programme checkpoint, button hit tests and authoritative
## ledger. No facts, battery, vote or event time are granted by the fixture.
const Tape=preload("res://scripts/campaign/night_line.gd")
const Cuts=preload("res://scripts/campaign/night_recordings.gd")

func deck(): return c.panel_body.get_node_or_null("OperatorDeck")

func send(code: int):
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code; event.keycode=code; event.pressed=pressed
		root.push_input(event,true)
	await step(8)

func route():
	await step(12)
	var phone=c.handbook.phone
	var keys=Tape.available(c.public)
	if not check(keys.size()==5 and "carrier" in keys,"the family history actually earned five tapes"): return
	key(KEY_TAB); key(KEY_TAB,false); await step(25)
	if not await ready_phone(): return
	if c.handbook.page!="home": phone.open("home"); await step(22)
	await capture_endpoint("pocket")
	if not await opening_click(c.panel_body.find_child("LineShortcut",true,false),"home call-back"): return
	var rig=deck()
	if not check(is_instance_valid(rig) and rig.roll=="carrier","open the last received frequency"): return
	await snap("station")
	var power=c.phone_power.ensure(p.peer_id)
	var start=float(power.level)
	if not await opening_click(rig.slots.A.view,"first read"): return
	await step(25)
	if not check(rig.player.playing and rig.line=="A" and rig.run>.1 and rig.travel>0.1 and not rig.erase.disabled,"a rotating reel, actual PCM and a lit key"): return
	await snap("listening")
	await send(KEY_SPACE)
	var at=rig.run
	await step(8)
	if not check(rig.player.stream_paused and is_equal_approx(rig.run,at),"space suspends this take"): return
	if not await opening_click(rig.keys[1],"physical playback"): return
	print("CONTINUE_HEAD ",at," ",rig.run," paused ",rig.player.stream_paused," playing ",rig.player.playing)
	if not check(rig.run>at and rig.player.playing,"resume at the same syllable"): return
	at=rig.run
	if not await opening_click(rig.keys[0],"rewind"): return
	if not check(rig.run<at and rig.player.playing,"rewind plays from the start"): return
	if not await opening_click(rig.keys[2],"hard stop"): return
	if not check(not rig.player.playing and rig.erase.disabled and not c.public.five_day.has("night_line"),"stop drops the arm, no playback purchases"): return
	await send(KEY_2)
	if not check(rig.line=="B" and rig.player.playing,"press two to audition the other track"): return
	await send(KEY_RIGHT)
	if not check(is_instance_valid(deck()) and deck().roll=="parcel" and not deck().player.playing,"end to beginning via keyboard, no sound left behind"): return
	if not check(float(power.level)>start-1.,"listening consumes no archive charge"): return
	await snap("door")
	for id in ["parcel","waybill","canvas","visit","carrier"]:
		if deck().roll!=id:
			if not await opening_click(deck().ports[keys.find(id)],"insert "+id): return
		rig=deck()
		var track=Tape.channel(c.public.five_day,id)
		if id=="visit": track="A" if track=="B" else "B"
		if not await opening_click(rig.slots[track].view,"audition "+id): return
		await step(27)
		if not check(rig.player.playing and rig.arm==track,"cue "+id): return
		await snap("cue-"+id)
		var before=float(power.level)
		var control=rig.keys[3] if id=="parcel" else rig.erase
		if not await opening_click(control,"seal "+id): return
		for i in 90:
			if is_instance_valid(deck()) and deck().saved==track and deck().line=="reply": break
			await step()
		rig=deck()
		if not check(is_instance_valid(rig) and rig.saved==track and rig.player.playing and rig.line=="reply","play the newly kept response "+id): return
		if not check(before-power.level>=2.98 and before-power.level<3.35 and c.public.evidence.has("line_"+id),"debit once after consent: "+id): return
		var charged=float(power.level)
		c.request("five_line",id+":"+track,"phone")
		if not check(is_equal_approx(charged,float(power.level)),"duplicate rejected: "+id): return
		await snap("kept-"+id)
	if not check(Tape.rescued(c.public.five_day) and c.public.evidence.has("line_brake") and c.five_day.refuge_radio.washroom.image==1,"enough matches put two birds on the tile"): return
	c.close_panel(); await step(6)
	check(not is_instance_valid(rig) or not rig.player.playing,"pocketing the phone stops the cassette")
	phone.apps.records_tab="线索对照"; phone.apps.record_target="fact:line_carrier"
	phone.open("records",false); await step(18)
	var book=c.panel_body.get_node_or_null("RecordDesk")
	if not check(is_instance_valid(book) and book.selected=="fact:line_carrier" and book.samples.has(book.selected),"archive exposes a replayable response"): return
	if not check(not c.services.photos.has("line_carrier") and book.samples[book.selected].media.still is AtlasTexture,"archive uses an impression, not the direction the player faced"): return
	await send(KEY_R)
	if not check(is_instance_valid(book.recorder) and book.recorder.playing,"record desk R plays the sealed sound"): return
	await capture_endpoint("index")
	c.close_panel(); await step(3)
	await aim(c.targets.pipe)
	var room=c.five_day.refuge_radio.washroom
	var toward=room.hint.global_position-p.camera.global_position
	p.yaw=atan2(-toward.x,-toward.z); p.pitch=atan2(toward.y,Vector2(toward.x,toward.z).length())
	await step(9); await capture_endpoint("pair")

func snap(tag: String):
	await step(5)
	var rig=deck()
	var cards={}
	for key_id in rig.slots:
		var b=rig.slots[key_id].view
		cards[key_id]=[str(b.get_global_rect()),str(b.message.get_global_rect()),b.message.get_line_count()]
		check(b.message.get_global_rect().end.y<=b.get_global_rect().end.y+2,tag+" text fits: "+key_id)
	print("DECK ",tag," ",rig.get_global_rect()," panel ",c.panel.get_global_rect()," row ",rig.panel.get_global_rect()," cards ",cards)
	check(c.panel.get_global_rect().encloses(rig.panel.get_global_rect()),tag+" rows within the active screen")
	await capture_endpoint(tag)
