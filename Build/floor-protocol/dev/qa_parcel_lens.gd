extends "res://dev/qa_five_day_continuous.gd"
## From D1-05 (or a D2-01 morning checkpoint) through both couriers.
## Keep the base runner's actual phone call, pickup and camera installations.
var looking_at_parcel=false
var inspected_carton=false

func aim(target: Node3D):
	await super.aim(target)
	if not looking_at_parcel or inspected_carton or target!=c.targets.five_delivered_parcel: return
	var doorstep=c.five_day.visitors
	var one=doorstep.delivery.is_visible_in_tree() and not (is_instance_valid(c.five_day.delivery.parcel) and c.five_day.delivery.parcel.is_visible_in_tree())
	for loose in c.five_day.physical_sources.values():
		if is_instance_valid(loose) and loose.is_visible_in_tree(): one=false
	if not check(one and doorstep.delivery_label.text==c.public.five_day.codes.order,"one sealed consignment at the door, no loose replacement pane"): return
	await capture_endpoint("doorstep")
	inspected_carton=true

func physical(task_id: String,move_to_station: bool=true) -> bool:
	looking_at_parcel=task_id=="receive"
	var ok=await super.physical(task_id,move_to_station)
	looking_at_parcel=false
	if not ok or task_id!="receive": return ok
	await step(4)
	var visitor_box=c.five_day.visitors.delivery
	if not check(inspected_carton and not visitor_box.visible and c.targets.five_delivered_parcel.collision_layer==0,"parcel and action leave together"): return false
	var inventory=preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id)
	return check(int(inventory.get("replacement_glass",0))==int(c.public.five_day.order.get("glass",false)),"no separate pick-up for the sealed glass")

func visitor(id: String) -> bool:
	if id=="label" or id=="real_label":
		if id=="real_label":
			if not await walk("door mirror",point("visitor")): return false
			await aim(c.targets.home_door)
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
		await step(8)
		var lens=c.actions.lens
		var view=c.actions.camera
		var slip=lens.ticket
		if not check(is_instance_valid(slip) and slip.has_meta("paper_waybill"),"real printed waybill: "+id): return false
		for pass_id in ["wide","near"]:
			if pass_id=="near": key(KEY_SHIFT)
			# Hold the view at the normal and magnified stops, including the lens animation.
			for i in 30: await process_frame
			var center=view.unproject_position(slip.global_position)/root.get_visible_rect().size
			print("PROJECTION ",id,"/",pass_id," ",center," facing ",slip.global_basis.z.normalized().dot((view.global_position-slip.global_position).normalized())," delta ",slip.global_position-view.global_position," fov ",view.fov)
			await capture_endpoint(id+"-"+pass_id)
			if not check(center.y<.68 and center.y>.12 and absf(center.x-.5)<.17,"label inside the glass above the subtitle: "+pass_id): return false
			if pass_id=="near":
				if not check(view.fov<55 and center.y<.55 and slip.text==("速冻披萨" if id=="label" else c.public.five_day.codes.order),"zoom reads the original clue"): return false
				key(KEY_SHIFT,false)
	if not await super.visitor(id): return false
	if id=="label":
		var reply=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D2-01/carton"][0][1]
		if not check(not c.public.dialogue_log.any(func(row): return row.text==reply),"merely reading the label does not ask about the box"): return false
		for frame in 900:
			if not c.dialogue_audio.door_busy(): break
			await step()
		await step(3)
		var picker=c.actions.textbox.choices
		if not check(picker.rows.size()==2 and picker.rows[0].text.contains("披萨") and c.actions.lens.phone,"ask about the pizza or call the station directly"): return false
		key(KEY_1); key(KEY_1,false); await step(4)
		var log=c.public.dialogue_log
		if not check(log[-2].get("voice_source")=="player" and log[-1].text==reply and not c.public.five_day.done.has("station"),"the borrowed-box excuse follows the question, never certifies delivery"): return false
	return check(c.actions.lens.visible and not c.actions.textbox.choices.scroll.visible,"live lens owns visitor controls: "+id)
