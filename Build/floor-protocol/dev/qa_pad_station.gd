extends SceneTree
## Settings-only harness. No game scene, physical device, vibration,
## preference file or controller binding is required.
const Settings=preload("res://scripts/settings_ui.gd")
const Station=preload("res://scripts/pad_station.gd")
const Phone=preload("res://scripts/campaign/phone_settings.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Caps=preload("res://scripts/pad_caps.gd")

class Chapter extends RefCounted:
	func enabled(): return true

class Session extends Node:
	const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
	const RenderQuality=preload("res://scripts/render_quality.gd")
	const VIEW_DEFAULT=79.
	const VIEW_MIN=60.
	const VIEW_MAX=100.
	signal captions_changed
	var phase="menu"
	var active=false
	var enabled=true
	var game=self
	var sound=self
	var clicks=0
	func ui(cue,channel):
		if cue=="tab" and channel==&"settings": clicks+=1
	var hud=self
	var campaign=self
	var c=self
	var apps=self
	var five_day=Chapter.new()
	var slap=preload("res://scripts/campaign/team_slap.gd").new()
	var practice=false
	var authority=true
	var team_slaps=true
	var public={"stage":"home"}
	var handbook={"page":"settings"}
	var guidance
	var subway
	var display_settings=preload("res://scripts/display_settings.gd").new()
	var theme=Ink.THEME
	var panel_body=VBoxContainer.new()
	var modal_controls=Control.new()
	var subtitle_size=2
	var dark_subtitles=false
	var noise_cues=false
	var game_brightness=1.
	var graphics_quality=1
	var graphics_detail={}
	var fsr2=RenderQuality.Fsr2.new()
	func custom_quality(): return not graphics_detail.is_empty()
	var neighborhood_shadows=1
	var horror_fx=true
	var sensitivity=.00185
	var walking_fov=VIEW_DEFAULT
	var head_bob=true
	var invert_y=false
	var field_mouse=preload("res://scripts/field_mouse.gd").new()
	var tap_to_study=false
	var reverse_belt=false
	var tap_to_run=false
	var tap_to_crouch=false
	var pad_speed=1.
	var pad_rumble=.65
	var writes=0
	var seen=0
	var opened=""
	func _input(event):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion: seen+=1
	func _ready(): add_child(modal_controls)
	func menu_theme(): return theme
	func save_settings(): writes+=1
	func set_game_brightness(v): game_brightness=v
	func close_modal(): pass
	func skin(): panel_body.theme=Glass.create(Ink.BODY)
	func open(value): opened=value

var checks=0
var failed=0

func picture(tag: String):
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var shot=root.get_texture().get_image()
	check(shot.save_webp(out.path_join("pad-"+tag+".webp"),false,.95)==OK,"frame "+tag)

func _initialize(): call_deferred("run")
func settle():
	for i in 6: await process_frame
func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",title)

func axis(id: JoyAxis,v: float):
	var e=InputEventJoypadMotion.new()
	e.device=99; e.axis=id; e.axis_value=v
	root.push_input(e,true)

func key(id: JoyButton,down=true):
	var e=InputEventJoypadButton.new()
	e.device=99; e.button_index=id; e.pressed=down
	root.push_input(e,true)

func click(b: Button):
	var p=b.get_global_rect().get_center()
	for down in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT
		e.position=p; e.global_position=p; e.pressed=down
		root.push_input(e,true)
	await settle()

func verify_face(station,place: String):
	var bounds=Rect2(Vector2.ZERO,station.size)
	var px=15 if station.narrow() else Station.DESK_FONT
	var free=1000.
	for i in Station.KEYS.size():
		var area=station.lane(i)
		var code=Station.KEYS[i]
		var word=station.words[code]
		var length=Ink.BODY.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		free=minf(free,area.size.x-51-length)
		check(bounds.encloses(area) and not station.plate().intersects(area) and station.piece(area.get_center())==code,place+" lane "+code)
		var at=Station.PARTS.get(code,Station.PARTS["左杆"] if code=="L3" else Station.PARTS["右杆"])
		var pick=station.piece(station.plate().position+at*station.plate().size/Station.BASE)
		check(pick==code or code=="左杆" and pick=="L3" or code=="右杆" and pick=="R3",place+" target "+code+" got "+pick)
	check(free>=2.,place+" legend labels not clipped")
	print("STATION ",place," size=",station.size," face=",station.plate().size," label headroom=",free)

func casing():
	var image=Image.new()
	if image.load_svg_from_string(Station.MOULD)!=OK:
		check(false,"invalid casing vector")
		return
	check(image.get_pixel(540,620).a==0. and image.get_pixel(91,569).a==1. and image.get_pixel(989,569).a==1.,"individual opaque grips and open centre")
	for x in [270,810]:
		var peak=0.
		for dx in range(-9,10):
			for dy in range(-9,10):
				peak=maxf(peak,image.get_pixel(x+dx,477+dy).r)
		check(peak>.52,"grip insert and screw "+str(x))

func drag_cap(station,g):
	var focus=root.gui_get_focus_owner()
	var down=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	down.position=station.global_position+station.plate().position+Station.PARTS["左杆"]*station.plate().size/Station.BASE
	down.global_position=down.position
	root.push_input(down,true)
	check(station.trial=="L3" and station.active("L3"),"mouse can locate a stick press without a device")
	var move=InputEventMouseMotion.new()
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.position=down.position+Vector2(21,-12); move.global_position=move.position
	root.push_input(move,true)
	check(station.trial=="左杆" and station.drag_axis.x>.6 and station.drag_axis.y<-.2 and g.writes==0,"drag stays on instrument")
	down.pressed=false
	root.push_input(down,true)
	check(station.trial.is_empty() and root.gui_get_focus_owner()==focus,"diagram releases without taking focus")

func pause_layout(g):
	var frame=PanelContainer.new()
	frame.size=Vector2(1440,900)
	frame.add_theme_stylebox_override("panel",Settings.Appearance.panel(true))
	g.add_child(frame)
	g.active=true; g.phase="playing"
	var footer=Settings.content(frame,g,g.close_modal,"第 3 天   /   医院")
	var actions=HBoxContainer.new()
	footer.add_child(actions)
	for title in ["继续游戏","保存进度",g.slap.option_label(g),"全体暂停投票","保存并返回主菜单"]:
		Settings.action(actions,title,g.close_modal)
	await settle()
	check(frame.find_child("KeyDeck",true,false).accessibility_name.contains("Z 扇巴掌"),"active host's keyboard guide includes pranks")
	for index in [0,1,2,3,4,5,8,6]:
		await click(frame.find_child("SettingsTab"+str(index),true,false))
		var pages=frame.find_child("SettingsPages",true,false)
		var current=pages.get_node(Settings.PAGES[index])
		check(current.is_visible_in_tree() and frame.get_global_rect().encloses(footer.get_global_rect()),"pause footer fits on tab "+str(index))
		check(root.get_visible_rect().encloses(frame.get_global_rect()),"pause fits the gameplay canvas")
	var page=frame.find_child("PadPage",true,false)
	var guide=frame.find_child("PadDeskGuide",true,false)
	check(guide.is_visible_in_tree() and not page.get_v_scroll_bar().visible and page.get_global_rect().encloses(frame.find_child("PadToggle_tap_to_run",true,false).get_global_rect()),"campaign pause panel fits faders, shared switches and guide")
	await picture("pause")
	print("STATION pause page=",page.size," footer endpoint=",footer.get_global_rect().end.y)
	frame.queue_free(); await settle()

func run():
	root.unfocusable=true; root.size=Vector2i(1440,900)
	for bus in ["Music","UI","Voice","SFX"]:
		if AudioServer.get_bus_index(bus)>=0: continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	var g=Session.new(); root.add_child(g)
	Settings.build(g)
	await settle()
	var panel=g.modal_controls.find_child("BloodlinesSettings",true,false)
	var station=panel.find_child("PadStation",true,false)
	var pad=panel.find_child("PadPage",true,false)
	var back=panel.find_child("SettingsBack",true,false)
	var speed=panel.find_child("Slider_右摇杆灵敏度",true,false)
	var buzz=panel.find_child("Slider_震动强度",true,false)
	var invert=panel.find_child("PadToggle_invert_y",true,false)
	var run_switch=panel.find_child("PadToggle_tap_to_run",true,false)
	var crouch=panel.find_child("PadToggle_tap_to_crouch",true,false)
	check(not station.is_processing_input() and not station.is_visible_in_tree() and back.text=="返回" and back.get_theme_stylebox("normal").key=="Esc","hidden by default")
	await click(panel.find_child("SettingsTab6",true,false))
	check(station.is_processing_input() and station.is_visible_in_tree() and station.focus_mode==Control.FOCUS_NONE,"interactive but no focus")
	check(Station.shell and Station.shell.get_size()==Vector2(1080,696),"grip mould parsed")
	var guide=panel.find_child("PadDeskGuide",true,false)
	var monitor=panel.find_child("SettingsGuide",true,false)
	check(monitor.symbol.texture==Settings.Appearance.Glyphs.icon("手柄") and monitor.current==6 and monitor.copy.text.contains("摇杆"),"controller owns the current monitor legend")
	check(g.clicks==1,"a real tab switch sounds once")
	check(guide is Station.PanelKeys and guide.chart==station and guide.mouse_filter==Control.MOUSE_FILTER_IGNORE,"live desktop legend never blocks the cursor")
	check(guide.accessibility_name.contains("RT") and guide.DESK_KEYS.size()==5 and guide.VERBS==["移动指针","滚动","点按","返回"],"menu actions separate from field bindings")
	check(guide.size.x>=384. and guide.size.y==108. and guide.get_global_rect().end.y<=pad.get_global_rect().end.y+1,"control legend fits the preview column")
	await picture("menu")
	casing()
	verify_face(station,"menu")
	drag_cap(station,g)
	print("STATION desktop panel=",panel.size," page=",pad.size," travel=",speed.size.x,",",buzz.size.x," vscroll=",pad.get_v_scroll_bar().visible)
	check(not pad.get_v_scroll_bar().visible and panel.size==Vector2(1440,900) and root.get_visible_rect().encloses(panel.get_global_rect()) and pad.get_global_rect().encloses(crouch.get_global_rect()),"all pad controls are visible together")
	check(speed.size.x>260. and buzz.size.x>260. and speed.value==1. and is_equal_approx(buzz.value,.65) and g.writes==0,"uncropped travel and defaults without writes")
	var owner=root.gui_get_focus_owner()
	var n=g.seen
	key(JOY_BUTTON_A); key(JOY_BUTTON_RIGHT_SHOULDER)
	axis(JOY_AXIS_LEFT_X,.92); axis(JOY_AXIS_RIGHT_Y,-.8)
	axis(JOY_AXIS_TRIGGER_RIGHT,.74); axis(JOY_AXIS_TRIGGER_RIGHT,.4)
	check(g.seen==n+6 and root.gui_get_focus_owner()==owner and g.writes==0,"joy events still reach the surrounding game")
	check(station.active("A") and station.active("RT") and station.active("RB") and station.words.RB=="背包" and station.words["→"]=="放下一件" and station.active("左杆") and station.active("右杆") and station.right.y<0.,"simultaneous stick, face, bumper and trigger")
	check(station.readout().contains("40%"),"live analog trigger travel")
	await picture("live")
	key(JOY_BUTTON_A,false); axis(JOY_AXIS_TRIGGER_RIGHT,.27); axis(JOY_AXIS_LEFT_X,.13)
	check(not station.active("A") and not station.active("RT") and not station.active("左杆") and station.active("右杆"),"release, trigger hysteresis, radial dead zone")
	station.connection(99,false)
	check(station.held.is_empty() and not station.active("右杆"),"unplug clears live lights")
	for button in Station.BUTTONS:
		key(button)
		check(station.active(Station.BUTTONS[button]),"button "+Station.BUTTONS[button])
		key(button,false)
	Caps.cursor=true; Caps.active=true
	check(back.get_theme_stylebox("normal").key=="B" and back.get_theme_stylebox("hover").key=="B","panel back follows device")
	Caps.active=false; Caps.cursor=false
	check(back.get_theme_stylebox("normal").key=="Esc","back restored")
	speed.drag_started.emit()
	speed.value=.4; speed.value=1.4; speed.value=1.8
	check(g.writes==0 and is_equal_approx(g.pad_speed,1.8),"speed follows drag live")
	speed.drag_ended.emit(true)
	buzz.value=0.
	check(g.writes==2 and g.pad_rumble==0. and speed.readout(speed.value)=="180%" and buzz.readout(0.)=="0%","one save per drag and off")
	await click(invert); await click(run_switch); await click(crouch)
	check(g.writes==5 and g.tap_to_run and g.tap_to_crouch and g.invert_y and station.words.L3=="点按奔跑" and station.words.B=="点按蹲下","one shared write per toggle")
	key(JOY_BUTTON_X)
	await click(panel.find_child("SettingsTab2",true,false))
	check(not guide.is_visible_in_tree(),"desktop legend clears on tab change")
	var deck=panel.find_child("KeyDeck",true,false)
	check(deck.accessibility_name.contains("J 值夜簿") and deck.accessibility_name.contains("滚轮 换手") and deck.accessibility_name.contains("鼠标右键 使用物品"),"journal and mouse controls are discoverable")
	check("鼠标左键 交互 / 攻击" in deck.accessibility_name and "鼠标中键 按住放大" in deck.accessibility_name,"primary and zoom have distinct bindings")
	await picture("keyboard")
	var glass=panel.find_child("SightGlass",true,false)
	for down in [true,false]:
		var press=InputEventMouseButton.new()
		press.position=glass.get_global_rect().get_center()
		press.global_position=press.position
		press.button_index=MOUSE_BUTTON_MIDDLE; press.pressed=down
		root.push_input(press,true)
		await create_timer(.32).timeout
		check(glass.holding==down and is_equal_approx(glass.phase,float(down)) and deck.held.has("鼠标中键")==down,"middle button drives only the test lens")
		if down: await picture("middle")
	check(not deck.accessibility_name.contains("互坑") and not deck.accessibility_name.contains("扇巴掌"),"no prank controls in the main menu")
	check(deck.is_visible_in_tree() and deck.accessibility_name.contains("点按蹲下") and not station.is_processing_input() and station.held.is_empty(),"old keyboard page stays live")
	await click(panel.find_child("Toggle_tap_to_run",true,false))
	check(not run_switch.button_pressed and g.writes==6 and not g.tap_to_run and g.sensitivity==.00185,"keyboard changes sync back")
	await click(panel.find_child("SettingsTab3",true,false))
	check(panel.find_child("SubtitleSize2",true,false).button_pressed,"subtitle tab keeps its original slot")
	panel.queue_free(); await settle()
	await pause_layout(g)
	var view=ScrollContainer.new()
	g.add_child(view); view.size=Vector2(392,584); view.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	g.panel_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	g.panel_body.add_theme_constant_override("separation",12)
	view.add_child(g.panel_body)
	var top=Control.new(); top.custom_minimum_size.y=44; g.panel_body.add_child(top)
	var handset=Phone.new(); handset.setup(g)
	handset.section="controls"; handset.page(); await settle()
	var link=g.panel_body.find_child("Settings_手柄",true,false)
	check(link and g.panel_body.find_child("PhoneSlider_鼠标灵敏度",true,false) and g.panel_body.find_child("KeyDeck",true,false),"handset retains mouse and keyboard and links pad")
	check(g.panel_body.find_child("KeyDeck",true,false).accessibility_name.contains("J 值夜簿"),"keyboard help also exposes the journal on the handset")
	link.pressed.emit()
	check(handset.section=="pad" and g.opened=="settings","new link navigates to pad")
	for child in g.panel_body.get_children():
		if child!=top: child.free()
	handset.page()
	await settle()
	var mobile=g.panel_body.find_child("PadStation",true,false)
	var face=mobile.plate()
	face.position+=mobile.global_position
	print("STATION phone first screen face=",face)
	check(view.get_global_rect().encloses(face),"face and both faders visible on original handset")
	view.size=Vector2(330,584); await settle()
	verify_face(mobile,"handset")
	var lens=g.panel_body.find_child("PhoneSlider_右摇杆灵敏度",true,false)
	var level=g.panel_body.find_child("PhoneSlider_震动强度",true,false)
	var posture=g.panel_body.find_child("GameToggle_tap_to_crouch",true,false)
	check(view.get_global_rect().encloses(level.get_global_rect()) and is_equal_approx(lens.value,1.8) and level.value==0. and posture.button_pressed,"handset inherits desktop calibration")
	lens.value=.4; level.value=1.; posture.button_pressed=false
	check(g.writes==9 and is_equal_approx(g.pad_speed,.4) and g.pad_rumble==1. and mobile.words.B=="按住蹲下","handset adjusts real values")
	for item in g.panel_body.find_children("*","Control",true,false):
		if item is HSlider or item is Button or item==mobile:
			check(item.get_global_rect().end.x<=view.get_global_rect().end.x,"narrow fit "+item.name)
	view.scroll_vertical=550; await settle()
	handset.target_title="震动强度"; await handset.reveal_setting("震动强度"); await settle()
	check(view.get_global_rect().encloses(level.get_global_rect()),"direct setting search reveals fader")
	handset.back()
	check(handset.section=="controls" and g.opened=="settings","return to parent section")
	g.enabled=false
	var host=Control.new(); g.add_child(host)
	var facility=Station.new(); facility.attach(host,g)
	check(facility.words.RB=="背包" and facility.words.LB=="终端" and facility.words["↑"]=="值班簿" and facility.words.X=="出示证件" and facility.words["→"]=="放下一件","facility bindings, not apartment")
	g.queue_free(); await settle()
	check(Caps.changes.changed.get_connections().is_empty(),"station releases device listeners")
	print("PAD_STATION ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)
