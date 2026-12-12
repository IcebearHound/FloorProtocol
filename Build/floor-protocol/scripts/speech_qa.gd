extends "res://scripts/field_devices_qa.gd"

func text_in(node: Node) -> String:
	var values=[]
	for label in node.find_children("*","Label",true,false): values.append(label.text)
	for label in node.find_children("*","RichTextLabel",true,false): values.append(label.get_parsed_text())
	return "\n".join(values)

func _ready():
	output_dir="res://qa/v088-speech"; DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.3); game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	var s=game.speech
	game.hud.rules_visible=false; game.pointer.focused=true
	for i in range(4):
		game.state.elapsed+=2
		await press(s.QUICK_KEYS[i])
		check(game.state.speech.p1.text==s.QUICK[i] and not s.is_open() and not game.ui_block,"direct phrase key "+str(i))
	var count=game.state.dialogue_log.size()
	await press(KEY_F5,true); check(game.state.dialogue_log.size()==count,"held quick key does not repeat")
	game.state.elapsed+=2; game.ui_block=true; await press(KEY_F5); game.ui_block=false
	check(game.state.dialogue_log.size()==count,"quick speech respects other interface lock")
	p.hidden=true; await press(KEY_F5); p.hidden=false
	check(game.state.dialogue_log.size()==count,"hidden player cannot speak")
	await press(KEY_ENTER)
	check(s.is_open() and is_instance_valid(s.panel) and game.ui_block,"standalone Enter opens local phone")
	check(not game.campaign.enabled and game.campaign.model.data.is_empty(),"standalone phone does not initialize campaign or save")
	check(s.panel.find_children("*","Button",true,false).all(func(b): return b.text not in s.QUICK),"no phrase selection buttons")
	s.entry.text="测试中文输入与草稿"; s.entry.text_changed.emit(s.entry.text)
	await press(KEY_ESCAPE); check(not s.is_open() and not game.ui_block and game.pointer.engaged,"Escape closes phone and resumes control without another click")
	await press(KEY_ENTER); check(s.entry.text=="测试中文输入与草稿","closing preserves unsent draft")
	game.state.elapsed+=2; s.send_after=0; await press(KEY_ENTER); await wait(.15)
	check(game.state.speech.p1.text=="测试中文输入与草稿" and s.draft.is_empty(),"phone input emits authoritative nearby speech")
	check(text_in(s.local_history).contains("测试中文输入与草稿"),"standalone phone refreshes actual sent transcript")
	s.entry.text="不能连发"; s.entry.text_changed.emit(s.entry.text); count=game.state.dialogue_log.size(); s.send()
	check(game.state.dialogue_log.size()==count and s.draft=="不能连发","local send cooldown preserves draft")
	await press(KEY_TAB); check(not s.is_open(),"Tab closes local phone")
	s.open(); game.pointer.lose_focus(); await wait(.15)
	check(not s.is_open() and not game.ui_block,"focus loss closes local phone")
	game.pointer.focused=true; s.open(); p.death_until=game.state.elapsed+5; await wait(.15)
	check(not s.is_open() and not game.ui_block,"death closes local phone"); p.death_until=0
	s.open(); p.captured=true; await wait(.15); check(not s.is_open(),"capture closes local phone"); p.captured=false
	# Exercise the actual campaign phone and its input ordering.
	game.campaign.model.save_path="user://qa-speech-v088.json"; game.start_campaign(); game.set_physics_process(false)
	game.campaign.model.data.stage="facility"; game.campaign.public=game.campaign.model.public_view(); game.campaign.enter_facility()
	p=game.local_player; p.set_physics_process(false); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	game.hud.rules_visible=false; game.pointer.focused=true
	await press(KEY_ENTER); var c=game.campaign
	check(s.is_open() and not is_instance_valid(s.panel) and c.modal_key=="handbook" and c.handbook.page=="messages","campaign Enter uses the full phone Message app")
	check(s.entry.has_focus(),"Enter focuses Message text input")
	s.entry.text="中文输入尚未发送"; s.entry.text_changed.emit(s.entry.text)
	var field=s.entry; var cursor=4; field.caret_column=cursor
	s.emit_line("visitor","来访员工","别急，我正在等你。")
	c.handbook.phone.tick(); await wait(.1)
	check(s.entry==field and field.text=="中文输入尚未发送" and field.caret_column==cursor,"network transcript refresh preserves focused IME field and caret")
	var flashlight=p.flashlight; var item=p.inventory.equipped
	for key in [KEY_B,KEY_R,KEY_F,KEY_F5,KEY_1]: await press(key)
	check(c.handbook.page=="messages" and not game.hud.rules_visible and p.flashlight==flashlight and p.inventory.equipped==item,"typing keys cannot open bags journal evidence or use equipment")
	field.text="手机记录联机现场发言"; field.text_changed.emit(field.text); game.state.elapsed+=2; s.send_after=0
	await press(KEY_ENTER); c.handbook.phone.tick(); await wait(.15)
	check(game.state.speech.p1.text=="手机记录联机现场发言" and text_in(c.panel_body).contains("手机记录联机现场发言"),"phone send appears in authoritative state and refreshed Message history")
	check(game.ui_block and c.panel.visible,"sending preserves phone interface lock")
	c.phone_facility.tick(.1); c.survival.tick(.1); game.hud.notice_until=0; await shot("phone-message")
	await press(KEY_TAB); check(not s.is_open() and not c.panel.visible and not game.ui_block,"Tab closes campaign messages even after input focus changes")
	await press(KEY_ENTER); await press(KEY_F1); check(not s.is_open() and not game.ui_block,"F1 releases focused campaign messaging")
	c.handbook.open("messages"); s.entry.text="保留草稿"; s.entry.text_changed.emit(s.entry.text)
	c.handbook.open("map"); await wait(.1)
	check(not s.is_open() and game.ui_block and c.handbook.page=="map","switching phone app preserves the destination lock")
	c.handbook.open("messages"); check(s.entry.text=="保留草稿","draft survives app navigation")
	game.pointer.lose_focus(); await wait(.1); check(not s.is_open() and not game.ui_block,"focus loss closes full phone Message app")
	game.pointer.focused=true; c.handbook.open("dialogue")
	check(text_in(c.panel_body).contains("手机记录联机现场发言"),"phone dialogue archive contains free speech")
	c.close_panel(); c.facility_story.checkpoint()
	var restored=c.State.new(); restored.load_game(c.model.save_path)
	var snapshot=bytes_to_var(Marshalls.base64_to_raw(restored.data.facility_snapshot))
	check(snapshot.dialogue_log.any(func(line): return line.text=="手机记录联机现场发言"),"free speech persists in actual facility checkpoint")
	pose(Vector3(-3,0,8),game.world.reception_npc.position+Vector3.UP)
	s.emit_line("visitor","来访员工","我记得你的声音。你刚刚来过这里。")
	c.phone_facility.tick(.1); c.survival.tick(.1)
	await wait(.2); await shot("onsite-caption")
	s.open(); game.return_menu(); await wait(.1)
	check(not s.is_open() and not game.ui_block,"menu clears messaging state")
	finish("speech-report")
