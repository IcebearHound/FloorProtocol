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

static func show(q) -> bool:
	q.key(KEY_F); q.key(KEY_F,false); await q.step(6); await q.process_frame; await q.process_frame
	var band=q.c.five_day.refuge_radio.band
	return q.check(q.c.modal_key=="five_refuge_radio" and is_instance_valid(band) and band.is_visible_in_tree() and not q.c.panel_body.get_parent().get_v_scroll_bar().visible,"watch screen opens on the real receiver without scrolling")

static func play(q) -> bool:
	var c=q.c; var radio=c.five_day.refuge_radio
	var f=c.model.data.five_day; var start=c.model.data.total_time; var when=f.wire_finished_at
	if not q.check(f.done.has_all(["radio","archive","wire"]) and Band.open_line(f) and Band.parts(f)==0,"all broadcasts reviewed before trial, hatch and update still undecided"): return false
	if not q.check(c.handbook.destination()=="pipe" and c.handbook.navigation_destination().title=="电池收音机","waiting marker leads to receiver instead of the hatch release"): return false
	if not await show(q): return false
	var band=radio.band
	c.request("five_refuge_radio","pulse","radio:watch")
	await q.step(20)
	if not q.check(not radio.sessions[1].watch and Band.parts(f)==0,"cannot start a time lapse by sending an early watch pulse"): return false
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
		await q.capture_endpoint("signal-"+str(i+1))
	var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	if not q.check(Band.parts(saved.five_day)==3 and saved.evidence.has(Band.FACT) and saved.evidence[Band.FACT].text.contains(str(f.codes.parcel).right(4)) and c.State.FiveDay.valid(saved.five_day),"three lines and this parcel number persist in an ordinary valid save"): return false
	if not await q.opening_click(band.watch_button,"listen through the next time signal"): return false
	if not q.check(band.watching and radio.sessions[1].watch,"real watch button enters the voluntary time lapse"): return false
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
	if not q.check(not radio.band.visible and radio.update_button.visible,"tuner clears and the actual new notice is reachable"): return false
	q.key(KEY_ESCAPE); q.key(KEY_ESCAPE,false); await q.step(5)
	return true
