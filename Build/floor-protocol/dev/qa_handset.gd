extends "res://dev/qa_five_day_continuous.gd"
## One unbroken call -> original contact -> store. Starts with an actual
## D1-04 save and uses the normal incoming/answer/callback input path.
func face():
	return c.panel_body.find_child("HandsetCall",true,false)

func line_ready() -> bool:
	var row=c.dialogue_audio.current
	var box=c.actions.textbox
	return c.five_day.community_call.caption_allowed(c,row) and box.is_visible_in_tree() and box.identity==str(row.id) and box.source_text==row.text

func converse(phase: String) -> bool:
	var last=-1
	var official=false
	var revealed=false
	for frame in 10800:
		var call=c.public.five_day.world.community_call
		if call.phase!=phase: break
		if not line_ready() or int(call.dialogue)==last:
			await step(); continue
		last=int(call.dialogue)
		var row=c.dialogue_audio.current
		var stamp=str(call.incident)
		if not check(is_instance_valid(face()) and face().mine and not face().button.visible,"no second answer action while speaking: "+str(last)): return false
		if not check(row.get("call_leg","")==phase,"logged line has the actual call direction"): return false
		if row.voice_source=="phone":
			var nameplate="陌生男声" if phase=="incoming" else "社区值班员"
			if not check(c.actions.textbox.speaker.text==nameplate,"caption identifies only the source we called: "+nameplate): return false
			var voice=c.dialogue_audio.current_voice
			for i in 60:
				if is_instance_valid(voice) and voice.player.playing: break
				await step()
			if not check(is_instance_valid(voice) and not voice.positional and voice.player.playing,"actual receiver plays "+row.text): return false
		if "城西" in row.text:
			if not check(phase=="callback" and official,"only the known number places the neighbour across town after readback"): return false
			revealed=true
		if stamp in row.text:
			official=true
			var voice=c.dialogue_audio.current_voice
			if not check(voice.player.stream is AudioStreamPlaylist and voice.player.stream.stream_count==4,"all four actual numbers play"): return false
			var head=[]
			for i in 115:
				if face().lit>0 and face().lit not in head: head.append(face().lit)
				if head.size()>=3: break
				await step()
			if not check(head==[1,2,3] and face().digits==stamp.right(4),"live digits progress with playback, in order: "+str(head)): return false
			if phase=="incoming" and not check(face().incident.is_empty(),"no reference is shown ahead of the caller"): return false
			if phase=="callback" and not check(face().incident==stamp,"the original number reads back the same incident"): return false
		key(KEY_SPACE); key(KEY_SPACE,false); await step(3)
		if not check(not c.actions.textbox.reveal and int(c.public.five_day.world.community_call.dialogue)==last,"Space reveals only the live line, not the next one"): return false
		if stamp in row.text: await capture_endpoint(phase+"-number")
		key(KEY_BACKSPACE); key(KEY_BACKSPACE,false); await step(9)
	return check(official and revealed==(phase=="callback") and c.public.five_day.done.has(phase),"the entire "+phase+" conversation was delivered")

func route():
	if not check(current_endpoint()=="D1-04" and c.public.five_day.done.is_empty(),"undecided D1-04 telephone checkpoint"): return
	await step(40)
	if not check(c.services.notifications.ring_count>0 and game.sound.samples.has("handset"),"a real incoming call sounds the local ringtone"): return
	var feed=c.services.notifications
	if not check(feed.toast_page=="call" and feed.toast_sender=="D1-04/incoming" and feed.toast.is_visible_in_tree(),"incoming call owns the upper-right card"): return
	check(feed.toast.title.text=="陌生来电" and feed.toast_preview.text=="未存入通讯录" and not is_instance_valid(feed.toast.find_child("ContactAvatar",true,false)),"no identity or incident before the answer")
	check(p.has_meta(&"phone_ring_ms") and feed.toast.hint.text.begins_with("Tab"),"same ring cues the local motor and the phone shortcut")
	await capture_endpoint("incoming-banner")
	# Re-create the HUD with a message in flight. The original contact key
	# must survive the interruption without replaying a ring on each tick.
	feed.clear_toast()
	feed.show_toast("值守短信","收到。","messages","社区值守 · 通讯录","npc:社区值守 · 通讯录")
	feed.ring(c)
	if not check(feed.toast_page=="call" and not feed.pending.is_empty() and feed.pending.front()[4]=="npc:社区值守 · 通讯录","live call takes priority without losing the SMS destination"): return
	feed.pending.pop_front()
	var rings=feed.ring_count
	feed.ring(c)
	check(feed.ring_count==rings,"rebuilding the card cannot stack audible rings")
	var file=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
	if not file.is_empty(): game.sound.samples.handset.save_to_wav(file+"-ring.wav")
	key(KEY_TAB); key(KEY_TAB,false); await step(5)
	if not await ready_phone(): return
	await step(28); await process_frame
	if not check(c.handbook.page=="home" and is_instance_valid(face()) and face().ringing and face().incident.is_empty(),"home offers the unidentified caller without leaking the reference"): return
	check(feed.toast_page!="call" and feed.shelved and c.public.five_day.world.get("community_call",{}).get("phase","idle")=="idle","opening the receiver silences the card without answering")
	await capture_endpoint("ringing")
	key(KEY_E); key(KEY_E,false); await step(6)
	if not check(c.handbook.page=="call" and c.public.five_day.world.community_call.phase=="incoming","E answers on home without opening a report"): return
	await step(6)
	check(feed.waiting.is_empty() and feed.toast_page!="call","answering retires the lock slip and the card")
	if not await converse("incoming"): return
	await step(45)
	var call=c.public.five_day.world.community_call
	if not check(call.phase=="await_callback" and not call.hung_up and face().waiting and face().button.visible and face().incident==call.incident and not c.public.evidence.has("five_community_callback"),"only an explicit callback can verify the incoming reference"): return
	await capture_endpoint("hangup")
	key(KEY_E); key(KEY_E,false); await step(7)
	if not check(c.public.five_day.world.community_call.phase=="callback" and c.public.five_day.world.community_call.hung_up,"E hangs up and dials only the original contact"): return
	if not await converse("callback"): return
	await step(21)
	if not check(face().complete and c.public.evidence.has("five_community_callback"),"evidence issued once the second call ends"): return
	var store=func():return face().button
	if not await opening_click(store.call(),"store from end of call",store): return
	var checkout=func():return c.panel_body.find_child("StoryFirstOrderCheckout",true,false)
	if not check(c.handbook.page=="shop" and is_instance_valid(checkout.call()) and not c.public.five_day.done.has("checkout"),"store is not a purchase"): return
	await capture_endpoint("cart")
	if not await opening_click(checkout.call(),"separate consent and payment",checkout): return
	check(c.public.five_day.get("order",{}).get("status","")=="paid","original paid order")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
