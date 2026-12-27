extends RefCounted
## Control panels on the desk and in the field share the receiver's materials.
const Ink=preload("res://scripts/registry_skin.gd")
const Glyphs=preload("res://scripts/campaign/phone_settings_icons.gd")
const Rubber=preload("res://assets/fieldwork/vulcanite.png")
const Zinc=preload("res://assets/fieldwork/old_zinc.png")
const AMBER=Color("ffc486")
const MINT=Color("8fd5bc")

static func panel(in_field=false) -> StyleBox:
	var shade=StyleBoxFlat.new()
	shade.bg_color=Color("040a0db3")
	# Cover the extra canvas on wide displays; keep controls in the central safe area.
	shade.set_expand_margin_all(3000)
	shade.content_margin_left=30 if in_field else 56
	shade.content_margin_right=shade.content_margin_left
	shade.content_margin_top=20 if in_field else 40
	shade.content_margin_bottom=shade.content_margin_top
	return shade

class Console extends StyleBox:
	const Brass=preload("res://assets/fieldwork/old_brass.png")
	func _draw(item: RID,rect: Rect2):
		var rs=RenderingServer
		var edge=rect.grow(-3.)
		var lip=rect.grow(-6.)
		rs.canvas_item_add_rect(item,rect,Color("100e0d"))
		Zinc.draw_rect(item,edge,false,Color("746c66"))
		Brass.draw_rect(item,lip,false,Color("b1a08e"))
		rs.canvas_item_add_rect(item,lip.grow(-2.),Color("0c0b0b"))
		Rubber.draw_rect(item,rect.grow(-13.),false,Color("526061"))
		rs.canvas_item_add_rect(item,rect.grow(-13.),Color("0a171ba6"))
		for x in [rect.position.x+19,rect.end.x-19]:
			for y in [rect.position.y+19,rect.end.y-19]:
				var at=Vector2(x,y)
				rs.canvas_item_add_circle(item,at+Vector2(0,1),5.,Color("0d0d0e"))
				rs.canvas_item_add_circle(item,at,3.6,Color("95867a"))
				rs.canvas_item_add_line(item,at-Vector2(2,1),at+Vector2(2,1),Color("211d18"),1.6,true)

static func console(parent: Control) -> PanelContainer:
	var case=PanelContainer.new()
	var face=Console.new()
	face.set_content_margin_all(29.)
	case.add_theme_stylebox_override("panel",face)
	case.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(case)
	return case

class Divider extends Control:
	func _draw():
		var y=floorf(size.y*.5)
		draw_line(Vector2(0,y),Vector2(size.x,y),Color("8f826d88"))
		for x in [0,5,10]:
			draw_line(Vector2(x,y+4),Vector2(x+3,y-4),AMBER,1.5,true)

static func section(page: Control,title: String):
	var strip=HBoxContainer.new()
	strip.custom_minimum_size.y=40
	strip.add_theme_constant_override("separation",18)
	page.add_child(strip)
	var heading=Label.new()
	heading.text="  "+title
	Ink.type(heading,Ink.BODY,22,AMBER)
	strip.add_child(heading)
	var rule=Divider.new()
	rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_child(rule)

class SettingLine extends HBoxContainer:
	func _ready():
		mouse_filter=MOUSE_FILTER_PASS
		mouse_entered.connect(update_selection)
		mouse_exited.connect(update_selection)
		get_viewport().gui_focus_changed.connect(focus_changed)

	func update_selection():
		queue_redraw()
		var focus=get_viewport().gui_get_focus_owner()
		if focus and focus.get_parent() is SettingLine: focus.get_parent().queue_redraw()

	func focus_changed(_widget):
		queue_redraw()

	func _draw():
		var focus=get_viewport().gui_get_focus_owner()
		var hovered=get_viewport().gui_get_hovered_control()
		if not (hovered and (hovered==self or is_ancestor_of(hovered))):
			if not focus or not is_ancestor_of(focus): return
			if hovered and (hovered is SettingLine or hovered.get_parent() is SettingLine): return
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]),
			PackedColorArray([Color("bb7b434d"),Color("bb7b4310"),Color("bb7b4310"),Color("bb7b434d")]))
		draw_rect(Rect2(0,5,4,size.y-10),AMBER)

class Exposure extends Control:
	const Print=preload("res://assets/fieldwork/behind_glass.png")
	var level: float
	var contrast=1.
	func attach(tabs: Control,page: Control,slider: HSlider):
		name="Exposure"; custom_minimum_size=Vector2(130,68)
		mouse_filter=MOUSE_FILTER_IGNORE
		tabs.add_child(self)
		level=slider.value
		slider.value_changed.connect(change)
		page.visibility_changed.connect(func(): visible=page.is_visible_in_tree())
		visible=page.is_visible_in_tree()
	func change(v: float):
		level=v
		queue_redraw()
	func _draw():
		var rect=Rect2(Vector2.ZERO,size)
		draw_rect(rect,Color("0a1012"))
		var pane=rect.grow(-5.)
		draw_texture_rect(Print,Rect2(pane.position,Vector2.ONE*pane.size.y),false,Color(.75*level,.82*level,.82*level))
		var w=(pane.size.x-pane.size.y-8.)/8.
		for i in 8:
			var gray=maxf(0.,([.02,.045,.075,.115,.18,.32,.52,.8][i]-.18)*contrast+.18)*level
			draw_rect(Rect2(pane.position.x+pane.size.y+8+i*w,pane.position.y,w-2.,pane.size.y),Color(gray,gray,gray))

class Sweep extends Control:
	const Dial=preload("res://assets/fieldwork/tuning_glass.png")
	var slider: HSlider
	var angle: HSlider
	var flip: Button
	var reference: float
	const Lens=preload("res://scripts/campaign/eye_focus.gd")
	var offset=Vector2.ZERO
	var focusable=false
	var holding=false
	var phase=0.
	var hovering=false
	func attach(tabs: Control,page: Control,fader: HSlider,fov: HSlider,invert: Button,default_angle: float,with_lens: bool):
		focusable=with_lens
		set_process(false)
		accessibility_name="移动鼠标试瞄，按住左键细看" if focusable else "移动鼠标试瞄"
		mouse_entered.connect(func(): hovering=true; queue_redraw())
		visibility_changed.connect(func():
			if not is_visible_in_tree(): reset())
		name="SightGlass"
		angle=fov
		flip=invert
		reference=tan(deg_to_rad(default_angle)*.5)
		angle.value_changed.connect(func(_value): queue_redraw())
		flip.toggled.connect(func(_down): queue_redraw())
		custom_minimum_size=Vector2(130,134); slider=fader
		mouse_default_cursor_shape=CURSOR_CROSS
		tabs.add_child(self)
		page.visibility_changed.connect(func(): visible=page.is_visible_in_tree())
		visible=page.is_visible_in_tree()
		slider.value_changed.connect(func(_level): queue_redraw())
		mouse_exited.connect(reset)
	func reset():
		offset=Vector2.ZERO
		hovering=false
		holding=false
		phase=0.
		set_process(false)
		queue_redraw()
	func _notification(what):
		if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: reset()
	func _process(dt):
		phase=move_toward(phase,1. if holding else 0.,dt/(Lens.IN_TIME if holding else Lens.OUT_TIME))
		queue_redraw()
		if phase==0. or phase==1.: set_process(false)
	func _gui_input(event):
		if focusable and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			holding=event.pressed
			set_process(true)
			accept_event()
		if event is InputEventMouseMotion:
			# Calibrate unscaled physical pixels as the player controller does.
			var screen=get_screen_transform()
			offset=screen*event.position-screen*Vector2(size.x*.5,55.)
			queue_redraw()
	func displacement() -> Vector2:
		var ratio=reference/tan(deg_to_rad(angle.value)*.5)
		var axis=Vector2(1,-1 if flip.button_pressed else 1)
		return offset*axis*(slider.value/.00185)*ratio
	func _draw():
		var lens=Rect2(0,12,size.x,86)
		var center=lens.get_center()
		draw_texture_rect(Dial,lens,false)
		var spread=Vector2(54,36)
		var aim=center+displacement().clamp(-spread,spread)
		var zoom=pow(Lens.POWER,smoothstep(0.,1.,phase))
		if focusable:
			var height=roundi(11.*zoom)
			draw_string(Ink.INDEX,center+Vector2(-40.,height*.35),"07",HORIZONTAL_ALIGNMENT_CENTER,80,height,Color(MINT,.68))
		for a in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(center+a*(10.*zoom),center+a*34,Color("675f51"),1.)
			draw_line(aim+a*4,aim+a*9,AMBER,1.5,true)
		draw_arc(center,11.*zoom if focusable else 22.,0.,TAU,48,Color("657064"),1.,true)
		draw_circle(aim,1.7,MINT)
		var label="移动鼠标试瞄"
		if focusable and hovering: label="按住左键细看"
		if phase>0.: label="× %.2f"%zoom
		draw_string(Ink.BODY,Vector2(0,124),label,HORIZONTAL_ALIGNMENT_CENTER,size.x,21,AMBER if phase>0. else Ink.MUTED)

static func rib(on: bool,fill: Color,focus=false):
	var s=StyleBoxFlat.new()
	s.bg_color=fill; s.set_corner_radius_all(2)
	s.set_border_width_all(1)
	s.border_width_bottom=2 if on else 1
	s.border_color=AMBER if focus else Color("495056")
	s.border_width_left=1
	s.set_content_margin_all(6)
	s.content_margin_left=12; s.content_margin_right=12
	s.shadow_color=Color("00000052"); s.shadow_size=1; s.shadow_offset=Vector2(0,1)
	return s

static func button(b: Button,primary=false):
	var off=Color("252d30") if not primary else Color("d9a46d")
	b.add_theme_stylebox_override("normal",rib(false,off))
	b.add_theme_stylebox_override("hover",rib(false,Color("394348") if not primary else AMBER))
	for state in ["pressed","hover_pressed"]:
		b.add_theme_stylebox_override(state,rib(true,Color("4c392a") if not primary else Color("c99663"),true))
	var focus=StyleBoxFlat.new(); focus.draw_center=false; focus.border_color=MINT
	focus.set_border_width_all(2); focus.set_corner_radius_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",Ink.INK if not primary else Color("1c1714"))
	for state in ["font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,AMBER if not primary else Color("191411"))
	b.add_theme_font_size_override("font_size",24)

static func instrument(b: Button,icon: String):
	b.icon=Glyphs.icon(icon)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",26)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		var face=StyleBoxFlat.new()
		var selected="pressed" in state
		face.bg_color=Color("e9af7114") if selected else Color.TRANSPARENT
		face.border_width_bottom=3 if selected else 1
		face.border_color=AMBER if selected else MINT if state=="focus" else Color("a89d8877")
		face.content_margin_left=27
		b.add_theme_stylebox_override(state,face)
		var color=AMBER if selected or state=="hover" else Ink.INK
		b.add_theme_color_override("icon_"+state+"_color",color)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",color)
	b.custom_minimum_size.y=62
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("ui_cue","tab")

static func fader(slider: HSlider):
	# Keep all pointer, keyboard, focus and accessibility behaviour on the
	# native slider. Only its face is replaced.
	var grip=PlaceholderTexture2D.new()
	grip.size=Vector2(24,32)
	slider.add_theme_icon_override("grabber",grip)
	slider.add_theme_icon_override("grabber_highlight",grip)
	slider.add_theme_constant_override("center_grabber",0)
	var cap=Fader.new()
	cap.name="Fader"; cap.owner_slider=slider
	cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	slider.self_modulate=Color(1,1,1,0)
	slider.add_child(cap); cap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slider.value_changed.connect(func(_v): cap.queue_redraw())
	for sig in [slider.mouse_entered,slider.mouse_exited,slider.focus_entered,slider.focus_exited,slider.drag_started]:
		sig.connect(cap.queue_redraw)

class Fader extends Control:
	var owner_slider: HSlider
	func _draw():
		var active=owner_slider.has_focus() or owner_slider.get_global_rect().has_point(get_global_mouse_position())
		var y=floorf(size.y*.5)
		var gap=12.
		var length=maxf(1.,size.x-gap*2.)
		var x=roundf(gap+owner_slider.ratio*length)
		var rail=Rect2(gap-2,y-4,length+4,9)
		draw_rect(rail,Color("0b0d0d"))
		draw_rect(Rect2(gap,y-2,x-gap,5),AMBER if active else Color("bf9469"))
		draw_line(Vector2(gap,y+5),Vector2(gap+length,y+5),Color("635955"))
		for i in 21:
			var dx=roundf(gap+i*length*.05)
			draw_line(Vector2(dx,y-7),Vector2(dx,y-(15 if i%5==0 else 11)),Color("94867a") if dx<=x else Color("585653"))
		draw_rect(Rect2(x-12,y-15,24,34),Color("090a0c"))
		draw_texture_rect(Zinc,Rect2(x-10,y-14,20,29),false,Color(1.21,1.13,1.) if active else Color("d2d0cc"))
		for dy in [-10,-7,6,9]:
			draw_rect(Rect2(x-7,y+dy,14,1),Color("514f4d"))
		draw_rect(Rect2(x-10,y-2,20,4),Color("252423"))
		draw_rect(Rect2(x-10,y-1,20,2),AMBER if active else Color("9f481f"))
		if active: draw_rect(Rect2(x-12,y-16,24,33),AMBER,false,1.)

# Retain the native popup for direct selection. The flanking keys let
# players compare adjacent values without opening and closing it.
static func stepper(picker: OptionButton):
	var line=picker.get_parent()
	line.add_theme_constant_override("separation",6)
	line.get_child(0).custom_minimum_size.x=278
	picker.alignment=HORIZONTAL_ALIGNMENT_CENTER
	picker.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button(picker)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var face=picker.get_theme_stylebox(state)
		face.bg_color=Color.TRANSPARENT
		face.set_border_width_all(0)
		face.shadow_size=0
	picker.add_theme_icon_override("arrow",ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8)))
	picker.add_theme_font_size_override("font_size",24)
	picker.add_theme_color_override("font_color",Ink.WARM)
	picker.get_popup().add_theme_font_size_override("font_size",23)
	var advance=func(delta: int):
		if picker.disabled: return
		var next=clampi(picker.selected+delta,0,picker.item_count-1)
		if next!=picker.selected:
			picker.select(next)
			picker.item_selected.emit(next)
		picker.grab_focus()
	picker.gui_input.connect(func(event):
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			picker.accept_event()
			advance.call(-1 if event.is_action_pressed("ui_left") else 1))
	for delta in [-1,1]:
		var arrow=Button.new()
		var left=delta<0
		arrow.name="Previous" if left else "Next"
		arrow.accessibility_name=picker.accessibility_name+("上一档" if left else "下一档")
		arrow.custom_minimum_size.x=52
		arrow.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		arrow.focus_mode=Control.FOCUS_NONE
		arrow.icon=Glyphs.vector(arrow.name,'<path d="M14 6l-6 6 6 6"/>' if left else '<path d="M10 6l6 6-6 6"/>')
		arrow.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button(arrow)
		arrow.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		arrow.add_theme_color_override("icon_normal_color",Ink.WARM)
		arrow.add_theme_color_override("icon_hover_color",AMBER)
		arrow.pressed.connect(advance.bind(delta))
		line.add_child(arrow)
		if left: line.move_child(arrow,picker.get_index())
