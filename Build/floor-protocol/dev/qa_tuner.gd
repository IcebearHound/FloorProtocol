extends "res://dev/qa_five_day_continuous.gd"
## A finished programme in a real D5-05 save: open from the phone and
## use the same presets and transport keys as a player. No injected state.
func keypress(code: int):
	game.set_process_input(true)
	for down in [true,false]:
		var ev=InputEventKey.new(); ev.keycode=code; ev.physical_keycode=code; ev.pressed=down
		root.push_input(ev,true)
	game.set_process_input(false)
	await process_frame; await process_frame

func route():
	var tv=c.five_day.tv
	var counts=c.public.five_day.world.broadcast.receipts.duplicate(true)
	var voice=tv.w.media.speech
	var level=voice.volume_db
	if not await phone_app("记录与核验"): return
	if not await actual_button("回拨与资料"): return
	if not await actual_button("国家应急广播 · 编号与完整规则"): return
	var deck=tv.tuner
	if not check(c.modal_key=="five_broadcast_record" and is_instance_valid(deck) and deck.film!=null,"a local approved recording, not a new broadcast"): return
	await step(18)
	if not check(deck.available==12 and not deck.finish.visible and not deck.more.visible,"all twelve segments unlocked, no dismissal on the fifth night"): return
	var inner=c.panel_body.get_parent().get_global_rect().grow(1)
	for item in deck.buttons.values()+deck.presets+[deck.motion,deck.captions]:
		if item.visible and not check(inner.encloses(item.get_global_rect()),"onscreen "+item.name): return
	if not await opening_click(deck.presets[3],"preset 04"): return
	for i in 8: await process_frame
	if not check(tv.record_page==3 and deck.segment==3 and deck.film.paused and not deck.playing,"silent preview of the actual phone segment"): return
	await capture_endpoint("preset")
	# Capture just the isolated game's voice bus, not the PC output.
	var bus=AudioServer.get_bus_index("Voice")
	var capture=AudioEffectCapture.new(); capture.buffer_length=2.
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,capture)
	await keypress(KEY_SPACE)
	await create_timer(.7).timeout
	var frames=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(bus,slot)
	var peak=0.
	for frame in frames: peak=maxf(peak,absf(frame.x))
	if not check(peak>.005,"audible original on Voice: "+str(peak)): return
	var at=deck.film.stream_position
	var start=deck.shots[3].start/tv.Media.MAIN_RATE
	if not check(deck.playing and at>=start+.25 and at<start+2.5 and voice.volume_db<-70,"the real film starts at the selected in-point and the room yields"): return
	await capture_endpoint("playing")
	await keypress(KEY_SPACE)
	var mark=deck.film.stream_position
	await create_timer(.25).timeout
	if not check(deck.film.paused and is_equal_approx(mark,deck.film.stream_position) and is_equal_approx(level,voice.volume_db),"pause holds the frame and restores the room"): return
	await keypress(KEY_SPACE)
	await create_timer(.25).timeout
	if not check(deck.film.stream_position>mark,"continues at the same sentence"): return
	await keypress(KEY_RIGHT)
	if not check(deck.segment==4 and not deck.playing and voice.volume_db==level,"changing presets stops the old track"): return
	await keypress(KEY_LEFT)
	if not check(deck.segment==3,"back without changing the programme clock"): return
	if not await opening_click(deck.reel_button,"personal bulletin from the phone"): return
	await step(15)
	if not check(deck.reading_digest() and deck.playing and not deck.film.is_playing() and deck.digest.index==3 and deck.digest.voice.playing and voice.volume_db< -70,"revisit a chosen cue with no duplicate soundtrack"): return
	await capture_endpoint("reel-preset")
	await keypress(KEY_V)
	await step(8)
	if not check(not deck.reading_digest() and not deck.digest.voice.playing and deck.segment==3 and not deck.playing and deck.film.paused and is_equal_approx(level,voice.volume_db),"V returns to the same silent preset and restores the room"): return
	await keypress(KEY_V)
	await keypress(KEY_RIGHT)
	if not check(deck.segment==4 and not deck.reading_digest() and not deck.digest.voice.playing and is_equal_approx(level,voice.volume_db),"changing channel interrupts a local bulletin cleanly"): return
	for i in deck.presets.size():
		if not await opening_click(deck.presets[i],"select preset "+str(i+1)): return
		for n in 6: await process_frame
		if not check(deck.segment==i and deck.captions.get_parsed_text()==deck.shots[i].narration and deck.captions.get_content_height()<=deck.captions.size.y+1,"full local caption on preset "+str(i+1)+", height="+str(deck.captions.get_content_height())): return
		if i in [1,9,11]: await capture_endpoint("preset"+str(i+1))
	if not check(deck.buttons[KEY_RIGHT].disabled,"right cannot go beyond the last segment"): return
	if not check(deck.route_card.visible,"final still uses this campaign's actual route and identifiers"): return
	await keypress(KEY_T)
	await create_timer(.5).timeout
	var master=tv.transport
	if not check(c.modal_key=="five_broadcast_master" and master.video.stream_position>.15 and voice.stream_paused,"original film enters a separate player and pauses nearby broadcast"): return
	if not check(inner.get_center().distance_to(c.panel.get_global_rect().get_center())<25 and c.panel_body.get_parent().get_global_rect().grow(1).encloses(master.video.get_global_rect()),"entire film fits below the controls"): return
	await keypress(KEY_SPACE)
	if not check(master.video.paused,"space pauses full recording"): return
	await keypress(KEY_RIGHT)
	await create_timer(.35).timeout
	if not check(master.video.stream_position>5 and not master.video.paused,"seek five seconds in the full recording"): return
	await capture_endpoint("master")
	await hold_skip()
	if not check(master.ended and not master.video.is_playing(),"holding Space ends the full recording without leaving the deck"): return
	await keypress(KEY_R)
	for i in 6: await process_frame
	deck=tv.tuner
	if not check(c.modal_key=="five_broadcast_record" and deck.segment==11 and not voice.stream_paused,"return from the master to the original preset"): return
	if not await opening_click(deck.find_child("ScreenPlay",true,false),"play on the tube"): return
	if not check(deck.playing,"screen and keyboard share the player"): return
	await keypress(KEY_ESCAPE)
	if not check(not c.panel.visible and is_equal_approx(level,voice.volume_db),"closing a playing segment returns to the room"): return
	for token in counts:
		if not check(counts[token].seen==c.public.five_day.world.broadcast.receipts[token].seen,"no changes to the accepted film"): return
