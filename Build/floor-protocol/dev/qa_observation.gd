extends "res://dev/qa_clinic_shift.gd"
## Follow the regular clinic run. At the switch, spend time on the lines
## that do not count, look back at the film, then actually call observation.

func stroke(code: int):
	key(code); key(code,false)

func contact(panel,number: int) -> bool:
	var at=panel.camera.unproject_position(panel.phone.button_at(number))
	if not check(panel.phone.pick(panel.camera,at)==number and root.get_visible_rect().has_point(at),"real brass contact "+str(number)): return false
	var before=game.is_processing_input()
	game.set_process_input(true)
	var motion=InputEventMouseMotion.new()
	motion.position=at; motion.global_position=at
	root.push_input(motion,true)
	mouse(root,at,true)
	mouse(root,at,false)
	game.set_process_input(before)
	return check(panel.number==number and panel.status=="down","click pressed the requested key "+str(number))

func ward_select() -> bool:
	var ward=c.five_day.clinic
	var panel=ward.extension_view
	var printed=ward.printed
	var handset=ward.phone
	var state=c.public.five_day
	if not check(not printed.watching and handset.state=="calling" and panel.camera.current,"ring without a preselected answer"): return false
	if not check(handset.original.layers==0 and handset.original.is_inside_tree(),"new casing uses original telephone position"): return false
	stroke(KEY_F)
	await step(8)
	if not check(panel.raised and panel.camera.is_position_in_frustum(printed.global_position) and not printed.watching,"look up before taking a line"): return false
	await capture_endpoint("glass-before")
	stroke(KEY_6); await step(4)
	if not check(not state.done.has("extension") and panel.number==0,"do not dial through a view of the wall"): return false
	stroke(KEY_F); await step(5)
	stroke(KEY_ESCAPE)
	await step(8)
	if not check(not game.ui_block and p.camera.current and not is_instance_valid(ward.extension_view) and not state.done.has("extension"),"closing the inspection cannot call the nurse"): return false
	await aim(printed)
	await capture_endpoint("before-reflection")
	await aim(c.targets.five_medical_phone)
	if not check(c.aim()=="five_medical_phone","can line up with the telephone again"): return false
	stroke(KEY_E)
	await step(24)
	panel=ward.extension_view
	if not check(is_instance_valid(panel),"can inspect again"): return false
	for n in [4,5]:
		stroke(KEY_4 if n==4 else KEY_KP_5)
		for frame in 65:
			if handset.state=="answer": break
			await step()
		if not check(handset.state=="answer" and panel.number==n and not c.public.five_day.done.has("extension"),"engaged line leaves task open: 0"+str(n)): return false
	if not await contact(panel,7): return false
	var seated=false
	for i in 60:
		if panel.hand.model.visible and panel.elapsed>.103 and panel.status=="down":
			var tip=panel.hand.model.to_global(panel.hand.PAD)
			var error=tip.distance_to(handset.button_at(7))
			if not check(error<.004,"finger seats on the moving contact to within 4 mm: "+str(error)): return false
			await capture_endpoint("press-07")
			seated=true
			break
		await step()
	if not check(seated,"index pressed line 07"): return false
	for i in 140:
		if panel.voice.player.playing: break
		await step()
	if not check(panel.voice.player.playing and panel.caption==heard.clinic_echo.text and not c.public.five_day.done.has("extension"),"07 returns the exact question from the corridor, not a receipt"): return false
	if not check(printed.watching and not panel.camera.is_position_in_frustum(printed.to_global(printed.CENTRE)),"only the reflection turned, while the glass was out of sight"): return false
	await capture_endpoint("unlisted")
	stroke(KEY_F); await step(6)
	if not check(panel.raised and panel.voice.player.playing and printed.watching,"the question continues while looking back at the glass"): return false
	await capture_endpoint("glass-after")
	stroke(KEY_Q); await step(9)
	if not check(p.camera.current and not game.ui_block and not is_instance_valid(panel) and not c.public.five_day.done.has("extension"),"leaving during 07 does not count as 06"): return false
	await aim(printed)
	await capture_endpoint("after-reflection")
	await aim(c.targets.five_medical_phone)
	stroke(KEY_E)
	await step(20)
	panel=ward.extension_view
	if not check(is_instance_valid(panel),"the desk still works after 07"): return false
	if not await contact(panel,6): return false
	for i in 90:
		if not is_instance_valid(ward.extension_view) and c.public.five_day.done.has("extension"): break
		await step()
	print("WARD_CONFIRM camera=",p.camera.current," blocked=",game.ui_block," extension=",c.public.five_day.done.has("extension")," state=",handset.state)
	return check(p.camera.current and not game.ui_block and c.public.five_day.done.has("extension") and handset.state=="done","only 06 confirms the family location and returns control")
