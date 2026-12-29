extends "res://dev/qa_five_day_continuous.gd"
## Restore an actual downed save through its real failure button. The source
## inventory, health and task snapshot are never patched by this harness.
func route():
	# A previous harness left the bedroom before activating the fixed alarm.
	# Let the actual chasing actor resolve that exposed save normally.
	if c.public.five_day.event=="D4-04" and not c.five_day.lure.bedroom(1):
		for i in 1800:
			if p.downed or c.failure: break
			await step()
		if not check(p.downed or c.failure,"actual exposed night save reaches normal pursuit failure"): return
	if p.downed:
		var token=c.member_tokens[1]
		await abandon_downed()
		if not check(c.failure and c.modal_key=="failure","actual all-down save offers normal checkpoint recovery"): return
		if not await actual_button("从本阶段检查点恢复"): return
		await step(180); p=game.local_player
		if not check(not p.downed and not c.failure and c.member_tokens[1]==token,"actual checkpoint recovery restores playable original identity"): return
	await super.route()
