extends RefCounted
const Bloodlines=preload("res://scripts/registry_skin.gd")
const LABELS={"new":"开始调查","continue":"继续旅程","network":"联机值守","identity":"身份与外观","modes":"特别值班","settings":"游戏设置","exit":"退出游戏"}

static func present(stage,hud):
	var content=Control.new(); content.name="BloodlinesMenu"; content.mouse_filter=Control.MOUSE_FILTER_IGNORE; hud.menu_controls.add_child(content)
	var panel=preload("res://scripts/registry_navigation_rail.gd").new()
	panel.name="MenuNavigation"; panel.position=Vector2(54,62); panel.size=Vector2(378,738); content.add_child(panel)
	content.theme=hud.theme
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",4); panel.add_child(body)
	var imprint=HBoxContainer.new(); imprint.add_theme_constant_override("separation",12); body.add_child(imprint)
	var seal=ColorRect.new(); seal.color=Bloodlines.RED; seal.custom_minimum_size=Vector2(6,20); seal.size_flags_vertical=Control.SIZE_SHRINK_CENTER; imprint.add_child(seal)
	caption(imprint,"HUAIYIN    /    NIGHT REGISTRY",Bloodlines.INDEX,18,Bloodlines.INK)
	gap(body,48)
	caption(body,"本层须知",Bloodlines.DISPLAY,80,Bloodlines.INK)
	caption(body,"F L O O R    P R O T O C O L",Bloodlines.INDEX,22,Bloodlines.MUTED)
	gap(body,22)
	caption(body,stage.SUBTITLE,Bloodlines.BODY,17,Bloodlines.INK)
	gap(body,29)
	for key in stage.PRIMARY:
		var b=preload("res://scripts/registry_nav_button.gd").new()
		b.name="Menu_"+key; b.text=LABELS[key]; b.configure(stage.PRIMARY.find(key)+1,key=="new")
		b.custom_minimum_size=Vector2(0,51); b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; b.tooltip_text=stage.props.items[key].hint
		body.add_child(b); stage.buttons[key]=b
		b.focus_entered.connect(func(): stage.pointer_mode=false; stage.navigation.focus_key=key; stage.select(key))
		b.pressed.connect(func(): stage.choose(key,hud)); b.set_meta("ui_audio_bound",true)
	gap(body,10)
	caption(body,"单人调查    /    2–8 人合作",Bloodlines.BODY,15,Bloodlines.MUTED)
	for spec in stage.props.SPECS:
		var key=str(spec[0])
		var primary_prop=key in stage.PRIMARY
		var b=Button.new(); b.name="Prop_"+key; b.text=spec[2] if primary_prop else "◇"; b.size=Vector2(126,36) if primary_prop else Vector2(32,32); b.tooltip_text=spec[3]; b.add_theme_font_size_override("font_size",15 if primary_prop else 14)
		if key=="tv": b.text="CG 放映室"; b.size=Vector2(140,36)
		b.add_theme_stylebox_override("normal",StyleBoxEmpty.new()); b.add_theme_stylebox_override("hover",Bloodlines.box("hover")); b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		if not primary_prop and key!="tv":
			# Full menu-button padding must not enlarge a small diamond's hit area.
			for state in ["hover","pressed","hover_pressed","disabled","focus"]:
				var artwork=hud.theme.get_stylebox(state,"Button").duplicate()
				for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: artwork.set_content_margin(side,0)
				b.add_theme_stylebox_override(state,artwork)
		b.pressed.connect(func(): stage.choose(key,hud)); b.focus_entered.connect(func(): stage.pointer_mode=false; stage.select(key)); b.set_meta("ui_audio_bound",true); content.add_child(b)
		if not primary_prop and key!="tv": b.size=Vector2(32,32)
		if primary_prop: stage.room_buttons[key]=b; b.hide()
		else: stage.buttons[key]=b
	if is_instance_valid(stage.game.campaign): sync_resume(stage)
	stage.clock_label=stage._label(content,"",Vector2(1170,64),16,Bloodlines.MUTED)
	stage.clock_label.name="ShiftTime"; stage.clock_label.size=Vector2(210,28)
	stage.clock_label.add_theme_font_override("font",Bloodlines.BODY)
	stage.clock_label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	stage.update_clock(stage.time)
	stage.object_title=stage._label(content,stage.SUBTITLE,Vector2(510,745),24,Bloodlines.INK); stage.object_title.size=Vector2(850,40); stage.object_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stage.hint=stage._label(content,"选择左侧菜单，或与值班室里的物品互动。",Vector2(510,790),16,Bloodlines.MUTED); stage.hint.size=Vector2(850,30); stage.hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var shortcuts=stage._label(content,"TAB / ↑↓  切换    ENTER  确认    F11  全屏",Vector2(54,851),15,Bloodlines.MUTED)
	var edge=stage._label(content,"菜\n单",Vector2(0,405),15,Bloodlines.INK); edge.name="MenuEdgeHint"; edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	edge.size=Vector2(28,90); edge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; edge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	stage._label(content,stage.game.VERSION,Vector2(520,852),14,Bloodlines.MUTED)
	stage.navigation.attach(stage,panel,shortcuts,edge)
	content.modulate.a=0; stage.entry_tween=content.create_tween(); stage.entry_tween.tween_property(content,"modulate:a",1.0,.4)

static func sync_resume(stage):
	if not is_instance_valid(stage.buttons.get("continue")): return
	# The desk and rail share the same validated resume slot, including
	# the automatic backup when a previous write was interrupted.
	var reader=stage.game.campaign_loading.resume_reader()
	var can_resume=reader.load_game()
	var preferred="continue" if can_resume else "new"
	stage.navigation.focus_key=preferred
	for key in ["new","continue"]:
		var b=stage.buttons[key]
		b.text=LABELS[key]; b.configure(stage.PRIMARY.find(key)+1,key==preferred)
		b.disabled=false; b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		if key=="continue":
			if can_resume:
				var section="第 %d 天"%int(reader.data.day) if reader.data.stage=="home" else "SAFE-07"
				b.text+="    /    "+section
				b.tooltip_text=reader.FiveDay.field_title(reader.data) if reader.data.stage=="home" else "回到 SAFE-07 登记点"
			else:
				b.disabled=true; b.mouse_default_cursor_shape=Control.CURSOR_ARROW
				b.add_theme_color_override("font_disabled_color",Color("858283"))
				b.tooltip_text="还没有可读取的调查进度"
	var keys=stage.buttons.keys().filter(func(k): return not stage.buttons[k].disabled)
	for i in keys.size():
		var b=stage.buttons[keys[i]]; b.focus_neighbor_top=b.get_path_to(stage.buttons[keys[posmod(i-1,keys.size())]]); b.focus_neighbor_bottom=b.get_path_to(stage.buttons[keys[(i+1)%keys.size()]])

static func caption(parent: Control,value: String,face: Font,px: int,ink: Color):
	var label=Label.new(); label.text=value; Bloodlines.type(label,face,px,ink); parent.add_child(label)

static func gap(parent: Control,height: int):
	var spacer=Control.new(); spacer.custom_minimum_size.y=height; spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(spacer)
