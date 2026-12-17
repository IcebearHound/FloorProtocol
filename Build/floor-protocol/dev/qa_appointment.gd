extends "res://dev/qa_five_day_continuous.gd"
## Original number, address book and door. No fixture reaches through the
## wall or overrides observation time. Shift merely brings the optics closer.
const Receipt=preload("res://scripts/campaign/repair_ticket.gd")
func visitor(task_id: String) -> bool:
	var start=c.public.five_day.event=="D1-01" and task_id=="slip"
	if not start: return await super.visitor(task_id)
	var lens=c.actions.lens
	var sms=Receipt.retained(c.public.five_day)
	if not check(sms==c.public.five_day.codes.repair and Receipt.retained({"messages":[]})=="","resident's serial derives from the delivered message only"): return false
	for i in 120:
		if is_instance_valid(lens.ticket) and lens.ticket.is_visible_in_tree(): break
		await step()
	var order=c.five_day.visitors.repair_label
	if not check(lens.ticket==order and is_instance_valid(order) and order.get_parent().name=="HandsetOLED","actual optical target belongs to the handset"): return false
	if not check(order.get_parent().get_node("WorkOrder/Original").order==sms,"the resident's text and the work order carry the same four digits"): return false
	await step(21)
	if not check(lens.primary==-3 and not c.actions.textbox.facts.visible,"the actual zoom control replaces the second line of instructions"): return false
	await capture_endpoint("serviceman")
	key(KEY_SHIFT); await step(31)
	if not check(lens.visible and lens.zoom and lens.counterfoil==sms,"holding Shift brings the original receipt to the rim"): return false
	await capture_endpoint("check-ticket")
	var passed=await super.visitor(task_id)
	if not passed: return false
	key(KEY_SHIFT,false); await step(29)
	if not check(lens.visible and not lens.zoom and lens.phone,"return to wide view with callback available"): return false
	if not check(lens.primary==-4 and not c.actions.textbox.facts.visible,"phone action lights up instead of printing a duplicate instruction"): return false
	await capture_endpoint("full-porch")
	return true
