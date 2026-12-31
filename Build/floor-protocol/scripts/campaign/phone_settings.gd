extends RefCounted
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const INK=Glass.INK
const MUTED=Glass.MUTED
const BLUE=Glass.BLUE
const GROUP=Glass.BACKGROUND
const Icons=preload("res://scripts/campaign/phone_settings_icons.gd")
const Switch=preload("res://scripts/campaign/phone_settings_switch.gd")
const TITLES={"":"设置","network":"网络与连接","unstuck":"脱离卡点","battery":"电池","display":"显示与亮度","sound":"声音","controls":"操作与辅助","pad":"手柄","security":"密码与安全","general":"通用","about":"关于本机"}
const SEARCH_ITEMS=[
	["网络与连接","network","Wi-Fi wifi House 联网 互联网"],["飞行模式","network","无线"],["蜂窝数据","network","4G 流量 网络"],
	["Wi-Fi","network","wifi House 互联网"],["House Wi-Fi","network","wifi House 住宅 路由器"],
	["脱离卡点","unstuck","卡住 卡死 脱困 脱卡 起身 沙发 椅子 走不动 unstuck"],
	["电池","battery","电量 充电 充电宝"],["低电量模式","battery","省电 蜂窝"],
	["显示与亮度","display","屏幕 画面"],["屏幕亮度","display","手机 耗电"],["游戏亮度","display","画面"],["画质","display","图像 性能"],["街区阴影","display","渲染"],["恐怖画面滤镜","display","效果"],
	["声音","sound","音频 音量"],["字幕大小","sound","文字 字号 大字 对白"],["加深字幕底色","sound","对比度 背景"],["声音方位","sound","辅助 听障 脚步 声源 方向"],["播放背景音乐","sound","BGM 配乐"],["主音量","sound","声音"],["背景音乐","sound","BGM 配乐 音量"],["环境与动作","sound","音效"],["界面音效","sound","声音"],["对话与配音","sound","语音"],["勿扰模式","sound","通知 静音"],
	["操作与辅助","controls","按键 控制"],["鼠标灵敏度","controls","操作"],["垂直视野","controls","镜头 FOV 视角"],["反转纵轴","controls","反转 Y 鼠标 上下"],["镜头起伏","controls","晃动"],["点按切换奔跑","controls","Shift 切换 跑步 冲刺"],["点按切换蹲下","controls","Ctrl 低姿 蹲行 轻声"],
	["手柄","pad","控制器 按键 图鉴 gamepad xbox"],["右摇杆灵敏度","pad","手柄 镜头 转向 速度"],["震动强度","pad","手柄 振动 反馈 rumble"],
	["密码与安全","security","密码 安全 PIN Face ID 人脸"],["更改密码","security","password pin 修改密码"],["录入人脸","security","Face ID 人脸识别 扫描"],["删除人脸","security","Face ID 人脸识别"],
	["通用","general","系统"],["关于本机","about","名称 版本 机型"],["系统版本号","about","开发者 调试"],["名称","about","手机"],["机型","about","手机"],["游戏版本","about","版本"]
]
var phone
var section=""
var summaries={}
var groups=[]
var bindings=[]
var energy: Control
const Echo=preload("res://scripts/campaign/return_signal.gd")
var circuit: Control
var probe: Control
var primary: Button
var primary_action=""
var pressed_action=""
var target_title=""
var version_taps=preload("res://scripts/campaign/phone_version_taps.gd").new()
func setup(owner_phone):
	phone=owner_phone
	version_taps.secret_spam_triggered.connect(pin_debug)

func pin_debug():
	var game=phone.c.game
	if not game.debug_on_home:
		game.debug_on_home=true
		game.save_settings()
	game.sound.ui("confirm")
	phone.open("home",false)
	var tile=phone.c.panel_body.find_child("DebugApp",true,false)
	if tile: tile.grab_focus.call_deferred()

func prepare(value: String,focus_title: String="") -> String:
	if section=="security" and value!="security": phone.lock.security.reset()
	phone.c.panel_body.get_parent().scroll_vertical=0
	section=value; target_title=focus_title; version_taps.reset()
	return "settings"
func navigate(value: String,focus_title: String=""):
	phone.open(prepare(value,focus_title))
	if not focus_title.is_empty(): reveal_setting(focus_title)
func reveal_setting(title: String):
	var body=phone.c.panel_body
	await phone.c.get_tree().process_frame
	if not is_instance_valid(body) or phone.c.handbook.page!="settings" or target_title!=title: return
	var nodes=body.find_children("*","Control",true,false).filter(func(item): return item.get_meta("setting_title","")==title)
	if not nodes.is_empty():
		var target=nodes[0]
		# Reveal the complete setting, including the slider or choices below its label.
		if target.get_parent().get_parent() is PanelContainer: target=target.get_parent().get_parent()
		body.get_parent().ensure_control_visible(target)
func back(): navigate({"about":"general","pad":"controls"}.get(section,""))
func clear_view():
	if phone!=null: phone.lock.security.reset()
	bindings.clear(); summaries.clear(); groups.clear(); energy=null; circuit=null; probe=null; primary=null; primary_action=""; target_title=""
func skin():
	phone.apps.skin()
static func box(color: Color,radius: int,padding: int) -> StyleBoxFlat:
	var b=StyleBoxFlat.new(); b.bg_color=color; b.set_corner_radius_all(radius); b.set_content_margin_all(padding); return b
func text(parent: Control,value: String,size: int=17,color: Color=INK) -> Label:
	var label=Label.new(); label.text=value; label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size); label.add_theme_color_override("font_color",color); parent.add_child(label); return label
func group(title: String="") -> VBoxContainer:
	var parent=phone.c.panel_body
	if not title.is_empty(): text(parent,title,13,MUTED)
	var panel=PanelContainer.new(); panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL; panel.add_theme_stylebox_override("panel",phone.apps.Glass.style("panel",12)); parent.add_child(panel)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",0); body.mouse_filter=Control.MOUSE_FILTER_PASS; panel.add_child(body); groups.append([panel,body]); return body
func icon(parent: Control,title: String):
	var tile=PanelContainer.new(); tile.name="SettingIcon"; tile.set_meta("setting_icon",title); tile.custom_minimum_size=Vector2(30,30); tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER; tile.add_theme_stylebox_override("panel",box(Icons.color(title),7,3)); tile.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(tile)
	var mark=TextureRect.new(); mark.texture=Icons.icon(title); mark.custom_minimum_size=Vector2(24,24); mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; mark.mouse_filter=Control.MOUSE_FILTER_IGNORE; tile.add_child(mark)
func row(parent: Control,title: String) -> HBoxContainer:
	if parent.get_child_count()>0: parent.add_child(HSeparator.new())
	var r=HBoxContainer.new(); r.set_meta("setting_title",title); r.add_theme_constant_override("separation",12); r.custom_minimum_size.y=52; r.size_flags_horizontal=Control.SIZE_EXPAND_FILL; r.mouse_filter=Control.MOUSE_FILTER_PASS; parent.add_child(r); icon(r,title); return r
func caption(parent: Control,title: String,subtitle: String="") -> VBoxContainer:
	var body=VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; body.size_flags_vertical=Control.SIZE_SHRINK_CENTER; body.add_theme_constant_override("separation",2); body.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(body)
	text(body,title,16)
	if not subtitle.is_empty(): text(body,subtitle,12,MUTED)
	return body
func link(parent: Control,title: String,value: String,callback: Callable,summary: bool=false) -> Button:
	if parent.get_child_count()>0: parent.add_child(HSeparator.new())
	var b=Button.new(); b.name="Settings_"+title; b.set_meta("setting_title",title); b.custom_minimum_size.y=48; b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; b.pressed.connect(callback); parent.add_child(b)
	for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,box(Color("ffffff",.04) if state in ["hover","focus"] else Color("000000",0),10,0))
	var margin=MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); margin.add_theme_constant_override("margin_left",2); margin.add_theme_constant_override("margin_right",2); b.add_child(margin)
	var r=HBoxContainer.new(); r.add_theme_constant_override("separation",12); margin.add_child(r); icon(r,title)
	var label=text(r,title,16); label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var detail=text(r,value,13,MUTED); detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL; detail.size_flags_stretch_ratio=.75; detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; detail.autowrap_mode=TextServer.AUTOWRAP_OFF; detail.clip_text=true; detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var chevron=text(r,"›",24,Color("90a2b4")); chevron.size_flags_horizontal=Control.SIZE_SHRINK_END; chevron.autowrap_mode=TextServer.AUTOWRAP_OFF; chevron.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	for child in b.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.tooltip_text=title+(" · "+value if not value.is_empty() else "")
	if summary:
		# The short, fixed title needs no wrapping. Leave the remaining width
		# for the changing connection status, including the offline message.
		label.autowrap_mode=TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		summaries[title]=[b,detail]
	return b
func live_label(parent: Control,read: Callable,size: int=13,color: Color=MUTED) -> Label:
	var label=text(parent,str(read.call()),size,color); bindings.append({"control":label,"read":read}); return label
func value_row(parent: Control,title: String,value: String,read: Callable=Callable()) -> Label:
	var body=caption(row(parent,title),title); var label=text(body,value,13,MUTED)
	if read.is_valid(): bindings.append({"control":label,"read":read})
	return label
func switch_row(parent: Control,title: String,name: String,read: Callable,write: Callable,status: Callable=Callable()):
	var r=row(parent,title); var body=caption(r,title)
	if status.is_valid(): live_label(body,status,12)
	var switch=Switch.new(); switch.name=name; switch.sync(bool(read.call())); switch.tooltip_text=title; r.add_child(switch)
	bindings.append({"control":switch,"read":read}); switch.toggled.connect(write)
	# The full row is clickable; the switch retains native keyboard focus.
	r.mouse_filter=Control.MOUSE_FILTER_STOP; r.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	r.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not switch.disabled:
			var previous=switch.button_pressed; switch.button_pressed=not previous
			# Row edits emit toggled, not pressed. Claim the action before focus
			# enters so one neutral request cue also suppresses incidental hover.
			if switch.button_pressed!=previous: phone.c.game.sound.ui("tab")
			switch.grab_focus(); r.accept_event())
	return switch
func toggle(parent: Control,title: String,key: String):
	switch_row(parent,title,"PhoneToggle_"+key,func(): return phone.c.phone_power.preference(key),func(on): phone.c.phone_power.request("setting",key+":"+("1" if on else "0")),func(): return toggle_status(key))
func toggle_status(key: String) -> String:
	var power=phone.c.phone_power; var on=bool(power.preference(key))
	if key=="wifi": return power.wifi_status()
	if key=="low_power": return "蜂窝已暂停 · 可用 Wi-Fi" if on else "省电 45% · 暂停蜂窝数据"
	if key=="cellular":
		if not on: return "已关闭"
		if power.preference("airplane"): return "已开启 · 飞行模式暂停连接"
		if power.preference("low_power"): return "已开启 · 低电量模式暂停连接"
		return "已开启 · 4G 可用" if phone.cellular_online() else "已开启 · 无服务"
	return ("已开启" if on else "已关闭")+{"airplane":" · 暂停所有无线连接" if on else "","quiet":" · 通知仍会保存" if on else ""}.get(key,"")
func game_toggle(parent: Control,title: String,key: String):
	return switch_row(parent,title,"GameToggle_"+key,func(): return phone.c.game.get(key),func(on): phone.c.game.set(key,on); phone.c.game.save_settings())
func slider(parent: Control,title: String,low: float,high: float,value: float,callback: Callable,suffix: String="%",read: Callable=Callable()):
	var r=row(parent,title); text(r,title,16)
	var number=text(r,"",14,MUTED); number.size_flags_horizontal=Control.SIZE_SHRINK_END; number.custom_minimum_size.x=56; number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var s=preload("res://scripts/settings_ui.gd").Tuning.new(); s.name="PhoneSlider_"+title; s.tune(low,high,value,suffix); s.custom_minimum_size=Vector2(0,40); s.size_flags_horizontal=Control.SIZE_EXPAND_FILL; s.tooltip_text=title; parent.add_child(s)
	var display=func(v): number.text=s.readout(v)
	display.call(value); s.value_changed.connect(func(v): display.call(v); callback.call(v))
	s.drag_started.connect(func(): s.set_meta("dragging",true)); s.drag_ended.connect(func(_changed): s.set_meta("dragging",false))
	if read.is_valid(): bindings.append({"control":s,"read":read,"display":display})
	return s
func note(value: String) -> Label: return text(phone.c.panel_body,value,13,MUTED)
func choices(parent: Control,title: String,names: Array,read: Callable,callback: Callable):
	caption(row(parent,title),title)
	var r=HBoxContainer.new(); r.add_theme_constant_override("separation",4); parent.add_child(r)
	var selection=ButtonGroup.new()
	for i in names.size():
		var b=Button.new(); b.text=names[i]; b.tooltip_text=title+" · "+str(names[i]); b.custom_minimum_size.y=44; b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.toggle_mode=true; b.button_group=selection; b.set_pressed_no_signal(i==int(read.call())); r.add_child(b)
		b.add_theme_stylebox_override("pressed",phone.apps.Glass.style("selected",8)); b.pressed.connect(func(): callback.call(i))
		bindings.append({"control":b,"read":func(): return int(read.call())==i})
func filter_results(results: VBoxContainer,links: Dictionary,query: String) -> bool:
	# Build only matches. Keep earlier results on this page so backspacing
	# never has to recreate icons, text, styles or signal connections.
	var slot=0
	var seen=false
	for item in SEARCH_ITEMS:
		var title=item[0]
		var hit=not query.is_empty() and (title+" "+item[2]).to_lower().contains(query)
		var button: Button=links.get(title)
		if not button:
			if not hit: continue
			button=link(results,title,TITLES[item[1]],navigate.bind(item[1],title))
			links[title]=button
			if slot<button.get_index():
				# link appends a divider and a button. Move both to keep
				# catalogue order even when an earlier match is added later.
				results.move_child(results.get_child(-2),slot)
				results.move_child(button,slot)
		button.visible=hit
		if slot>0: results.get_child(slot-1).visible=seen and hit
		seen=seen or hit
		slot+=2
	return seen
func search_home(search: LineEdit):
	var normal=phone.c.panel_body.get_children().filter(func(node): return node!=search and node is Control and not node is HBoxContainer and not node is HSeparator and not (node is Label and node.text==TITLES[section]))
	var results=group(); var result_panel=results.get_parent(); result_panel.hide()
	var links={}
	var empty=note("没有匹配的设置。可试试“Wi-Fi”“背景音乐”或“亮度”。"); empty.hide()
	search.text_changed.connect(func(query):
		query=query.strip_edges().to_lower()
		for node in normal: node.visible=query.is_empty()
		result_panel.visible=not query.is_empty()
		empty.visible=not query.is_empty() and not filter_results(results,links,query))
func page():
	skin(); summaries={}; groups=[]; bindings=[]; energy=null; circuit=null; probe=null; primary=null; primary_action=""
	var c=phone.c; var g=c.game; var p=c.panel_body
	match section:
		"":
			var search=LineEdit.new(); search.name="PhoneSettingsSearch"; search.placeholder_text="搜索设置"; Glass.search(search); p.add_child(search)
			link(group(),"槐荫居民",str(g.display_name),func(): phone.open("character"))
			link(group(),"网络与连接","",navigate.bind("network"),true)
			var hardware=group(); link(hardware,"电池","",navigate.bind("battery"),true); link(hardware,"显示与亮度","",navigate.bind("display")); link(hardware,"声音","",navigate.bind("sound"))
			var assistance=group(); link(assistance,"脱离卡点","",navigate.bind("unstuck")); link(assistance,"操作与辅助","",navigate.bind("controls"))
			var system=group(); link(system,"密码与安全","",navigate.bind("security")); link(system,"通用","",navigate.bind("general"))
			search_home(search)
		"unstuck":
			var resting=c.active and not c.furniture.session(g.local_player.peer_id).is_empty()
			text(group(),"起身后，你会站到附近的空地上。" if resting else "卡在家具或墙角时，移到附近的空地。")
			var confirm=phone.apps.action(p,"起身并脱困" if resting else "移到附近空地",func():
				c.request("close")
				c.request("unstuck"))
			confirm.name="UnstuckConfirm"; confirm.theme_type_variation=&"PhonePrimary"
			confirm.custom_minimum_size.y=50
			note("也可以收起手机，按 Esc 或空格起身。" if resting else "成功移动后，需等 10 秒才能再次使用。")
		"security": phone.lock.security.page()
		"network":
			circuit=preload("res://scripts/campaign/house_link.gd").new()
			p.add_child(circuit)
			if c.five_day.enabled():
				probe=Echo.new(); p.add_child(probe); probe.setup(c)
				primary=phone.apps.action(p,"",use_link)
				primary.button_down.connect(func(): pressed_action=primary_action)
				primary.name="FaultAction"; primary.theme_type_variation=&"PhonePrimary"
				primary.custom_minimum_size.y=50
			var body=group()
			var inset=phone.apps.Glass.style("panel",12).duplicate()
			inset.content_margin_top=4; inset.content_margin_bottom=4
			body.get_parent().add_theme_stylebox_override("panel",inset)
			for item in [["飞行模式","airplane"],["Wi-Fi","wifi"],["蜂窝数据","cellular"]]:
				var key=item[1]
				switch_row(body,item[0],"PhoneToggle_"+key,func(): return c.phone_power.preference(key),func(on): c.phone_power.request("setting",key+":"+("1" if on else "0")))
				body.get_child(-1).custom_minimum_size.y=44
			var buy=Button.new(); buy.text="购买蜂窝时长包"; buy.custom_minimum_size.y=44; p.add_child(buy); buy.pressed.connect(func(): phone.apps.store_section="蜂窝时长"; phone.open("shop"))
		"battery":
			energy=preload("res://scripts/campaign/phone_energy.gd").new()
			energy.mount(group(),c.phone_power)
			toggle(group(),"低电量模式","low_power")
		"display":
			slider(group("手机屏幕"),"屏幕亮度",.15,1,float(c.phone_power.preference("brightness")),func(v): c.phone_power.request("setting","brightness:"+str(v)); apply_screen(v),"%",func(): return c.phone_power.preference("brightness"))
			note("屏幕亮度越低，手机耗电越少。")
			preload("res://scripts/settings_ui.gd").display_rows(group("显示"),g)
			slider(group("游戏画面"),"游戏亮度",.65,1.5,g.game_brightness,g.set_game_brightness,"%",func(): return g.game_brightness).persist(g)
			var body=group(); choices(body,"画质",g.RenderQuality.NAMES,func(): return -1 if g.custom_quality() else g.graphics_quality,func(i): g.set_graphics_quality(i); g.save_settings())
			choices(body,"街区阴影",["完整","近景","关闭"],func(): return g.neighborhood_shadows,func(i): g.set_neighborhood_shadows(i); g.save_settings())
			game_toggle(body,"恐怖画面滤镜","horror_fx"); note("自定义画质请在暂停菜单中微调。选择档次会重置图形与光影选项，不改变屏幕校色。")
		"sound":
			var music_bus=AudioServer.get_bus_index("Music")
			var playback=group()
			switch_row(playback,"播放背景音乐","Toggle_music_enabled",func(): return not AudioServer.is_bus_mute(music_bus),func(on): AudioServer.set_bus_mute(music_bus,not on); g.save_settings())
			game_toggle(playback,"声音方位","noise_cues")
			var subtitles=group()
			choices(subtitles,"字幕大小",["标准","加大","特大"],func(): return g.subtitle_size,func(i): g.subtitle_size=i; g.save_settings())
			game_toggle(subtitles,"加深字幕底色","dark_subtitles")
			var bank=preload("res://scripts/audition.gd").Bank.new()
			bank.install(playback)
			for spec in [["主音量","Master"],["背景音乐","Music"],["环境与动作","SFX"],["界面音效","UI"],["对话与配音","Voice"]]:
				var bus=AudioServer.get_bus_index(spec[1])
				var fader=slider(group(),spec[0],0,1,db_to_linear(AudioServer.get_bus_volume_db(bus)),func(v):
					AudioServer.set_bus_volume_db(bus,linear_to_db(v))
					if spec[1]!="Music": AudioServer.set_bus_mute(bus,false),"%",func(): return db_to_linear(AudioServer.get_bus_volume_db(bus)))
				fader.persist(g)
				bank.watch(fader,spec[0],spec[1],true)
			toggle(group(),"勿扰模式","quiet"); note("关闭背景音乐会保留音量。勿扰关闭手机横幅与提示音，消息仍保存在通知中心。")
		"controls":
			slider(group(),"鼠标灵敏度",.0006,.004,g.sensitivity,func(v): g.sensitivity=v,"×",func(): return g.sensitivity).persist(g)
			slider(group(),"垂直视野",g.VIEW_MIN,g.VIEW_MAX,g.walking_fov,func(v): g.walking_fov=v,"°",func(): return g.walking_fov).persist(g)
			var assist=group()
			game_toggle(assist,"镜头起伏","head_bob")
			var sprint=game_toggle(assist,"点按切换奔跑","tap_to_run")
			game_toggle(assist,"反转纵轴","invert_y")
			var crouch=game_toggle(assist,"点按切换蹲下","tap_to_crouch")
			link(group(),"手柄","按键与震动",navigate.bind("pad"))
			var deck=preload("res://scripts/key_deck.gd").new()
			deck.attach(group("常用按键"),g,true)
			sprint.toggled.connect(func(_on): deck.refresh())
			crouch.toggled.connect(func(_on): deck.refresh())
		"pad":
			var tuning=group()
			var speed=slider(tuning,"右摇杆灵敏度",.4,1.8,g.pad_speed,func(v): g.pad_speed=v,"%",func(): return g.pad_speed)
			speed.persist(g)
			var rumble=slider(tuning,"震动强度",0,1,g.pad_rumble,func(v): g.pad_rumble=v,"%",func(): return g.pad_rumble)
			rumble.persist(g)
			rumble.tooltip_text="调到 0% 关闭震动"
			var station=preload("res://scripts/pad_station.gd").new()
			station.attach(group(),g,true)
			text(p,"面板内：左杆移动指针，右杆滚动。A 或 RT 点按，B 返回。",15,MUTED)
			var assist=group("与键鼠共用")
			game_toggle(assist,"反转纵轴","invert_y")
			var run_switch=game_toggle(assist,"点按切换奔跑","tap_to_run")
			var low_switch=game_toggle(assist,"点按切换蹲下","tap_to_crouch")
			run_switch.toggled.connect(func(_on): station.refresh())
			low_switch.toggled.connect(func(_on): station.refresh())
		"general":
			link(group(),"关于本机","槐荫 Phone",navigate.bind("about")); note("设备设置随个人手机存档；画面、声音和操作偏好自动保存在本机。")
		"about":
			var body=group(); value_row(body,"名称","槐荫 Phone")
			var version=row(body,"系统版本号"); caption(version,"系统版本号","槐荫 OS 1.0"); version.name="Settings_系统版本号"; version.mouse_filter=Control.MOUSE_FILTER_STOP
			version.gui_input.connect(func(event):
				if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed: version_taps.interact(Time.get_ticks_msec()); version.accept_event())
			value_row(body,"游戏版本",g.VERSION); value_row(body,"机型","槐荫 Phone Pro"); note("居民随身终端 · 本地资料在离线时可用。")
			if g.debug_on_home: note("「开发者调试」已添加到主屏幕。")
	update()
func network_text() -> String:
	var power=phone.c.phone_power
	if power.preference("airplane"): return "飞行模式"
	if phone.wifi_online(): return "House Wi-Fi · 已联网"
	if phone.wifi_connected(): return "House Wi-Fi · 无互联网连接"+(" · 蜂窝 4G 可用" if phone.cellular_online() else "")
	return "蜂窝 4G" if phone.cellular_online() else "离线"
func network_summary() -> String:
	if phone.wifi_connected(): return "House Wi-Fi · "+("已联网" if phone.wifi_online() else "无互联网连接")
	return "Wi-Fi · "+("已关闭" if not phone.c.phone_power.preference("wifi") else "未连接")
func update():
	var c=phone.c
	if section=="network" and c.modal_key=="handbook" and c.panel.visible and c.handbook.page=="settings" and c.five_day.enabled() and c.public.five_day.event=="D1-01" and c.public.five_day.done.has("pliers") and not c.public.five_day.done.has("network") and phone.wifi_online():
		c.request("five_network_view","D1-01/network","phone")
	for binding in bindings:
		var control=binding.control
		if not is_instance_valid(control): continue
		var value=binding.read.call()
		if control is Switch: control.sync(bool(value))
		elif control is Label: control.text=str(value)
		elif control is HSlider:
			if not control.get_meta("dragging",false) and not control.has_focus(): control.set_value_no_signal(float(value)); binding.display.call(control.value)
		elif control is Button: control.set_pressed_no_signal(bool(value))
	if section=="" and phone.c.handbook.page=="settings":
		for title in summaries:
			var item=summaries[title]
			if not is_instance_valid(item[0]): continue
			var value=network_summary() if title=="网络与连接" else str(phone.c.phone_power.shown_percent())+"%"
			if item[1].text!=value:
				item[1].text=value
				item[0].tooltip_text=title+" · "+value
	if is_instance_valid(energy): energy.pull()
	if is_instance_valid(circuit): sync_link()

func sync_link():
	var c=phone.c
	circuit.sync(c.phone_power)
	if not is_instance_valid(primary): return
	probe.visible=Echo.available(c)
	var action=link_action()
	var show_action=not action.is_empty()
	var changed=primary.visible!=show_action
	primary.visible=show_action
	primary_action=action[0] if primary.visible else ""
	if primary.visible: primary.text=action[1]
	if changed and c.panel.visible and phone.c.handbook.page=="settings":
		c.five_day.phone_intro.render(phone)

func link_action() -> Array:
	var c=phone.c
	var p=c.phone_power
	var f=c.public.five_day
	if f.event!="D1-01" or f.done.has("network"): return []
	var step=c.five_day.phone_intro.current(c.public)
	if step.is_empty() and not f.done.has("pliers"): return []
	if p.preference("airplane"): return ["airplane:0","关闭飞行模式"]
	if step.is_empty() or step=="wifi_check":
		if not p.preference("wifi"): return ["wifi:1","打开 Wi-Fi"]
		return []
	if step=="repair_sms" and c.five_day.phone_intro.can_send(p): return ["chat","联系周师傅报修"]
	if not p.preference("cellular"): return ["cellular:1","开启蜂窝数据"]
	if p.preference("low_power"): return ["low_power:0","关闭低电量模式，恢复 4G"]
	var price=int(c.social.PACKS["2"].price)
	if not p.voice_online() or p.cellular_remaining()>0 or c.social.cents()<price: return []
	return ["buy","开通 2 分钟 4G   ·   "+c.social.Accounts.money(price)]

func use_link():
	# A state change while a press is held must not turn a toggle into a purchase.
	var next=link_action()
	var expected=pressed_action
	pressed_action=""
	if next.is_empty() or next[0]!=primary_action or not expected.is_empty() and next[0]!=expected: return
	match primary_action:
		"chat": phone.c.five_day.phone_intro.navigate(phone,"repair_sms")
		"buy": phone.c.request("five_phone_intro","starter_pack","phone")
		_: phone.c.phone_power.request("setting",primary_action)

func apply_screen(value: float=-1):
	if value<0: value=float(phone.c.phone_power.preference("brightness"))
	phone.c.panel.modulate=Color(1,1,1).darkened((1-value)*.4)
