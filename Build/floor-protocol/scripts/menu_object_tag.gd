extends Button
## A prop, its pin and the unfolding name slip are one accessible target.
## Geometry below is in square pixels at a reference height of 900.
const Type=preload("res://scripts/registry_skin.gd")
const PIN=32.
const TITLE=22
const BODY=17
const HEIGHT=39.
const ACTION=33.
var key=""
var command=""
var marker=true
var title_width=0.
var small_plate=false
var command_width=0.
var anchor=Vector2.ZERO
var slip=Rect2()
var detail=Rect2()
var hot=false
var weight=0.
var motion: Tween

func setup(id: String,title: String):
	key=id; name="Prop_"+id
	text=title; accessibility_name=title; clip_text=true
	title_width=ceilf(Type.DISPLAY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,TITLE).x)+36.
	action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	set_meta("ui_audio_bound",true)
	add_theme_font_size_override("font_size",1)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	hide()

func prepare(ratio: float,compact: bool,action: String,small: bool=false):
	marker=compact
	scale.x=ratio
	if small!=small_plate:
		small_plate=small
		title_width=ceilf(Type.DISPLAY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18 if small else TITLE).x)+(28. if small else 36.)
	if command!=action:
		command=action; accessibility_description=action
		command_width=ceilf(Type.BODY.get_string_size(command,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x)+39.
	var target=Vector2.ONE*PIN if marker else Vector2(_name_width(),_height())
	if size!=target: size=target

func _name_width() -> float:
	return title_width+(18. if disabled else 0.)

func _height() -> float:
	return 32. if small_plate else HEIGHT

func ticket_size() -> Vector2:
	return Vector2(maxf(_name_width(),command_width),_height()+ACTION)

func light(value: bool):
	if hot==value: return
	hot=value; z_index=3 if value else 1
	if is_instance_valid(motion): motion.kill()
	if not value:
		# A departing label must not steal the next prop's mouse-down.
		weight=0.; queue_redraw()
		return
	motion=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_method(_tint,0.,1.,.19)

func _tint(value: float):
	weight=value; queue_redraw()

func place(pin: Vector2,rect: Rect2,ticket: Rect2,focused: bool,alpha: float):
	var old_pin=anchor; var old_slip=slip; var old_detail=detail
	position=rect.position
	anchor=(pin-position)/scale
	light(focused)
	slip=Rect2(Vector2.ZERO,size)
	detail=Rect2()
	if hot:
		slip=Rect2((ticket.position-position)/scale,Vector2(ticket.size.x/scale.x,_height()))
		detail=Rect2(slip.position+Vector2.DOWN*slip.size.y,Vector2(slip.size.x,ACTION))
	if modulate.a!=alpha: modulate.a=alpha
	mouse_filter=MOUSE_FILTER_IGNORE if alpha<.04 else MOUSE_FILTER_STOP
	if old_pin!=anchor or old_slip!=slip or old_detail!=detail or not visible: queue_redraw()
	show()

func contains(screen: Vector2) -> bool:
	return is_visible_in_tree() and mouse_filter!=MOUSE_FILTER_IGNORE and _has_point(get_global_transform().affine_inverse()*screen)

func _has_point(point: Vector2) -> bool:
	if Rect2(Vector2.ZERO,size).has_point(point): return true
	if not marker and point.distance_squared_to(anchor)<144.: return true
	if not hot: return false
	var paper=slip.merge(detail).grow(3.)
	if paper.has_point(point): return true
	# Preserve the hover while crossing the leader to read or click either
	# line. Don't cover the empty corners of the pin-to-card bounding box.
	var end=paper.get_center()
	if end.is_equal_approx(anchor): return false
	var nearest=Geometry2D.get_closest_point_to_segment(point,anchor,end)
	return point.distance_squared_to(nearest)<196.

func _draw():
	var named=not marker or hot
	var ink=Color("f7edd8") if not disabled else Color("c8c3b7")
	var line=Color("e2d3b6bd").lerp(Color("ffad73"),weight)
	if disabled: line=Color("c9c8bcc2")
	if named:
		var box=slip.merge(detail) if hot else slip
		var edge=box.get_center()
		var delta=anchor-edge
		edge+=delta/maxf(1.,maxf(absf(delta.x)/box.size.x,absf(delta.y)/box.size.y)*2.)
		var start=anchor+anchor.direction_to(edge)*6.
		draw_line(start,edge,Color("0a0b0bee"),3.,true)
		draw_line(start,edge,line,1.15,true)
	var radius=3.7+weight*1.2 if named else 2.55
	draw_circle(anchor,radius+1.8,Color("100e0dda"),true,-1,true)
	draw_circle(anchor,radius,Color("ff7443") if hot and not disabled else ink,true,-1,true)
	if marker or hot:
		var arc=7.+weight*3.
		var sweep=0. if hot else .47
		for angle in [0.,PI]:
			draw_arc(anchor,arc,angle+sweep,angle+PI-sweep,18,Color("140d09a0"),3.,true)
			draw_arc(anchor,arc,angle+sweep,angle+PI-sweep,18,line,1.24,true)
	if not named: return
	var pos=slip.position
	var w=slip.size.x
	var h=slip.size.y
	var paper=Color("101919eb")
	var paint=ink
	var stamp=Color("e0724e") if not disabled else Color("938e81")
	if hot:
		paper=Color("f4e4c4") if not disabled else Color("d5cfc0")
		paint=Color("271e16") if not disabled else Color("45433f")
		stamp=Color("ab2815") if not disabled else paint
	var quad=PackedVector2Array([pos,pos+Vector2(w-7,0),pos+Vector2(w,7),pos+Vector2(w,h),pos+Vector2(0,h)])
	draw_rect(Rect2(pos+Vector2(1,3),slip.size-Vector2(2,2)),Color("07040370"))
	draw_colored_polygon(quad,paper)
	draw_line(pos+Vector2(1,h-1),pos+Vector2(w-1,h-1),line,1.,true)
	draw_rect(Rect2(pos+Vector2(8,roundf(h*.25)),Vector2(3,floorf(h*.5))),stamp)
	var origin=Vector2(15+(w-title_width)*.5,22) if small_plate else Vector2(19,27)
	draw_string(Type.DISPLAY,pos+origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,18 if small_plate else TITLE,paint)
	if disabled:
		var lock=pos+Vector2(w-24.,17.)
		draw_rect(Rect2(lock,Vector2(10,9)),paint,false,1.5,true)
		draw_arc(lock+Vector2(5,0),3.6,PI,TAU,14,paint,1.4,true)
	if not hot: return
	var bar=detail
	bar.position.y-=4.*(1.-weight)
	draw_rect(bar,Color(.036,.055,.055,.98*weight))
	var mark=bar.position+Vector2(12,16)
	if disabled:
		draw_line(mark-Vector2(3,0),mark+Vector2(3,0),Color(.84,.81,.74,weight),1.5,true)
	else:
		draw_colored_polygon(PackedVector2Array([mark+Vector2(-3,-5),mark+Vector2(4,0),mark+Vector2(-3,5)]),Color(1.,.49,.3,weight))
	draw_string(Type.BODY,bar.position+Vector2(23,23),command,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY,Color(.98,.94,.87,weight))
