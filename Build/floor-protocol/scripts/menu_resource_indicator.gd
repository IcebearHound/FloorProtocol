extends PanelContainer
## The HUD uses a fixed 1440x900 canvas and scales it to the window.
## This small overlay never consumes mouse or keyboard navigation.
const Visual=preload("res://scripts/registry_skin.gd")
var loading
var ring: Control
var status: Label
class Ring extends Control:
	var step=-1
	func _draw():
		draw_arc(size*.5,10,0,TAU,32,Color("525955"),2,true)
		if step>0: draw_arc(size*.5,10,-PI*.5,TAU*.01*step-PI*.5,32,Visual.WARM,2,true)
func _ready():
	name="MenuResourceLoading"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(255,36)
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var row=HBoxContainer.new(); row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10); add_child(row)
	row.alignment=BoxContainer.ALIGNMENT_END
	ring=Ring.new(); ring.custom_minimum_size=Vector2(24,24); ring.mouse_filter=Control.MOUSE_FILTER_IGNORE; row.add_child(ring)
	status=Label.new(); status.text="准备入住"
	status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Visual.type(status,Visual.BODY,16,Visual.WARM)
	row.add_child(status)
	loading.progress.value_changed.connect(update_progress)
	get_viewport().size_changed.connect(place)
	refresh()

func refresh():
	visible=is_instance_valid(loading) and loading.preloading and not loading.busy and not loading.foreground_claimed and loading.game.phase=="menu"
	if visible:
		place()
		update_progress(loading.progress.value)

func place():
	scale.x=1.6/get_viewport().get_visible_rect().size.aspect()
	position=Vector2(1360.-size.x*scale.x,834.)

func update_progress(value: float):
	if not visible: return
	var step=floori(value)
	if ring.step==step: return
	ring.step=step; ring.queue_redraw()
	status.text="槐荫里  /  准备入住   %02d%%"%step
