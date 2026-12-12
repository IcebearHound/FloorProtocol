extends "res://dev/qa_five_day_false_return_continuous.gd"
func finish_platform():
	var token=c.member_tokens[1]
	if not await walk_line("actual crossing of false-platform inner line",c.ORIGIN+Vector3(29,c.five_day.false_platform.FLOOR+.025,-74)): return
	if not check(c.public.five_day.world.false_platform.group,"solo physical crossing starts whole-team danger"): return
	for i in 900:
		if c.failure: break
		await step()
	if not check(c.failure and p.downed and c.public.five_day.failure=="false_platform","real sealed pursuit ends with checkpoint failure"): return
	if not await actual_button("从本阶段检查点恢复"): return
	await step(180); p=game.local_player
	if not check(not c.failure and not p.downed and c.member_tokens[1]==token and c.Layout.in_bathroom(c,p.position),"actual failure button restores same living identity in refuge"): return
	if not check(not c.public.five_day.world.false_platform.opened and c.public.five_day.world.false_platform.danger.is_empty(),"actual checkpoint recovery clears false-platform danger"): return
	if not await refuge_drink(): return
	for device in ["wire","archive","radio"]:
		if not c.public.five_day.done.has(device) and not await refuge_device(device): return
	for i in 8000:
		if c.public.five_day.correction_published: break
		await step()
	if not c.public.five_day.done.has("wait") and not await physical("wait"): return
	if not await refuge_device("correction"): return
	check(c.public.five_day.event=="D5-06","actual dangerous branch recovery permits normal continuation")
