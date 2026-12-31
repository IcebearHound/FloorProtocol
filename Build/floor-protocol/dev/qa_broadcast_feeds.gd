extends "res://dev/qa_tuner.gd"
## Unified acceptance: an early earned D5-01 checkpoint, RESUME/STOP D5-01,
## FLOOR_PROTOCOL_QA_TIMING=realtime, audio-enabled renderer. No clock edits.
const Channels=preload("res://scripts/campaign/broadcast_feeds.gd")

func wait_for_air(sec: float) -> bool:
	var tv=c.five_day.tv
	for frame in 60*22:
		if not tv.live() or not tv.cinema.active: break
		if float(tv.state().elapsed)>=tv.LEAD+sec: return true
		await step()
	return check(false,"still on the live programme at "+str(sec))

func listen_at_window() -> bool:
	var tv=c.five_day.tv
	var monitor=tv.w.media.receiver
	if not await wait_for_air(6.4): return false
	var time=tv.state().elapsed-tv.LEAD
	if not tv.cinema.reduced and time<8.4:
		if not check(tv.cinema.channel==Channels.POST and tv.cinema.finder.inset.visible,"the opening cuts to the post office automatically while the broadcast stays visible"): return false
	if not check(monitor.playing and monitor.bus=="Voice" and not tv.w.media.speech.playing,"one close programme track before F"): return false
	var playing=monitor.get_stream_playback()
	var before=monitor.get_playback_position()
	await keypress(KEY_F)
	var bus=AudioServer.get_bus_index("Voice")
	var capture=AudioEffectCapture.new()
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,capture)
	await create_timer(.52).timeout
	var samples=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(bus,slot)
	var peak=0.
	for sample in samples: peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	var now=monitor.get_playback_position()
	if not check(tv.cinema.at_window and tv.observing_street(1) and tv.cinema.finder.inset.visible and peak>.005,"north port has the broadcast plus audible Voice samples, peak="+str(peak)): return false
	if not check(monitor.get_stream_playback()==playing and now>before and absf(now-(tv.state().elapsed-tv.LEAD)/tv.Media.MAIN_RATE)<.65,"F did not replace, stall or restart the soundtrack"): return false
	await keypress(KEY_F)
	return check(not tv.observing_street(1) and monitor.get_stream_playback()==playing,"back from F on the same sentence")

func phone_feeds() -> bool:
	var tv=c.five_day.tv
	var cut=tv.cinema
	var home=c.channel
	await keypress(KEY_ESCAPE)
	await keypress(KEY_C)
	await keypress(KEY_SPACE)
	if not check(cut.active,"Esc, C and tapping Space do not cut the broadcast"): return false
	await hold_skip()
	await step(5)
	if not check(tv.w.media.speech.playing and not tv.w.media.receiver.playing,"leaving the viewer restores room sound"): return false
	# Use the chapter's actual pause path: no TV or media visuals are
	# dispatched while the menu is up, even though audio can still run.
	await keypress(KEY_ESCAPE)
	await step(3)
	var speech=tv.w.media.speech
	var held_audio=speech.get_playback_position()
	var held_video=tv.ready_video.stream_position
	await create_timer(.35).timeout
	if not check(c.paused and c.modal_key=="pause" and speech.stream_paused and tv.ready_video.paused and not tv.w.media.voice_active(),"Esc silences the TV and releases the voice duck"): return false
	if not check(absf(speech.get_playback_position()-held_audio)<.08 and absf(tv.ready_video.stream_position-held_video)<.01,"pause holds both clocks without a presentation tick"): return false
	await keypress(KEY_ESCAPE)
	await step(5)
	if not check(not c.paused and not tv.ready_video.paused and tv.w.media.voice_active() and not tv.w.media.receiver.playing,"resume restores only the local set"): return false
	await keypress(KEY_TAB)
	await step(5)
	if not await ready_phone() or not await phone_back_home(): return false
	var link=route_phone_button.bind("EmergencyBroadcast",true)
	await capture_endpoint("phone-air")
	if not await opening_click(link.call(),"live card on the unlocked handset",link): return false
	if not check(cut.mobile and cut.finder.picture.is_visible_in_tree() and cut.finder.picture.texture==tv.viewport.get_texture() and c.phone_power.mode=="monitor","phone shows the real programme at monitor power"): return false
	if not check(tv.cinema_sessions.get(1,{}).get("phone",false) and tv.w.media.receiver.playing,"host and local speaker agree on the phone session"): return false
	var seconds=tv.receipt(1).seconds.duplicate()
	var before=p.global_position
	var old=cut.camera.global_position
	for index in [Channels.PORCH,Channels.HIGH,Channels.POST,Channels.WASH,Channels.CLINIC,Channels.ALLEY]:
		if index==Channels.POST:
			if not await opening_click(cut.finder.stations[index],"public parcel canopy camera"): return false
		else: await keypress(KEY_1+index)
		await step(4)
		if not check(cut.channel==index and cut.camera.global_position.distance_to(old)>2. and cut.finder.inset.visible and not cut.finder.handset.visible,"live picture-in-picture: "+Channels.PLACES[index]): return false
		if not check(not cut.finder.street and not tv.observing_street(1) and tv.w.media.receiver.playing and not tv.w.media.speech.playing,"no false window credit or doubled audio"): return false
		old=cut.camera.global_position
		if index==Channels.ALLEY:
			if not await wait_for_air(16.4): return false
			var spill=cut.feeds.actors.stains
			if not check(is_instance_valid(spill) and spill.is_visible_in_tree() and spill.multimesh.visible_instance_count>0,"a dark trace remains on the pavement after the cut"): return false
		await capture_endpoint("channel-"+str(index+1))
	var wide=cut.camera.fov
	await keypress(KEY_Q)
	if not check(cut.camera.fov<wide and not cut.finder.street,"CCTV zoom never opens a north-window portrait"): return false
	await keypress(KEY_LEFT)
	if not check(cut.channel==Channels.CLINIC and not cut.focused,"new shot releases the old zoom"): return false
	await keypress(KEY_1)
	if not check(cut.finder.handset.visible and not cut.feeds.visible and tv.receipt(1).seconds!=seconds and not tv.qualified(1),"phone receives elapsed portions, not a completed programme"): return false
	await hold_skip()
	await step(6)
	return check(p.global_position.distance_to(before)<.1 and p.camera.current and c.channel==home and not cut.active and tv.live() and not tv.receiving(1) and c.phone_power.mode!="monitor","exit leaves the real operator, DVR and control intact")

func visit_receiver(tv,index: int) -> bool:
	var screen=tv.screens[index]
	var point=tv.w.approach(screen.key)
	if screen.key=="television": point=c.map.get_node("Buildings/HouseA").to_global(Vector3(3.311,.56,3.88))
	if not await walk_target(screen.key,screen.key,point): return false
	await aim(tv.bindings[index].bezel)
	if not check(c.aim()==screen.key and c.presentation_aim()==screen.key and tv.w.hint(screen.key).contains("看直播"),"HUD and use ray select "+screen.key): return false
	await keypress(KEY_E)
	var cut=tv.cinema
	var expected=cut.screen_pose(screen.name)
	if not check(cut.active and cut.camera.global_transform.is_equal_approx(expected),"E enters the chosen set, not the living room: "+screen.name): return false
	await keypress(KEY_F)
	await keypress(KEY_F)
	if not check(cut.camera.global_transform.is_equal_approx(expected) and not cut.at_window,"F returns to the same glass"): return false
	await hold_skip()
	await step(5)
	if not check(tv.w.media.speech.global_position.distance_to(screen.node.to_global(screen.point))<.02,"speaker follows the nearby set"): return false
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	if not check(c.modal_key=="five_broadcast_record" and is_instance_valid(tv.tuner),"left click opens the recording at "+screen.key): return false
	await keypress(KEY_ESCAPE)
	await step(5)
	return true

func route():
	var tv=c.five_day.tv
	if not check(qa_timing=="realtime" and tv.live() and tv.cinema.active and tv.state().elapsed<tv.LEAD+11. and tv.Media.matches(c.public.five_day.codes),"early real-time D5-01 broadcast"): return
	if not await listen_at_window(): return
	if not await phone_feeds(): return
	if not check(tv.screens.size()==4,"all four home receivers"): return
	for key_name in tv.BEDROOMS+["television"]:
		var index=tv.screens.find_custom(func(screen): return screen.key==key_name)
		if not check(index>=0,"glass mapped to "+key_name) or not await visit_receiver(tv,index): return
