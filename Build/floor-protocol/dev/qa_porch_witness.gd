extends "res://dev/qa_five_day_continuous.gd"
## Real morning save at D4-01. Don't infer delivery from the speaker labels:
## watch all three world players while the visitor lens is open.

func route():
	var rules=c.five_day.Rules
	for original in ["拍下后门玻璃边锁扣","查看外部释放机构与旧锁罩","关闭侧边观察缝并确认他们离开"]:
		var row={"speaker":"三人互相作证" if original.begins_with("关闭") else "四处门都要加固","text":original}
		check(rules.procedural_history(row),"legacy activity is not voice: "+original)
		row.kind="dialogue"
		check(not rules.procedural_history(row),"typed speech remains audible: "+original)
	if OS.get_environment("FLOOR_PROTOCOL_ADMIT_VISITORS")=="1":
		await wrong_door()
	else:
		await super.route()

func wrong_door():
	for actor in ["group_0","group_1","group_2"]:
		if not await wait_actor(actor,"waiting"): return
	if not await visitor("ask"): return
	await step(240)
	await exit_dialogue()
	if not await open_door("first"): return
	var low=p.health
	var separate=false
	var nearest=INF
	var spacing=INF
	var members=c.five_day.group_visit.members()
	await capture_endpoint("admit")
	for tick in 2400:
		if c.failure: break
		if p.downed:
			await abandon_downed()
			break
		await step()
		var cue=c.survival.close_call
		if not separate and cue.caption.is_visible_in_tree() and c.icon_hints.is_visible_in_tree() and "关门" in c.prompt.text:
			separate=not cue.caption.get_global_rect().intersects(c.icon_hints.get_global_rect())
			if separate: await capture_endpoint("warning")
		for actor in members:
			var at=c.five_day.actors[actor].global_position
			nearest=minf(nearest,at.distance_to(p.global_position))
			for other in members:
				if actor!=other: spacing=minf(spacing,at.distance_to(c.five_day.actors[other].global_position))
		if p.health<low:
			print("HEALTH ",low," -> ",p.health)
			if low==p.max_health(): await capture_endpoint("approach")
			low=p.health
	if not check(c.failure and p.downed,"holding one's ground fails without scripted damage"): return
	await step(53)
	await capture_endpoint("fail")
	print("PORCH_CLEARANCE camera=",nearest," guests=",spacing)
	check(separate,"the warning and E close-door prompt are readable simultaneously")
	check(spacing>.45,"visitors keep separate silhouettes in the doorway")
	check(nearest>.55,"no visitor walks through the camera on cooldown or after the last contact")
	var lesson=c.panel_body.find_child("PorchLesson",true,false)
	check(is_instance_valid(lesson) and lesson.is_visible_in_tree() and not lesson.called and not lesson.watched,"the restored decision still needs both independent checks")
	await step(55)
	await capture_endpoint("lesson")
	key(KEY_ENTER); key(KEY_ENTER,false)
	await step(25)
	p=game.local_player
	if not await wait_actual_loading(): return
	var f=c.public.five_day
	if not check(c.active and not c.failure and not p.downed and f.event=="D4-01" and f.done.has("ask") and not f.branches.has("visitors") and not c.public.flags.get("home_door_open",false),"Enter restores the morning decision with the door closed"): return
	if not await walk("return to the real door after waking",point("visitor")): return
	await aim(c.targets.home_door)
	await capture_endpoint("again")
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(36)
	dispatched_key(KEY_SHIFT); await step(38)
	await capture_endpoint("revisit")
	check(is_instance_valid(c.actions.lens.register) and c.actions.lens.register.is_visible_in_tree(),"the registrar still has the signed sheet after retry")
	dispatched_key(KEY_SHIFT,false); await exit_dialogue()
	if not await open_door("retry"): return
	await capture_endpoint("ajar")
	for tick in 85:
		if not p.restrained(): break
		await step()
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(7)
	print("FRONT open=",c.public.flags.get("home_door_open",false)," aim=",c.aim()," notice=",c.notice.text)
	if not check(not c.public.five_day.done.has("escape"),"a latch is not instant safety"): return
	for tick in 710:
		if c.failure or c.public.five_day.done.has("escape"): break
		await step()
	await capture_endpoint("shut")
	f=c.public.five_day
	if not check(f.done.has("escape") and not c.public.flags.get("home_door_open",false),"ten seconds behind the real closed leaf elude the assigned pursuer"): return
	if not check(c.five_day.Rules.primary(c.five_day.Rules.tasks(c.public)).id=="slit","shade next instead of the computer"): return
	check(c.five_day.Rules.tasks(c.public,"phone").any(func(task):return task.id=="callback"),"the call is still available to a teammate")

func open_door(take: String) -> bool:
	await aim(c.targets.home_door)
	if not check(c.aim()=="home_door" and "让三人进屋" in c.five_day.hint("home_door"),"E names the people the player would admit"): return false
	await capture_endpoint("answer-"+take)
	var before=p.health
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(23)
	var members=c.five_day.group_visit.members()
	var rows=c.model.data.five_day.world.actors
	if not check(members.size()==3 and c.public.flags.get("home_door_open",false) and members.filter(func(k):return rows[k].has("entry_slot") and rows[k].target==0 and not rows[k].chasing).size()==2,"two visitors head inside without a target"): return false
	if not check(p.impact.left>0 and p.health==before-25 and members.filter(func(k):return rows[k].chasing and int(rows[k].target)==p.peer_id).size()==1,"one opening, one portrait, one pursuer for a lone resident"): return false
	if not check(c.five_day.Rules.primary(c.five_day.Rules.tasks(c.public)).id=="escape" and c.handbook.destination().is_empty(),"no navigation back into the chase"): return false
	return true

func capture_endpoint(tag: String="endpoint"):
	if tag=="closed-observation-slit":
		check(c.handbook.destination().is_empty() and not c.handbook.navigation_destination().get("mobile",false),"no stale marker or phone prompt over the closed shade")
		check(c.five_day.interaction.primary("five_side_window").is_empty(),"no more E after the shade closes")
		check(not "观察缝" in c.notice.text and not "拒绝入户" in c.notice.text,"no duplicate shade or refusal toast")
	await super.capture_endpoint(tag)

func visitor(task_id: String) -> bool:
	if not await walk("door mirror",point("visitor")): return false
	await aim(c.targets.home_door)
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(23)
	await capture_endpoint(task_id+"-start")
	var neighbor_first=task_id=="ask" and OS.get_environment("FLOOR_PROTOCOL_ADMIT_VISITORS")=="1"
	if neighbor_first:
		dispatched_key(KEY_2); dispatched_key(KEY_2,false); await step(3)
	elif not await super.visitor(task_id): return false
	if task_id=="reject":
		await step(39)
		var clerk=c.five_day.actors.group_1.get_meta("group_props")
		var frozen=clerk.scribble
		await step(10)
		check(frozen==clerk.scribble and clerk.reaction>.85,"the clerk really stops writing when refused")
		await capture_endpoint("pen-stopped")
		return true
	var expected=["group_2","group_0","group_1"] if neighbor_first else ["group_0","group_2","group_1"]
	var heard=[]
	for tick in 600:
		await step(3)
		var audio=c.dialogue_audio
		var entry=audio.current
		var key_name=str(entry.get("source_key",""))
		if not key_name.begins_with("group_") or key_name in heard: continue
		var voice=audio.current_voice
		if not is_instance_valid(voice) or not voice.active or not voice.player.playing: continue
		if not check(key_name==expected[heard.size()],"only the addressed visitor answers"): return false
		var body=c.five_day.actors[key_name]
		heard.append(key_name)
		await step(37)
		var grip=body.get_meta("group_props")
		var clip=preload("res://scripts/dialogue/qwen_voice.gd").lookup(entry.speaker,entry.text)
		print("SPEAK ",key_name," ",entry.text," wrist=",grip.hand_error," lift=",grip.lift)
		if not check(voice.positional and voice.player.playing and voice.player.stream.resource_path==voice.DIRECTORY+clip.file and voice.player.global_position.distance_to(body.global_position+Vector3.UP*1.5)<.5,"voice at the actual visitor: "+key_name): return false
		if not check(grip.on_porch and grip.talking>.8 and grip.hand_error<.012,"posing the speaker's original arms: "+key_name): return false
		await capture_endpoint(key_name)
		if key_name=="group_2":
			dispatched_key(KEY_SHIFT); await step(37)
			if not check(c.actions.camera.current and c.actions.camera.fov<60 and c.actions.lens.register.is_visible_in_tree(),"Shift sees the real signed sheet in the peephole"): return false
			await capture_endpoint("register")
			dispatched_key(KEY_SHIFT,false)
		if heard.size()==3: break
		for frame in 900:
			if not audio.door_busy(): break
			await step()
		await step(12)
		var menu=c.actions.textbox.choices
		var question=menu.rows[0]
		if not check(not audio.door_busy() and c.actions.lens.phone and menu.rows.size()==4-heard.size(),"silence until another question; callback is independent"): return false
		if not check(("打个电话" in question.text)==(heard.size()==2),"only mentioning the telephone cues the registrar"): return false
		var before=int(c.public.dialogue_serial)
		dispatched_key(KEY_1); dispatched_key(KEY_1,false); await step(4)
		var log=c.public.dialogue_log
		if not check(int(c.public.dialogue_serial)==before+2 and log[-2].text==question.text and log[-2].voice_source=="player" and log[-1].source_key==expected[heard.size()],"a new question produces exactly one answer"): return false
		if not check(not c.public.five_day.done.has("callback") and not c.public.five_day.done.has("camera") and not c.model.flag("home_door_open"),"mentioning a call does not dial, certify or admit"): return false
	return check(heard==expected,"three separate speakers, each prompted by the resident")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id!="camera": return true
	if not await phone_app("记录与核验"): return false
	if c.handbook.phone.apps.records_tab!="线索对照":
		if not await actual_button("线索对照"): return false
		await step(8)
	var desk=c.panel_body.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(desk) and desk.selected=="fact:five_group_camera","morning camera record in the phone"): return false
	if not check(desk.book.quotes.has("five_group_callback") and desk.book.quotes.has("five_group_camera"),"both the independent call and the footage have their own quote"): return false
	if not await actual_button("找到原话"): return false
	await step(8)
	desk=c.panel_body.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(desk) and desk.fixed=="fact:five_group_camera" and desk.book.rows[desk.selected].entry.source_key=="group_2","the still stays beside the witness, not the other speakers"): return false
	dispatched_key(KEY_R); dispatched_key(KEY_R,false); await step(40)
	if not check(desk.voice.active and desk.voice.player.playing,"the neighbor's tape can be heard a second time"): return false
	await capture_endpoint("quote")
	key(KEY_TAB); key(KEY_TAB,false); await step(6)
	return check(not c.game.ui_block,"leaving the desk releases the door")

func aim(target: Node3D):
	await super.aim(target)
	if target==c.targets.five_side_window:
		await step(10)
		await capture_endpoint("aperture")
