extends RefCounted
const Visual=preload("res://scripts/registry_skin.gd")
const LABELS={"new":"开始调查","continue":"继续旅程","network":"联机值守","identity":"身份与外观","modes":"特别值班","settings":"游戏设置","exit":"退出游戏"}

class SurfaceButton extends Button:
	var marker=false
	func setup(key: String,title: String,icon: bool):
		name="Prop_"+key; marker=icon; accessibility_name=title
		if not marker: text=title
		# A floating label and its moving 3D surface both act on mouse-down.
		# Don't let the next camera tick cancel a press on a tiny marker.
		action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		set_meta("ui_audio_bound",true)
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
			add_theme_color_override(state,Color.TRANSPARENT)
		add_theme_font_size_override("font_size",16)
		size=Vector2(36,36) if marker else Vector2(126,36)
	func _draw():
		var c=size*.5
		var lit=is_hovered() or has_focus()
		var ink=Color("fff3d9") if lit else Color("ddd8c9")
		if marker:
			draw_circle(c,7,Color("0b0f12cb"))
			draw_arc(c,11 if lit else 7,0,TAU,24,ink,1.,true)
			draw_circle(c,3.5 if lit else 2.,Color("ff8061") if lit else ink,true,-1.,true)
		else:
			var width=Visual.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			var left=c.x-width*.5
			draw_rect(Rect2(left-11,2,width+22,32),Color("883523ed") if lit else Color("090f12d9"))
			draw_string(Visual.BODY,Vector2(left,c.y+6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink if not disabled else Visual.MUTED)

static func present(stage,hud):
	var content=Control.new(); content.name="BloodlinesMenu"
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE; content.theme=hud.theme
	hud.menu_controls.add_child(content)
	var panel=preload("res://scripts/registry_navigation_rail.gd").new()
	panel.build(stage.SUBTITLE); content.add_child(panel)
	panel.seal.pressed.connect(func(): stage.choose("notice",hud))
	for key in stage.PRIMARY:
		var b=preload("res://scripts/registry_nav_button.gd").new()
		b.name="Menu_"+key; b.text=LABELS[key]; b.description=stage.props.items[key].hint
		panel.choices.add_child(b); stage.buttons[key]=b
		b.focus_entered.connect(func(): stage.pointer_mode=false; stage.navigation.focus_key=key; stage.select(key))
		b.pressed.connect(func(): stage.choose(key,hud))
	for spec in stage.props.SPECS:
		var key=str(spec[0])
		var b=SurfaceButton.new()
		b.setup(key,"CG 放映室" if key=="tv" else spec[2],key in stage.object_labels.MARKERS)
		b.pressed.connect(func(): stage.choose(key,hud))
		b.focus_entered.connect(func(): stage.pointer_mode=false; stage.select(key))
		content.add_child(b)
		if key in stage.PRIMARY: stage.room_buttons[key]=b; b.hide()
		else: stage.buttons[key]=b
	stage.clock_label=stage._label(content,"",Vector2(1128,837),16,Visual.MUTED)
	stage.clock_label.name="ShiftTime"; stage.clock_label.size=Vector2(232,34)
	stage.clock_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	stage.update_clock(stage.time)
	stage.object_title=stage._label(content,"",Vector2(510,752),22,Visual.INK)
	stage.object_title.add_theme_font_override("font",Visual.DISPLAY)
	stage.hint=stage._label(content,"",Vector2(510,788),17,Color("e5dfd1"))
	for label in [stage.object_title,stage.hint]:
		label.size=Vector2(850,34); label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color",Color("000000f4"))
		label.add_theme_constant_override("shadow_outline_size",4)
	stage.atmosphere.build(stage)
	stage.atmosphere.drawer(stage.drawer_inspecting)
	stage.navigation.attach(stage,panel)
	if is_instance_valid(stage.game.campaign): sync_resume(stage)
	if stage.drawer_inspecting: stage.navigation.set_exploring(true)
	content.modulate.a=0
	stage.entry_tween=content.create_tween()
	stage.entry_tween.tween_property(content,"modulate:a",1.0,.42).set_trans(Tween.TRANS_SINE)

static func sync_resume(stage):
	if not is_instance_valid(stage.buttons.get("continue")): return
	# Both physical and keyboard entries share the reader's backup recovery.
	var reader=stage.game.campaign_loading.resume_reader()
	var can_resume=reader.load_game()
	stage.navigation.focus_key="continue" if can_resume else "new"
	stage.buttons.new.prefer(not can_resume)
	var resume=stage.buttons["continue"]
	resume.prefer(can_resume); resume.text=LABELS["continue"]
	for b in [resume,stage.room_buttons["continue"]]:
		b.disabled=not can_resume
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if can_resume else Control.CURSOR_ARROW
	if can_resume:
		var home=reader.data.stage=="home"
		resume.text+="    /    "+("第 %d 天"%int(reader.data.day) if home else "SAFE-07")
		resume.description=reader.FiveDay.field_title(reader.data) if home else "回到 SAFE-07 登记点"
	else:
		resume.description="还没有可读取的调查进度"
	var keys=stage.PRIMARY.filter(func(k): return not stage.buttons[k].disabled)
	for i in keys.size():
		var b=stage.buttons[keys[i]]
		b.focus_neighbor_top=b.get_path_to(stage.buttons[keys[posmod(i-1,keys.size())]])
		b.focus_neighbor_bottom=b.get_path_to(stage.buttons[keys[(i+1)%keys.size()]])
		b.focus_previous=b.focus_neighbor_top; b.focus_next=b.focus_neighbor_bottom
