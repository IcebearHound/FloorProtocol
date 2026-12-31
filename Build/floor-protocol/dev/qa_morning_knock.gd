extends "res://dev/qa_morning_trace.gd"
## Start at a real wake save, or continue from the preceding intake.
var heard={}

func monitor_knocks():
	for voice in game.sound.spatial_pool:
		var cue=str(voice.get_meta("sfx_key",""))
		if voice.playing and cue in ["room_knock","room_answer","room_extra"]:
			heard[voice.get_meta("sfx_serial")]=cue

func compare_stubs(safe,slot) -> bool:
	var props=safe.service_view
	var original=props.ticket.is_visible_in_tree() and props.serial.text==props.number.text and not props.papers.clipped
	return check(original and slot.paper.is_visible_in_tree(),"the dinner stub in hand and the duplicate in the door are both physical")

func safe07_walk_anchor(label: String,at: Vector3) -> bool:
	if label=="report contradiction" and "--return-counter" in OS.get_cmdline_user_args():
		if not await super.safe07_walk_anchor("check warming pad",Vector3(17.978,0,-16.65)): return false
		if not await walk_line("inspect scale",c.map.to_global(Vector3(19.731,0,-16.65))): return false
		var rail=c.safe07.fittings.ward.pass_rail
		await aim(rail.ghost)
		var warm=c.public.evidence.has("morning_bowl")
		if not check(not c.safe07.serving_bowls[0].visible and rail.ghost.is_visible_in_tree()==warm and not rail.pilots.any(func(n):return n.visible),"the empty scale remembers only the disputed bowl"): return false
		await capture_endpoint("after-heat" if warm else "cold-scale")
		if not await walk_line("past the meal ticket",c.map.to_global(Vector3(17.978,0,-16.65))): return false
	return await super.safe07_walk_anchor(label,at)

func knock_path() -> bool:
	return "--knock" in OS.get_cmdline_user_args()

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	var distant=label=="morning inside door" and "--from-bed" in OS.get_cmdline_user_args()
	if distant:
		var intake=c.safe07; var latch=intake.room_for(int(intake.live_row(p.peer_id).bed))
		# The regular morning checkpoint is saved *after* walking 60 cm from the bed.
		var x=c.map.to_local(c.targets[latch].global_position).x
		if not await super.walk_line("return to bedside",c.map.to_global(Vector3(x,0,-11.543)),false,.02): return false
		await aim(c.targets[latch])
		if not check(c.aim()==latch and intake.hint(latch).contains("敲门") and not c.Reach.accessible(p,c.targets[latch],2.),"both wake options are available before approaching the slot"): return false
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(24)
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
		var frozen=c.model.data.total_time
		await step(70)
		if not check(c.paused and c.model.data.total_time==frozen and not c.public.evidence.has("morning_echo"),"pause freezes the reply mid-rhythm"): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(93)
		if not check(c.public.evidence.has("morning_echo") and not intake.service_view.cuff.visible,"a single knock earns a second beat, not a distant arm overlay"): return false
	if not await super.walk_line(label,to,sprint,precision): return false
	if label not in ["morning inside door","morning hallway"]: return true
	var safe=c.safe07; var door=safe.room_for(int(safe.live_row(p.peer_id).bed))
	if label=="morning hallway":
		if not check(not safe.service_view.ticket.visible and not safe.service_view.cuff.visible,"no floating stubs on the way to breakfast"): return false
		if not check(c.handbook.destination()=="meal" and not safe.hint(door).contains("敲门"),"breakfast guidance replaces the door and 左键 disappears"): return false
		var snapshot=c.public.safe07.knocks.duplicate(true)
		c.request("safe07","knock",door); await step(2)
		return check(c.public.safe07.knocks==snapshot,"a departed visitor cannot be summoned from the corridor")
	await aim(c.targets[door])
	var slot=safe.fittings.slots[door]
	if distant:
		await step(33); await capture_endpoint("one-beat")
		return check(slot.lit==[1,2] and slot.paper.visible and safe.service_view.cuff.visible and not c.crosshair.visible,"walking close brings the band up to the ticket")
	if "--restore-echo" in OS.get_cmdline_user_args():
		await step(30)
		await capture_endpoint("saved-carbon")
		if not compare_stubs(safe,slot): return false
		return check(slot.lit==[3,4] and slot.paper.is_visible_in_tree() and safe.service_view.cuff.visible and not safe.hint(door).contains("敲门") and c.public.evidence.has("morning_echo"),"continued ticket remains physical and does not restart the rhythm")
	if not check(c.aim()==door and safe.hint(door).contains("敲门") and c.handbook.destination()==door,"own door has two genuine options"): return false
	await capture_endpoint("at-door")
	var other=safe.DOORS[1-safe.DOORS.find(door)]
	c.request("safe07","knock",other); await step(2)
	if not check(not c.public.safe07.get("knocks",{}).has(other),"no tapping the remote dormitory"): return false
	if not knock_path():
		if "--cut" in OS.get_cmdline_user_args(): key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(7)
		return true
	physics_frame.connect(monitor_knocks)
	for pause in [17,31,12]:
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false)
		c.request("safe07","knock",door)
		await step(pause)
	var taps=c.public.safe07.knocks[door].taps
	if not check(taps.size()==3 and taps[2]-taps[1]>taps[1]-taps[0]+.1 and slot.lit==[3,0],"only intentional taps illuminate the three amber pilots"): return false
	var answer=safe.Knock.reply(taps)
	while c.public.total_time<answer+.1: await step()
	if not check(slot.lit==[3,1] and not safe.hint(door).contains("敲门"),"answer starts only after silence and owns the latch rhythm"): return false
	c.request("safe07","knock",door)
	while c.public.total_time<answer+taps.back()-taps.front()+.1: await step()
	if not check(slot.lit==[3,3] and not slot.paper.visible and not safe.service_view.ticket.visible and not c.public.evidence.has("morning_echo"),"matched answer does not give the ticket early"): return false
	var room_lamps=safe.fittings.ward
	if not check(room_lamps.bulbs.size()==c.map.get_node("P/Circuit").get_child_count() and room_lamps.resting.size()==2,"room lights run on separate branches of the installed circuit"): return false
	if not check(room_lamps.dimmed.is_empty(),"the player's taps do not trigger the extra beat"): return false
	await capture_endpoint("answered")
	await step(78)
	if not check(slot.lit==[3,4] and slot.paper.is_visible_in_tree() and c.public.evidence.has("morning_echo") and not c.public.evidence.has("morning_list"),"fourth beat prints a duplicate without resolving breakfast"): return false
	if not compare_stubs(safe,slot): return false
	var socket=room_lamps.resting[door]
	if not check(not socket.is_empty() and room_lamps.dimmed.get(door,0.)>.1 and not room_lamps.dimmed.has(other) and socket.all(func(part):return part[0].light_energy<part[1]),"the extra beat drains every lamp in just this room"): return false
	await capture_endpoint("carbon")
	physics_frame.disconnect(monitor_knocks)
	print("AUDIBLE ",heard.values())
	if not check(heard.values()==["room_knock","room_knock","room_knock","room_answer","room_answer","room_answer","room_extra"],"spatial audio pool plays every tap and one unmatched bass response"): return false
	if not check(safe.service_view.cuff.is_visible_in_tree() and not c.crosshair.visible and not game.ui_block,"actual wrist raised in open play without a reticle over the ticket"): return false
	var snapshot=c.public.safe07.duplicate(true)
	var now=float(c.public.total_time)
	if not check(safe.Knock.valid(snapshot,now),"actual timing is serialisable"): return false
	var row=snapshot.knocks[door]
	for damaged in [[],[now+.1],[0,0],[1.,.1],[0.,.2,.4,.6,.8],["bad"],[INF],[NAN]]:
		row.taps=damaged
		if not check(not safe.Knock.valid(snapshot,now),"reject invalid or impossible saving of taps: "+str(damaged)): return false
	row.taps=taps
	row.opened=taps[2]
	if not check(not safe.Knock.valid(snapshot,now),"an interrupted echo cannot own a slip"): return false
	await save_checkpoint("echo")
	return true

func morning_door_swing(door: String):
	await step(48)
	var slot=c.safe07.fittings.slots[door]
	var row=c.public.safe07.knocks[door]
	check(row.opened>=0 and row.slip==knock_path() and not c.safe07.service_view.cuff.visible,"E always opens and lowers the arm")
	check(is_instance_valid(slot.runner)!=knock_path(),"only the interrupted visitor is visible escaping")
	if knock_path():
		var ward=c.safe07.fittings.ward
		for tick in 65:
			if ward.complete.has(door): break
			await step()
		var lamp=ward.resting[door]
		check(ward.complete.has(door) and lamp.all(func(part):return is_equal_approx(part[0].light_energy,part[1]) and part[0].light_color.is_equal_approx(part[2])),"light temperature and intensity both recover once")
	else:
		check(not c.safe07.fittings.ward.dimmed.has(door),"direct exit does not forge a fourth beat")
	await capture_endpoint("visitor")
	await step(27)
