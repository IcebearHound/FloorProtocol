extends "res://dev/qa_five_day_continuous.gd"
## Use actual D1-03 / D1-05 / D5-05 saves. Photos are optional local
## album files; the facts themselves must travel with the save.
func desk():
	return c.panel_body.find_child("RecordDesk",true,false)

func find_control(id: String):
	return c.panel_body.find_child(id,true,false)

func tap(id: String) -> bool:
	var lookup=func(): return find_control(id)
	return await opening_click(lookup.call(),id,lookup)

func select(id: String) -> bool:
	for i in 35:
		for button in find_control("ReelStrip").get_children():
			if button.get_meta("record_id","")==id:
				if not await tap(str(button.name)): return false
				return check(desk().selected==id,"select the actual strip item: "+id)
		if not await tap("NextReel"): return false
	return check(false,"cannot find "+id)

func push(code: int):
	game.set_process_input(true)
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code; event.keycode=code; event.pressed=down
		root.push_input(event,true)
	game.set_process_input(false)
	await step(6); await process_frame

func fits() -> bool:
	await process_frame; await process_frame
	var view=c.panel_body.get_parent()
	var rail=find_control("ReelStrip")
	var inner=view.get_global_rect().grow(1)
	var ok=inner.encloses(rail.get_global_rect())
	for button in rail.get_children():
		if not inner.encloses(button.get_global_rect()): ok=false
	for label in desk().find_children("Words","Label",true,false):
		if not inner.encloses(label.get_global_rect()): ok=false
	return check(ok,"readout and strip both visible  "+str(rail.get_global_rect())+" in "+str(inner))

func route():
	var start=current_endpoint()
	var facts=c.public.evidence.duplicate(true)
	if not await phone_app("记录与核验"): return
	await step(21)
	if not check(is_instance_valid(desk()) and desk().book.reels.facts.size()==facts.size(),"all discovered records indexed once"): return
	if not await fits(): return
	await capture_endpoint("first")
	if start=="D1-03":
		if not check(desk().selected=="fact:five_aunt_callback","most recent discovery is the private call, not the last alphabetical key"): return
		if not check(desk().samples.has(desk().selected),"play a verified call directly from its receipt"): return
		await push(KEY_R)
		for j in 120:
			if desk().voice and desk().voice.player.playing and desk().voice_art.rotation_phase>0.: break
			await process_frame
		if not check(desk().track==desk().selected and desk().voice.player.playing and desk().voice_art.rotation_phase>0.,"tape turns during direct speech playback"): return
		await capture_endpoint("listening")
		await push(KEY_R)
		if not check(desk().track.is_empty() and not desk().voice.player.playing,"stop receipt playback before comparing"): return
		if c.services.photos.has("five_aunt_callback"):
			if not await tap("RightPhoto"): return
			if not check(desk().zoom==desk().selected and find_control("RecordMedia").photo,"original local discovery image enlarged"): return
			await capture_endpoint("photo")
			if not await tap("FoldPhoto"): return
		if not await tap("PinRecord"): return
		if not check(desk().fixed=="fact:five_aunt_callback" and desk().selected=="fact:five_aunt_sms","compare her words against the earlier text message"): return
	elif start=="D5-05":
		if facts.has("five_radio_standby"):
			var newest="fact:switchboard_leak" if facts.has("switchboard_leak") else "fact:five_radio_standby"
			if not check(desk().selected==newest,"latest independent reception follows the wired notice"): return
			if not await select("fact:five_wire_notice"): return
		elif not check(desk().selected=="fact:five_wire_notice","wired notice most recent after midnight"): return
		if c.public.five_day.correction_published and c.public.five_day.done.has("wait"):
			if not check(desk().on_air and desk().samples[desk().selected].button.disabled and c.five_day.media.speech.playing,"on-air correction takes priority over the old bulletin"): return
			await push(KEY_R)
			if not check(desk().track.is_empty(),"keyboard cannot talk over the live correction"): return
			await capture_endpoint("priority")
			for j in 2400:
				if current_endpoint()=="D5-06": break
				await process_frame
			await step(4)
			if not check(current_endpoint()=="D5-06" and not c.panel.visible and not game.ui_block and c.public.five_day.grace>0.,"first knock returns the player's hands before the pressure rises"): return
			await capture_endpoint("cut-in")
			return
		if preload("res://scripts/campaign/five_day_broadcast_media.gd").matches(c.public.five_day.codes):
			var db=c.five_day.media.speech.volume_db
			await push(KEY_R)
			for j in 190:
				if desk().voice_art and desk().voice_art.elapsed>.75: break
				await process_frame
			if not check(desk().track=="fact:five_wire_notice" and desk().recorder.playing and desk().voice_art.elapsed>.75,"live caption follows actual night recording"): return
			await capture_endpoint("wired")
			await push(KEY_R)
			if not check(desk().track.is_empty() and is_equal_approx(c.five_day.media.speech.volume_db,db),"room gain restored"): return
		await push(KEY_Q)
		if not await select("fact:five_tv_baseline"): return
		if not check(desk().fixed=="fact:five_wire_notice","surface and screen shown together"): return
		if not await fits(): return
		await capture_endpoint("air")
		await push(KEY_Q)
		if not await select("fact:five_plate"): return
		if not await tap("PinRecord"): return
		if not await select("fact:five_blueprint"): return
		if not check(find_control("PinnedRecord").find_child("Words",true,false).text in find_control("CurrentRecord").find_child("Words",true,false).text,"compare actual recovered segment with the printed route"): return
		if not await fits(): return
		await capture_endpoint("plate")
		if not await tap("PinRecord"): return
		if facts.has_all(["five_visit_line","five_factory_window"]):
			if not await select("fact:five_visit_line") or not await tap("PinRecord"): return
			var originals=preload("res://scripts/campaign/visit_view.gd")
			if not check(desk().fixed=="fact:five_visit_line" and desk().selected=="fact:five_factory_window","only filed family documents are paired"): return
			if not check(find_control("CurrentRecord").find_child("RecordMedia",true,false).still==originals.Memo and find_control("PinnedRecord").find_child("RecordMedia",true,false).still==originals.Picture,"show the carbon and bus photograph, not the later reply"): return
			if not await fits(): return
			await capture_endpoint("window-seat")
			if not await tap("PinRecord"): return
		if not await select("fact:five_group_camera"): return
		if not check(find_control("RecordMedia").still!=null,"stored camera still present without the local album"): return
	if not await fits(): return
	await capture_endpoint("compare")
	if start=="D1-03":
		if not await tap("PinRecord"): return
		if not await select("fact:five_aunt_callback"): return
		if not await tap("FindQuote"): return
		if not check(desk().book.rows[desk().selected].source=="张阿姨 · 原号码","the callback receipt locates the exact voice"): return
		if not await actual_button("线索对照"): return
		if not await tap("PinRecord"): return
	if not await actual_button("对话与通话"): return
	await step(14)
	var ix=desk().book
	for mode in ["speech","activity"]:
		var seen=[]
		for first in ix.reels[mode]:
			for id in ix.rows[first].reel.ids:
				var entry=ix.rows[id].entry
				if entry.kind!=("activity" if mode=="activity" else "dialogue") or id in seen:
					check(false,"duplicate or misfiled entry: "+id); return
				seen.append(id)
		if not check(seen.size()==c.public.dialogue_log.filter(func(row):return (row.kind=="activity")==(mode=="activity")).size(),"all "+mode+" rows retained and separated: "+str(seen.size())): return
	if not await fits(): return
	await capture_endpoint("voices")
	if start=="D1-03":
		if not check(desk().fixed=="fact:five_aunt_callback","pin survives crossing to the actual conversation"): return
		await push(KEY_Q)
		if not check(desk().fixed.is_empty(),"Q releases the pinned discovery"): return
		var original=""
		for id in ix.reels.speech:
			if ix.rows[id].source=="张阿姨 · 原号码": original=id
		if not await select(original): return
		if not await tap("PinRecord"): return
		if not check(desk().fixed==original and ix.rows[desk().selected].source=="张阿姨？","two distinct sources remain separate"): return
		if not await fits(): return
		if not await tap("LeftPlay"): return
		for i in 180:
			if desk().voice and desk().voice.player.playing: break
			await process_frame
		if not check(desk().track==original and desk().voice.player.playing,"playback loads the original phone clip"): return
		await capture_endpoint("two")
		await push(KEY_R)
		await step(12)
		if not check(desk().track==desk().selected and desk().voice.player.playing and desk().voice_key.name=="RightPlay","switch to the person outside without overlap"): return
		await push(KEY_R)
		if not check(desk().track.is_empty() and not desk().voice.player.playing,"R stops playback"): return
	elif start=="D1-05":
		var callback=desk().selected
		var first=ix.rows[callback]
		var fresh=first.source=="你"
		if not check(first.reel.ids.size()>5 and first.reel.kind=="回拨" and (fresh or first.source=="社区值班员"),"callback grouped separately from incoming"): return
		if not await tap("NextLine"): return
		if not fresh:
			if not check(ix.rows[desk().selected].source=="你","the player's answer belongs to this call"): return
			await push(KEY_RIGHT)
		if not check(ix.rows[desk().selected].source=="社区值班员" and c.public.five_day.world.community_call.incident in find_control("Words").text,"actual incident reported by the desk"): return
		await push(KEY_Q)
		if not check(desk().fixed!=desk().selected and ix.rows[desk().selected].reel.kind=="来电","compare original incoming with callback"): return
		await push(KEY_LEFT)
		if not check(c.public.five_day.world.community_call.incident in find_control("CurrentRecord").find_child("Words",true,false).text,"both calls read the same incident"): return
		if fresh:
			for side in ["LeftPlay","RightPlay"]:
				if not await tap(side): return
				for frame in 120:
					if desk().voice and desk().voice.player.playing: break
					await process_frame
				var player=desk().voice.player
				if not check(player.playing and player.stream is AudioStreamPlaylist and player.stream.stream_count==4 and desk().voice_key.name==side,"replay actual four digits on "+side): return
		await capture_endpoint("two")
	if not desk().fixed.is_empty(): await push(KEY_Q)
	if not await tap("HistorySwitch"): return
	if not check(desk().mode=="activity" and desk().samples.is_empty(),"activity remains accessible but never staged as dialogue"): return
	await capture_endpoint("actions")
	if not await tap("HistorySwitch"): return
	if not check(desk().mode=="speech" and facts==c.public.evidence and start==current_endpoint(),"nothing filed or progressed by comparing or replaying"): return
	if start=="D5-05":
		if not await actual_button("线索对照"): return
		if not await select("fact:five_tv_baseline"): return
		if not await tap("RightOriginal"): return
		if not check(c.modal_key=="five_broadcast_record","the desk opens the original broadcast"): return
	else:
		if not await phone_app("通知中心"): return
		await step(18)
		await capture_endpoint("inbox")
		if not await actual_button("线索"): return
		await step(22); await capture_endpoint("inbox-clues")
		if not await jump_to("fact:five_aunt_callback"): return
		if not await phone_app("通知中心"): return
		if not await actual_button("对话"): return
		await step(22); await capture_endpoint("inbox-talk")
		var first=ix.reels.speech[0]
		var target=ix.rows[first].reel.ids.back()
		if not await jump_to(target): return
		if not check(find_control("Words").text==ix.rows[target].entry.text,"notification opens the actual logged line, without playback"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)

func jump_to(target: String) -> bool:
	for button in c.panel_body.find_children("Notice*","Button",true,false):
		if button.get_meta("target","")!=target: continue
		if not await tap(str(button.name)): return false
		return check(is_instance_valid(desk()) and desk().selected==target,"notification opens "+target)
	return check(false,"notification target missing: "+target)
