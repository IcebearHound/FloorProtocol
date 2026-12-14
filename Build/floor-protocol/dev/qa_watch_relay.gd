extends "res://dev/qa_bedside_relay.gd"
## Resume the actual D5-07 pause save between withdrawing and consenting
## again (FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS=rest). Join a second client.
func treated_save(): return true

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(24)
	var watch=c.five_day.medical_care.rest
	if not check(care_state().comfort and not care_state().rotation.active,"saved scene still needs consent"): return
	if not await join_at("together"): return
	await point_at(c.five_day.station_target("bath"))
	report("wall")
	if c.aim()!="bath":
		if not await walk_line("approach the watch",point("bath")): return
		await point_at(c.five_day.station_target("bath"))
		report("closer")
	if not check(c.aim()=="bath","real wall ray"): return
	if not await join_at("at-wall"): return
	if host: await take()
	if not await wait_for(func():return care_state().rotation.members.values().any(func(m):return m.ready),"first consent",7.): return
	if not check(not watch.sleeping() and not watch.overlay.visible and not care_state().rotation.active,"first player cannot consent for the other"): return
	if not await join_at("one-ready"): return
	if not host: await take()
	if not await wait_for(func():return watch.overlay.visible and watch.threshold.visible and care_state().rotation.elapsed>.6,"both see the door light",10.): return
	if not check(watch.sleeping()==host and c.ui.visible!=host and not c.objective_hud.visible,"patient rests first; guest keeps control"): return
	if host: key(KEY_F)
	else: await point_at(c.targets.bath_door)
	await step(24)
	await shot("first")
	if host:
		var saw_gap=watch.display.peeking and not p.lamp.visible
		key(KEY_F,false)
		if not check(saw_gap and not c.panel.visible,"injured player peeks without a panel"): return
	if not await wait_for(func():return float(care_state().rotation.elapsed)>4.25,"watch changes on the shared clock",8.): return
	if not check(watch.sleeping()!=host and c.ui.visible==host and watch.threshold.last>=4.,"second watch swaps HUD and seat without restarting footsteps"): return
	if not host: key(KEY_F)
	else: await point_at(c.targets.bath_door)
	await step(23)
	await shot("second")
	if not host: key(KEY_F,false)
	if not await wait_for(func():return c.public.five_day.event=="E-01","shared dawn",8.): return
	await step(8)
	check(not watch.overlay.visible and not watch.threshold.visible and not watch.sleeping() and c.ui.visible and p.camera.position.y>1.4,"both restore the standing view")
	await join_at("dawn")
