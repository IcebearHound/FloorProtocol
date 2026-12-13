extends "res://dev/qa_five_day_continuous.gd"
## From D1-05 (or a D2-01 morning checkpoint) through both couriers.
## Keep the base runner's actual phone call, pickup and camera installations.
func visitor(id: String) -> bool:
	if id=="label" or id=="real_label":
		if id=="real_label":
			if not await walk("door mirror",point("visitor")): return false
			await aim(c.targets.home_door)
			key(KEY_Q); key(KEY_Q,false); await step(3)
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
	return check(c.actions.lens.visible and not c.actions.textbox.choices.scroll.visible,"live lens owns visitor controls: "+id)
