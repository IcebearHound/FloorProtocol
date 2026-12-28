extends "res://dev/qa_carbon_copy.gd"
## Use a genuine D3-05 save at the latch. No rescued or inventory flags set by QA.
func route():
	var days=c.five_day
	var receipt=days.camp.second_handle
	await step(86)
	var hook=receipt.hook
	if not check(receipt.available(c.public) and hook.is_visible_in_tree(),"they both got in; cuff waits inside the gate"): return
	var before=c.public.five_day.done.duplicate()
	var supply=c.public.supplies.duplicate()
	var token=receipt.KEY
	await aim(hook)
	await step(142)
	print("PORTERS from=",p.global_position-c.ORIGIN," hook=",hook.position," layer=",hook.collision_layer," aim=",c.aim()," age=",c.public.five_day.event_seconds)
	await capture_endpoint("winch")
	if p.global_position.distance_to(hook.global_position)>1.48:
		if not await walk_line("deputy",days.approach(token),false,.15): return
	await aim(hook); await step(13)
	print("PORTERS close=",p.global_position-c.ORIGIN," aim=",c.aim()," status=",c.prompt.text)
	await capture_endpoint("guard")
	if not check(c.aim()==token and "护腕" in days.hint(token),"the tag hangs in reach of the actual inside approach"): return
	await press(KEY_E)
	if not check(receipt.collected(c.public) and not hook.visible and hook.collision_layer==0,"E signs out a single guard and removes the world pickup"): return
	if not check(c.public.five_day.done==before and c.public.supplies==supply and not c.failure,"the extra is not a door task or stock"): return
	await press(KEY_J)
	var page=days.carbon.page
	if not check(is_instance_valid(page) and page.has_ticket() and not page.reverse_ticket,"J opens the front of the attached tag"): return
	await capture_endpoint("porters")
	await press(KEY_R)
	if not check(page.reverse_ticket and "你的声音" in page.accessibility_name,"the other side can be read with the keyboard"): return
	await capture_endpoint("print")
	if not await button("reverse"): return
	check(not page.reverse_ticket and "装卸货" in page.accessibility_name,"the tag turns back under the pointer")
	await press(KEY_F)
	check(not page.buttons.has("reverse"),"utility letter unobscured")
	await press(KEY_F)
	await press(KEY_LEFT)
	check(page.has_ticket() and page.buttons.has("reverse"),"the night of the rescue keeps the paper in the archive")
	await press(KEY_J)
	await step(6)
	check(not c.panel.visible and c.public.five_day.done==before,"no notebook input carries through to the machinery")
