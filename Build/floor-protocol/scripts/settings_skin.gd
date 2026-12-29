extends RefCounted
## Control panels on the desk and in the field share the receiver's materials.
const Ink=preload("res://scripts/registry_skin.gd")
const Glyphs=preload("res://scripts/campaign/phone_settings_icons.gd")
const Zinc=preload("res://assets/fieldwork/old_zinc.png")
const AMBER=Color("ffc486")
const MINT=Color("8fd5bc")

const RED=Color("c52018")
const PAPER=Color("f5ead6")
const DARK=Color("17130e")
static var strong: FontVariation

static func bold() -> Font:
	if not strong:
		strong=FontVariation.new()
		strong.base_font=Ink.BODY
		strong.variation_embolden=.65
	return strong

class Landing extends StyleBox:
	const Hall=preload("res://assets/ui/registry/landing13.png")
	var width=1600.
	func _draw(item: RID,rect: Rect2):
		var w=maxf(width,rect.size.x)
		var scene=Rect2(rect.get_center()-Vector2(w,rect.size.y)*.5,Vector2(w,rect.size.y))
		Hall.draw_rect(item,scene,false)

static func panel(in_field=false) -> StyleBox:
	var shade=Landing.new()
	shade.content_margin_left=14 if in_field else 40
	shade.content_margin_right=shade.content_margin_left
	shade.content_margin_top=4 if in_field else 24
	shade.content_margin_bottom=shade.content_margin_top
	return shade

class Brush extends StyleBox:
	var progress=1.
	var stroke: Tween
	func sign(b: Button):
		if not b.button_pressed: return
		if stroke: stroke.kill()
		stroke=b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stroke.tween_method(func(v): progress=v; b.queue_redraw(),.16,1.,.19)
	func _draw(item: RID,rect: Rect2):
		var rand=RandomNumberGenerator.new()
		rand.seed=1307
		rect.size.x*=progress
		var mid=Vector2(rect.get_center().x,rect.end.y-5)
		for i in 34:
			var x=rand.randf_range(-.48,.28)
			var p=mid+Vector2(x*rect.size.x,rand.randf_range(-3.,3.)-x*5.)
			var n=rand.randf_range(.06,.39)
			RenderingServer.canvas_item_add_line(item,p,p+Vector2(n*rect.size.x,-n*5),Color(RED,rand.randf_range(.55,1.)),rand.randf_range(.6,2.6),true)

class Masthead extends Control:
	var heading="设 置"
	var brush=Brush.new()
	var title_font: Font
	var serif=FontVariation.new()
	func _init():
		custom_minimum_size.y=137
		serif.base_font=preload("res://assets/fonts/NotoSerifSC-Variable.ttf")
		serif.variation_embolden=.85
	func _draw():
		var x=22.
		draw_rect(Rect2(x,9,35,34),RED)
		for side in [-1,1]:
			var apex=Vector2(x+17,26)
			draw_colored_polygon(PackedVector2Array([apex+Vector2(-10,2*side),apex+Vector2(10,2*side),apex+Vector2(0,15*side)]),DARK)
		draw_string(serif,Vector2(x+48,40),"本层须知",HORIZONTAL_ALIGNMENT_LEFT,-1,35,PAPER)
		draw_style_box(brush,Rect2(x+105,42,136,14))
		draw_string(title_font,Vector2(x,126),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,67,PAPER)

# A single marked slip follows pointer or keyboard focus within each page.
class SettingLine extends HBoxContainer:
	const Slip=preload("res://assets/fieldwork/waybill.png")
	signal audio_feedback(key: String,group: StringName)
	var marked=false
	var slide=0.
	var movement: Tween
	func _ready():
		mouse_filter=MOUSE_FILTER_PASS
		mouse_entered.connect(func(): mark(Input.get_last_mouse_velocity().length_squared()>1.))
		get_viewport().gui_focus_changed.connect(focus_changed)
		call_deferred("setup")

	func setup():
		# Keep the final hit target clear of the torn end.
		if get_child(-1) is Button:
			var end=Control.new()
			end.mouse_filter=MOUSE_FILTER_IGNORE
			end.custom_minimum_size.x=maxf(0,32-get_theme_constant("separation"))
			add_child(end)
		for part in get_children():
			if part is Button:
				part.set_meta("ui_group",&"settings")
				if part.toggle_mode and not part.has_meta("ui_cue"): part.set_meta("ui_cue","confirm")
				part.begin_bulk_theme_override()
				part.add_theme_font_override("font",get_child(0).get_theme_font("font"))
				for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
					var face=StyleBoxFlat.new()
					face.bg_color=Color.TRANSPARENT
					if state in ["pressed","hover_pressed"] and not part is OptionButton:
						face.border_width_bottom=3
						face.border_color=RED
					if state in ["focus","hover","hover_pressed"]: face.bg_color=Color("bb19141c")
					part.add_theme_stylebox_override(state,face)
				part.end_bulk_theme_override()
		paint(marked)

	func focus_changed(widget):
		if widget and is_ancestor_of(widget): mark(true)

	func mark(feedback=false):
		var page=get_parent()
		while page and not page is ScrollContainer: page=page.get_parent()
		if not page: return
		var last=page.get_meta("selected_line",self)
		if last==self and marked: return
		if last!=self: last.paint(false)
		if feedback and is_visible_in_tree(): audio_feedback.emit("hover",&"settings")
		page.set_meta("selected_line",self)
		paint(true)

	func paint(on: bool):
		if marked!=on:
			if movement: movement.kill()
			slide=0.
			if on and is_visible_in_tree():
				movement=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				movement.tween_method(func(v): slide=v; queue_redraw(),-18.,0.,.145)
		marked=on
		var color=DARK if on else PAPER
		for part in get_children():
			if part is Label: part.add_theme_color_override("font_color",color)
			if part is HSlider: part.get_node("Fader").queue_redraw()
			if part.name=="SoundLegend": part.modulate=DARK if on else Color.WHITE
			if part is Button:
				part.begin_bulk_theme_override()
				part.add_theme_color_override("font_color",color)
				part.add_theme_color_override("font_disabled_color",Color(color,.53))
				for state in ["hover","focus","pressed","hover_pressed"]:
					part.add_theme_color_override("font_"+state+"_color",Color("94130f") if on and "pressed" in state else color)
				for state in ["normal","hover","pressed","focus","disabled"]:
					part.add_theme_color_override("icon_"+state+"_color",color if on else Color.TRANSPARENT)
				part.end_bulk_theme_override()
		queue_redraw()

	func _draw():
		if not marked: return
		draw_set_transform(Vector2(slide,0))
		var p=PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size-Vector2(29,0),Vector2(0,size.y)])
		var uv=PackedVector2Array([Vector2(.09,.03),Vector2(.96,.03),Vector2(.92,.25),Vector2(.09,.25)])
		draw_polygon(p,PackedColorArray([Color.WHITE]),uv,Slip)
		draw_rect(Rect2(0,0,11,size.y),RED)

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
		accessibility_name="移动鼠标试瞄，按住中键放大" if focusable else "移动鼠标试瞄"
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
		if focusable and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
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
		if focusable and hovering: label="按住中键放大"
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
	b.begin_bulk_theme_override()
	var off=Color("141412cf") if not primary else RED
	b.add_theme_stylebox_override("normal",rib(false,off))
	b.add_theme_stylebox_override("hover",rib(false,Color("493633") if not primary else Color("ee382e")))
	for state in ["pressed","hover_pressed"]:
		b.add_theme_stylebox_override(state,rib(true,Color("4c392a") if not primary else Color("c99663"),true))
	var focus=StyleBoxFlat.new(); focus.draw_center=false; focus.border_color=MINT
	focus.set_border_width_all(2); focus.set_corner_radius_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",PAPER)
	for state in ["font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,PAPER)
	b.add_theme_font_size_override("font_size",24)
	b.end_bulk_theme_override()

static func instrument(b: Button):
	b.begin_bulk_theme_override()
	b.add_theme_font_override("font",bold())
	b.add_theme_font_size_override("font_size",29)
	b.add_theme_color_override("font_outline_color",Color("0a0604bf"))
	b.add_theme_constant_override("outline_size",4)
	var brush=Brush.new()
	b.pressed.connect(brush.sign.bind(b))
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		b.add_theme_stylebox_override(state,brush if "pressed" in state else StyleBoxEmpty.new())
		var color=Color("bdb5a8") if state=="normal" else Color.WHITE
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",color)
	b.end_bulk_theme_override()
	b.custom_minimum_size=Vector2(98,59)
	b.set_meta("ui_audio_bound",true)

class KeyFace extends StyleBox:
	var key=""
	var accent=false
	func _draw(item: RID,rect: Rect2):
		var box=StyleBoxFlat.new()
		box.bg_color=Color("99130dcc") if accent else Color("09090880")
		box.border_color=RED if accent else PAPER
		box.set_corner_radius_all(5)
		box.set_border_width_all(3 if accent else 2)
		var r=Rect2(rect.position+Vector2(0,roundf((rect.size.y-36.)*.5)),Vector2(56,36))
		box.draw(item,r)
		if key=="↵":
			var p=r.get_center()
			RenderingServer.canvas_item_add_line(item,p+Vector2(12,-10),p+Vector2(12,4),PAPER,3.,true)
			RenderingServer.canvas_item_add_line(item,p+Vector2(13,4),p+Vector2(-13,4),PAPER,3.,true)
			RenderingServer.canvas_item_add_polygon(item,PackedVector2Array([p+Vector2(-18,4),p+Vector2(-9,-2),p+Vector2(-9,10)]),PackedColorArray([PAPER]))
		else:
			Ink.BODY.draw_string(item,r.position+Vector2(0,26),key,HORIZONTAL_ALIGNMENT_CENTER,56,21,PAPER)

static func keycap(b: Button,key: String,code: Key=KEY_NONE,accent=false):
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.y=54
	b.begin_bulk_theme_override()
	b.add_theme_font_override("font",bold())
	b.add_theme_font_size_override("font_size",25)
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var face=KeyFace.new()
		face.key=key
		face.accent=accent or state in ["hover","pressed","hover_pressed"]
		face.content_margin_left=70
		b.add_theme_stylebox_override(state,face if state!="focus" else StyleBoxEmpty.new())
	b.add_theme_color_override("font_focus_color",AMBER)
	b.add_theme_color_override("font_color",PAPER)
	b.end_bulk_theme_override()
	if code!=KEY_NONE:
		var event=InputEventKey.new()
		event.keycode=code
		b.shortcut=Shortcut.new()
		b.shortcut.events=[event]
		b.shortcut_feedback=false

static func fader(slider: HSlider):
	# Keep all pointer, keyboard, focus and accessibility behaviour on the
	# native slider. Only its face is replaced.
	slider.set_meta("ui_group",&"settings")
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
		var active=owner_slider.has_focus() or get_viewport().gui_get_hovered_control()==owner_slider
		var y=floorf(size.y*.5)
		var gap=12.
		var length=maxf(1.,size.x-gap*2.)
		var x=roundf(gap+owner_slider.ratio*length)
		var ink=DARK if owner_slider.get_parent().marked else PAPER
		draw_rect(Rect2(gap,y-1,length,2),Color(ink,.55))
		draw_rect(Rect2(gap,y-1,x-gap,3),ink)
		for i in 11:
			var h=7 if i%2==0 else 3
			draw_rect(Rect2(roundf(gap+i*length*.1),y-h,1.5,h*2),ink)
		draw_rect(Rect2(x-9,y-15,18,30),Color("521611"))
		draw_texture_rect(Zinc,Rect2(x-8,y-14,16,28),false,Color(1.9,.28,.15) if active else Color(1.65,.18,.11))
		for dy in [-4,0,4]: draw_rect(Rect2(x-5,y+dy,10,1),Color("780d09"))

# Retain the native popup for direct selection. The flanking keys let
# players compare adjacent values without opening and closing it.
static var invisible:ImageTexture
static func empty_arrow() -> ImageTexture:
	if not invisible:
		invisible=ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))
	return invisible

static func stepper(picker: OptionButton):
	var line=picker.get_parent()
	line.add_theme_constant_override("separation",6)
	line.get_child(0).custom_minimum_size.x=251
	picker.alignment=HORIZONTAL_ALIGNMENT_CENTER
	picker.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	# SettingLine styles every state during setup. Don't build an extra
	# set of raised buttons and invalidate it one property at a time.
	picker.begin_bulk_theme_override()
	picker.add_theme_icon_override("arrow",empty_arrow())
	picker.add_theme_font_size_override("font_size",27)
	picker.end_bulk_theme_override()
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
		arrow.custom_minimum_size.x=50
		arrow.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		arrow.focus_mode=Control.FOCUS_NONE
		arrow.icon=Glyphs.vector("Landing"+arrow.name,'<path d="M17 4L5 12l12 8z" fill="#fff"/>' if left else '<path d="M7 4l12 8-12 8z" fill="#fff"/>')
		arrow.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		arrow.add_theme_font_size_override("font_size",24)
		# The picker emits the only sound, and only when its value changes.
		arrow.set_meta("ui_cue","")
		arrow.pressed.connect(advance.bind(delta))
		line.add_child(arrow)
		if left: line.move_child(arrow,picker.get_index())
