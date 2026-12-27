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
	parent.add_child(b)
	if callback.is_valid(): b.pressed.connect(callback)
	return b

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
	var preferred: int
	var desktop: int
	func changed(i: int):
		select(i)
		sizes.disabled=i==2
		sizes.select(desktop if i==2 and desktop>=0 else preferred)
		for arrow in sizes.get_parent().get_children():
			if arrow is Button and arrow!=sizes: arrow.disabled=sizes.disabled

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
	var size_row=row(parent,"屏幕分辨率")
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
	if compact:
		resolution.tooltip_text="窗口化全屏使用桌面分辨率"
		mode.tooltip_text="F11 切换全屏 / 窗口"
	else: label(parent,"窗口化全屏使用桌面分辨率 · F11 切换全屏 / 窗口",14,true)

const Monitor=preload("res://scripts/settings_monitor.gd")
const TABS=["声音","显示","操作","字幕","图形","光影"]
const GLYPHS=["声音","显示与亮度","操作与辅助","字幕大小","画质","街区阴影"]
const PAGES=["AudioPage","GraphicsPage","ControlsPage","SubtitlesPage","DetailPage","LightingPage"]
const INTRO=[
	["声音混音","拖动推子调节音量。试听只在本机播放，不会惊动附近的住户。"],
	["显示与校色","先调亮度，直到能分辨暗部色阶和掌纹，再微调对比度。界面文字不受校色影响。"],
	["镜头与移动","移动鼠标在右侧试瞄，比较视野和灵敏度。下方按键图随当前场景切换。"],
	["字幕预览","试听一段来电，检查字形大小和底色。预览使用游戏内的对白样式。"],
	["图形预设","先选基础档次，再逐项微调。重新选择预设会同时重置图形和光影，不改变显示校色。"],
	["光影细节","室外卡顿时先缩短街区阴影距离。室内可先关闭间接光，再比较墙角和家具下方的层次。"]
]

static func section(parent: Control,title: String,detail: String="") -> Label:
	var bar=HBoxContainer.new()
	bar.add_theme_constant_override("separation",15)
	parent.add_child(bar)
	Bloodlines.type(label(bar,title),Bloodlines.BODY,19,Appearance.AMBER)
	var rule=ColorRect.new()
	rule.custom_minimum_size.y=1
	rule.color=Color("526060")
	rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	bar.add_child(rule)
	var info=label(bar,detail,15,true)
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return info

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

static func display_page(page: Control,g,scope: Monitor):
	var display=g.display_settings
	section(page,"显示输出","F11   切换全屏")
	display_rows(page,g,true)
	scope.guide(page.find_child("DisplayMode",true,false),"显示模式","窗口化全屏使用桌面分辨率。按 F11 可在全屏与窗口之间切换。")
	scope.guide(page.find_child("DisplayResolution",true,false),"屏幕分辨率","窗口超过可用桌面大小时会等比缩小。若想提高帧率又保持文字清晰，优先降低图形页的渲染比例。")
	var caps=[]
	for value in display.LIMITS: caps.append("不限" if value==0 else "%d FPS"%value)
	selector(page,"帧率上限","fps",caps,display.LIMITS.find(display.fps),func(i):
		display.fps=display.LIMITS[i]
		Engine.max_fps=display.fps
		g.save_settings(),scope,"限制每秒绘制的帧数，可以降低功耗和风扇噪声。开启垂直同步后，实际帧率还受显示器刷新率限制。")
	selector(page,"垂直同步","vsync",["关闭","开启"],int(display.vsync),func(i):
		display.vsync=i==1
		display.sync_window(g.get_window())
		g.save_settings(),scope,"让画面跟随屏幕刷新，减少横向撕裂。若转动视角时感觉迟缓，可以尝试关闭。")
	section(page,"场景校色","标准值   100%")
	var brightness=slider_row(g,page,"游戏亮度",.65,1.5,g.game_brightness,g.set_game_brightness)
	var strip=Appearance.Exposure.new()
	strip.contrast=display.contrast
	strip.attach(scope.instruments,page.get_parent(),brightness)
	var colors=[brightness]
	scope.guide(brightness,"游戏亮度",INTRO[1][1])
	for spec in [["对比度","contrast",.7,1.3,"拉开明暗差异。若暗处的衣物与背景融在一起，可适当降低。"],["饱和度","saturation",0.,1.5,"控制场景的色彩浓度。调到零会变成黑白画面，部分环境线索可能更难区分。"]]:
		var fader=slider_row(g,page,spec[0],spec[2],spec[3],display.get(spec[1]),func(v):
			display.set(spec[1],v)
			strip.contrast=display.contrast
			strip.queue_redraw()
			g.apply_color())
		colors.append(fader)
		scope.guide(fader,spec[0],spec[4])
	var reset=action(scope,"恢复标准色彩",func():
		for fader in colors: fader.value=1.)
	reset.name="ResetGrade"
	reset.custom_minimum_size.y=40
	reset.visible=page.is_visible_in_tree()
	page.visibility_changed.connect(func(): reset.visible=page.is_visible_in_tree())

static func segmented(parent: Control,title: String,prefix: String,items: Array,select: Callable,scope: Monitor,description: String,cost: String="") -> Array:
	var line=row(parent,title)
	line.get_child(0).custom_minimum_size.x=150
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

static func detail_pages(image: Control,light: Control,g,scope: Monitor):
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var state=section(image,"图形预设")
	var binding={}
	var quality=[]
	var shadows=[]
	var initial=[g.graphics_quality,g.neighborhood_shadows,g.graphics_detail.duplicate()]
	var revert=action(scope,"撤销本次画质调整",Callable())
	revert.name="RevertDetail"
	revert.custom_minimum_size.y=40
	var refresh=func():
		state.text=("自定义   /   基于" if g.custom_quality() else "当前   /   ")+["流畅","均衡","精细"][g.graphics_quality]
		for i in 3:
			quality[i].set_pressed_no_signal(not g.custom_quality() and g.graphics_quality==i)
			shadows[i].set_pressed_no_signal(g.neighborhood_shadows==i)
		for key in binding:
			var setting=g.RenderQuality.value(g.graphics_quality,g.graphics_detail,key)
			binding[key].select(g.RenderQuality.SCALES.find(float(setting)) if key in ["scale","gl_scale"] else setting)
		if forward:
			var upscale=binding.upscale
			var native=g.RenderQuality.value(g.graphics_quality,g.graphics_detail,"scale")>=100.
			for item in upscale.get_parent().get_children():
				if item is Button: item.disabled=native
			if native: upscale.text="渲染比例低于 100% 时可用"
			else: upscale.text=upscale.get_item_text(upscale.selected)
		revert.disabled=initial==[g.graphics_quality,g.neighborhood_shadows,g.graphics_detail]
	var commit=func():
		refresh.call()
		g.save_settings()
	revert.pressed.connect(func():
		g.graphics_quality=initial[0]
		g.neighborhood_shadows=initial[1]
		g.graphics_detail=initial[2].duplicate()
		g.apply_render_quality(true)
		commit.call())
	var show_revert=func(): revert.visible=image.is_visible_in_tree() or light.is_visible_in_tree()
	image.visibility_changed.connect(show_revert)
	light.visibility_changed.connect(show_revert)
	show_revert.call()
	quality.append_array(segmented(image,"画质档次","Quality",["低  ·  流畅","中  ·  均衡","高  ·  精细"],func(i):
		g.set_graphics_quality(i)
		commit.call(),scope,INTRO[4][1]))
	for i in 3: quality[i].tooltip_text=g.RenderQuality.DESCRIPTIONS[i]
	section(image,"清晰度与几何细节","Forward+" if forward else "兼容渲染")
	var scales=[]
	for value in g.RenderQuality.SCALES:
		scales.append("100%   原生" if value==100. else "112.5%" if value==112.5 else "%d%%"%value)
	var image_options=[
		["渲染比例","scale" if forward else "gl_scale",scales,"只缩放三维场景。低于 100% 可减轻负担；高于 100% 会先用更多像素绘制再缩小。右上角显示估算的内部尺寸。","开销高"],
		["抗锯齿","aa",["关闭","FXAA","SMAA"],"FXAA 较快，可能柔化纹理。SMAA 更适合观察电线、栏杆等细边。","开销低"] if forward else ["多重采样","msaa",["关闭","MSAA  2×","MSAA  4×"],"对几何边缘增加采样。提高档次可减少锯齿，也会占用更多显存。","开销高"],
		["各向异性过滤","filter",["关闭","2×","4×","8×","16×"],"改善斜视时的纹理清晰度。可观察沿走廊延伸的地砖、木地板和标线。","开销低"],
		["远景模型细节","lod",["精简","标准","精细"],"控制带有多级细节的模型何时切换到简化版本。精细档可让远处轮廓保持更久。","开销中"]
	]
	if forward:
		image_options.insert(1,["画面放大","upscale",["双线性","FSR 1.0   ·   柔和","FSR 1.0   ·   标准","FSR 1.0   ·   锐利"],"低于原生比例时，FSR 会在放大场景后锐化细节。若边缘有白边，改用柔和档。原生及以上比例不执行放大。","开销低"])
	section(light,"阴影")
	shadows.append_array(segmented(light,"街区阴影","Shadows",["完整  55 m","近景  30 m","关闭"],func(i):
		g.set_neighborhood_shadows(i)
		commit.call(),scope,"调整街区日光投影的范围。关闭只影响太阳投影，手电筒仍保留独立阴影。","开销高"))
	var light_options=[
		["阴影分辨率","atlas",["1024 × 1024","2048 × 2048","4096 × 4096"],"增加方向光和局部光照的阴影贴图尺寸，减少边缘锯齿。分辨率翻倍时像素数变为四倍。","显存占用高"],
		["阴影柔化","softness",["硬边","低","中","高"],"平滑投影边缘。阴影分辨率较低时，适当柔化可减轻台阶感。","开销中"]
	]
	var effects=[
		["环境光遮蔽","ao",["关闭","标准","增强"],"加强物品与桌面、墙脚与地板接触处的暗部，避免小物件看起来悬空。","开销中"],
		["屏幕空间间接光","indirect",["关闭","开启"],"用屏幕内的明亮表面补充附近的反射光。画面外的物体不参与计算。","开销高"],
		["高光辉光","glow",["关闭","轻微","明显"],"调节灯管、路灯等明亮区域周围的光晕，不改变场景整体亮度。","开销低"],
		["体积雾","fog",["关闭","开启"],"只在原本布置了体积雾的场景中生效。关闭不会移除街区远雾或剧情天气。","开销高"]
	]
	for spec in image_options+light_options+(effects if forward else []):
		var key=spec[1]
		var page=image if spec in image_options else light
		if key=="ao": section(light,"环境与光效")
		binding[key]=selector(page,spec[0],key,spec[2],0,func(i):
			g.set_graphics_detail(key,g.RenderQuality.SCALES[i] if key in ["scale","gl_scale"] else i)
			commit.call(),scope,spec[3],spec[4])
	if not forward: label(light,"环境光遮蔽、间接光、辉光与体积雾需要 Forward+。",16,true)
	section(image,"风格")
	var film=toggle_row(image,"恐怖画面滤镜",g,"horror_fx")
	scope.guide(film,"恐怖画面滤镜","切换监控干扰与部分恐怖视觉效果。此偏好独立于画质预设，切换档次时保留。")
	refresh.call()

static func content(parent: Control,g,close: Callable,subtitle: String,archive=null) -> VBoxContainer:
	var root=VBoxContainer.new()
	root.name="SettingsContent"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.theme=g.hud.menu_theme() if g.phase in ["menu","lobby","connecting"] else g.hud.theme
	root.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_theme_constant_override("separation",18)
	parent.add_child(root)
	var header=HBoxContainer.new()
	header.add_theme_constant_override("separation",24)
	root.add_child(header)
	var identity=VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",0)
	header.add_child(identity)
	Bloodlines.type(label(identity,"07     /     FLOOR PROTOCOL"),Bloodlines.INDEX,15,Appearance.AMBER)
	Bloodlines.type(label(identity,"游戏设置"),Bloodlines.DISPLAY,38,Bloodlines.INK)
	var context=label(header,subtitle if subtitle!="" else "调整即时生效  ·  自动保存",16,true)
	context.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if archive!=null:
		var stamp=preload("res://scripts/deposit_imprint.gd").new()
		header.add_child(stamp)
		stamp.listen(archive)
	var back=action(header,"返回    Esc",close)
	back.name="SettingsBack"
	back.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	var tabs=HBoxContainer.new()
	tabs.name="SettingsTabs"
	tabs.add_theme_constant_override("separation",3)
	root.add_child(tabs)
	var columns=HBoxContainer.new()
	columns.add_theme_constant_override("separation",28)
	root.add_child(columns)
	var pages=Control.new()
	pages.name="SettingsPages"
	pages.custom_minimum_size.y=478
	pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	columns.add_child(pages)
	var divider=ColorRect.new()
	divider.color=Color("465252")
	divider.custom_minimum_size.x=1
	columns.add_child(divider)
	var scope=Monitor.new()
	scope.mount(columns)
	var tab_buttons={}
	var tab_pages={}
	var group=ButtonGroup.new()
	for i in [0,1,4,5,2,3]:
		var scroll=ScrollContainer.new()
		scroll.name=PAGES[i]
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus=true
		pages.add_child(scroll)
		var page=VBoxContainer.new()
		page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation",8 if i==4 else 9)
		scroll.add_child(page)
		scroll.visible=i==0
		tab_pages[i]=scroll
		var tab=action(tabs,TABS[i],func():
			for j in tab_pages:
				tab_pages[j].visible=i==j
				tab_buttons[j].set_pressed_no_signal(i==j)
			scope.explain(INTRO[i][0],INTRO[i][1]))
		Appearance.instrument(tab,GLYPHS[i])
		tab.name="SettingsTab"+str(i)
		tab.toggle_mode=true
		tab.button_group=group
		tab.set_pressed_no_signal(i==0)
		tab_buttons[i]=tab
	scope.explain(INTRO[0][0],INTRO[0][1])
	display_page(tab_pages[1].get_child(0),g,scope)
	detail_pages(tab_pages[4].get_child(0),tab_pages[5].get_child(0),g,scope)
	var captions=tab_pages[3].get_child(0)
	var spool=preload("res://scripts/dialogue/playback_sample.gd").new()
	section(captions,"对白样片")
	captions.add_child(spool)
	section(captions,"字幕样式")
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
	monitor.attach(scope.instruments,tab_pages[0])
	audio.add_theme_constant_override("separation",12)
	section(audio,"声道混音","本机试听")
	for spec in [["主音量","Master"],["背景音乐","Music"],["环境与动作音效","SFX"],["界面音效","UI"],["对话与配音","Voice"]]:
		var bus=AudioServer.get_bus_index(spec[1])
		var fader=slider_row(g,audio,spec[0],0,1,db_to_linear(AudioServer.get_bus_volume_db(bus)),func(v):
			AudioServer.set_bus_volume_db(bus,linear_to_db(v))
			if spec[1]!="Music": AudioServer.set_bus_mute(bus,false))
		if spec[1]=="Voice": fader.name="Slider_对话提示音"
		var bar=fader.get_parent()
		bar.add_theme_constant_override("separation",12)
		bar.custom_minimum_size.y=52
		if spec[1]=="Music": music_toggle(bar,g)
		else: monitor.player.watch(fader,spec[0],spec[1])
	section(audio,"辅助提示")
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
	var controls=tab_pages[2].get_child(0)
	section(controls,"视角与移动")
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
	section(controls,"按键示意","按键试亮")
	var deck=preload("res://scripts/key_deck.gd").new()
	deck.attach(controls,g)
	Appearance.Sweep.new().attach(scope.instruments,tab_pages[2],response,view,options.find_child("Toggle_invert_y",true,false),g.VIEW_DEFAULT,deck.entries.any(func(row): return row[0]=="鼠标左键"))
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
	var footer=VBoxContainer.new()
	footer.name="SettingsActions"
	root.add_child(footer)
	tab_buttons[0].grab_focus.call_deferred()
	return footer

static func campaign(c):
	c.handbook.phone.backdrop.show()
	c.panel.position=((c.panel.get_parent().size-Vector2(1248,794))*.5).round()
	c.panel.size=Vector2(1248,794)
	c.panel.set_deferred("size",Vector2(1248,794))
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	c.panel.add_theme_stylebox_override("panel",Appearance.panel(true))
	var resume=func(): c.request("close")
	var context=str(c.TITLES.get(c.public.stage,"本层须知"))
	if c.active and c.public.stage=="home":
		context="第 %d 天   /   %s   ·   %s"%[c.public.day,c.handbook.phone.time_text(),context]
	var footer=content(c.panel_body,c.game,resume,context,c if c.game.authority else null)
	var scope=footer.get_parent().find_child("FieldMonitor",true,false)
	scope.fit_panel(c.panel,true)
	var actions=HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	footer.add_child(actions)
	action(actions,"继续游戏",resume,true)
	if c.game.authority: action(actions,"保存进度",func(): c.request("save","","pause"))
	if not c.game.practice: action(actions,"请求 / 同意全体暂停" if not c.paused else "恢复世界",func(): c.request("pause_vote","","pause"))
	action(actions,"保存并返回主菜单" if c.game.authority else "离开房间",func(): c.request("menu" if c.game.authority else "leave","","pause"))

static func build(h):
	var panel=PanelContainer.new()
	panel.name="BloodlinesSettings"
	var play=h.game.phase=="playing"
	panel.position=Vector2(96,53 if play else 85)
	panel.size=Vector2(1248,794 if play else 730)
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel",Appearance.panel())
	h.modal_controls.add_child(panel)
	var footer=content(panel,h.game,h.close_modal,"")
	footer.get_parent().find_child("FieldMonitor",true,false).fit_panel(panel,false)
	if play:
		var actions=HBoxContainer.new()
		footer.add_child(actions)
		action(actions,"继续游戏",h.close_modal,true)
		action(actions,"返回主菜单",h.game.return_menu)
	else: footer.hide()
