extends RefCounted
## Called by the walking D3 route on its normal campaign save. No teleport,
## synthetic receipts, injected floor changes or clock skips.
const Visit=preload("res://scripts/campaign/visit_line.gd")
const Till=preload("res://scripts/campaign/counter_service.gd")

static func exclusive(h,key: String) -> bool:
	var c=h.c
	var ward=c.five_day.clinic
	var live=[]
	for id in ward.DESKS:
		if c.targets[id].collision_layer&4: live.append(id)
	var chemist=c.targets.hospital_pharmacy
	var table=c.targets.five_medical_table
	var phone=c.targets.five_medical_phone
	var hospital=c.map.get_node("Buildings/B01")
	return h.check(live==[key] and chemist.collision_layer&4 and Till.available(c.public,"hospital_pharmacy")
		and hospital.to_local(phone.global_position).x< -3. and hospital.to_local(table.global_position).x>5.
		and table.global_position.distance_to(phone.global_position)>8.
		and minf(chemist.global_position.distance_to(table.global_position),chemist.global_position.distance_to(phone.global_position))>4.7,
		"one active work surface, separate open dispensary: "+str(live))

static func tap(h,key: int,ticks: int=4):
	h.key(key); h.key(key,false)
	await h.step(ticks)

static func at_window(h) -> bool:
	var ward=h.c.five_day.clinic
	var panel=ward.extension_view
	if not h.check(is_instance_valid(panel) and panel.key==Visit.NOTE and not panel.slip,"204 first shows the factory bus, not the clue"): return false
	await h.step(26)
	await h.capture_endpoint("factory-bus")
	await tap(h,KEY_ESCAPE)
	if not h.check(not h.game.ui_block and not h.c.public.five_day.done.has("visit_note"),"putting down a photograph cannot read the slip"): return false
	await tap(h,KEY_E)
	panel=ward.extension_view
	if not h.check(is_instance_valid(panel),"can inspect the same physical envelope again"): return false
	await tap(h,KEY_E,28)
	if not h.check(panel.slip and not h.c.public.five_day.done.has("visit_note"),"turning the paper reveals but does not skip the family clue"): return false
	await h.capture_endpoint("carbon-006")
	await tap(h,KEY_E,9)
	return h.check(not h.game.ui_block and h.c.public.evidence.has("five_factory_window") and h.c.public.five_day.done.has("visit_note"),"filed the physical carbon before leaving 204")

static func at_relay(h) -> bool:
	var c=h.c
	var ward=c.five_day.clinic
	var panel=ward.extension_view
	var device=ward.intercom
	if not h.check(is_instance_valid(panel) and panel.key==Visit.KEY and panel.camera.current and c.game.ui_block,"3F uses the mounted family relay"): return false
	if not h.check(is_instance_valid(device.queue) and is_instance_valid(device.photograph) and device.phase==2,"the queue and group photograph are the installed surfaces"): return false
	for i in 3:
		var screen=panel.camera.unproject_position(device.to_global(device.KEYS[i]))
		if not h.check(device.pick(panel.camera,screen)==i and panel.get_viewport_rect().has_point(screen),"separate clickable contact "+str(i)): return false
	await tap(h,KEY_F)
	if not h.check(panel.reading and not panel.commands[0].visible and not panel.commands[2].visible,"F re-reads the carbon without patching"): return false
	await tap(h,KEY_F)
	await tap(h,KEY_E,21)
	await tap(h,KEY_E,3)
	if not h.check(panel.typed.size()==2,"two actual presses set the phrase"): return false
	await tap(h,KEY_A)
	if not h.check(not c.public.five_day.done.has("visit_line"),"no choice during recording"): return false
	for tick in 430:
		if panel.ready_to_patch(): break
		await h.step()
	var trial=c.public.five_day.get("visit_line",{})
	if not h.check(panel.ready_to_patch() and trial.beats.size()==2 and device.played.min()==2 and device.played.max()==3,"one line mirrors both knocks and one adds a third"): return false
	await h.capture_endpoint("both-lines")
	await tap(h,KEY_ESCAPE)
	if not h.check(h.p.camera.current and not h.game.ui_block and not c.public.five_day.done.has("visit_line"),"leaving a completed trial does not choose a line"): return false
	await tap(h,KEY_E,6)
	panel=ward.extension_view
	if not h.check(is_instance_valid(panel) and panel.ready_to_patch() and panel.trial==trial.serial,"returning keeps this household's completed trial"): return false
	var echo=OS.get_environment("FLOOR_PROTOCOL_CLINIC_LINE")=="echo"
	var correct=Visit.original(c.public.five_day)
	await tap(h,KEY_A if (correct==0)!=echo else KEY_D,86)
	if not h.check(c.public.five_day.done.has("visit_line") and c.public.evidence.has("five_visit_line")
		and Visit.result(c.public.five_day)==(Visit.ECHO if echo else Visit.HOME)
		and device.phase==(4 if echo else 3) and is_instance_valid(ward.extension_view),"chosen circuit changes the board and produces one household receipt"): return false
	await h.capture_endpoint("own-voice" if echo else "one-more")
	await tap(h,KEY_E,8)
	return h.check(not h.game.ui_block and h.p.camera.current and not is_instance_valid(ward.extension_view),"return to the same landing and camera")

static func pharmacy(h) -> bool:
	var c=h.c
	var chemist=c.targets.hospital_pharmacy
	var stand=chemist.get_parent().to_global(chemist.get_meta("approach"))
	if not await h.walk_target("dispensary while the nurse waits","hospital_pharmacy",stand): return false
	await h.aim(chemist)
	if not Visit.result(c.public.five_day).is_empty() and not h.check(c.five_day.clinic.fittings.answered,"the routed line reaches the lobby on our return, without a new task"): return false
	if not h.check(c.aim()=="hospital_pharmacy" and c.Reach.accessible(h.p,chemist),"E at the right-hand window belongs to Chen"): return false
	await tap(h,KEY_E,16)
	if not h.check(is_instance_valid(c.counter) and c.panel.visible and "bandage" in c.counter.items and not is_instance_valid(c.five_day.clinic.extension_view),"open the real till, not a telephone, lesson or label"): return false
	await h.capture_endpoint("separate-pharmacy")
	await tap(h,KEY_ESCAPE,8)
	return h.check(not h.game.ui_block and c.public.five_day.event=="D3-02" and not c.public.five_day.done.has("kit"),"browsing never accepts the medical bag")
