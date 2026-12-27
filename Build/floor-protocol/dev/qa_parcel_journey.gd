extends "res://dev/qa_five_day_continuous.gd"
## Start from a normal D1-02 save, before reading the SMS. Exercise both
## real counter targets and a dropped handoff using the original input path.
var collect_at_box=false
func aim(target: Node3D):
	await super.aim(c.five_day.parcel if collect_at_box and target==c.targets.parcel_desk else target)

func read_aunt_sms() -> bool:
	if not await super.read_aunt_sms(): return false
	var inbox=c.services.notifications
	var sender="npc:张阿姨 · 通讯录"
	if not check(inbox.toast_sender!=sender or inbox.toast_fading,"reading a thread withdraws its own banner"):return false
	if not check(inbox.toast_sender!="fact:five_aunt_sms" and not inbox.pending.any(func(row):return row[4]=="fact:five_aunt_sms"),"no duplicate evidence toast above the SMS"):return false
	return check(not inbox.pending.any(func(row):return row[4]==sender),"read SMS cannot reappear in the toast queue")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var w=c.five_day
	if c.public.five_day.event!="D1-02": return await super.physical(task_id,move_to_station)
	if task_id=="parcel":
		if not await walk("parcel_desk",point("parcel_desk")): return false
		var box=w.parcel
		if not check(is_instance_valid(box) and box.visible and box.has_node("AuntWaybill"),"101 slip is on counter before collection"): return false
		await aim(c.targets.parcel_desk)
		if not check(c.aim()=="parcel_desk" and not w.physical_sources.has("D1-02/parcel/parcel"),"one carton and an unobstructed collection sheet"): return false
		var terminal=c.map.get_node_or_null("Dispatch/Counter/Readout")
		if not check(is_instance_valid(terminal) and terminal.text==c.public.five_day.codes.parcel,"counter confirms today's actual SMS digits"): return false
		p.pitch=.07; await step(5)
		await capture_endpoint("branch")
		await aim(c.targets.parcel_desk)
		await capture_endpoint("desk")
		await aim(box)
		var items=preload("res://scripts/campaign/physical_items.gd")
		if not check(c.aim()=="parcel_desk" and items.aimed(p,c.targets.parcel_desk,4.6),"looking at the box also passes the host ray check"):return false
		await capture_endpoint("stub")
		collect_at_box=true
		var taken=await super.physical(task_id,false)
		collect_at_box=false
		if not taken:return false
		if not check(terminal.text.is_empty() and not is_instance_valid(w.counter_box),"no phantom pickup left on the scale"):return false
		p.pitch=-.14; await step(12)
		var e=p.equipment
		await capture_endpoint("grip")
		if not check(box==w.parcel and e.push.active and e.push.targets.size()==2,"both hands take the same parcel"): return false
		if not check(e.push.error<.036,"hand targets fit authored skeleton"): return false
		key(KEY_G); key(KEY_G,false); await step(22)
		await aim(w.moving_parcel); await step(4)
		await capture_endpoint("dropped")
		if not check(c.aim()=="five_cargo" and box.visible and not w.carrying(c.public,p.peer_id) and not c.handbook.quickbar.text.contains("放下包裹"),"G releases one sealed box at the real pickup area"): return false
		key(KEY_E); key(KEY_E,false); await step(40)
		if not check(w.carrying(c.public,p.peer_id) and box==w.parcel and box.visible and p.inventory.equipped=="parcel","E recovers the same object"): return false
		return true
	if task_id=="pressure":
		if not await walk("aunt_junction",point("aunt_junction")):return false
		p.pitch=0.; await step(6)
		var footer=c.handbook.quickbar.get_meta("action_footer_cues",[])
		if not check(footer.any(func(row):return row.id==&"drop" and row.key=="G") and "放下包裹" not in c.prompt.text,"G is in the equipment bar, not over the label"):return false
		await capture_endpoint("entrance")
		p.pitch=-.53; await step(8)
		await capture_endpoint("enamel")
		return await super.physical(task_id,false)
	var ok=await super.physical(task_id,move_to_station)
	if ok and task_id=="store":
		await step(38)
		await capture_endpoint("table")
		if not check(w.parcel.visible and w.parcel.position.distance_to(w.station_target("parcel_shelf").global_position-c.ORIGIN)<.002,"same closed box rests on the table"): return false
	return ok
