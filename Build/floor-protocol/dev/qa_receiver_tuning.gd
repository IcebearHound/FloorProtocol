extends RefCounted
const Band=preload("res://scripts/campaign/radio_sideband.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")

static func tap(q,band,value: int):
	var pos=band.get_global_transform_with_canvas()*Vector2(24+(band.size.x-48)*value/100.0,89)
	var motion=InputEventMouseMotion.new(); motion.position=pos; motion.global_position=pos; q.root.push_input(motion,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new(); event.position=pos; event.global_position=pos
		event.button_index=MOUSE_BUTTON_LEFT; event.pressed=down; q.root.push_input(event,true)
	await q.step(3)

static func knob(q) -> bool:
	var r=q.c.five_day.refuge_radio
	var prop=r.deck.prop
	var initial=r.band.dial
	var angle=prop.tuning.rotation.z
	var from=r.deck.get_global_transform_with_canvas()*prop.knob()
	var to=from+Vector2(57,0)
	for dest in [from,to]:
		var move=InputEventMouseMotion.new()
		move.position=dest; move.global_position=dest
		move.button_mask=0 if dest==from else MOUSE_BUTTON_MASK_LEFT
		q.root.push_input(move,true)
		var button=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.position=dest; button.global_position=dest; button.pressed=dest==from
		q.root.push_input(button,true)
		await q.step(5)
	# A slow draw can dispatch several 60 Hz physics ticks in a single
	# frame. The bronze grip is eased on the presentation clock, not there.
	var prior=prop.needle.position.y
	await q.process_frame
	await q.process_frame
	print("DIAL_DRAG ",from," -> ",to," value ",initial," -> ",r.band.dial," needle ",prior," -> ",prop.needle.position.y," grip ",angle," -> ",prop.tuning.rotation.z," turning=",r.deck.turning)
	if not q.check(r.band.dial>initial+12 and not r.deck.turning and prop.needle.visible and prop.needle.position.y>1. and absf(prop.tuning.rotation.z-angle)>.32,"dragging the projected knob turns the metal grip and moves the needle above the printed station"):return false
	await q.capture_endpoint("turning-knob")
	return true

static func show(q) -> bool:
	q.key(KEY_E); q.key(KEY_E,false); await q.step(6); await q.process_frame; await q.process_frame
	var band=q.c.five_day.refuge_radio.band
	return q.check(q.c.modal_key=="five_refuge_radio" and is_instance_valid(band) and band.is_visible_in_tree() and not q.c.panel_body.get_parent().get_v_scroll_bar().visible,"watch screen opens on the real receiver without scrolling")

static func live_record(q) -> bool:
	var radio=q.c.five_day.refuge_radio
	if not q.check(radio.page=="correction" and radio.deck.playing and radio.deck.seconds<1.5 and not is_instance_valid(radio.band),"the original live correction begins automatically without a second key"): return false
	await q.capture_endpoint("live-correction")
	q.key(KEY_Q); q.key(KEY_Q,false); await q.step(8)
	if not q.check(radio.page=="radio" and radio.update_button.visible and not radio.band.visible,"deliberate Q returns to the old channel after the live cut"):return false
	q.key(KEY_Q); q.key(KEY_Q,false); await q.step(3)
	return q.check(radio.page=="correction" and radio.deck.seconds>0 and radio.deck.playing,"Q rejoins this broadcast without restarting it")

static func standby(q) -> bool:
	var c=q.c; var radio=c.five_day.refuge_radio
	var f=c.model.data.five_day; var start=c.model.data.total_time
	await q.step(12)
	if not q.check(c.aim()=="pipe" and c.five_day.hint("pipe").contains("[ 左键 ] 加速等待") and radio.signal_strip.kind=="wait" and radio.signal_strip.visible,"countdown and deliberate shortcut at the real receiver"): return false
	if not q.check(c.icon_hints.is_visible_in_tree() and c.icon_hints.signature.contains("加速等待") and c.icon_hints.get_child_count()==2,"both real shortcut chips survive after the radio task disappears"):return false
	if not q.check(c.notice.text!=c.State.FiveDay.find_task(c.public,"radio").title,"no duplicate receipt under the existing task readback"):return false
	await q.capture_endpoint("wait-hud")
	q.key(MOUSE_BUTTON_LEFT); q.key(MOUSE_BUTTON_LEFT,false); await q.step(18)
	if not q.check(radio.band.watching and radio.sessions[1].watch and Band.parts(f)==0 and not radio.deck.memory.visible,"左键 commits only a wait; no hidden fragment awarded"):return false
	var elapsed=f.elapsed
	await q.step(34)
	if not q.check(f.elapsed-elapsed>2.9,"public channel compresses the gap"):return false
	var band=radio.band
	await tap(q,band,3)
	if not q.check(not band.watching and not radio.sessions[1].watch and band.dial<=4,"returning to the dial withdraws the vote immediately"):return false
	q.key(KEY_ENTER); q.key(KEY_ENTER,false); await q.step(30)
	if not q.check(band.watching and radio.sessions[1].watch,"Enter consents again"):return false
	await q.capture_endpoint("wait-fast")
	var premature=false
	for i in 1560:
		if f.correction_published: break
		if f.branches.has("broadcast_choice") or f.done.has("wait"): premature=true
		await q.step()
	var seconds=c.model.data.total_time-start
	print("RADIO_WAIT field_seconds=",seconds," correction_offset=",Film.correction_offset(f)," delay=",Film.correction_delay(f))
	# Interaction.tick can close the wait choice on the very publication
	# tick. It must never commit it while a player can still take the hatch.
	if not q.check(not premature and f.branches.get("broadcast_choice","wait")=="wait","the exit remains a choice for the entire silent gap"):return false
	if not q.check(f.correction_published and seconds<24 and Film.correction_offset(f)<.18 and Band.parts(f)==0 and not c.model.has_fact(Band.FACT) and not f.done.has("correction") and radio.receipt(1).correction<.25,"public route reaches the live boundary without inventing evidence or a listening receipt"):return false
	await q.step(6)
	if not await live_record(q):return false
	q.key(KEY_ESCAPE); q.key(KEY_ESCAPE,false); await q.step(5)
	return true

static func play(q) -> bool:
	var c=q.c; var radio=c.five_day.refuge_radio
	var f=c.model.data.five_day; var start=c.model.data.total_time; var when=f.wire_finished_at
	if not q.check(f.done.has_all(["radio","archive","wire"]) and Band.open_line(f) and Band.parts(f)==0,"all broadcasts reviewed before trial, hatch and update still undecided"): return false
	if not q.check(c.handbook.destination()=="pipe" and c.handbook.navigation_destination().title=="蓝牌 · 电池收音机","waiting marker leads to receiver instead of the hatch release"): return false
	if not await show(q): return false
	var band=radio.band
	c.request("five_refuge_radio","pulse","radio:watch")
	await q.step(20)
	if not q.check(not radio.sessions[1].watch and Band.parts(f)==0,"cannot start a time lapse by sending an early watch pulse"): return false
	if not await knob(q): return false
	await tap(q,band,Band.peak(f,0))
	await q.step(11)
	q.key(KEY_ESCAPE); q.key(KEY_ESCAPE,false); await q.step(53)
	if not q.check(not radio.sessions.has(1) and not band.hiss.playing and Band.parts(f)==0,"closing during a partial tune clears the sound, lock and reading session"): return false
	if not await show(q): return false
	band=radio.band
	for i in 3:
		var mark=Band.peak(f,i)
		if i==1:
			# The second peak is approached by keyboard only.
			for j in 50:
				if absi(mark-band.dial)<=1: break
				q.key(KEY_RIGHT); q.key(KEY_RIGHT,false)
				await q.step(1)
		else: await tap(q,band,mark)
		if not q.check(absi(mark-band.dial)<=1,"needle moves from actual pointer/keys for fragment "+str(i+1)): return false
		for j in 118:
			if Band.parts(c.public.five_day)>i: break
			await q.step()
		await q.step(8)
		if not q.check(Band.parts(f)==i+1 and not f.correction_published and not f.branches.has("broadcast_choice"),"stable dial catches only its own fragment "+str(i+1)): return false
		await q.step(34)
		if not q.check(radio.deck.memory.visible and radio.deck.shot==i and radio.deck.clarity>.93,"the sound resolves into its own memory "+str(i+1)):return false
		if not q.check(band.leak.playing and band.leak.stream.get_length()>2. and band.leak.bus=="Voice","the line itself is audible through the dialogue mixer "+str(i+1)): return false
		await q.capture_endpoint("signal-"+str(i+1))
	await q.step(144)
	if not q.check(radio.deck.shot==3 and not radio.deck.ring_pending and radio.deck.developed>=.99,"the cable leads through the floor after the third line"):return false
	await q.capture_endpoint("signal-below")
	if not q.check(band.replay.caption=="重听" and band.watch_button.caption=="加速等待" and band.replay.text.is_empty(),"the two printed keys are visible before choosing a recording"): return false
	if not q.check(band.replay.get_rect().end.x+9<=band.watch_button.position.x,"the replay and acceleration keys are independent targets"): return false
	if not await q.opening_click(band.replay,"play the crossed line from the start"): return false
	if not q.check(band.cursor==0 and band.leak.playing and band.replay.caption=="停止","the exchange and the current parcel number start the review"): return false
	q.key(KEY_T); q.key(KEY_T,false)
	if not q.check(band.cursor==-1 and not band.leak.playing,"T stops only this recording"): return false
	var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	if not q.check(Band.parts(saved.five_day)==3 and saved.evidence.has(Band.FACT) and saved.evidence[Band.FACT].text.contains(str(f.codes.parcel).right(4)) and c.State.FiveDay.valid(saved.five_day),"three lines and this parcel number persist in an ordinary valid save"): return false
	if not await q.opening_click(band.watch_button,"listen through the next time signal"): return false
	if not q.check(band.watching and radio.sessions[1].watch and band.watch_button.caption=="停止加速","real watch button enters the voluntary time lapse"): return false
	await q.step(35)
	q.key(KEY_ESCAPE); q.key(KEY_ESCAPE,false)
	if not q.check(not radio.sessions.has(1) and not c.panel.visible,"Esc cancels host watch before another physics step"): return false
	await q.step(6)
	var paused_at=f.elapsed; var sim_at=c.model.data.total_time
	await q.step(60)
	if not q.check(absf(f.elapsed-paused_at-(c.model.data.total_time-sim_at))<.06 and not f.correction_published and not f.branches.has("broadcast_choice"),"Esc ends time lapse immediately, ordinary clock and exit choice remain"): return false
	if not await show(q): return false
	q.key(KEY_ENTER); q.key(KEY_ENTER,false); await q.step(24)
	if not q.check(radio.band.watching and radio.sessions[1].watch,"keyboard resumes without repeating recovered fragments"): return false
	await q.capture_endpoint("listening")
	for i in 1200:
		if f.correction_published: break
		await q.step()
	var elapsed=c.model.data.total_time-start
	print("SIDEBAND field_seconds=",elapsed," correction_offset=",Film.correction_offset(f)," delay=",Film.correction_delay(f)," receipt=",radio.receipt(1).correction)
	if not q.check(f.correction_published and f.wire_finished_at==when and Film.correction_offset(f)>=0 and Film.correction_offset(f)<.18 and elapsed<28,"voluntary watch reaches the original programme boundary without shortening either broadcast"): return false
	if not q.check(float(radio.receipt(1).correction)<.25 and not f.done.has("correction") and not c.model.has_fact("five_correction"),"a tuned signal cannot acknowledge the correction for the player"): return false
	await q.step(6); await q.process_frame
	if not await live_record(q): return false
	q.key(KEY_ESCAPE); q.key(KEY_ESCAPE,false); await q.step(5)
	return true
