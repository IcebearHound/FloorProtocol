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
	Appearance.button(b,primary)
	b.pressed.connect(callback); parent.add_child(b); return b

# The game follows a moving fader every frame. Commit its preference once
# when released, or if the user leaves this panel mid-drag.
class Tuning extends HSlider:
	var dragging=false
	var changed_in_drag=false
	var write: Callable
	var unit: String
	func tune(low: float,high: float,current: float,symbol: String):
		unit=symbol
		min_value=low
		max_value=high
		step=.00005 if unit=="×" else 1. if unit=="°" else .01
		value=current
	func readout(v: float) -> String:
		if unit=="×": return "%.2f×"%(v/.00185)
		if unit=="°": return str(roundi(v))+"°"
		return str(roundi(v*100))+unit
	func persist(game):
		write=game.save_settings
		drag_started.connect(func(): dragging=true)
		drag_ended.connect(func(_changed): flush())
		visibility_changed.connect(func():
			if not is_visible_in_tree(): flush())
		tree_exiting.connect(flush)
		value_changed.connect(func(_value):
			if dragging: changed_in_drag=true
			elif write.is_valid(): write.call())
	func flush():
		dragging=false
		if changed_in_drag and write.is_valid(): write.call()
		changed_in_drag=false
	func _notification(what):
		if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: flush()

class ModeChoice extends OptionButton:
	var sizes: OptionButton
	func changed(i: int):
		select(i)
		sizes.disabled=i==2

static func slider_row(g,parent: Control,title: String,low: float,high: float,current: float,callback: Callable,unit: String="%") -> HSlider:
	var r=row(parent,title); var slider=Tuning.new(); slider.name="Slider_"+title
	slider.tune(low,high,current,unit)
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER; slider.custom_minimum_size.y=42; slider.tooltip_text=title; r.add_child(slider)
	Appearance.fader(slider)
	slider.accessibility_name=title
	var value=label(r,"",17,true); value.custom_minimum_size.x=56; value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; value.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Bloodlines.type(value,Bloodlines.INDEX,19,Appearance.AMBER)
	var display=func(v): value.text=slider.readout(v)
	display.call(slider.value); slider.value_changed.connect(func(v): display.call(v); callback.call(v))
	slider.persist(g)
	return slider

static func toggle_row(parent: Control,title: String,g,key: String):
	var r=row(parent,title); var spacer=Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; r.add_child(spacer)
	var toggle=Button.new(); toggle.toggle_mode=true; toggle.name="Toggle_"+key; toggle.button_pressed=g.get(key); toggle.text="开启" if toggle.button_pressed else "关闭"; toggle.tooltip_text=title; toggle.custom_minimum_size=Vector2(90,41); r.add_child(toggle)
	Appearance.button(toggle)
	toggle.accessibility_name=title; toggle.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	toggle.toggled.connect(func(on): toggle.text="开启" if on else "关闭"; g.set(key,on); g.save_settings())
	return toggle

static func music_toggle(r: Control,g):
	var bus=AudioServer.get_bus_index("Music")
	var toggle=Button.new(); toggle.name="Toggle_music_enabled"; toggle.toggle_mode=true
	toggle.button_pressed=not AudioServer.is_bus_mute(bus)
	toggle.text="开启" if toggle.button_pressed else "关闭"; toggle.custom_minimum_size=Vector2(76,39)
	toggle.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	toggle.tooltip_text="只切换背景音乐，保留音量"; toggle.accessibility_name="播放背景音乐"
	toggle.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Appearance.button(toggle); r.add_child(toggle)
	toggle.toggled.connect(func(on): toggle.text="开启" if on else "关闭"; AudioServer.set_bus_mute(bus,not on); g.save_settings())

static func display_rows(parent: Control,g,compact=false):
	var display=g.display_settings
	var mode_row=row(parent,"显示模式")
	var mode=ModeChoice.new(); mode.name="DisplayMode"; mode.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for title in display.MODES: mode.add_item(title)
	mode_row.add_child(mode)
	if compact:
		var shortcut=Action.hint(&"","F11","全屏")
		shortcut.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mode_row.add_child(shortcut)
		label(shortcut,"全屏",15,true)
	var size_row=row(parent,"屏幕分辨率")
	var sizes=display.options()
	var resolution=OptionButton.new(); resolution.name="DisplayResolution"; resolution.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for value in sizes: resolution.add_item("%s × %s"%[value.x,value.y])
	resolution.select(sizes.find(display.resolution)); size_row.add_child(resolution)
	mode.sizes=resolution; mode.changed(display.mode)
	display.mode_changed.connect(mode.changed)
	mode.item_selected.connect(func(i): display.mode=i; display.apply(g.get_window()); g.save_settings())
	resolution.item_selected.connect(func(i): display.resolution=sizes[i]; display.apply(g.get_window()); g.save_settings())
	if compact:
		resolution.tooltip_text="窗口化全屏使用桌面分辨率"
		mode.tooltip_text="F11 切换全屏 / 窗口"
	else: label(parent,"窗口化全屏使用桌面分辨率 · F11 切换全屏 / 窗口",14,true)

static func content(parent: Control,g,close: Callable,subtitle: String,page_height: float=366,archive=null) -> VBoxContainer:
	var root=VBoxContainer.new(); root.name="SettingsContent"; root.size_flags_horizontal=Control.SIZE_EXPAND_FILL; root.theme=g.hud.theme; root.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; root.add_theme_constant_override("separation",14); parent.add_child(root)
	if g.phase in ["menu","lobby","connecting"]: root.theme=g.hud.menu_theme()
	var header=HBoxContainer.new(); root.add_child(header)
	var identity=VBoxContainer.new(); identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(identity)
	var imprint=label(identity,"07   /   FLOOR PROTOCOL",15)
	Bloodlines.type(imprint,Bloodlines.INDEX,15,Bloodlines.RED)
	var title=label(identity,"游戏设置",38); title.add_theme_font_override("font",Bloodlines.DISPLAY)
	var back=action(header,"返回  Esc",close,g.phase!="playing"); back.name="SettingsBack"; back.size_flags_vertical=Control.SIZE_SHRINK_CENTER; back.size_flags_horizontal=Control.SIZE_SHRINK_END
	var context=label(header,subtitle,16,true)
	context.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	context.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	header.move_child(context,1); header.add_theme_constant_override("separation",24)
	if archive!=null:
		var stamp=preload("res://scripts/deposit_imprint.gd").new()
		header.add_child(stamp)
		header.move_child(stamp,2)
		stamp.listen(archive)
	root.add_child(HSeparator.new())
	var columns=HBoxContainer.new(); columns.add_theme_constant_override("separation",24); root.add_child(columns)
	var tabs=VBoxContainer.new(); tabs.name="SettingsTabs"; tabs.custom_minimum_size.x=136; tabs.add_theme_constant_override("separation",6); columns.add_child(tabs)
	var pages=Control.new(); pages.name="SettingsPages"; pages.custom_minimum_size.y=page_height; pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL; columns.add_child(pages)
	var tab_buttons=[]; var tab_pages=[]; var group=ButtonGroup.new()
	for i in 4:
		var scroll=ScrollContainer.new(); scroll.name=["AudioPage","GraphicsPage","ControlsPage","SubtitlesPage"][i]; scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; pages.add_child(scroll)
		var page=VBoxContainer.new(); page.size_flags_horizontal=Control.SIZE_EXPAND_FILL; page.add_theme_constant_override("separation",10); scroll.add_child(page); scroll.visible=i==0; tab_pages.append(scroll)
		var tab=action(tabs,["声音","画面","操作","字幕"][i],func():
			for j in tab_pages.size(): tab_pages[j].visible=i==j
			for j in tab_buttons.size(): tab_buttons[j].set_pressed_no_signal(i==j))
		Appearance.instrument(tab,["声音","显示与亮度","操作与辅助","对话与配音"][i])
		tab.alignment=HORIZONTAL_ALIGNMENT_LEFT; tab.name="SettingsTab"+str(i); tab.toggle_mode=true; tab.button_group=group; tab.set_pressed_no_signal(i==0); tab_buttons.append(tab)
	var captions=tab_pages[3].get_child(0)
	var spool=preload("res://scripts/dialogue/playback_sample.gd").new()
	captions.add_child(spool)
	var sizes=row(captions,"字幕大小")
	var fonts=ButtonGroup.new()
	for n in 3:
		var option=action(sizes,["标准","加大","特大"][n],func():
			if g.subtitle_size==n: return
			g.subtitle_size=n
			g.save_settings())
		option.name="SubtitleSize"+str(n)
		option.toggle_mode=true; option.button_group=fonts
		option.set_pressed_no_signal(g.subtitle_size==n)
	toggle_row(captions,"加深字幕底色",g,"dark_subtitles")
	var replay=action(spool,"试听",spool.listen)
	spool.mount(g,replay)
	var audio=tab_pages[0].get_child(0)
	var monitor=preload("res://scripts/audition.gd").new()
	monitor.attach(tabs,tab_pages[0])
	audio.add_theme_constant_override("separation",7)
	for spec in [["主音量","Master"],["背景音乐","Music"],["环境与动作音效","SFX"],["界面音效","UI"],["对话与配音","Voice"]]:
		var bus=AudioServer.get_bus_index(spec[1])
		var fader=slider_row(g,audio,spec[0],0,1,db_to_linear(AudioServer.get_bus_volume_db(bus)),func(v):
			AudioServer.set_bus_volume_db(bus,linear_to_db(v))
			if spec[1]!="Music": AudioServer.set_bus_mute(bus,false))
		if spec[1]=="Voice": fader.name="Slider_对话提示音"
		var bar=fader.get_parent()
		bar.add_theme_constant_override("separation",12)
		bar.custom_minimum_size.y=49
		if spec[1]=="Music": music_toggle(bar,g)
		else: monitor.player.watch(fader,spec[0],spec[1])
	var subtitle_switch=toggle_row(audio,"声音方位",g,"noise_cues")
	subtitle_switch.tooltip_text="用短弧提示附近的声音。上方是面前，下方是身后。"
	subtitle_switch.custom_minimum_size.x=76
	var legend=subtitle_switch.get_parent().get_child(1)
	var strip=HBoxContainer.new()
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	legend.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.alignment=BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation",7)
	const Hear=preload("res://scripts/nearby_sounds.gd")
	for i in Hear.ICONS.size():
		var sample=Hear.new()
		sample.preview=i
		sample.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sample.custom_minimum_size=Vector2(24,24)
		strip.add_child(sample)
		var title_key=label(strip,Hear.ICONS[i],16,true)
		title_key.custom_minimum_size.x=48
		title_key.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var graphics=tab_pages[1].get_child(0)
	display_rows(graphics,g,true)
	graphics.add_theme_constant_override("separation",5)
	var brightness=slider_row(g,graphics,"游戏亮度",.65,1.5,g.game_brightness,g.set_game_brightness)
	Appearance.Exposure.new().attach(tabs,tab_pages[1],brightness)
	var shadow_buttons=[]; var quality_buttons=[]; var quality_group=ButtonGroup.new()
	var quality=row(graphics,"画质档次")
	for i in 3:
		var b=action(quality,g.RenderQuality.NAMES[i]+"  ·  "+["流畅","均衡","精细"][i],func():
			g.set_graphics_quality(i); g.save_settings()
			for j in quality_buttons.size(): quality_buttons[j].set_pressed_no_signal(i==j)
			for j in shadow_buttons.size(): shadow_buttons[j].set_pressed_no_signal(g.neighborhood_shadows==j))
		b.add_theme_font_size_override("font_size",16)
		b.name="Quality"+str(i); b.tooltip_text=g.RenderQuality.DESCRIPTIONS[i]; b.toggle_mode=true; b.button_group=quality_group; b.set_pressed_no_signal(g.graphics_quality==i); quality_buttons.append(b)
	var shadows=row(graphics,"街区阴影"); var shadow_group=ButtonGroup.new()
	for i in 3:
		var b=action(shadows,["完整","近景","关闭"][i],func(): g.set_neighborhood_shadows(i); g.save_settings())
		b.name="Shadows"+str(i); b.toggle_mode=true; b.button_group=shadow_group; b.set_pressed_no_signal(g.neighborhood_shadows==i); shadow_buttons.append(b)
	toggle_row(graphics,"恐怖画面滤镜",g,"horror_fx")
	if RenderingServer.get_current_rendering_method()!="forward_plus":
		var row_fx=graphics.get_child(-1)
		var mode=label(row_fx,"兼容模式",15,true)
		mode.tooltip_text="部分高级光影会自动简化"
		mode.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row_fx.move_child(mode,2)
	var controls=tab_pages[2].get_child(0)
	var response=slider_row(g,controls,"鼠标灵敏度",.0006,.004,g.sensitivity,func(v): g.sensitivity=v,"×")
	var view=slider_row(g,controls,"垂直视野",g.VIEW_MIN,g.VIEW_MAX,g.walking_fov,func(v): g.walking_fov=v,"°")
	var options=HBoxContainer.new(); options.add_theme_constant_override("separation",12); controls.add_child(options)
	for choice in [["镜头起伏","head_bob"],["点按奔跑","tap_to_run"],["点按蹲下","tap_to_crouch"],["反转纵轴","invert_y"]]:
		var side=VBoxContainer.new(); side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		options.add_child(side)
		var switch=toggle_row(side,choice[0],g,choice[1])
		var block=switch.get_parent(); block.add_theme_constant_override("separation",4)
		block.get_child(0).custom_minimum_size.x=76
		switch.custom_minimum_size.x=72
	var deck=preload("res://scripts/key_deck.gd").new()
	deck.attach(controls,g)
	Appearance.Sweep.new().attach(tabs,tab_pages[2],response,view,options.find_child("Toggle_invert_y",true,false),g.VIEW_DEFAULT,deck.entries.any(func(row): return row[0]=="鼠标左键"))
	for movement in ["Toggle_tap_to_run","Toggle_tap_to_crouch"]:
		options.find_child(movement,true,false).toggled.connect(func(_on): deck.refresh())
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
	if g.phase=="playing": root.add_child(HSeparator.new())
	var footer=VBoxContainer.new(); footer.name="SettingsActions"; footer.add_theme_constant_override("separation",10); root.add_child(footer)
	var focus_back=func():
		if is_instance_valid(back) and back.is_inside_tree(): back.grab_focus()
	focus_back.call_deferred()
	return footer

static func campaign(c):
	c.handbook.phone.backdrop.show()
	c.panel.position=Vector2(248,75); c.panel.size=Vector2(944,750); c.panel.set_deferred("size",Vector2(944,750)); c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	c.panel.add_theme_stylebox_override("panel",Appearance.panel(true))
	var resume=func(): c.request("close")
	var context=str(c.TITLES.get(c.public.stage,"本层须知"))
	if c.active and c.public.stage=="home":
		context="第 %d 天   /   %s   ·   %s"%[c.public.day,c.handbook.phone.time_text(),context]
	var footer=content(c.panel_body,c.game,resume,context,364 if c.game.practice else 338,c if c.game.authority else null)
	var actions=HBoxContainer.new(); actions.add_theme_constant_override("separation",10); footer.add_child(actions)
	action(actions,"继续游戏",resume,true)
	if c.game.authority: action(actions,"保存进度",func(): c.request("save","","pause"))
	action(footer,"保存并返回主菜单" if c.game.authority else "离开房间",func(): c.request("menu" if c.game.authority else "leave","","pause"))
	if not c.game.practice: action(footer,"请求 / 同意全体暂停" if not c.paused else "恢复世界",func(): c.request("pause_vote","","pause"))

static func build(h):
	var panel=PanelContainer.new(); panel.name="BloodlinesSettings"; var play=h.game.phase=="playing"
	panel.position=Vector2(236,121 if play else 180); panel.size=Vector2(968,658 if play else 540); panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel",Appearance.panel()); h.modal_controls.add_child(panel)
	var footer=content(panel,h.game,h.close_modal,"",348)
	if play:
		action(footer,"继续游戏",h.close_modal,true)
		action(footer,"返回主菜单",h.game.return_menu)
	else: footer.hide()
