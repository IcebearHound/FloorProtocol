extends RefCounted
const Appearance=preload("res://scripts/settings_skin.gd")
const Bloodlines=preload("res://scripts/registry_skin.gd")
const Speech=preload("res://scripts/speech.gd")
const Action=preload("res://scripts/action_ui.gd")

const Caps=preload("res://scripts/pad_caps.gd")
const Break=preload("res://scripts/watch_break.gd")

class ReturnKey extends Button:
	func _ready():
		Caps.watch(refresh)
		refresh()
	func refresh(): Appearance.keycap(self,Caps.label("Esc"))

static func label(parent: Control,text: String,size: int=26,muted: bool=false) -> Label:
	var l=Label.new(); l.text=text; l.add_theme_font_size_override("font_size",size)
	if muted: l.add_theme_color_override("font_color",Bloodlines.MUTED)
	parent.add_child(l); return l

static func row(parent: Control,title: String,phone=false) -> HBoxContainer:
	var r=HBoxContainer.new() if phone else Appearance.SettingLine.new()
	r.custom_minimum_size.y=44 if phone else 57
	r.add_theme_constant_override("separation",20)
	parent.add_child(r)
	var caption=label(r,title if phone else "    "+title,18 if phone else 29)
	if not phone: Bloodlines.type(caption,Appearance.bold(),29,Appearance.PAPER)
	caption.custom_minimum_size.x=138 if phone else 225
	caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return r

static func action(parent: Control,text: String,callback: Callable,primary: bool=false,button: Button=null) -> Button:
	var b=button if button else Button.new()
	b.text=text; b.custom_minimum_size.y=56; b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if primary: b.theme_type_variation="BloodlinesPrimary"
	Appearance.button(b,primary)
	parent.add_child(b)
	if callback.is_valid(): b.pressed.connect(callback)
	return b

# The game follows a moving fader every frame. Commit its preference once
# when released, or if the user leaves this panel mid-drag.
class Tuning extends HSlider:
	var dragging=false
	var changed_in_drag=false
	var write: Callable
	var on_commit: Callable
	var output: Label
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
	func restore(v: float):
		set_value_no_signal(v)
		output.text=readout(value)
		get_node("Fader").queue_redraw()
	func commit():
		if not write.is_valid(): return
		if on_commit.is_valid(): on_commit.call(value)
		write.call()
	func persist(game):
		write=game.save_settings
		drag_started.connect(func(): dragging=true)
		drag_ended.connect(func(_changed): flush())
		visibility_changed.connect(func():
			if not is_visible_in_tree(): flush())
		tree_exiting.connect(flush)
		value_changed.connect(func(_value):
			if dragging: changed_in_drag=true
			else: commit())
	func flush():
		dragging=false
		if changed_in_drag: commit()
		changed_in_drag=false
	func _notification(what):
		if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: flush()

class ModeChoice extends OptionButton:
	var sizes: OptionButton
	var preferred: int
	var desktop: int
	func changed(i: int):
		select(i)
		sizes.disabled=i==2
		sizes.select(desktop if i==2 and desktop>=0 else preferred)
		for arrow in sizes.get_parent().get_children():
			if arrow is Button and arrow!=sizes: arrow.disabled=sizes.disabled

static func slider_row(g,parent: Control,title: String,low: float,high: float,current: float,callback: Callable,unit: String="%") -> Tuning:
	var r=row(parent,title); var slider=Tuning.new(); slider.name="Slider_"+title
	slider.tune(low,high,current,unit)
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER; slider.custom_minimum_size.y=42; r.add_child(slider)
	Appearance.fader(slider)
	slider.accessibility_name=title
	var value=label(r,"",17,true); value.custom_minimum_size.x=112; value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; value.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Bloodlines.type(value,Bloodlines.INDEX,28,Appearance.AMBER)
	var inset=StyleBoxEmpty.new()
	inset.content_margin_right=33
	value.add_theme_stylebox_override("normal",inset)
	slider.output=value
	value.text=slider.readout(slider.value)
	slider.value_changed.connect(func(v):
		value.text=slider.readout(v)
		if callback.is_valid(): callback.call(v))
	slider.persist(g)
	return slider

static func toggle_row(parent: Control,title: String,g,key: String):
	var r=row(parent,title); var spacer=Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; r.add_child(spacer)
	var toggle=Button.new(); toggle.toggle_mode=true; toggle.name="Toggle_"+key; toggle.button_pressed=g.get(key); toggle.text="开启" if toggle.button_pressed else "关闭"; toggle.custom_minimum_size=Vector2(138,48); r.add_child(toggle)
	toggle.size_flags_vertical=Control.SIZE_SHRINK_CENTER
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
	var mode_row=row(parent,"显示模式",not compact)
	var mode=ModeChoice.new(); mode.name="DisplayMode"; mode.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for title in display.MODES: mode.add_item(title)
	mode_row.add_child(mode)
	var size_row=row(parent,"屏幕分辨率",not compact)
	var sizes=display.options()
	var resolution=OptionButton.new(); resolution.name="DisplayResolution"; resolution.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for value in sizes: resolution.add_item("%s × %s"%[value.x,value.y])
	resolution.select(sizes.find(display.resolution)); size_row.add_child(resolution)
	if compact:
		mode.accessibility_name="显示模式"
		resolution.accessibility_name="屏幕分辨率"
		Appearance.stepper(mode)
		Appearance.stepper(resolution)
	mode.sizes=resolution
	mode.preferred=resolution.selected
	mode.desktop=sizes.find(DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())) if DisplayServer.get_name()!="headless" else -1
	mode.changed(display.mode)
	display.mode_changed.connect(mode.changed)
	mode.item_selected.connect(func(i): display.mode=i; display.apply(g.get_window()); g.save_settings())
	resolution.item_selected.connect(func(i): mode.preferred=i; display.resolution=sizes[i]; display.apply(g.get_window()); g.save_settings())
	if not compact: label(parent,"窗口化全屏使用桌面分辨率 · F11 切换全屏 / 窗口",14,true)

const Monitor=preload("res://scripts/settings_monitor.gd")
const TABS=["声音","显示","控制","字幕","画面","光影","手柄","暂停菜单","鼠标"]
const PAGES=["AudioPage","GraphicsPage","ControlsPage","SubtitlesPage","DetailPage","LightingPage","PadPage","DutyPage","MousePage"]
const INTRO=[
	"试听只在本机播放。",
	"调到刚好能辨认暗部掌纹。",
	"",
	"试听来电，检查字幕是否清晰。",
	"切换预设会重置图形和光影，不影响 FSR 2.2。",
	"室外掉帧时，先缩短阴影距离。",
	"按键试亮。也可以用鼠标拖动摇杆。",
	"",
	"E 交互，左键次操作或攻击，中键放大，右键使用物品。"
]

static func selector(parent: Control,title: String,key: String,items: Array,selected: int,callback: Callable,scope: Monitor,hint: String,cost: String="") -> OptionButton:
	var line=row(parent,title)
	var picker=OptionButton.new()
	picker.name="Select_"+key
	picker.accessibility_name=title
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for item in items: picker.add_item(str(item))
	picker.select(selected)
	line.add_child(picker)
	Appearance.stepper(picker)
	picker.item_selected.connect(callback)
	scope.guide(picker,title,hint,cost)
	return picker

static func display_page(page: Control,g,scope: Monitor,bar: HBoxContainer):
	var display=g.display_settings
	display_rows(page,g,true)
	scope.guide(page.find_child("DisplayMode",true,false),"显示模式","按 F11 切换全屏与窗口。")
	scope.guide(page.find_child("DisplayResolution",true,false),"屏幕分辨率","无边框全屏使用桌面分辨率。")
	var caps=[]
	for value in display.LIMITS: caps.append("不限" if value==0 else "%d FPS"%value)
	selector(page,"帧率上限","fps",caps,display.LIMITS.find(display.fps),func(i):
		display.fps=display.LIMITS[i]
		Engine.max_fps=display.fps
		g.save_settings(),scope,"限制帧率可降低功耗和风扇噪声。")
	selector(page,"垂直同步","vsync",["关闭","开启"],int(display.vsync),func(i):
		display.vsync=i==1
		display.sync_window(g.get_window())
		g.save_settings(),scope,"减少画面撕裂，可能增加操作延迟。")
	var brightness=slider_row(g,page,"游戏亮度",.65,1.5,g.game_brightness,g.set_game_brightness)
	var strip=Appearance.Exposure.new()
	strip.contrast=display.contrast
	strip.attach(scope.instruments,page.get_parent(),brightness)
	brightness.value_changed.connect(func(_v): scope.grade())
	var colors=[brightness]
	scope.guide(brightness,"游戏亮度",INTRO[1])
	for spec in [["对比度","contrast",.7,1.3,"暗处细节不清时，试着调低。"],["饱和度","saturation",0.,1.5,"调到零，场景会变为黑白。"]]:
		var fader=slider_row(g,page,spec[0],spec[2],spec[3],display.get(spec[1]),func(v):
			display.set(spec[1],v)
			strip.contrast=display.contrast
			strip.queue_redraw()
			g.apply_color())
		fader.value_changed.connect(func(_v): scope.grade())
		colors.append(fader)
		scope.guide(fader,spec[0],spec[4])
	var reset=action(bar,"重置色彩",func():
		for fader in colors: fader.value=1.)
	reset.name="ResetGrade"
	Appearance.keycap(reset,"R",KEY_R)
	reset.visible=page.is_visible_in_tree()
	page.visibility_changed.connect(func(): reset.visible=page.is_visible_in_tree())

static func segmented(parent: Control,title: String,prefix: String,items: Array,select: Callable,scope: Monitor,description: String,cost: String="") -> Array:
	var line=row(parent,title)
	line.get_child(0).custom_minimum_size.x=185
	var buttons=[]
	var group=ButtonGroup.new()
	line.add_theme_constant_override("separation",8)
	for i in items.size():
		var b=action(line,items[i],select.bind(i))
		b.name=prefix+str(i)
		b.toggle_mode=true
		b.button_group=group
		b.accessibility_name=title+" "+items[i]
		scope.guide(b,title,description,cost)
		buttons.append(b)
	return buttons

static func sync_resolution(g,controls: Dictionary,binding: Dictionary):
	var temporal=g.fsr2.mode>0
	var scale=g.RenderQuality.value(g.graphics_quality,g.graphics_detail,"scale")
	var spatial=not temporal and scale<100.
	# Old presets and manual scaling are not 1:1. Keep the five choices,
	# with no selection until the player explicitly chooses one of them.
	if not temporal and scale!=100.:
		controls.mode.select(-1)
		controls.mode.text="手动缩放"
	else:
		controls.mode.select(g.fsr2.mode)
	var strength: Tuning=controls.strength
	strength.get_parent().visible=not spatial
	strength.editable=temporal
	strength.get_parent().modulate.a=1. if temporal else .55
	if not is_equal_approx(strength.value,g.fsr2.sharpness): strength.restore(g.fsr2.sharpness)
	binding.scale.get_parent().visible=not temporal
	binding.aa.get_parent().visible=not temporal
	binding.upscale.get_parent().visible=spatial
	binding.upscale.disabled=not spatial

static func detail_pages(image: Control,light: Control,g,scope: Monitor,bar: HBoxContainer):
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var binding={}
	var resolution={}
	var quality=[]
	var shadows=[]
	var snapshot=func(): return [g.graphics_quality,g.neighborhood_shadows,g.graphics_detail,g.fsr2.mode,g.fsr2.sharpness,g.horror_fx]
	var initial=snapshot.call().duplicate(true)
	var revert=action(bar,"撤销调整",Callable())
	revert.name="RevertDetail"
	Appearance.keycap(revert,"R",KEY_R)
	var refresh=func():
		quality[0].get_parent().get_child(0).text="    自定义画质" if g.custom_quality() else "    画质预设"
		for i in 3:
			quality[i].set_pressed_no_signal(not g.custom_quality() and g.graphics_quality==i)
			shadows[i].set_pressed_no_signal(g.neighborhood_shadows==i)
		for key in binding:
			var setting=g.RenderQuality.value(g.graphics_quality,g.graphics_detail,key)
			binding[key].select(g.RenderQuality.SCALES.find(float(setting)) if key in ["scale","gl_scale"] else setting)
		if forward: sync_resolution(g,resolution,binding)
		scope.sync_quality()
		revert.disabled=initial==snapshot.call()
	var commit=func():
		refresh.call()
		g.save_settings()
	var show_revert=func(): revert.visible=image.is_visible_in_tree() or light.is_visible_in_tree()
	image.visibility_changed.connect(show_revert)
	light.visibility_changed.connect(show_revert)
	show_revert.call()
	quality.append_array(segmented(image,"画质预设","Quality",["流畅","均衡","精细"],func(i):
		g.set_graphics_quality(i)
		commit.call(),scope,INTRO[4]))
	if forward:
		resolution.mode=selector(image,"AMD FSR","fsr2",g.fsr2.MODES,0,func(i):
			g.set_fsr2_mode(i)
			commit.call(),scope,"提高帧率可选质量档，保留原始像素可选原生抗锯齿。","FSR 2.2")
		var strength=slider_row(g,image,"锐化强度",0.,1.,g.fsr2.sharpness,Callable())
		resolution.strength=strength
		strength.value_changed.connect(scope.sharpness)
		# Commit on release (or a keyboard step) as advertised. Older
		# preview editors also rebuild the targets on each change.
		strength.on_commit=func(v):
			g.fsr2.sharpness=v
			if g.fsr2.mode>0: g.fsr2.apply_sharpness(g.get_viewport())
			revert.disabled=initial==snapshot.call()
		scope.guide(strength,"锐化强度","开启 FSR 2.2 后向右拖动，松开查看效果。0% 关闭锐化。")
	var scales=[]
	for value in g.RenderQuality.SCALES:
		scales.append("100%   原生" if value==100. else "112.5%" if value==112.5 else "%d%%"%value)
	var image_options=[
		["渲染比例","scale" if forward else "gl_scale",scales,"降低比例能提高帧率，界面仍然清晰。","开销高"],
		["抗锯齿","aa",["关闭","FXAA","SMAA"],"FXAA 更快，SMAA 更适合细线条。","开销低"] if forward else ["多重采样","msaa",["关闭","MSAA  2×","MSAA  4×"],"减少轮廓锯齿，但会占用更多显存。","开销高"],
		["各向异性过滤","filter",["关闭","2×","4×","8×","16×"],"让斜向延伸的地砖和标线更清晰。","开销低"],
		["远景模型细节","lod",["精简","标准","精细"],"提高档次可保留更多远处模型细节。","开销中"]
	]
	if forward:
		image_options.insert(1,["画面放大","upscale",["双线性","FSR 1.0   ·   柔和","FSR 1.0   ·   标准","FSR 1.0   ·   锐利"],"放大后出现白边时，试试柔和档。","开销低"])
	shadows.append_array(segmented(light,"街区阴影","Shadows",["完整  55 m","近景  30 m","关闭"],func(i):
		g.set_neighborhood_shadows(i)
		commit.call(),scope,"只影响室外日光，不影响手电筒。","开销高"))
	var light_options=[
		["阴影分辨率","atlas",["1024 × 1024","2048 × 2048","4096 × 4096"],"提高分辨率可减少阴影边缘的锯齿。","显存占用高"],
		["阴影柔化","softness",["硬边","低","中","高"],"柔化投影边缘，减轻台阶感。","开销中"]
	]
	var effects=[
		["环境光遮蔽","ao",["关闭","标准","增强"],"加深墙角和物体接触处的阴影。","开销中"],
		["间接光照","indirect",["关闭","开启"],"让明亮表面的反光照亮周围物体。","开销高"],
		["辉光","glow",["关闭","轻微","明显"],"调节灯管和路灯周围的光晕。","开销低"],
		["体积雾","fog",["关闭","开启"],"仅影响局部雾效，不改变剧情天气。","开销高"]
	]
	for spec in image_options+light_options+(effects if forward else []):
		var key=spec[1]
		var page=image if spec in image_options else light
		binding[key]=selector(page,spec[0],key,spec[2],0,func(i):
			g.set_graphics_detail(key,g.RenderQuality.SCALES[i] if key in ["scale","gl_scale"] else i)
			commit.call(),scope,spec[3],spec[4])
	if not forward: label(light,"兼容模式仅支持阴影调整。",23,true)
	var film=toggle_row(image,"恐怖画面滤镜",g,"horror_fx")
	film.toggled.connect(func(_on): refresh.call())
	revert.pressed.connect(func():
		g.horror_fx=initial[5]
		film.set_pressed_no_signal(g.horror_fx)
		film.text="开启" if g.horror_fx else "关闭"
		# A filter-only undo does not need to rebuild the scene's materials.
		if initial!=snapshot.call():
			g.graphics_quality=initial[0]
			g.neighborhood_shadows=initial[1]
			g.graphics_detail=initial[2].duplicate()
			g.fsr2.mode=initial[3]
			g.fsr2.sharpness=initial[4]
			g.apply_render_quality(true)
		commit.call())
	scope.guide(film,"恐怖画面滤镜","关闭后停用红灯闪动和监控干扰。")
	refresh.call()

static func mouse_page(parent: Control,g,scope: Monitor,deck: Control):
	var station=preload("res://scripts/mouse_station.gd").new()
	station.attach(parent,g.field_mouse)
	for i in 2:
		var change=func(selected):
			g.field_mouse.keys[i]=g.field_mouse.KEYS[selected]
			station.update_names()
			g.save_settings()
		selector(parent,["后侧键  4","前侧键  5"][i],"thumb_"+str(i),g.field_mouse.TITLES,g.field_mouse.KEYS.find(g.field_mouse.keys[i]),change,scope,"现场按住与原键等效。提示仍显示原键。")
	var study=toggle_row(parent,"点按细看",g,"tap_to_study")
	study.toggled.connect(func(_on): deck.refresh())
	scope.guide(study,"点按细看","点一下鼠标中键放大，再点恢复。奔跑时自动松开。")
	var reverse=toggle_row(parent,"换手反向",g,"reverse_belt")
	scope.guide(reverse,"换手反向","只改变滚轮切换快捷格的方向。")

static func pad_page(scroll: ScrollContainer,instruments: VBoxContainer,options: Control,g):
	var panel=scroll.get_child(0)
	panel.add_theme_constant_override("separation",12)
	const Controller=preload("res://scripts/pad_station.gd")
	var station=Controller.new()
	station.attach(panel,g)
	var guide=Controller.PanelKeys.new()
	guide.attach(station,instruments)
	guide.visible=scroll.visible
	scroll.visibility_changed.connect(func(): guide.visible=scroll.is_visible_in_tree())
	var faders=VBoxContainer.new()
	faders.add_theme_constant_override("separation",10)
	panel.add_child(faders)
	slider_row(g,faders,"右摇杆灵敏度",.4,1.8,g.pad_speed,func(v): g.pad_speed=v)
	var buzz=slider_row(g,faders,"震动强度",0.,1.,g.pad_rumble,func(v): g.pad_rumble=v)
	buzz.tooltip_text="调到 0% 关闭震动"
	# A second view of the exact same switches, not a second saved value
	# or callback. The keyboard deck and sight glass still observe these.
	var switches=HBoxContainer.new()
	switches.add_theme_constant_override("separation",10)
	panel.add_child(switches)
	for choice in [["反转纵轴","invert_y"],["点按奔跑","tap_to_run"],["点按蹲下","tap_to_crouch"]]:
		var original=options.find_child("Toggle_"+choice[1],true,false)
		var b=action(switches,choice[0],func(): original.button_pressed=not original.button_pressed)
		b.name="PadToggle_"+choice[1]; b.toggle_mode=true
		b.custom_minimum_size.y=60
		b.tooltip_text=choice[0]+" · 与键鼠共用"
		var sync=func(on):
			b.set_pressed_no_signal(on)
			b.text=choice[0]+("  ·  开" if on else "  ·  关")
			station.refresh()
		original.toggled.connect(sync)
		sync.call(original.button_pressed)

static func achievements(parent: Control,g) -> Button:
	var stamps=action(parent,"夜班成就",Callable())
	stamps.name="PauseAchievements"
	stamps.pressed.connect(func():
		g.sound.ui("open")
		g.hud.achievements.show_album(stamps))
	return stamps

static func content(parent: Control,g,close: Callable,subtitle: String,chapter=null) -> VBoxContainer:
	var root=VBoxContainer.new()
	root.name="SettingsContent"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.theme=g.hud.menu_theme() if g.phase in ["menu","lobby","connecting"] else g.hud.theme
	root.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var in_game=g.phase=="playing" or not subtitle.is_empty()
	root.add_theme_constant_override("separation",6 if in_game else 25)
	root.alignment=BoxContainer.ALIGNMENT_CENTER
	parent.add_child(root)
	var header=Break.Heading.new() if chapter else Appearance.Masthead.new()
	header.title_font=Appearance.bold()
	if not in_game: header.custom_minimum_size.y=144
	root.add_child(header)
	if in_game and not chapter:
		var stamps=achievements(header,g)
		stamps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		stamps.offset_left=-211; stamps.offset_right=-22
		stamps.offset_top=34; stamps.offset_bottom=92
	var context: Label
	if chapter or not subtitle.is_empty():
		context=label(header,subtitle,22)
		context.position=Vector2(290,11)
	var tabs=HBoxContainer.new()
	tabs.name="SettingsTabs"
	tabs.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	tabs.add_theme_constant_override("separation",18)
	root.add_child(tabs)
	var columns=HBoxContainer.new()
	columns.add_theme_constant_override("separation",104)
	root.add_child(columns)
	var pages=Control.new()
	pages.name="SettingsPages"
	pages.custom_minimum_size=Vector2(692,503)
	columns.add_child(pages)
	var bar=HBoxContainer.new()
	bar.add_theme_constant_override("separation",46)
	root.add_child(bar)
	var back=action(bar,"返回",close,false,ReturnKey.new())
	back.name="SettingsBack"
	var scope=Monitor.new()
	scope.mount(columns,g)
	scope.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var tab_buttons={}
	var tab_pages={}
	var group=ButtonGroup.new()
	var order=[4,1,5,0,2,8,6,3]
	var landing=7 if chapter else 0
	var sheet=Break.new() if chapter else null
	if chapter: order.push_front(landing)
	# The pause menu owns the landing page. Do not construct eight hidden
	# menus and connect their devices to every short glance at the watch.
	# Leave the standalone settings entry point fully populated.
	var space=Control.new()
	var prepare=func(index:int):
		if tab_pages[index].get_child(0).get_child_count(): return
		var before=bar.get_child_count()
		match index:
			0: sound_page(tab_pages[0],g,scope)
			1: display_page(tab_pages[1].get_child(0),g,scope,bar)
			3: subtitle_page(tab_pages[3].get_child(0),g)
			4,5: detail_pages(tab_pages[4].get_child(0),tab_pages[5].get_child(0),g,scope,bar)
			2,6,8: input_pages(tab_pages,g,scope)
		# Reset/revert belong before the flexible gap, even when their
		# owner is the last page opened in this session.
		if bar.get_child_count()>before and space.get_parent():
			bar.move_child(bar.get_child(-1),space.get_index())
	for i in order:
		var scroll=ScrollContainer.new()
		scroll.name=PAGES[i]
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus=true
		pages.add_child(scroll)
		var page=VBoxContainer.new()
		page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		page.size_flags_vertical=Control.SIZE_EXPAND_FILL
		if i==3: page.alignment=BoxContainer.ALIGNMENT_CENTER
		page.add_theme_constant_override("separation",[12,8,5,22,5,8,12,0,10][i])
		scroll.add_child(page)
		scroll.visible=i==landing
		tab_pages[i]=scroll
		var tab=action(tabs,TABS[i],func():
			if scope.current==i: return
			prepare.call(i)
			for j in tab_pages:
				tab_pages[j].visible=i==j
				tab_buttons[j].set_pressed_no_signal(i==j)
			scope.page(i,INTRO[i],pages)
			if sheet: sheet.show_page(i)
			if not sheet or i!=landing: tab_buttons[i].grab_focus()
			for child in tab_pages[i].get_child(0).get_children():
				if child is Appearance.SettingLine:
					child.mark()
					break)
		Appearance.instrument(tab)
		tab.name="SettingsTab"+str(i)
		tab.toggle_mode=true
		tab.button_group=group
		tab.set_pressed_no_signal(i==landing)
		tab_buttons[i]=tab
	scope.page(landing,INTRO[landing],pages)
	if not chapter:
		for index in [1,4,3,0,2]: prepare.call(index)
	space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(space)
	var done=action(bar,"完成",close)
	Appearance.keycap(done,"↵",KEY_ENTER,true)
	var footer=VBoxContainer.new()
	footer.name="SettingsActions"
	root.add_child(footer)
	if chapter:
		sheet.mount(chapter,tab_pages[landing].get_child(0),header,context,tabs,pages,bar,footer)
		campaign_actions(sheet,close,tab_buttons[4])
		sheet.bind_actions()
	if not chapter: tab_buttons[landing].grab_focus.call_deferred()
	return footer

static func subtitle_page(captions:VBoxContainer,g):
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

static func sound_page(scroll:ScrollContainer,g,scope:Monitor):
	var audio=scroll.get_child(0)
	var monitor=preload("res://scripts/audition.gd").new()
	monitor.attach(scope.instruments,scroll)
	for spec in [["主音量","Master"],["背景音乐","Music"],["环境与动作音效","SFX"],["界面音效","UI"],["对话与配音","Voice"]]:
		var bus=AudioServer.get_bus_index(spec[1])
		var fader=slider_row(g,audio,spec[0],0,1,db_to_linear(AudioServer.get_bus_volume_db(bus)),func(v):
			AudioServer.set_bus_volume_db(bus,linear_to_db(v))
			if spec[1]!="Music": AudioServer.set_bus_mute(bus,false))
		scope.guide(fader,spec[0],"音乐可单独静音，音量设置会保留。" if spec[1]=="Music" else INTRO[0])
		if spec[1]=="Voice": fader.name="Slider_对话提示音"
		var channel=fader.get_parent()
		channel.add_theme_constant_override("separation",12)
		channel.custom_minimum_size.y=64
		if spec[1]=="Music": music_toggle(channel,g)
		else: monitor.player.watch(fader,spec[0],spec[1])
		channel.get_child(-1).custom_minimum_size=Vector2(118,56)
	audio.get_child(0).mark.call_deferred()
	var subtitle_switch=toggle_row(audio,"声音方位",g,"noise_cues")
	scope.guide(subtitle_switch,"声音方位","弧线标出附近的声源，上方代表前方。")
	subtitle_switch.custom_minimum_size.x=128
	var legend=subtitle_switch.get_parent().get_child(1)
	legend.name="SoundLegend"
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
		var title_key=label(strip,Hear.ICONS[i],21,true)
		title_key.custom_minimum_size.x=48
		title_key.size_flags_vertical=Control.SIZE_SHRINK_CENTER

# All three input diagrams refer to the same live binding deck. Toggling a
# control on the pad page must update the keyboard illustration and vice versa.
static func input_pages(tab_pages:Dictionary,g,scope:Monitor):
	var controls=tab_pages[2].get_child(0)
	var response=slider_row(g,controls,"鼠标灵敏度",.0006,.004,g.sensitivity,func(v): g.sensitivity=v,"×")
	var view=slider_row(g,controls,"垂直视野",g.VIEW_MIN,g.VIEW_MAX,g.walking_fov,func(v): g.walking_fov=v,"°")
	var options=GridContainer.new()
	options.columns=2
	options.add_theme_constant_override("h_separation",12)
	options.add_theme_constant_override("v_separation",8)
	controls.add_child(options)
	for choice in [["镜头起伏","head_bob"],["点按奔跑","tap_to_run"],["点按蹲下","tap_to_crouch"],["反转纵轴","invert_y"]]:
		var side=VBoxContainer.new(); side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		options.add_child(side)
		var switch=toggle_row(side,choice[0],g,choice[1])
		var block=switch.get_parent(); block.add_theme_constant_override("separation",4)
		block.get_child(0).custom_minimum_size.x=158
		switch.custom_minimum_size.x=130
	var deck=preload("res://scripts/key_deck.gd").new()
	deck.attach(controls,g)
	deck.bed.draw_center=false
	Appearance.Sweep.new().attach(scope.instruments,tab_pages[2],response,view,options.find_child("Toggle_invert_y",true,false),g.VIEW_DEFAULT,deck.entries.any(func(row): return row[0]=="鼠标中键"))
	for movement in ["Toggle_tap_to_run","Toggle_tap_to_crouch"]:
		options.find_child(movement,true,false).toggled.connect(func(_on): deck.refresh())
	mouse_page(tab_pages[8].get_child(0),g,scope,deck)
	pad_page(tab_pages[6],scope.instruments,options,g)
	var key_guide=VBoxContainer.new(); key_guide.add_theme_constant_override("separation",3); controls.add_child(key_guide)
	key_guide.hide()
	if is_instance_valid(g.guidance) and g.guidance.campaign_facility():
		var release=Action.hint(&"","F1","释放鼠标")
		release.name="FacilityReleasePointerGuide"
		release.set_meta("action_id",&"release_pointer")
		var mark: Texture2D=g.hud.facility_release_mark()
		if mark!=null:
			var icon=TextureRect.new(); icon.texture=mark; icon.custom_minimum_size=Vector2(20,20)
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter=Control.MOUSE_FILTER_IGNORE; release.add_child(icon)
		key_guide.show()
		key_guide.add_child(release)
	if not deck.route:
		key_guide.show()
		var voice=HBoxContainer.new(); voice.add_theme_constant_override("separation",12)
		key_guide.add_child(voice)
		voice.add_child(Action.hint(&"","Y","附近发言"))
		var warning=label(voice,"声音会被模仿",22,true)
		warning.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var phrases=GridContainer.new(); phrases.columns=2; phrases.add_theme_constant_override("h_separation",12)
		key_guide.add_child(phrases)
		var lines=Speech.QUICK if is_instance_valid(g.subway) and g.subway.active() else Speech.FLOOR_QUOTES
		for index in lines.size():
			phrases.add_child(Action.hint(&"",OS.get_keycode_string(Speech.QUICK_KEYS[index]),lines[index]))

static func campaign(c):
	c.handbook.phone.backdrop.show()
	c.panel.position=((c.panel.get_parent().size-Vector2(1440,900))*.5).round()
	c.panel.size=Vector2(1440,900)
	c.panel.set_deferred("size",Vector2(1440,900))
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	c.panel.add_theme_stylebox_override("panel",Appearance.panel(true))
	var resume=func(): c.request("close")
	var context=str(c.TITLES.get(c.public.stage,"本层须知"))
	if c.active and c.public.stage=="home":
		context="第 %d 天   /   %s   ·   %s"%[c.public.day,c.handbook.phone.time_text(),context]
	var footer=content(c.panel_body,c.game,resume,context,c)
	var scope=footer.get_parent().find_child("SettingsGuide",true,false)
	scope.fit_panel(c.panel,true)

static func campaign_actions(sheet: Break,resume: Callable,graphics: Button):
	var c=sheet.c
	var actions=sheet.actions
	sheet.resume_key=action(actions,"继续游戏",resume,true)
	sheet.resume_key.name="PauseResume"
	if c.game.authority:
		sheet.save=action(actions,"保存进度",func(): c.request("save","","pause"))
		var stamp=preload("res://scripts/deposit_imprint.gd").new()
		sheet.save.add_child(stamp)
		stamp.listen(c)
	sheet.settings=action(actions,"游戏设置",func(): graphics.pressed.emit())
	sheet.settings.name="PauseSettings"
	sheet.stamps=achievements(actions,c.game)
	# Consent must remain reachable when the handset is on a charger or on the floor.
	if c.slap.offered(c):
		var prank=action(actions,c.slap.option_label(c.game),Callable())
		prank.name="SlapToggle"
		prank.tooltip_text="切换是否参与扇巴掌。退出后双方都不能对彼此使用。"
		prank.pressed.connect(func():
			c.slap.toggle(c.game)
			prank.text=c.slap.option_label(c.game)
			var deck=c.panel_body.find_child("KeyDeck",true,false)
			if deck: deck.refresh())
	if not c.game.practice:
		sheet.vote=action(actions,Break.Rest.button(c),sheet.cast_vote)
		sheet.vote.name="RestBallot"
	action(actions,"保存并返回主菜单" if c.game.authority else "离开房间",func(): c.request("menu" if c.game.authority else "leave","","pause"))

static func build(h):
	var panel=PanelContainer.new()
	panel.name="BloodlinesSettings"
	var play=h.game.phase=="playing"
	panel.position=Vector2.ZERO
	panel.size=Vector2(1440,900)
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel",Appearance.panel())
	h.modal_controls.add_child(panel)
	var footer=content(panel,h.game,h.close_modal,"")
	footer.get_parent().find_child("SettingsGuide",true,false).fit_panel(panel,false)
	if play:
		var actions=HBoxContainer.new()
		footer.add_child(actions)
		action(actions,"继续游戏",h.close_modal,true)
		var leave=action(actions,"返回主菜单",h.game.return_menu)
		var c=h.game.campaign
		if h.game.authority and is_instance_valid(c) and c.enabled and not c.active and is_instance_valid(c.facility_story):
			# The facility uses regular Settings, not the home pause sheet.
			# Keep a failed receipt on the control that retries the write.
			leave.alignment=HORIZONTAL_ALIGNMENT_LEFT
			var stamp=preload("res://scripts/deposit_imprint.gd").new()
			leave.add_child(stamp)
			stamp.listen(c)
	else: footer.hide()
