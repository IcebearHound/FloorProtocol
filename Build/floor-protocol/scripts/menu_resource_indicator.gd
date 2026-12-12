extends PanelContainer
## The HUD uses a fixed 1440x900 canvas and scales it to the window.
## This small overlay never consumes mouse or keyboard navigation.
var loading
var ring: Control
var status: Label
var angle=0.0
class Ring extends Control:
	var angle=0.0
	func _draw():
		draw_arc(size*.5,10,0,TAU,32,Color("4c4141"),2,true)
		draw_arc(size*.5,10,angle,angle+TAU*.7,28,Color("c8aa91"),2,true)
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
	status=Label.new(); status.text="正在加载游戏资源"
	status.mouse_filter=Control.MOUSE_FILTER_IGNORE; status.add_theme_font_size_override("font_size",15)
	status.add_theme_color_override("font_color",Color("d6c4b4")); row.add_child(status)
	hide()
func _process(delta: float):
	visible=is_instance_valid(loading) and loading.preloading and not loading.busy and not loading.foreground_claimed and loading.game.phase=="menu"
	if not visible: return
	var message="正在准备游戏场景与资源"
	if status.text!=message: status.text=message
	angle=fmod(angle+delta*TAU*.75,TAU)
	ring.angle=angle; ring.queue_redraw()
