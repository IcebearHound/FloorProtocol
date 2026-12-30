extends "res://scripts/field_devices_qa.gd"

# Offscreen sessions never capture the user's desktop.
class LocalPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return focused
	func refresh(): pass

func text_in(node: Node) -> String:
	var values=[]
	for label in node.find_children("*","Label",true,false): values.append(label.text)
	for label in node.find_children("*","RichTextLabel",true,false): values.append(label.get_parsed_text())
	return "\n".join(values)

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	else: output_dir="user://qa-speech"
	DirAccess.make_dir_recursive_absolute(output_dir)
	while not game.can_process(): await get_tree().process_frame
	game.start_solo(); game.set_physics_process(false)
	game.pointer=LocalPointer.new(); game.pointer.game=game
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	await get_tree().process_frame
	var s=game.speech
	game.hud.rules_visible=false; game.pointer.focused=true
	for i in range(4):
		game.state.elapsed+=2
		await press(s.QUICK_KEYS[i])
		check(game.state.speech.get("p1",{}).get("text","")==s.FLOOR_QUOTES[i] and not s.is_open() and not game.ui_block,"direct phrase key "+str(i))
	if failed>0: finish("speech-report"); return
	var count=game.state.dialogue_log.size()
	await press(KEY_F5,true); check(game.state.dialogue_log.size()==count,"held quick key does not repeat")
	game.state.elapsed+=2; game.ui_block=true; await press(KEY_F5); game.ui_block=false
	check(game.state.dialogue_log.size()==count,"quick speech respects other interface lock")
	p.hidden=true; await press(KEY_F5); p.hidden=false
	check(game.state.dialogue_log.size()==count,"hidden player cannot speak")
	await press(KEY_ENTER)
	check(s.is_open() and is_instance_valid(s.panel) and game.ui_block,"standalone Enter opens nearby speech")
	check(not game.campaign.enabled and game.campaign.model.data.is_empty(),"standalone phone does not initialize campaign or save")
	check(s.quotes.visible and not s.transcript_view.visible and s.quotes.get_child_count()==4,"quick speech occupies one compact strip, history is opt-in")
	await shot("nearby")
	check(s.panel.position.y>=420 and s.panel.get_rect().end.y<=864,"input stays below the sight line",s.panel.get_rect())
	s.send_after=0
	s.quotes.get_child(2).pressed.emit()
	check(not s.is_open() and game.state.speech.p1.text==s.FLOOR_QUOTES[2],"clicking a quote only speaks the line")
	await press(KEY_Y)
	s.entry.text="测试中文输入与草稿"; s.entry.text_changed.emit(s.entry.text)
	await press(KEY_ESCAPE); check(not s.is_open() and not game.ui_block and game.pointer.engaged,"Escape closes phone and resumes control without another click")
	await press(KEY_ENTER); check(s.entry.text=="测试中文输入与草稿","closing preserves unsent draft")
	game.state.elapsed+=2; s.send_after=0; await press(KEY_ENTER); await wait(.15)
	check(game.state.speech.p1.text=="测试中文输入与草稿" and s.draft.is_empty(),"phone input emits authoritative nearby speech")
	s.toggle_history(true); await wait(.15); await shot("history")
	check(s.transcript_view.is_visible_in_tree() and text_in(s.local_history).contains("测试中文输入与草稿"),"opt-in history refreshes actual sent transcript")
	s.entry.text="不能连发"; s.entry.text_changed.emit(s.entry.text); count=game.state.dialogue_log.size(); s.send()
	check(game.state.dialogue_log.size()==count and s.draft=="不能连发","local send cooldown preserves draft")
	await press(KEY_TAB); check(not s.is_open(),"Tab closes local phone")
	s.open(); game.pointer.lose_focus(); await wait(.15)
	check(not s.is_open() and not game.ui_block,"focus loss closes local phone")
	game.pointer.focused=true; s.open(); p.death_until=game.state.elapsed+5; await wait(.15)
	check(not s.is_open() and not game.ui_block,"death closes local phone"); p.death_until=0
	s.open(); p.captured=true; await wait(.15); check(not s.is_open(),"capture closes local phone"); p.captured=false
	# Exercise the actual campaign phone and its input ordering.
	var c=game.campaign
	var supplied=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if not supplied.is_empty():
		if not c.model.load_game(supplied): check(false,"cannot load QA source"); finish("speech-report"); return
		game.reconnect_token="qa-five-day-continuous-v6".sha256_text()
	else:
		c.model.begin(1234); c.model.data.stage="facility"
	c.model.save_path="user://qa-speech-v088.json"
	if not c.model.save_game(): check(false,"cannot save QA fixture"); finish("speech-report"); return
	game.start_campaign(true); game.set_physics_process(false)
	p=game.local_player; p.set_physics_process(false); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	game.hud.rules_visible=false; game.pointer.focused=true
	await press(KEY_ENTER)
	check(not s.is_open() and c.panel.visible and c.handbook.page=="juxin","campaign Enter retains private/team messages")
	c.close_panel()
	await press(KEY_Y)
	if not s.is_open(): check(false,"Y opens nearby speech"); finish("speech-report"); return
	check(s.entry.has_focus() and not c.panel.visible,"nearby field owns focus independently of private chat")
	s.entry.text="中文输入尚未发送"; s.entry.text_changed.emit(s.entry.text)
	var field=s.entry; var cursor=4; field.caret_column=cursor
	s.emit_line("visitor","来访员工","别急，我正在等你。")
	c.handbook.phone.tick(); await wait(.1)
	check(s.entry==field and field.text=="中文输入尚未发送" and field.caret_column==cursor,"network transcript refresh preserves focused IME field and caret")
	var flashlight=p.flashlight; var item=p.inventory.equipped
	for key in [KEY_B,KEY_R,KEY_F,KEY_F5,KEY_1]: await press(key)
	check(s.is_open() and not s.quotes.visible and not game.hud.rules_visible and p.flashlight==flashlight and p.inventory.equipped==item,"typing keys cannot open bags journal evidence or use equipment")
	field.text="手机记录联机现场发言"; field.text_changed.emit(field.text); game.state.elapsed+=2; s.send_after=0
	await press(KEY_ENTER); c.handbook.phone.tick(); await wait(.15)
	check(game.state.speech.p1.text=="手机记录联机现场发言" and text_in(s.local_history).contains("手机记录联机现场发言"),"nearby send appears in authoritative state and refreshed history")
	check(game.ui_block and s.is_open(),"sending preserves input lock")
	c.phone_facility.tick(.1); c.survival.tick(.1); game.hud.notice_until=0; await shot("phone-message")
	await press(KEY_TAB); check(not s.is_open() and not c.panel.visible and not game.ui_block,"Tab closes local speech even after input focus changes")
	await press(KEY_Y); await press(KEY_F1); check(not s.is_open() and not game.ui_block and not game.pointer.engaged,"F1 releases local keyboard and pointer")
	await press(KEY_Y); s.entry.text="保留草稿"; s.entry.text_changed.emit(s.entry.text)
	await press(KEY_ESCAPE); c.handbook.open("inventory"); await wait(.1)
	check(not s.is_open() and game.ui_block and c.handbook.page=="inventory","phone inventory owns its own input lock")
	c.close_panel(); await press(KEY_Y); check(s.entry.text=="保留草稿","draft survives app navigation")
	game.pointer.lose_focus(); await wait(.1); check(not s.is_open() and not game.ui_block,"focus loss closes nearby input")
	game.pointer.focused=true; c.handbook.open("dialogue")
	check(text_in(c.panel_body).contains("手机记录联机现场发言"),"phone dialogue archive contains free speech")
	c.close_panel(); c.facility_story.checkpoint()
	var restored=c.State.new(); restored.load_game(c.model.save_path)
	var snapshot=bytes_to_var(Marshalls.base64_to_raw(restored.data.facility_snapshot))
	check(snapshot.dialogue_log.any(func(line): return line.text=="手机记录联机现场发言"),"free speech persists in actual facility checkpoint")
	pose(Vector3(-9.,0.,12.54),game.world.reception_npc.position+Vector3.UP)
	s.emit_line("visitor","来访员工","我记得你的声音。你刚刚来过这里。")
	c.phone_facility.tick(.1); c.survival.tick(.1)
	await wait(.2); await shot("onsite-caption")
	s.open(true); game.return_menu(); await wait(.1)
	check(not s.is_open() and not game.ui_block,"menu clears messaging state",[s.is_open(),game.ui_block,game.phase])
	finish("speech-report")
