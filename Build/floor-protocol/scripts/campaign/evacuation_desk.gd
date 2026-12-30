extends HBoxContainer
## The phone's fold-out plan. Keep the map and the user's zoom alive when
## the guide changes. The tabs alter only the index, never the actual tasks.
const Plan=preload("res://scripts/campaign/evacuation_plan.gd")
const Signs=Plan.Signs
const Pad=Plan.Pad
const Mode=preload("res://scripts/facility_dial.gd")
const Pair=preload("res://scripts/campaign/double_entry.gd")
const NIGHT=Color("111a1f")
const LABELS=["撤离","支援","录音"]
const PAPER=Plan.PAPER
const TEAL=Plan.TEAL
const AMBER=Plan.HONEY
const DIM=Plan.DIM
var guide
var plan
var left: VBoxContainer
var right: VBoxContainer
var goal: Label
var instruction: Label
var room: Label
var legend: Label
var alarm: Label
var checklist: HBoxContainer
var pages=[]
var routes=[]
var arrows=[]
var roll: ScrollContainer
var list: VBoxContainer
var index={}
var group=0
var current=""
var identity=[]
var highlight=""
var second=-1

func band(parent: Control,gap:=10) -> HBoxContainer:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

func column(parent: Control,gap: int) -> VBoxContainer:
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	parent.add_child(v)
	return v

func label(parent: Control,words: String,px: int,ink: Color) -> Label:
	var l=Label.new()
	l.text=words
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.clip_text=true
	l.size_flags_horizontal=SIZE_EXPAND_FILL
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",Plan.Ink.BODY)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",ink)
	parent.add_child(l)
	return l

func plate(bg: Color,rim: Color) -> StyleBoxFlat:
	var mat=StyleBoxFlat.new()
	mat.bg_color=bg
	mat.set_corner_radius_all(5)
	mat.set_content_margin_all(7.)
	mat.border_width_left=3
	mat.border_color=rim
	return mat

func action(parent: Control,words: String,px: int,callback: Callable,pale:=false) -> Button:
	var b=Button.new()
	b.text=words
	b.add_theme_font_override("font",Plan.Ink.BODY)
	b.add_theme_font_size_override("font_size",px)
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.custom_minimum_size.y=43.
	b.clip_text=true
	b.add_theme_constant_override("h_separation",9)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var pressed=state.ends_with("pressed")
		var over=state.begins_with("hover")
		var fill=Color("3b473f") if pale else Color("64482e")
		if not pressed: fill=Color("334448") if over else Color("202a2f")
		var tint=TEAL if pale else AMBER
		b.add_theme_stylebox_override(state,plate(fill,tint if pressed else Color.TRANSPARENT))
		b.add_theme_color_override("font_"+state+"_color" if state!="normal" else "font_color",tint if pressed or over else PAPER)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func setup(phone):
	name="EvacuationDesk"
	var c=phone.c
	guide=c.game.guidance
	guide.refresh()
	add_theme_constant_override("separation",26)
	size_flags_vertical=SIZE_EXPAND_FILL
	c.panel_body.size_flags_vertical=SIZE_EXPAND_FILL
	c.panel_body.add_child(self)
	left=column(self,9)
	left.size_flags_horizontal=SIZE_EXPAND_FILL
	plan=Plan.new()
	left.add_child(plan)
	plan.setup(c.game)
	plan.chosen.connect(track)
	plan.spotlight.connect(light_row)
	var key=band(left)
	Plan.Sheet.key_badge(key,true)
	Plan.Sheet.key_badge(key,false)
	if c.game.players.size()>1:
		var ally=label(key,"●  同伴",16,Color("b5cff8"))
		ally.custom_minimum_size.x=82; ally.size_flags_horizontal=SIZE_FILL
	legend=label(key,"",16,DIM)
	legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	Pad.watch(instructions)
	instructions()
	right=column(self,13)
	right.custom_minimum_size.x=490
	var row=band(right)
	for i in 2:
		var change=action(row,["正门电梯","泵房维护道"][i],19,route.bind(i==1))
		Signs.decorate(change,"lift" if i==0 else "water",21)
		change.toggle_mode=true; change.custom_minimum_size.y=49.
		routes.append(change)
	checklist=band(right,5)
	checklist.custom_minimum_size.y=34.
	var head=band(right)
	room=label(head,"",16,TEAL)
	alarm=label(head,"",17,DIM)
	alarm.custom_minimum_size.x=137
	alarm.size_flags_horizontal=SIZE_FILL
	alarm.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var focus=band(right,8)
	for side in [-1,1]:
		var arrow=action(focus,"‹" if side<0 else "›",27,cycle.bind(side))
		arrow.name="PrevTarget" if side<0 else "NextTarget"
		arrow.accessibility_name="上一个目标" if side<0 else "下一个目标"
		arrow.custom_minimum_size=Vector2(43,44)
		arrow.size_flags_horizontal=SIZE_FILL
		arrows.append(arrow)
		if side==-1:
			goal=label(focus,"",22,AMBER)
			goal.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	instruction=label(right,"",18,PAPER)
	instruction.custom_minimum_size.y=60
	instruction.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	instruction.max_lines_visible=2
	var choices=band(right,6)
	for i in LABELS.size():
		var option=action(choices,LABELS[i],17,browse.bind(i),true)
		option.toggle_mode=true
		option.name="Index"+str(i)
		pages.append(option)
	roll=ScrollContainer.new()
	roll.size_flags_vertical=SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roll.follow_focus=true
	right.add_child(roll)
	list=column(roll,4)
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	var footer=band(right)
	var rules=phone.apps.action(footer,"现场规则",phone.open.bind("evidence"),"records")
	rules.name="FacilityEvidence"
	var direct=phone.task_sheet.action(phone.apps,footer,"继续行动",c.close_panel,"track",true)
	direct.name="FacilityResumeAction"
	direct.custom_minimum_size.y=51
	refresh()
	clock()

func instructions():
	hint_for(plan.pointing)
	if guide: describe()

func hint_for(key: String):
	if plan.room_hover!="":
		legend.text="放大查看  ·  "+plan.labels[plan.room_hover].title
		legend.add_theme_color_override("font_color",TEAL)
		return
	for job in guide.entries:
		if job.key!=key: continue
		var dist=guide.walking_distance(job)
		var place="B%d · %s"%[Plan.Levels.number(job.pos),guide.game.world.layout.at(job.pos).title]
		if Plan.Levels.private_floor(job.pos): place="图外"
		legend.text="追踪    %s  /  %s"%[name_for(job),place]+("  %d m"%dist if dist>=0 else "")
		legend.add_theme_color_override("font_color",TEAL)
		return
	legend.text="右摇杆缩放    按住 A 平移" if Pad.active else "点房名放大　滚轮缩放　拖动平移　[ ] 切换"
	legend.add_theme_color_override("font_color",DIM)

func clock():
	if not is_instance_valid(guide) or not guide.campaign_facility(): return
	var seconds=maxi(0,ceili(guide.game.state.remaining))
	if second==seconds: return
	second=seconds
	alarm.text="封楼   %02d:%02d"%[seconds/60,seconds%60]
	alarm.add_theme_color_override("font_color",Plan.ALARM if seconds<90 else DIM)

func _process(_delta):
	if not is_visible_in_tree(): return
	clock()

func route(service: bool):
	guide.choose_route(service)
	guide.update_route()
	guide.game.sound.ui("tab")
	current=""
	refresh()

func cycle(direction: int):
	guide.cycle(direction)
	guide.update_route()
	guide.game.sound.ui("tab")
	refresh()

func track(key: String):
	if guide.selected=="rescue" and key!="rescue": return
	guide.track(key)
	guide.update_route()
	guide.game.sound.ui("click")
	current=""
	refresh()

static func category(job: Dictionary) -> int:
	if job.key.begins_with("tape_") or job.key.begins_with("loose_tapes_"): return 2
	return 1 if job.optional else 0

static func name_for(job: Dictionary) -> String:
	return str(job.label).trim_prefix("可选 · ").trim_suffix(" · 备用路线")

func describe():
	if not is_instance_valid(instruction): return
	var job=guide.current()
	if job.is_empty():
		room.text="暂时没有目标"; goal.text=""; instruction.text=""
		return
	var s=guide.game.state
	var area="图外" if Plan.Levels.private_floor(job.pos) else "B%d · "%Plan.Levels.number(job.pos)+guide.game.world.layout.at(job.pos).title
	var dist=guide.walking_distance(job)
	var step=job.get("cue",{}).get("progress","")
	var task=Mode.mode(guide,job)
	room.text="%s  /  %s"%[task,area]+("   %d m"%dist if dist>=0 else "")
	var title=name_for(job)
	goal.text=title if step=="" else "%s    %s"%[title,step]
	goal.mouse_filter=MOUSE_FILTER_PASS
	goal.tooltip_text=goal.text
	var text=job.get("hint","")
	match job.key:
		"reception":
			text="按 E 与来人交谈。照工牌、查预约。同一张证，只能放行一次。" if Pair.active(s) else "在接待台按 E 交谈。核对紫外标记和原始预约，再决定是否放行。"
		"campaign_manifest": text="到交档厅 02 复核窗，按住 E 展开原始名单，核对转运记录。"
		"order_console_5":
			if Pair.active(s): text="在冲印架上对齐三段红线，按 E 冲印。" if s.power_done else "冲印架没电，先去备用配电室恢复供电。"
		"archive": text="靠近档案夹，按住 E 取出档案。带它去电梯口的读卡器。" if Pair.active(s) else "按住 E 封存出楼档案。"
		"dossier": text="档案落在地上了。沿标记返回，按住 E 拾取。"
		"exit": text="持档人在读卡器前按住 E 交档并呼梯。门灯变绿后，全员进入电梯。" if not guide.game.director.Car.called(s) else "等门打开，全员进入电梯。"
		"supply_campaign": text="在来访前厅东侧的 B-07 寄存间，按住 E 开箱取回物资。"
		"medical_station": text="按住 E 处理伤口。共用配给剩余 %d 份。"%s.medical_uses
		"charge": text="按住 E 给随身终端充电。"
		"rescue": text="同事被留在待核验室。到门旁的复核台按住 E 救出同事。"
		"campaign_service":
			if guide.game.campaign.facility_story.route_ready(): text="在 B3 备用出口集合，对准内线电话按住 E 联络接应。"
		"facility_inlet","facility_outlet": text="面朝手轮按住 E 转动。每听到一声卡响，进度就会保留一格。"
		"facility_hub","facility_dense":
			if not s.power_done: text="设备没电，先去备用配电室恢复供电。"
		"relay_pump": text="两道阀门都已就位。按住 E 合上泵房旁路。"
		"emf": text="在 B1 来访前厅东侧的 B-07 寄存间领取感应仪。按 Z 扫描附近的动静。"
	if Pair.active(s) and job.key in preload("res://scripts/campaign/ninth_shift.gd").PRESS: text="对准替班钟按住 E，九号灯亮就松手。它能替全队挡一次凝视客。"
	if guide.west_signal():
		if job.key==Pair.STATION and s.power_done and Plan.Levels.number(guide.game.local_player.position)==3:
			text="西干管的封板开了。回 B1 仍可按 E 冲印。" if s.section_file.has("opened") else "西干管尽头多了一截红阶。回 B1 可照常冲印。"
		elif job.key in ["exit","campaign_service"] and s.section_file.has("last_call"):
			text="07-乙 在西干管。要走，松手再按住 E。"
	if text=="" and job.key.begins_with("tape_"): text="按住 E 收取原带。拿在手里按 T 回放，或在背包里选带。"
	if text=="": text="沿亮线前往%s，对准设备按住 E。"%area
	# Directions describe actions after dismissing the map, not the cursor.
	instruction.text=text.replace(" E "," RT ").replace(" T "," View·T ") if Pad.active else text

func steps():
	var g=guide.game
	var s=g.state
	for b in checklist.get_children():
		checklist.remove_child(b); b.queue_free()
	var milestones=[["供电",s.power_done]]
	if guide.prefer_maintenance:
		milestones.append_array([["名单",s.get("campaign_manifest",false)],["隔离",s.facility_done.get("facility_inlet",false)],["泄压",s.facility_done.get("facility_outlet",false)],["旁路",s.wing_relays.get("relay_pump",false)]])
	elif Pair.Depth.active(s):
		var second=Pair.Depth.witness(s,Pair.Depth.SECOND)
		var third=Pair.Depth.witness(s,Pair.Depth.THIRD)
		milestones.append_array([["核验",s.reception_done],["复测" if second else "到场",second and third],["取档" if s.orders[Pair.LOCK].done else "底片",s.archive_done],["叫梯",g.director.Car.called(s)]])
	else:
		milestones.append_array([["接待",s.reception_done],["底片" if Pair.active(s) else "工单",s.orders[Pair.LOCK].done if Pair.active(s) else s.orders_done>=s.orders_required],["取档",s.archive_done],["叫梯",g.director.Car.called(s)]])
	var pending=true
	for i in milestones.size():
		var part=milestones[i]
		var on=pending and not part[1]
		if on: pending=false
		var tint=TEAL if part[1] else AMBER if on else Color("96a5aa")
		var l=label(checklist,("✓  " if part[1] else str(i+1)+"  ")+part[0],16,tint)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_stylebox_override("normal",plate(Color(tint,.09 if on or part[1] else .034),Color.TRANSPARENT))

func refresh():
	var job=guide.current()
	var follow=guide.selected!=current
	current=guide.selected
	if follow and not job.is_empty(): group=category(job)
	for i in routes.size():
		var on=guide.prefer_maintenance==(i==1)
		routes[i].set_pressed_no_signal(on)
		routes[i].name="Gate"+str(i)
	for tab in routes: tab.name="FacilityCurrentRoute" if tab.button_pressed else "FacilityRouteSwitch"
	for arrow in arrows: arrow.disabled=guide.entries.size()<2 or current=="rescue"
	steps()
	describe()
	if follow:
		plan.reveal_target()
		plan.queue_redraw()
	var counts=[0,0,0]
	var rows=[]
	for item in guide.entries:
		counts[category(item)]+=1
		rows.append([item.key,item.label,category(item)])
	if counts[group]==0:
		group=category(job) if not job.is_empty() else 0
	for i in pages.size():
		pages[i].text=LABELS[i]+"   "+str(counts[i])
		pages[i].disabled=counts[i]==0
	if identity!=rows or not pages[group].button_pressed:
		identity=rows
		populate()
	update_rows(follow)

func browse(i: int):
	group=i
	guide.game.sound.ui("tab")
	populate()
	update_rows(true)

func populate():
	for i in pages.size(): pages[i].set_pressed_no_signal(i==group)
	for b in list.get_children(): list.remove_child(b); b.queue_free()
	index.clear()
	roll.scroll_vertical=0
	plan.row_hover=""
	for job in guide.entries:
		if category(job)!=group: continue
		var key=job.key
		var button=action(list," "+name_for(job),17,track.bind(key))
		button.name="Track_"+key
		for state in ["normal","pressed","hover","hover_pressed"]: button.get_theme_stylebox(state).content_margin_right=78.
		button.toggle_mode=true
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text=true
		button.mouse_entered.connect(aim.bind(key))
		button.mouse_exited.connect(aim.bind(""))
		Signs.decorate(button,plan.symbol(key),20)
		var n=guide.walking_distance(job)
		var location="图外" if Plan.Levels.private_floor(job.pos) else "B%d"%Plan.Levels.number(job.pos)
		var word="%d m"%n if n>=0 else location
		var metric=label(button,word,16,DIM)
		metric.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
		metric.offset_left=-72.; metric.offset_right=-13.
		metric.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		button.accessibility_name="%s，%s，%d 米"%[name_for(job),location,n] if n>=0 else "%s，%s"%[name_for(job),location]
		index[key]=button

func update_rows(reveal: bool):
	for key in index:
		var button=index[key]
		button.set_pressed_no_signal(key==guide.selected)
		button.disabled=guide.selected=="rescue" and key!="rescue"
		if reveal and button.button_pressed: roll.ensure_control_visible.call_deferred(button)

func aim(key: String):
	plan.row_hover=key
	plan.queue_redraw()

func light_row(key: String):
	if index.has(highlight): index[highlight].remove_theme_color_override("font_color")
	highlight=key
	hint_for(key)
	if index.has(key): index[key].add_theme_color_override("font_color",TEAL)
