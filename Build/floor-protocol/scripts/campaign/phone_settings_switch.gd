extends Button
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
## A focusable, keyboard-accessible switch with native-sized hit area.
var track=StyleBoxFlat.new()
var ring=StyleBoxFlat.new()
func _init():
	# BaseButton ignores button_pressed until toggle_mode is enabled. Callers
	# populate the saved state before this control enters the scene tree.
	toggle_mode=true; custom_minimum_size=Vector2(58,44); mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	track.set_corner_radius_all(16)
	ring.bg_color=Color.TRANSPARENT; ring.border_color=Glass.BLUE; ring.set_border_width_all(2); ring.set_corner_radius_all(18)
func _ready():
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
	toggled.connect(func(_on): queue_redraw())
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
func sync(value: bool):
	if button_pressed==value: return
	set_pressed_no_signal(value); queue_redraw()
func _draw():
	var area=Rect2((size-Vector2(48,25))*.5,Vector2(48,25))
	track.bg_color=Color("#8c5848") if button_pressed else Color("#4a4a50")
	draw_style_box(track,area)
	draw_circle(area.position+Vector2(35.5 if button_pressed else 12.5,12.5),8.5,Glass.INK,true,-1,true)
	if has_focus():
		draw_style_box(ring,Rect2(Vector2.ZERO,size))
