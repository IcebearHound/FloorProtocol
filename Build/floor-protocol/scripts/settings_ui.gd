extends RefCounted
const Appearance=preload("res://scripts/settings_skin.gd")
const Bloodlines=preload("res://scripts/registry_skin.gd")
const Speech=preload("res://scripts/speech.gd")
const Action=preload("res://scripts/action_ui.gd")

static func label(parent: Control,text: String,size: int=18,muted: bool=false) -> Label:
	var l=Label.new(); l.text=text; l.add_theme_font_size_override("font_size",size)
	if muted: l.add_theme_color_override("font_color",Bloodlines.MUTED)
	parent.add_child(l); return l

static func row(parent: Control,title: String) -> HBoxContainer:
	var r=HBoxContainer.new(); r.custom_minimum_size.y=44; r.add_theme_constant_override("separation",20); parent.add_child(r)
	var caption=label(r,title); caption.custom_minimum_size.x=138; caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return r

static func action(parent: Control,text: String,callback: Callable,primary: bool=false) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size.y=46; b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if primary: b.theme_type_variation="BloodlinesPrimary"
	b.pressed.connect(callback); parent.add_child(b); return b

static func slider_row(parent: Control,title: String,low: float,high: float,current: float,callback: Callable) -> HSlider:
	var r=row(parent,title); var slider=HSlider.new(); slider.name="Slider_"+title
	slider.min_value=low; slider.max_value=high; slider.step=.00005 if title=="鼠标灵敏度" else .01; slider.value=current
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER; slider.custom_minimum_size.y=42; slider.tooltip_text=title; r.add_child(slider)
	var value=label(r,"",17,true); value.custom_minimum_size.x=56; value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; value.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var display=func(v): value.text=("%.2f×"%(v/.00185)) if high<.01 else str(roundi(v*100))+"%"
	display.call(slider.value); slider.value_changed.connect(func(v): display.call(v); callback.call(v))
	return slider

static func toggle_row(parent: Control,title: String,g,key: String):
	var r=row(parent,title); var spacer=Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; r.add_child(spacer)
	var toggle=CheckButton.new(); toggle.name="Toggle_"+key; toggle.button_pressed=g.get(key); toggle.text="开启" if toggle.button_pressed else "关闭"; toggle.tooltip_text=title; toggle.custom_minimum_size.x=112; r.add_child(toggle)
	toggle.toggled.connect(func(on): toggle.text="开启" if on else "关闭"; g.set(key,on); g.save_settings())
	return toggle

static func music_toggle(parent: Control,g):
	var r=row(parent,"播放背景音乐"); var spacer=Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; r.add_child(spacer)
	var bus=AudioServer.get_bus_index("Music")
	var toggle=CheckButton.new(); toggle.name="Toggle_music_enabled"; toggle.button_pressed=not AudioServer.is_bus_mute(bus)
	toggle.text="开启" if toggle.button_pressed else "关闭"; toggle.custom_minimum_size.x=112; toggle.tooltip_text="只切换背景音乐，保留音量"; r.add_child(toggle)
	toggle.toggled.connect(func(on): toggle.text="开启" if on else "关闭"; AudioServer.set_bus_mute(bus,not on); g.save_settings())

static func display_rows(parent: Control,g):
	var display=g.display_settings
	var mode_row=row(parent,"显示模式")
	var mode=OptionButton.new(); mode.name="DisplayMode"; mode.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for title in display.MODES: mode.add_item(title)
	mode.select(display.mode); mode_row.add_child(mode)
	var size_row=row(parent,"屏幕分辨率")
	var sizes=display.options()
	var resolution=OptionButton.new(); resolution.name="DisplayResolution"; resolution.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for value in sizes: resolution.add_item("%s × %s"%[value.x,value.y])
	resolution.select(sizes.find(display.resolution)); resolution.disabled=display.mode==2; size_row.add_child(resolution)
	mode.item_selected.connect(func(i): display.mode=i; display.apply(g.get_window()); resolution.disabled=i==2; g.save_settings())
	resolution.item_selected.connect(func(i): display.resolution=sizes[i]; display.apply(g.get_window()); g.save_settings())
	label(parent,"窗口化全屏使用桌面分辨率 · F11 切换全屏 / 窗口",14,true)

static func content(parent: Control,g,close: Callable,subtitle: String,page_height: float=366) -> VBoxContainer:
	var root=VBoxContainer.new(); root.name="SettingsContent"; root.size_flags_horizontal=Control.SIZE_EXPAND_FILL; root.theme=Appearance.build(g.hud.theme); root.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; root.add_theme_constant_override("separation",14); parent.add_child(root)
	if g.phase in ["menu","lobby","connecting"]: root.theme=g.hud.menu_theme()
	var header=HBoxContainer.new(); root.add_child(header)
	var identity=VBoxContainer.new(); identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(identity)
	var imprint=label(identity,"SYSTEM   /   PREFERENCES",15)
	Bloodlines.type(imprint,Bloodlines.INDEX,15,Bloodlines.RED)
	var title=label(identity,"游戏设置",38); title.add_theme_font_override("font",Bloodlines.DISPLAY)
	var back=action(header,"返回  Esc",close); back.name="SettingsBack"; back.size_flags_vertical=Control.SIZE_SHRINK_CENTER; back.size_flags_horizontal=Control.SIZE_SHRINK_END
	label(root,subtitle,15,true); root.add_child(HSeparator.new())
	var columns=HBoxContainer.new(); columns.add_theme_constant_override("separation",24); root.add_child(columns)
	var tabs=VBoxContainer.new(); tabs.name="SettingsTabs"; tabs.custom_minimum_size.x=136; tabs.add_theme_constant_override("separation",6); columns.add_child(tabs)
	var pages=Control.new(); pages.name="SettingsPages"; pages.custom_minimum_size.y=page_height; pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL; columns.add_child(pages)
	var tab_buttons=[]; var tab_pages=[]; var group=ButtonGroup.new()
	for i in 3:
		var scroll=ScrollContainer.new(); scroll.name=["AudioPage","GraphicsPage","ControlsPage"][i]; scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; pages.add_child(scroll)
		var page=VBoxContainer.new(); page.size_flags_horizontal=Control.SIZE_EXPAND_FILL; page.add_theme_constant_override("separation",10); scroll.add_child(page); scroll.visible=i==0; tab_pages.append(scroll)
		var tab=action(tabs,["声音","画面","操作"][i],func():
			for j in tab_pages.size(): tab_pages[j].visible=i==j
			for j in tab_buttons.size(): tab_buttons[j].set_pressed_no_signal(i==j))
		tab.alignment=HORIZONTAL_ALIGNMENT_LEFT; tab.name="SettingsTab"+str(i); tab.toggle_mode=true; tab.button_group=group; tab.set_pressed_no_signal(i==0); tab_buttons.append(tab)
	var audio=tab_pages[0].get_child(0)
	music_toggle(audio,g)
	for spec in [["主音量","Master"],["背景音乐","Music"],["环境与动作音效","SFX"],["界面音效","UI"],["对话与配音","Voice"]]:
		var bus=AudioServer.get_bus_index(spec[1])
		slider_row(audio,spec[0],0,1,db_to_linear(AudioServer.get_bus_volume_db(bus)),func(v):
			AudioServer.set_bus_volume_db(bus,linear_to_db(v))
			if spec[1]!="Music": AudioServer.set_bus_mute(bus,false)
			g.save_settings())
	label(audio,"拖动滑条调整音量，界面操作可试听反馈。",14,true)
	var graphics=tab_pages[1].get_child(0)
	display_rows(graphics,g)
	slider_row(graphics,"游戏亮度",.65,1.5,g.game_brightness,func(v): g.set_game_brightness(v); g.save_settings())
	var shadow_buttons=[]; var quality_buttons=[]; var quality_group=ButtonGroup.new()
	var quality=row(graphics,"画质档次")
	var description=Label.new(); description.text=g.RenderQuality.DESCRIPTIONS[g.graphics_quality]; description.add_theme_font_size_override("font_size",14); description.add_theme_color_override("font_color",Bloodlines.MUTED); description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for i in 3:
		var b=action(quality,g.RenderQuality.NAMES[i],func():
			g.set_graphics_quality(i); g.save_settings(); description.text=g.RenderQuality.DESCRIPTIONS[i]
			for j in quality_buttons.size(): quality_buttons[j].set_pressed_no_signal(i==j)
			for j in shadow_buttons.size(): shadow_buttons[j].set_pressed_no_signal(g.neighborhood_shadows==j))
		b.name="Quality"+str(i); b.tooltip_text=g.RenderQuality.DESCRIPTIONS[i]; b.toggle_mode=true; b.button_group=quality_group; b.set_pressed_no_signal(g.graphics_quality==i); quality_buttons.append(b)
	graphics.add_child(description)
	var shadows=row(graphics,"街区阴影"); var shadow_group=ButtonGroup.new()
	for i in 3:
		var b=action(shadows,["完整","近景","关闭"][i],func(): g.set_neighborhood_shadows(i); g.save_settings())
		b.name="Shadows"+str(i); b.toggle_mode=true; b.button_group=shadow_group; b.set_pressed_no_signal(g.neighborhood_shadows==i); shadow_buttons.append(b)
	toggle_row(graphics,"恐怖画面滤镜",g,"horror_fx")
	label(graphics,"F11  切换全屏 / 窗口",15,true)
	if RenderingServer.get_current_rendering_method()!="forward_plus": label(graphics,"兼容模式下，部分高级光影会自动简化。",14,true)
	var controls=tab_pages[2].get_child(0)
	slider_row(controls,"鼠标灵敏度",.0006,.004,g.sensitivity,func(v): g.sensitivity=v; g.save_settings())
	var options=HBoxContainer.new(); options.add_theme_constant_override("separation",16); controls.add_child(options)
	for choice in [["镜头起伏","head_bob"],["点按切换奔跑","tap_to_run"]]:
		var side=VBoxContainer.new(); side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		options.add_child(side)
		var switch=toggle_row(side,choice[0],g,choice[1])
		var block=switch.get_parent(); block.add_theme_constant_override("separation",4)
		block.get_child(0).custom_minimum_size.x=110
	var deck=preload("res://scripts/key_deck.gd").new()
	deck.attach(controls,g)
	options.find_child("Toggle_tap_to_run",true,false).toggled.connect(func(_on): deck.refresh())
	var key_guide=VBoxContainer.new(); key_guide.add_theme_constant_override("separation",3); controls.add_child(key_guide)
	if is_instance_valid(g.guidance) and g.guidance.campaign_facility():
		var release=Action.hint(&"","F1","释放鼠标")
		release.name="FacilityReleasePointerGuide"
		release.set_meta("action_id",&"release_pointer")
		var mark: Texture2D=g.hud.facility_release_mark()
		if mark!=null:
			var icon=TextureRect.new(); icon.texture=mark; icon.custom_minimum_size=Vector2(20,20)
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter=Control.MOUSE_FILTER_IGNORE; release.add_child(icon)
		key_guide.add_child(release)
	if not deck.route:
		var voice=HBoxContainer.new(); voice.add_theme_constant_override("separation",12)
		key_guide.add_child(voice)
		voice.add_child(Action.hint(&"","Y","附近发言"))
		var warning=label(voice,"声音会被模仿",16,true)
		warning.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var phrases=GridContainer.new(); phrases.columns=2; phrases.add_theme_constant_override("h_separation",12)
		key_guide.add_child(phrases)
		var lines=Speech.QUICK if is_instance_valid(g.subway) and g.subway.active() else Speech.FLOOR_QUOTES
		for index in lines.size():
			phrases.add_child(Action.hint(&"",OS.get_keycode_string(Speech.QUICK_KEYS[index]),lines[index]))
	root.add_child(HSeparator.new()); label(root,"设置即时生效 · 自动保存",14,true)
	var footer=VBoxContainer.new(); footer.name="SettingsActions"; footer.add_theme_constant_override("separation",10); root.add_child(footer)
	var focus_back=func():
		if is_instance_valid(back) and back.is_inside_tree(): back.grab_focus()
	focus_back.call_deferred()
	return footer

static func campaign(c):
	c.handbook.phone.backdrop.show()
	c.panel.position=Vector2(290,50); c.panel.size=Vector2(860,800); c.panel.set_deferred("size",Vector2(860,800)); c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	c.panel.add_theme_stylebox_override("panel",Appearance.panel())
	var resume=func(): c.request("close")
	var footer=content(c.panel_body,c.game,resume,c.TITLES.get(c.public.stage,"本层须知"),340 if c.game.practice else 270)
	var actions=HBoxContainer.new(); actions.add_theme_constant_override("separation",10); footer.add_child(actions)
	action(actions,"继续游戏",resume,true)
	if c.game.authority: action(actions,"保存进度",func(): c.request("save","","pause"))
	action(footer,"保存并返回主菜单" if c.game.authority else "离开房间",func(): c.request("menu" if c.game.authority else "leave","","pause"))
	if not c.game.practice: action(footer,"请求 / 同意全体暂停" if not c.paused else "恢复世界",func(): c.request("pause_vote","","pause"))

static func build(h):
	var panel=PanelContainer.new(); panel.name="BloodlinesSettings"; panel.position=Vector2(236,99); panel.size=Vector2(968,702); panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel",Appearance.panel()); h.modal_controls.add_child(panel)
	var footer=content(panel,h.game,h.close_modal,"本层须知  /  值守偏好")
	action(footer,"继续游戏" if h.game.phase=="playing" else "完成设置",h.close_modal,true)
	if h.game.phase=="playing": action(footer,"返回主菜单",h.game.return_menu)
