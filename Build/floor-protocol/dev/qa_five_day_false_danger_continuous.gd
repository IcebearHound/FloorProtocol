extends "res://dev/qa_five_day_false_return_continuous.gd"
func inspect_guidance():
	# Exercise only the pure instruction reader with copies of the actual
	# snapshot. The live state, team identities and gate stay untouched.
	var view={"five_day":c.public.five_day.duplicate(true)}
	view.five_day.done.erase("inspect")
	var platform=view.five_day.world.false_platform
	if not check(c.State.FiveDay.instruction(view,[],1).contains("栅栏落下"),"sealed before inspecting still takes priority over retreat guidance"): return
	platform.group=false; platform.gate=0.
	var danger=platform.danger.values()[0]
	danger.phase="warning"; danger.elapsed=1.
	check(c.State.FiveDay.instruction(view,[],1).contains("退回白线外") and not c.State.FiveDay.instruction(view,[],2).contains("退回白线外"),"only the player inside an open gate gets the retreat call")

func finish_platform():
	var token=c.member_tokens[1]
	if not await walk_line("actual crossing of false-platform inner line",c.ORIGIN+Vector3(29,c.five_day.false_platform.FLOOR+.025,-74)): return
	if not check(c.public.five_day.world.false_platform.group,"solo physical crossing starts whole-team danger"): return
	var a=c.five_day.false_platform
	var cues=a.cues
	if not check(cues.shut and cues.impact.playing and not cues.chain.playing and a.gate.collision_layer!=0 and a.gate.position.y-a.FLOOR<.025,"metal slam comes only from the fully closed physical gate"): return
	if not check(cues.impact.global_position.distance_to(a.gate.global_position)<.3 and cues.impact.bus=="SFX","the falling grille lands at floor level"): return
	if not check(c.goal_text().contains("栅栏落下") and c.handbook.destination().is_empty(),"no retreat instruction or map pointer through a sealed gate"): return
	check(c.notice_kind!=a.LINE_NOTICE and not c.notice.text.contains("最后一个人越过白线"),"warning has cleared by the moment of impact")
	inspect_guidance()
	var queue=c.public.five_day.world.false_platform.crowd
	var running=0
	for i in queue.size():
		if queue[i].moving and a.crowd[i].avatar.locomotion=="run": running+=1
	if not check(running>0 and running==queue.filter(func(row): return row.moving).size(),"every moving queue row presents a running gait"): return
	print("PLATFORM_DROP peer=",p.peer_id," runners=",running," gate=",a.gate.position," speaker=",cues.impact.position," seconds=",cues.impact.stream.get_length())
	p.yaw=-PI*.5; p.pitch=0; await step(7)
	check(a.crowd.any(func(actor): return is_instance_valid(actor.avatar.animation) and actor.avatar.animation.current_animation=="motion/run" and not actor.avatar.animation_sleeping),"visible pursuer plays the running clip, not just the state flag")
	if not check(c.instrument.mode=="sealed" and c.handbook.navigation_destination().get("sealed",false) and not c.instrument.needle.visible,"sealed grille replaces the phone prompt and route needle"): return
	await capture_endpoint("platform-rush")
	p.yaw=PI*.5; await step(3)
	await capture_endpoint("platform-gate")
	p.yaw=-PI*.5; await step(3)
	var raised=false; var reached=false; var captured=false
	for i in 900:
		if c.failure or p.downed: break
		if a.crowd.any(func(actor): return actor.avatar.action=="windup"): raised=true
		if raised and not captured and a.state().danger[token].elapsed>=1.46:
			captured=true
			print("PLATFORM_ARMS gap=",a.crowd[0].global_position.distance_to(p.global_position)," elapsed=",a.state().danger[token].elapsed)
			await capture_endpoint("platform-reach")
		if not reached and a.crowd.any(func(actor): return actor.avatar.action=="attack"): reached=true
		await step()
	if not check(raised and captured and reached and cues.next_step>0,"real moving pursuers step, raise their arms and strike before contact failure"): return
	if not check(not c.failure and p.downed and p.rescue_left>118.,"even the last victim receives the rescue window"): return
	await abandon_downed()
	if not check(c.failure and p.fully_dead() and c.public.five_day.failure=="false_platform","real sealed pursuit ends with checkpoint failure"): return
	await step(60); await capture_endpoint("platform-loss")
	var retry=c.panel.find_children("*","Button",true,false).filter(func(button):
		return button.get_script()==preload("res://scripts/field_key.gd") and button.legend=="Enter" and button.is_visible_in_tree() and not button.disabled and button.size.x>0 and button.size.y>0)
	if not check(c.modal_key=="failure" and retry.size()==1,"checkpoint offers one visible, enabled Enter key"): return
	key(KEY_ENTER); key(KEY_ENTER,false)
	await step(180); p=game.local_player
	if not check(not c.failure and not p.downed and c.member_tokens[1]==token and c.Layout.in_bathroom(c,p.position),"actual Enter restores same living identity in refuge"): return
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
