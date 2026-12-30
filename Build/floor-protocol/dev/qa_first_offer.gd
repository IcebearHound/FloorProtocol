extends "res://dev/qa_five_day_continuous.gd"
## The same unscripted route as the ordinary invitation probe, except we
## try the contact number immediately, before seeing anyone at the corner.
func route():
	if not check(c.public.five_day.event=="D1-02","offer starts with repair save"): return
	if not await phone("sms"): return
	if not await physical("parcel"): return
	var meeting=c.five_day.invitation
	var hint=c.actions.observation_hint
	await step(28)
	if not check(not meeting.greeted and c.goal_text()=="抱着包裹走到回家路口","no invitation before the turn"): return
	await capture_endpoint("parcel-road")
	if not await phone("private_call"): return
	if not check(not meeting.greeted and c.goal_text()=="抱着包裹走到回家路口","the call does not reveal who might be ahead"): return
	if not check(not hint.visible and hint.heard.is_empty(),"no hint or chime for the unseen woman"): return
	await step(36)
	key(KEY_G); key(KEY_G,false); await step(24)
	if not check(c.goal_text()=="捡起 101 的包裹" and c.handbook.unscoped_destination()=="five_cargo","set-down before the invitation re-pins the real parcel"): return
	await aim(c.targets.five_cargo)
	if not check(c.aim()=="five_cargo","can take the dropped parcel without a menu"): return
	await capture_endpoint("recover-parcel")
	key(KEY_E); key(KEY_E,false); await step(28)
	if not check(c.five_day.carrying(c.public,p.peer_id) and not meeting.greeted,"same box picked up"): return
	if not await walk_target("aunt_junction","five_aunt",point("aunt_junction")): return
	await aim(c.targets.five_aunt)
	await step(53)
	await capture_endpoint("red-cord")
	if not check(meeting.greeted and c.goal_text()=="她不是说不回来吗？","question arrives with the woman, not the carton"): return
	if not check(hint.heard.has("flower"),"the first sighting points out the lapel even after an early call"): return
	var hold=meeting.welcome
	if not check(is_instance_valid(hold) and hold.rung and hold.reach>.83 and hold.pendant.is_visible_in_tree(),"pressed sleeve, two raised hands, audible keys"): return
	# Modifier poses are restored after the last skeleton_updated signal.
	# Measure the frame consumed by Skin, not the idle clip on the next tick.
	var last={}
	var observe=func():
		for side in hold.chains:
			var arm=hold.chains[side]
			last[side]=[hold.world_pose(arm.hand).origin,hold.world_pose(arm.arm).origin]
	hold.rig.skeleton_updated.connect(observe)
	await step(8)
	hold.rig.skeleton_updated.disconnect(observe)
	if not check(last.size()==2,"both offered hands were skinned"): return
	for side in hold.chains:
		var wrist=last[side][0]
		var shoulder=last[side][1]
		var front=hold.actor.global_basis.z.normalized()
		print("WRIST ",side," ",wrist," from shoulder ",wrist-shoulder," forward ",front)
		if not check((wrist-shoulder).dot(front)>.2 and (wrist-shoulder).dot((p.global_position-hold.actor.global_position).normalized())>.12,"reaches towards parcel with "+side+" arm"): return
	await super.route()
