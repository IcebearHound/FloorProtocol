extends VBoxContainer
## The complete invitation is a native Button. Its content sits above the
## action strip, never intercepting mouse, keyboard focus or scroll gestures.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Avatar=preload("res://scripts/campaign/phone_avatar.gd")
const Digits=preload("res://assets/fonts/Oswald-Variable.ttf")
const COLORS={"map":"9ecff3","shop":"ffc599","juxin":"96e2c6","terminal":"8bddd9","settings":"c3c8ff","camera":"a3c9ff","records":"d5bcea"}
const EDGE=18
const STRIP=52
var accent: Color
var paper=[]
var stamps=[]
var phone_time=""
const LATE=Color("ffad87")

static func aunt_times(f: Dictionary) -> Array:
	var times=[]
	for m in f.get("messages",[]):
		if m.get("from","")=="张阿姨 · 通讯录" and m.get("day",1)==1 and not str(m.get("time","")).is_empty():
			times.append(str(m.time))
	return times
var timeline: Control

static func destination(event: String,task: Dictionary) -> String:
	var id=str(task.id)
	if event=="D1-01":
		if id in ["wifi_check","network"]: return "settings"
		if id=="data_pack": return "shop"
		if id=="repair_sms": return "juxin"
	if event=="D1-02" and id=="sms": return "juxin"
	if event=="D5-01" and id=="broadcast": return "terminal"
	if event=="D4-04" and task.station in ["outdoor_monitor","spider_lure","fixed_alarm"]: return "camera"
	return {"phone":"records","phone_shop":"shop","bedroom_monitor":"terminal"}.get(task.station,"map")

func mount(button: Button,apps,task: Dictionary,words: String,notes: Array):
	var f=apps.c.public.five_day
	var to=destination(f.event,task)
	accent=Color(COLORS[to])
	var sender=f.event=="D1-02" and task.id=="sms"
	var repair=f.event=="D1-01" and task.id=="repair_sms"
	var title=words.trim_prefix("Tab 打开手机，").trim_prefix("Tab　")
	button.tooltip_text=""
	button.set_meta("task_id",str(task.id))
	button.accessibility_name=title+"，"+button.text
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.icon=null
	button.add_theme_font_size_override("font_size",19)
	var base=Color("202329").lerp(accent,.065)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style=StyleBoxFlat.new()
		var strength=.16 if state in ["pressed","hover_pressed"] else .09 if state=="hover" else .0
		style.bg_color=base.lerp(accent,strength)
		style.set_corner_radius_all(14)
		style.content_margin_left=EDGE; style.content_margin_right=EDGE+24
		style.content_margin_bottom=12
		style.border_color=Color(accent,.17+strength); style.set_border_width_all(1)
		button.add_theme_stylebox_override(state,style)
		paper.append(style)
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(state,accent)
	button.draw.connect(draw_strip.bind(button))
	button.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_left=EDGE; offset_right=-EDGE; offset_top=EDGE
	add_theme_constant_override("separation",14)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var head=apps.row(self)
	head.alignment=BoxContainer.ALIGNMENT_CENTER
	var lines=VBoxContainer.new()
	lines.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	lines.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if sender or repair:
		var person="张阿姨" if sender else "周师傅"
		Avatar.add(head,apps.c,"npc:"+person+" · 通讯录",person,70)
		head.add_child(lines)
		apps.text(lines,person,24,Glass.INK)
		if sender:
			stamps=aunt_times(f)
			phone_time=apps.phone.story_time()
			var early=stamps.size()==3 and stamps[-1]>phone_time
			apps.text(lines,"手机上才 "+phone_time+"……" if early else "留意三条短信的时间",17,LATE if early else accent)
			if stamps.size()==3:
				timeline=Control.new(); timeline.name="MessageTimes"; timeline.custom_minimum_size.y=83
				timeline.accessibility_name="，".join(stamps); timeline.draw.connect(draw_times)
				add_child(timeline)
		else: apps.text(lines,"报修短信",17,accent)
	else:
		var icon=TextureRect.new()
		icon.texture=Glass.glyph(to,true)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size=Vector2(52,52)
		icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		head.add_child(icon); head.add_child(lines)
		if not task.required: apps.text(lines,"可选行动",16,accent)
		# A short second clause should start intact, not leave a single
		# character on the next line of a narrow phone.
		if title.length()>13 and not "\n" in title:
			var split=title.find("，")
			if split>=5 and split<13: title=title.insert(split+1,"\n")
		apps.text(lines,title,21)
	for line in notes:
		if not line.is_empty() and line not in title: apps.text(self,line,16,Glass.MUTED)
	for child in find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	minimum_size_changed.connect(fit)
	fit()

func fit():
	var h=get_combined_minimum_size().y
	for style in paper: style.content_margin_top=h+EDGE*2+11
	get_parent().custom_minimum_size.y=h+EDGE*2+STRIP

func draw_strip(button: Button):
	var y=button.size.y-STRIP
	button.draw_line(Vector2(EDGE,y),Vector2(button.size.x-EDGE,y),Color(accent,.25))
	var end=Vector2(button.size.x-EDGE-4,y+STRIP*.5)
	if button.is_hovered() or button.has_focus(): end.x+=3.
	button.draw_line(end-Vector2(18,0),end,accent,2.2,true)
	button.draw_polyline(PackedVector2Array([end-Vector2(7,7),end,end+Vector2(-7,7)]),accent,2.2,true)

func draw_times():
	var step=timeline.size.x/3.
	for i in 3:
		var mid=Vector2(step*(i+.5),24)
		if i>0:
			timeline.draw_line(mid-Vector2(step-26,0),mid-Vector2(26,0),Color(accent,.5),1.4,true)
		# These are sender stamps, not unlock times. Let the player spot
		# the mismatch with the handset clock before reading the words.
		var tint=LATE if stamps[i]>phone_time else accent
		timeline.draw_circle(mid,22,Color(tint,.11),true,-1,true)
		timeline.draw_rect(Rect2(mid-Vector2(11,7),Vector2(22,15)),tint,false,1.8,true)
		timeline.draw_polyline(PackedVector2Array([mid-Vector2(11,7),mid+Vector2(0,1),mid+Vector2(11,-7)]),tint,1.8,true)
		timeline.draw_string(Digits,Vector2(step*i,74),stamps[i],HORIZONTAL_ALIGNMENT_CENTER,step,21,tint)

static func pin(button: Button,apps,preview: String):
	var tint=Color(COLORS.map)
	button.icon=Glass.icon("map")
	button.expand_icon=true
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text=""
	button.add_theme_constant_override("icon_max_width",24)
	button.add_theme_constant_override("h_separation",10)
	button.add_theme_font_size_override("font_size",19)
	button.add_theme_color_override("font_color",tint)
	button.add_theme_color_override("icon_normal_color",tint)
	var note=apps.text(button,preview,16,Glass.INK)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.offset_top=44; note.offset_left=16; note.offset_right=-16
	var go=apps.text(button,"带路  →",17,tint)
	go.autowrap_mode=TextServer.AUTOWRAP_OFF
	go.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	go.offset_left=-83; go.offset_top=11
	var surfaces=[]
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("252e36").lerp(tint,.0 if state=="normal" else .11 if state=="hover" else .20)
		style.set_corner_radius_all(12)
		style.content_margin_top=9; style.content_margin_left=16; style.content_margin_right=90
		button.add_theme_stylebox_override(state,style)
		surfaces.append(style)
	var size_note=func():
		var depth=note.get_combined_minimum_size().y+16
		for style in surfaces: style.content_margin_bottom=depth
	note.minimum_size_changed.connect(size_note)
	size_note.call()
