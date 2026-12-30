extends Button
## Native focus, activation and accessible names. Paint the selection as
## one brushstroke, leaving the paper's edge and the desk visible.
const Visual=preload("res://scripts/registry_skin.gd")
const STROKE=preload("res://assets/ui/registry/rain/stroke.png")
var face=FontVariation.new()
var description=""
var primary=false
var marked=false
var weight=0.0
var movement: Tween

func _init():
	face.base_font=Visual.DISPLAY; face.spacing_glyph=4
	custom_minimum_size=Vector2(0,63)
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	set_meta("ui_audio_bound",true)
	add_theme_font_override("font",face)
	add_theme_font_size_override("font_size",24)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)

func prefer(value: bool):
	primary=value
	mark(value)

func mark(value: bool):
	if marked==value: return
	marked=value
	if is_instance_valid(movement): movement.kill()
	var end=1.0 if value else 0.0
	if not is_visible_in_tree():
		_paint(end)
		return
	movement=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	movement.tween_method(_paint,weight,end,.23 if value else .13)

func _paint(value: float):
	weight=value
	queue_redraw()

func _draw():
	var mid=roundf(size.y*.5)
	var x=26.+roundf(9.*weight)
	if is_pressed(): x+=2.
	if weight>.001:
		# The transparent margins on the brush leave room for the dry edge.
		var stroke=Rect2(-23,mid-90,382,174)
		var visible_width=lerpf(.16,1.,weight)
		stroke.size.x*=visible_width
		var source=Rect2(Vector2.ZERO,STROKE.get_size()*Vector2(visible_width,1.))
		draw_texture_rect_region(STROKE,stroke,source,Color(.88,.64,.53,weight*.85))
		var point=Vector2(x-21,mid)
		draw_colored_polygon(PackedVector2Array([point+Vector2(-4,-5),point+Vector2(4,0),point+Vector2(-4,5)]),Color(1.,.92,.79,weight))
	var label=text.get_slice("    /    ",0)
	var color=Color("e3ded2").lerp(Color("fff4d9"),weight)
	if disabled: color=Color("94978f")
	var baseline=Vector2(x,mid+10)
	draw_string(face,baseline+Vector2(1,2),label,HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("00000094"))
	draw_string(face,baseline,label,HORIZONTAL_ALIGNMENT_LEFT,-1,27,color)
	var end=x+face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x+14.
	if disabled:
		var pos=Vector2(end+3.,mid-2.)
		draw_rect(Rect2(pos,Vector2(11,9)),color,false,1.5,true)
		draw_arc(pos+Vector2(5.5,0),3.8,PI,TAU,16,color,1.5,true)
	elif "    /    " in text:
		draw_line(Vector2(end,mid-8),Vector2(end,mid+9),Color(color,.66),1.,true)
		draw_string(Visual.BODY,Vector2(end+13,mid+6),text.get_slice("    /    ",1),HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
