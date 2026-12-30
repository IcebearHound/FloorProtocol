extends Node
## The visitor remains in the world. Only the local player's view is framed.
var game
var talking=false
var visitor_serial=-1
var camera: Camera3D
var overlay: Control
var speaker: Label
var subtitle: RichTextLabel
var textbox
var facts: Label
var keys: Label
var last_talk={}
var ending_until=0
var motion_serial=-1
var caption_serial=-1
var verification_card: PanelContainer
var verification_values: Dictionary={}
var pair_card
const Pair=preload("res://scripts/campaign/double_entry.gd")

func _ready():
	textbox=preload("res://scripts/dialogue/ev_textbox.gd").new(); textbox.name="EvMeshProReception"
	textbox.field_subtitles=true
	textbox.position=Vector2(200,560); textbox.size=Vector2(1040,0); textbox.bottom_limit=865; game.hud.canvas.add_child(textbox)
	textbox.listen_to(game)
	overlay=textbox; speaker=textbox.speaker; subtitle=textbox.body; facts=textbox.facts; keys=textbox.hints
	textbox.enable_choices(); textbox.choices.confirmed.connect(submit_choice)
	build_verification_card()
	overlay.hide()

func facility_verification_active() -> bool:
	return is_instance_valid(game.guidance) and game.guidance.campaign_facility()

func build_verification_card():
	# This card belongs to reception, not to the shared dialogue layout.
	verification_card=PanelContainer.new()
	verification_card.name="VisitorVerification"
	verification_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var card_style=StyleBoxFlat.new()
	card_style.bg_color=Color("#151a1bdc")
	card_style.border_color=Color("#b8a080")
	card_style.border_width_left=2
	verification_card.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: card_style.set_content_margin(side,10)
	verification_card.add_theme_stylebox_override("panel",card_style)
	var rows=VBoxContainer.new()
	rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation",5)
	verification_card.add_child(rows)
	verification_values["progress"]=verification_label(rows,"Progress","",17,true)
	var grid=GridContainer.new()
	grid.columns=3
	grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation",26)
	grid.add_theme_constant_override("v_separation",4)
	rows.add_child(grid)
	verification_label(grid,"Spacer","",16,true)
	verification_label(grid,"DocumentHeading","证件所示",16,true)
	verification_label(grid,"RecordHeading","登记依据",16,true)
	verification_label(grid,"SignatureHeading","签章",16,true)
	verification_values["stamp"]=verification_label(grid,"Stamp","",18)
	verification_values["tail"]=verification_label(grid,"RuleTail","",18)
	verification_label(grid,"AppointmentHeading","预约",16,true)
	verification_values["claim"]=verification_label(grid,"Claim","",18)
	verification_values["record"]=verification_label(grid,"OriginalAppointment","",18)
	var container=facts.get_parent()
	container.add_child(verification_card)
	container.move_child(verification_card,facts.get_index()+1)
	verification_card.hide()

func verification_label(parent: Control,field_name: String,value: String,points: int,muted_color: bool=false) -> Label:
	var row=Label.new()
	row.name=field_name
	row.text=value
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_font_size_override("font_size",points)
	row.add_theme_color_override("font_color",Color("#c6bfba") if muted_color else Color("#f1ede6"))
	parent.add_child(row)
	return row

func update_verification_card(s: Dictionary):
	if Pair.active(s):
		if not is_instance_valid(pair_card):
			pair_card=preload("res://scripts/transfer_badge.gd").new()
			game.hud.canvas.add_child(pair_card)
		facts.hide(); verification_card.hide()
		pair_card.display(game)
		return
	var verified=bool(s.get("visitor_checked",false)); var recorded=bool(s.get("visitor_crosschecked",false))
	var progress=int(verified)+int(recorded)
	verification_values.progress.text="来访核对    %d / 2"%progress
	verification_values.progress.add_theme_color_override("font_color",Color("ffc388"))
	verification_values.stamp.text=str(s.visitor_number) if verified else "待紫外核验"
	verification_values.tail.text="有效尾号："+("偶数" if s.parity==0 else "奇数")
	verification_values.claim.text=game.director.APPOINTMENTS[s.visitor_claim]
	verification_values.record.text=game.director.APPOINTMENTS[s.visitor_expected] if recorded else "待查询"
	facts.hide()
	verification_card.show()

func reset():
	finish(false); last_talk.clear(); motion_serial=-1; caption_serial=-1

func label(at: Vector2,extent: Vector2,size: int) -> Label:
	var n=Label.new(); n.position=at; n.size=extent; n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	n.add_theme_font_size_override("font_size",size); n.add_theme_color_override("font_color",Color("e4ddca")); n.add_theme_color_override("font_shadow_color",Color("080b0a")); n.add_theme_constant_override("shadow_offset_x",2); n.add_theme_constant_override("shadow_offset_y",2); overlay.add_child(n); return n

func present() -> bool:
	return game.phase=="playing" and not game.subway.active() and not (is_instance_valid(game.campaign) and game.campaign.active)

func reachable(p) -> bool:
	if not present() or p.hidden or p.captured or p.death_until>game.state.get("elapsed",0): return false
	if not game._near(p,"reception"): return false
	# The glazed screen is solid between 1.33 m and the lintel. Pass
	# documents across the counter, not through the pane at eye level.
	var post=game.world.targets.reception.area
	if post.to_local(p.position).z<.31: return false
	var gap=post.to_global(Vector3(0,-.135,-.266))
	var clerk=game.world.reception_npc.global_position+Vector3.UP*1.36
	return game.clear_line(p.position+Vector3.UP*1.29,gap) and game.clear_line(gap,clerk)

func input(event: InputEvent) -> bool:
	if talking:
		if not game.pointer.focused: finish(false); return true
		refresh_choices()
		if textbox.choices.input(event): return true
		if event.is_action_pressed("fullscreen"): return false
		if event is InputEventKey and event.pressed and not event.echo:
			var code=event.physical_keycode if event.physical_keycode else event.keycode
			if code==KEY_SPACE:
				if textbox.complete(): game.sound.ui("tab")
				return true
			if code==KEY_ESCAPE: game.sound.ui("close"); finish(true); return true
			if code==KEY_F1: finish(false); return true
			if code==KEY_TAB:
				finish(false)
				if game.campaign.enabled: game.campaign.handbook.open("dialogue")
				return true
			if not game.pointer.focused: finish(false); return true
		return true
	if not present() or game.ui_block or not game.pointer.gameplay() or game.hud.rules_visible or not is_instance_valid(game.local_player) or game.local_player.monitor: return false
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_E and game.local_player.aim_target()=="reception":
		begin(); return true
	return false

func begin():
	var p=game.local_player
	if not reachable(p): return
	if game.state.get("reception_done",false): return
	game.sound.ui("open")
	finish(false); talking=true; visitor_serial=int(game.state.get("visitor_serial",0)); ending_until=0
	if game.campaign.enabled: game.campaign.services.notifications.clear_toast()
	game.ui_block=true; game.pointer.suspend(); p.velocity=Vector3.ZERO; p.hold_progress=0
	camera=Camera3D.new(); camera.near=p.camera.near; camera.far=p.camera.far; camera.cull_mask=p.camera.cull_mask & ~2; camera.environment=p.camera.environment; camera.fov=39 if Pair.active(game.state) else 56; add_child(camera)
	camera.global_transform=p.camera.global_transform; camera.look_at(game.world.reception_npc.global_position+Vector3.UP*1.55); camera.current=true
	textbox.voice_name=preload("res://scripts/dialogue/qwen_voice.gd").name_for_skin("来访员工",str(game.state.get("visitor_skin","")))
	textbox.set_voice_source(game.world.reception_npc)
	var greeting="你好，我来赴约。证件放这儿吗？"
	if Pair.active(game.state):
		greeting="交档。能替我看一眼门外吗？" if not game.state.visitor_index else "怎么了？我才刚到。"
	textbox.present("来访员工",greeting,str(visitor_serial)); facts.text=""; facts.show(); keys.text="Tab   对话记录"; keys.visible=game.campaign.enabled
	if facility_verification_active(): update_verification_card(game.state)
	game.world.reception_npc.begin_dialogue(camera)
	overlay.show(); refresh_choices(); game.request_action("visit",str(visitor_serial)+":talk")

func refresh_choices():
	if not talking: return
	var s=game.state; var verified=bool(s.get("visitor_checked",false)); var recorded=bool(s.get("visitor_crosschecked",false))
	if facility_verification_active():
		var options=[]
		if not verified: options.append({"id":"check","text":"照工牌" if Pair.active(s) else "紫外核验"})
		if not recorded: options.append({"id":"record","text":"抽出底联" if Pair.active(s) else "查询原始预约"})
		# When both checks finish, neutral inquiry remains the initial
		# selection. Enter alone does not accept or reject anyone.
		options.append({"id":"talk","text":"我们见过？" if Pair.active(s) and s.visitor_index else "你约了谁？"})
		if verified and recorded:
			options.append({"id":"admit","text":"放行"})
			options.append({"id":"reject","text":"拒绝来访"})
		options.append({"id":"__end","text":"结束交谈"})
		textbox.choices.set_options(options)
		return
	textbox.choices.set_options([
		{"id":"talk","text":"你约了谁？"},
		{"id":"check","text":"紫外核验"+(" · 已完成" if verified else ""),"disabled":verified},
		{"id":"record","text":"查询原始预约"+(" · 已完成" if recorded else ""),"disabled":recorded},
		{"id":"admit","text":"放行"+(" · 待核验" if not (verified and recorded) else ""),"disabled":not (verified and recorded)},
		{"id":"reject","text":"拒绝来访"+(" · 待核验" if not (verified and recorded) else ""),"disabled":not (verified and recorded)},
		{"id":"__end","text":"结束交谈"}])

func submit_choice(id: String):
	if not talking or not game.pointer.focused: return
	if id=="__end": finish(true); return
	if not is_instance_valid(game.local_player) or not reachable(game.local_player): finish(false); return
	if int(game.state.get("visitor_serial",-1))!=visitor_serial: finish(true); return
	if id not in ["talk","check","record","admit","reject"]: return
	textbox.complete(); game.request_action("visit",str(visitor_serial)+":"+id); refresh_choices()

func finish(capture: bool=false,keep_reply: bool=false):
	var owned=talking; talking=false
	verification_card.hide()
	if is_instance_valid(pair_card): pair_card.leave(keep_reply)
	textbox.choices.set_options([])
	if owned and is_instance_valid(game.world.reception_npc): game.world.reception_npc.end_dialogue()
	if is_instance_valid(camera): camera.queue_free()
	camera=null
	if not keep_reply: ending_until=0; overlay.hide()
	else: facts.text=""; keys.text=""; ending_until=Time.get_ticks_msec()+3500
	if not owned: return
	var p=game.local_player
	if is_instance_valid(p) and not p.captured and p.death_until<=game.state.get("elapsed",0): p.camera.current=true
	if game.hud.modal.is_empty() and not (game.campaign.enabled and game.campaign.modal_key=="handbook") and not game.speech.is_open(): game.ui_block=false
	if capture: game.pointer.resume_from_ui()
	else: game.pointer.release()

func _process(_delta):
	var voice=game.state.get("speech",{}).get("visitor",{})
	if not voice.is_empty() and int(voice.serial)!=motion_serial and voice.name=="来访员工" and present():
		motion_serial=int(voice.serial); game.world.reception_npc.play_action("interact",.85)
	if not talking:
		if ending_until>0:
			var viewer=game.local_player
			var left=not is_instance_valid(viewer) or not reachable(viewer) or viewer.aim_target() not in ["","reception"]
			if left or Time.get_ticks_msec()>ending_until or game.ui_block or not present():
				ending_until=0; overlay.hide()
		return
	var p=game.local_player
	if not is_instance_valid(p) or not game.pointer.focused or not reachable(p) or game.hud.modal!="" or (game.campaign.enabled and game.campaign.modal_key=="handbook"):
		finish(false); return
	camera.global_position=p.camera.global_position; camera.look_at(game.world.reception_npc.global_position+Vector3.UP*1.55)
	var s=game.state; var reply=s.get("visitor_reply",{})
	if int(reply.get("serial",-1))==visitor_serial:
		# Only the listener who already heard this line at the desk
		# suppresses its overhead echo. Other players still hear it.
		if not voice.is_empty() and voice.text==reply.text and voice.name==reply.speaker:
			caption_serial=int(voice.serial)
		textbox.voice_name=preload("res://scripts/dialogue/qwen_voice.gd").name_for_skin(str(reply.get("speaker","来访员工")),str(s.get("visitor_skin","")))
		textbox.present(str(reply.get("speaker","来访员工")),str(reply.get("text","")),str(visitor_serial))
	if int(s.get("visitor_serial",0))!=visitor_serial or s.get("reception_done",false): finish(true,true); return
	refresh_choices()
	if facility_verification_active():
		update_verification_card(s)
		return
	verification_card.hide()
	facts.show()
	var stamp=str(s.visitor_number) if s.visitor_checked else "待紫外核验"
	var expected=game.director.APPOINTMENTS[s.visitor_expected] if s.visitor_crosschecked else "待查询"
	facts.text="有效尾号：%s · 签章：%s\n证件预约：%s · 原始预约：%s"%["偶数" if s.parity==0 else "奇数",stamp,game.director.APPOINTMENTS[s.visitor_claim],expected]

func respond(p,player_text: String,name_tag: String,text: String):
	var serial=int(game.state.get("visitor_serial",0))
	game.speech.emit_line("p"+str(p.peer_id),p.name_tag,player_text,true)
	game.speech.emit_line("visitor",name_tag,text)
	game.state["visitor_reply"]={"serial":serial,"speaker":name_tag,"text":text}

func action(p,action_name: String,value: String) -> bool:
	if action_name not in ["visit","check_visit","crosscheck_visit","submit_visit"]: return false
	if not reachable(p) or game.state.get("reception_done",false): return true
	var verb="check" if action_name=="check_visit" else "record" if action_name=="crosscheck_visit" else value
	if action_name=="visit":
		var parts=value.split(":")
		if parts.size()!=2 or not parts[0].is_valid_int() or int(parts[0])!=int(game.state.get("visitor_serial",0)): return true
		verb=parts[1]
	var s=game.state
	if verb=="talk":
		if s.elapsed<float(last_talk.get(p.peer_id,-1)): return true
		last_talk[p.peer_id]=s.elapsed+.8
		if Pair.active(s):
			var again=not s.double_entry.first.is_empty()
			if again: s.double_entry["spoken"]=true
			respond(p,"你刚才来过。" if again else "你约了谁？","来访员工","我才刚到。你手里怎么有我的回执？" if again else "档案室约我交接。别让后面那个人跟进来。")
		else: respond(p,"请说明来访事由，并出示证件。","来访员工","我约的是"+game.director.APPOINTMENTS[s.visitor_claim]+"。证件在这儿，你查吧。")
	elif verb=="check":
		if s.visitor_checked: return true
		p.inventory.begin(p,"interact"); s.visitor_checked=true
		if Pair.active(s):
			respond(p,"借一下你的工牌。","来访员工","灯别照我的脸。")
			game.broadcast_sound("click",game.world.targets.reception.position)
		else: respond(p,"请把证件放到紫外灯下。","来访员工","放好了。号码是 %s，约的%s，你看清楚了吗？"%[s.visitor_number,game.director.APPOINTMENTS[s.visitor_claim]])
	elif verb=="record":
		if s.visitor_crosschecked: return true
		p.inventory.begin(p,"interact"); s.visitor_crosschecked=true
		if Pair.active(s):
			respond(p,"等一下。","值班登记","同一张证，只能放行一次。")
			game.broadcast_sound("record",game.world.targets.reception.position)
		else: respond(p,"我核对一下原始预约。","值班登记","登记册记载：%s；本班有效尾号为%s数。"%[game.director.APPOINTMENTS[s.visitor_expected],"偶" if s.parity==0 else "奇"])
	elif verb in ["admit","reject"]:
		if not s.visitor_checked or not s.visitor_crosschecked:
			game.notify_player(p.peer_id,"先完成紫外核验和原始预约查询。",4); return true
		var accepted=verb=="admit"; var valid=game.director.visitor_valid()
		var decision="对上了，请进。" if accepted else "这份登记有出入，先在外面等复核。"
		if Pair.active(s) and accepted==valid:
			if s.visitor_index==0: respond(p,decision,"你","……门没响。")
			else: respond(p,decision,"值班登记",Pair.next_line(s))
		else: respond(p,decision,"来访员工","好，谢谢。我进去了。" if accepted else "那我在这儿等。查好了叫我。")
		if accepted!=valid:
			s.visitor_errors+=1; game.violate(p,27,"错误放行：对方抄下了你的名字。" if accepted else "误拒有效访客：交接时间被扣减。")
			s.remaining=maxf(0,s.remaining-12)
			if accepted: game.director.cue("接待记录里出现了第三个人的笔迹")
			game.director.add_pressure(20)
		else:
			s.visitor_index+=1; game.log_event("访客核验","第 %s 位处理正确"%s.visitor_index)
			game.task_complete("来访核验  %d / %d"%[s.visitor_index,s.visitor_required],p.peer_id)
			if s.visitor_index>=s.visitor_required:
				s.reception_done=true
		if Pair.active(s):
			Pair.advance(s,accepted,accepted==valid)
			if s.reception_done:
				game.log_event("交档人",Pair.next_line(s))
				game.broadcast_sound("click",game.world.targets.reception.position)
			elif accepted==valid:
				game.broadcast_sound("case_clasp",game.world.targets.reception.position)
			game.campaign.facility_story.checkpoint()
		else: game.director.roll_visitor()
	return true
