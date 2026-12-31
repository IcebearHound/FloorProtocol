extends "res://dev/qa_tuner.gd"
## Play from the television in an earned, unedited D5-01 checkpoint.
## The host owns every reading receipt; this route only sends normal input.
func route():
	var tv=c.five_day.tv
	if not check(tv.live() and tv.cinema.active and tv.cinema.finder.bulletin_key.visible,"the actual live set offers a local newsreel"): return
	if not check(not tv.qualified(1) and float(tv.state().elapsed)<18.,"the programme has only just begun"): return
	await capture_endpoint("live")
	var room=tv.w.media.speech
	var level=room.volume_db
	var start=float(tv.state().elapsed)
	await keypress(KEY_V)
	var deck=tv.tuner
	if not check(c.modal_key=="five_broadcast_record" and is_instance_valid(deck) and deck.reading_digest(),"V changes to a personal tuner, not the shared broadcast"): return
	if not check(not tv.cinema.active and not deck.finish.visible and not tv.state().finished and not tv.qualified(1),"neither switching views nor selecting a cue grants evidence"): return
	var bus=AudioServer.get_bus_index("Voice")
	var capture=AudioEffectCapture.new()
	capture.buffer_length=2.
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,capture)
	var clean=await inspect_reel(deck,capture)
	AudioServer.remove_bus_effect(bus,slot)
	if not clean: return
	var elapsed=(float(tv.state().elapsed)-start)/tv.rate()
	print("BULLETIN_WATCH_SECONDS ",elapsed)
	if not check(elapsed<105. and tv.solo_reading() and tv.qualified(1) and not tv.state().finished and deck.finish.visible,"twelve real readings leave the choice of staying or going to the viewer"): return
	if not check(not c.five_day.siege.guard(1).is_empty(),"a news flash is not a look at the street"): return
	await capture_endpoint("twelve")
	await keypress(KEY_ENTER)
	await step(8)
	if not check(not c.panel.visible and is_equal_approx(room.volume_db,level) and c.public.five_day.done.has("broadcast"),"end of viewing releases the room with all receipts intact"): return
	await fifth_day_blueprint_route()

func inspect_reel(deck,capture) -> bool:
	var reading=[]
	var index=-1
	var glass_seen=false
	var peak=0.
	var last=0.
	var panel=c.panel_body.get_parent().get_global_rect().grow(1.)
	for button in deck.buttons.values()+deck.presets+[deck.motion,deck.captions]:
		if button.visible and not check(panel.encloses(button.get_global_rect()),"on glass: "+button.name): return false
	for i in 60*120:
		if c.failure or not is_instance_valid(deck): return check(false,"lost the tuner")
		if not deck.playing or deck.segment!=index:
			if index>=0:
				var shot=deck.shots[index]
				var seconds=deck.tv.receipt(1).reading.get(str(index),0)
				if not check(seconds>=deck.tv.read_time(shot) and int(shot.id) in deck.tv.receipt(1).seen,"server credited only after sufficient visible time: "+str(index+1)): return false
				if not check(peak>.005 and last>float(deck.shots[index].start),"original voice plays inside shot "+str(index+1)+": "+str(peak)): return false
				peak=0.; last=0.
			if not deck.playing: break
			index=deck.segment; reading.append(index)
			var line=deck.captions.get_parsed_text()
			if not check(deck.digest.voice.stream.resource_path==deck.tv.Media.audio("main") and not deck.film.is_playing() and not deck.route_card.visible,"only approved master narration at cut "+str(index+1)): return false
			if not check(line==deck.shots[index].narration and line.contains(str(deck.digest.cue[2]).replace("\n","")) and deck.captions.get_content_height()<=deck.captions.size.y+1,"the entire source segment and exact highlighted cue fit the glass "+str(index+1)): return false
			if index==0:
				await step(25)
				await keypress(KEY_SPACE)
				var paused=deck.digest.position_s
				await step(17)
				if not check(not deck.playing and is_equal_approx(paused,deck.digest.position_s) and deck.digest.voice.stream_paused,"pause freezes both track and plate"): return false
				if not await opening_click(deck.get_node("ScreenPlay"),"continue from the glass"): return false
				if not check(deck.playing and not deck.digest.voice.stream_paused,"the same cue continues"): return false
			await step(6)
			if index in [1,2,7,8,9,10]: await capture_endpoint("plate-%02d"%(index+1))
		if index==11 and deck.digest.position_s>7.1 and not glass_seen:
			glass_seen=true
			await capture_endpoint("hand")
		if deck.digest.voice.playing: last=deck.digest.voice.get_playback_position()
		var count=capture.get_frames_available()
		if count>0:
			for pair in capture.get_buffer(count): peak=maxf(peak,absf(pair.x))
		await step()
	return check(reading==range(12) and not deck.playing,"the twelve lamps reach the end once in air order")
