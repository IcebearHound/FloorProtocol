extends PanelContainer
## The HUD uses a fixed 1440x900 canvas and scales it to the window.
## This small overlay never consumes mouse or keyboard navigation.
var loading
var ring: Control
var status: Label
class Ring extends Control:
	var step=-1
	func _draw():
		draw_arc(size*.5,10,0,TAU,32,Color("4c4141"),2,true)
		if step>0: draw_arc(size*.5,10,-PI*.5,TAU*.01*step-PI*.5,32,Color("e7bc8e"),2,true)
func _ready():
	name="MenuResourceLoading"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Keep the loading panel below the menu's y=823 divider with 14px air.
	position=Vector2(1080,837); size=Vector2(288,42)
	var box=StyleBoxFlat.new(); box.bg_color=Color(.055,.045,.05,.86)
	box.set_corner_radius_all(5); box.content_margin_left=12; box.content_margin_right=14
	box.content_margin_top=6; box.content_margin_bottom=6
	add_theme_stylebox_override("panel",box)
	var row=HBoxContainer.new(); row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10); add_child(row)
	ring=Ring.new(); ring.custom_minimum_size=Vector2(28,28); ring.mouse_filter=Control.MOUSE_FILTER_IGNORE; row.add_child(ring)
	status=Label.new(); status.text="准备入住"
	status.mouse_filter=Control.MOUSE_FILTER_IGNORE; status.add_theme_font_size_override("font_size",15)
	status.add_theme_color_override("font_color",Color("d6c4b4")); row.add_child(status)
	hide()
func _process(_delta: float):
	visible=is_instance_valid(loading) and loading.preloading and not loading.busy and not loading.foreground_claimed and loading.game.phase=="menu"
	if not visible: return
	var step=roundi(loading.progress.value)
	if ring.step==step: return
	ring.step=step; ring.queue_redraw()
	status.text="槐荫里   /   准备入住    %02d%%"%step
