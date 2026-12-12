extends Button
const Visual=preload("res://scripts/registry_skin.gd")
var ordinal=1
var primary=false

func configure(number: int,preferred: bool=number==1):
	ordinal=number
	alignment=HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_size_override("font_size",22)
	primary=preferred
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var item=StyleBoxFlat.new()
		item.content_margin_left=52; item.content_margin_right=32
		item.content_margin_top=4; item.content_margin_bottom=4
		item.bg_color=Color("#e5dfd4") if primary else Color("#1617199e")
		item.border_width_bottom=1; item.border_color=Color("#ffffff33")
		if state in ["hover","pressed","hover_pressed"]:
			item.bg_color=Color("#fff4df") if primary else Color("#3e3936")
			item.border_width_left=3; item.border_color=Visual.RED
		if state=="focus":
			item.bg_color=Color.TRANSPARENT; item.border_color=Visual.RED; item.set_border_width_all(2)
		add_theme_stylebox_override(state,item)
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		add_theme_color_override(state,Visual.BASE if primary else Visual.INK)

func _draw():
	var ink=Color("#5d524c") if primary else Visual.MUTED
	var mid=size.y*.5
	draw_string(Visual.INDEX,Vector2(13,mid+6),"%02d"%ordinal,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
	if not disabled and (primary or is_hovered() or has_focus()):
		var x=size.x-20
		draw_line(Vector2(x-9,mid),Vector2(x,mid),ink,1.4,true)
		draw_polyline(PackedVector2Array([Vector2(x-4,mid-4),Vector2(x,mid),Vector2(x-4,mid+4)]),ink,1.4,true)
