extends Button
## A bound action, not a menu row. Native text keeps wrapping, accessible
## names and language fallback; the printed key is always an actual binding.
const Ink=preload("res://scripts/registry_skin.gd")
const GOLD=Color("#ffc388")
var key=""
var manual=false

func setup(verb: String,binding: String,controlled=false):
	key=binding; manual=controlled
	text=verb; alignment=HORIZONTAL_ALIGNMENT_LEFT
	autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	custom_minimum_size=Vector2(0,49)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var empty=StyleBoxEmpty.new()
	empty.content_margin_left=62; empty.content_margin_right=12
	empty.content_margin_top=6; empty.content_margin_bottom=6
	for state in ["normal","focus","hover","pressed","hover_pressed","disabled"]:
		add_theme_stylebox_override(state,empty)
	add_theme_font_override("font",Ink.BODY)
	add_theme_font_size_override("font_size",20)
	add_theme_color_override("font_outline_color",Color("080909aa"))
	add_theme_constant_override("outline_size",4)
	add_theme_color_override("font_color",Color("#d3cfca") if binding=="Esc" else Ink.INK)
	add_theme_color_override("font_disabled_color",Color("#9a9997"))
	for state in ["pressed","hover","focus","hover_pressed"]:
		add_theme_color_override("font_"+state+"_color",GOLD)
	if manual:
		toggle_mode=true; mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	else:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)

func _draw():
	var chosen=not disabled and (button_pressed if manual else has_focus() or is_hovered() or button_pressed)
	var mid=roundf(size.y*.5)
	var ink=GOLD if chosen else Color("#a8a39e") if not disabled else Color("#858380")
	if chosen:
		draw_rect(Rect2(0,3,size.x,size.y-6),Color(GOLD,.075))
		draw_rect(Rect2(0,6,3,size.y-12),GOLD)
	var cap=Rect2(15,mid-14,35,28)
	draw_rect(cap,ink if chosen else Color("#111516c9"))
	if not chosen: draw_rect(cap,Color(ink,.66),false,1)
	if key.is_empty() or disabled:
		draw_circle(cap.get_center(),3.5,ink,false,1.5,true)
	else:
		draw_string(Ink.INDEX,Vector2(15,mid+6),key,HORIZONTAL_ALIGNMENT_CENTER,35,16,Color("#191918") if chosen else Ink.INK)
