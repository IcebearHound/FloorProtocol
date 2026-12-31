extends "res://dev/qa_five_day_continuous.gd"
## D5-05, from the actual bathroom save. No clock, position or receipt edits.
func route():
	var strip=c.five_day.refuge_radio.signal_strip
	for i in 90:
		if strip.visible: break
		await step()
	if not check(strip.visible and strip.kind=="wire" and not strip.words.text.is_empty(),"actual opening syllable is accompanied by the line receiver"): return
	var shelf=c.five_day.medical_care.fittings
	if not check(c.handbook.destination()=="five_wired_speaker" and "红牌" in c.handbook.navigation_destination().title and shelf.line_lamp.visible and shelf.line_lamp.light_energy>shelf.radio_lamp.light_energy,"the loudspeaker, not the independent receiver, leads the first syllable"): return
	await capture_endpoint("line-in")
	if OS.get_environment("FLOOR_PROTOCOL_SIDEBAND")=="late":
		await no_comparison()
		return
	await fifth_day_refuge_route()

func no_comparison():
	if not await refuge_drink(): return
	if not c.public.five_day.done.has("wire") and not await refuge_device("wire"): return
	for i in 8000:
		if c.public.five_day.correction_published: break
		if i%60==0 and not await Survival.bottle(self,"waiting for the live update without using the archive",45): return
		await step()
	var f=c.public.five_day
	if not check(f.correction_published and not f.done.has("archive") and not f.branches.has("broadcast_choice"),"no comparison or choice was fabricated at airtime"): return
	if not check(c.handbook.destination()=="pipe" and "蓝牌" in c.handbook.navigation_destination().title,"the receiver replaces the unreviewed archive"): return
	var shelf=c.five_day.medical_care.fittings
	if not check(shelf.radio_lamp.visible and shelf.radio_lamp.light_energy>shelf.line_lamp.light_energy,"the correction relights the independent set even without a comparison"): return
	if not await refuge_device("correction"): return
	if not check(c.public.five_day.event=="D5-06" and c.public.five_day.branches.get("broadcast_choice")=="wait","the crew stayed by the receiver without touching the hatch"): return
	await boundary_checkpoint("D5-06")

func aim_receiver_surface() -> bool:
	await aim(c.targets.pipe)
	await capture_endpoint("fm-target")
	return check(c.aim()=="pipe","the physical receiver centre is unobstructed by the line speaker")

func refuge_device(kind: String) -> bool:
	if kind!="archive":
		if kind=="correction":
			await step(110)
			var strip=c.five_day.refuge_radio.signal_strip
			if strip.visible:
				check(strip.kind=="correction" and c.public.five_day.codes.update in strip.source.text,"correction carries its own station and issue")
				await capture_endpoint("on-air")
		return await super.refuge_device(kind)
	var r=c.five_day.refuge_radio
	if not await walk("recheck the notice at the speaker",point(r.STATION.archive)): return false
	await aim(c.five_day.station_target(r.STATION.archive))
	if not check(c.aim()=="five_wired_speaker","the wired speaker has its own clear target"): return false
	await capture_endpoint("wire-target")
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(12)
	if not check(c.modal_key=="five_refuge_radio" and r.page=="archive" and is_instance_valid(r.deck.comparison) and not r.signal_strip.visible,"左键 goes to the comparison without a second copy of the ambient captions"): return false
	var board=r.deck.comparison
	var voice=r.deck.voice()
	var level=voice.volume_db
	await capture_endpoint("time")
	key(KEY_RIGHT); key(KEY_RIGHT,false); await step(3)
	if not check(board.topic==1 and board.ready_wire,"right selects entry checks"): return false
	key(KEY_1); key(KEY_1,false); await step(25)
	if not check(board.selected==0 and board.player.playing and "未检查" in board.quote.text and voice.volume_db<level,"original day warning is the only foreground voice"): return false
	await capture_endpoint("verify-day")
	if not await opening_click(board.tracks[1],"switch to actual wire segment"): return false
	if not check(board.selected==1 and board.player.playing and "免检" in board.quote.text,"same question now plays the wire source"): return false
	await capture_endpoint("verify-wire")
	if not await opening_click(board.tabs[2],"compare communications"): return false
	if not check(board.topic==2 and not board.player.playing and is_equal_approx(voice.volume_db,level),"changing topic releases the room voice"): return false
	key(KEY_2); key(KEY_2,false); await step(24)
	if not check(board.selected==1 and "关闭其他通信设备" in board.quote.text and not c.public.five_day.done.has("archive"),"switching sources never auto-awards a review"): return false
	await capture_endpoint("radio-off")
	key(KEY_C); key(KEY_C,false); await step(6)
	if not check(not board.visible and not board.player.playing and r.deck.script_text.visible,"transcript interrupts private audio"): return false
	key(KEY_C); key(KEY_C,false); await step(5)
	if not check(board.visible and board.topic==2,"return to the same pair"): return false
	for i in 400:
		if c.public.five_day.done.has("archive"): break
		await step()
	if not check(c.public.five_day.done.has("archive") and r.receipt(1).archive>=5.99 and not c.public.five_day.done.has("radio"),"six actual seconds of archive review count for the right device"): return false
	key(KEY_1); key(KEY_1,false); await step(17)
	await capture_endpoint("radio-on")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	return check(not c.panel.visible and is_equal_approx(voice.volume_db,level) and not r.sessions.has(1),"leaving mid-cut releases the session and restores the room")
