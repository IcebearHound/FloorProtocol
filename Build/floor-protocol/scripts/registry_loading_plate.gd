extends Control
## The loading sheet has one coordinate system, including the hot spots.
## Scale the print uniformly instead of stretching it on wide monitors.
const Lookout=preload("res://scripts/registry_lookout.gd")
const Visual=preload("res://scripts/registry_skin.gd")
const Print=preload("res://scripts/registry_loading_print.gd")
const STOPS={
	"intake":["接待区","SAFE-07   /   INTAKE","登记时，请核对自己的姓名和编号。"],
	"facility":["设施区","FLOOR  07   /   FACILITY","每次交班，先确认本层须知。"],
	"metro":["地铁站台","PLATFORM   /   EXIT","上车前，核对目的地、灯组和车窗。"],
}
var artwork=Print.new()
var glass=Lookout.new()
var destination="home"
var origin=""
var transferring=false
var meter=Control.new()
var caption: Label
var progress: ProgressBar
var amount: Label
var cancel_button=Button.new()
var cancel_label="":
	set(value):
		if cancel_label==value: return
		cancel_label=value
		cancel_button.visible=not value.is_empty()
		cancel_button.accessibility_name=value
		queue_redraw()

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Lookout.SHEET
	get_viewport().size_changed.connect(fit)
	fit()
	add_child(artwork)
	glass.name="NightWindows"; add_child(glass)
	# The splash baker hides this whole group. It cannot show a
	# percentage or an interactive control before the engine is running.
	meter.mouse_filter=MOUSE_FILTER_IGNORE; meter.size=size
	add_child(meter); meter.visibility_changed.connect(queue_redraw)
	caption=Label.new(); caption.position=Vector2(96,683); caption.size=Vector2(418,55)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Visual.type(caption,Visual.BODY,21,Visual.INK)
	meter.add_child(caption)
	amount=Label.new(); amount.position=Vector2(506,667); amount.size=Vector2(112,72)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Visual.type(amount,Visual.INDEX,44,Visual.WARM)
	meter.add_child(amount)
	progress=ProgressBar.new(); progress.show_percentage=false
	progress.position=Vector2(96,748); progress.size=Vector2(522,7); progress.step=.01
	for key in ["background","fill"]:
		var ink=StyleBoxFlat.new()
		ink.bg_color=Visual.RULE if key=="background" else Visual.RED
		progress.add_theme_stylebox_override(key,ink)
	meter.add_child(progress)
	progress.value_changed.connect(func(v): amount.text="%02d%%"%floori(v))
	amount.text="00%"
	cancel_button.name="LeavePlate"
	cancel_button.visible=not cancel_label.is_empty()
	cancel_button.focus_mode=FOCUS_NONE
	cancel_button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed"]:
		cancel_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(cancel_button)
	cancel_button.position=Vector2(90,818); cancel_button.size=Vector2(189,47)
	for event in [cancel_button.mouse_entered,cancel_button.mouse_exited,cancel_button.button_down,cancel_button.button_up]:
		event.connect(queue_redraw)
	var signal_lights=Control.new()
	signal_lights.mouse_filter=MOUSE_FILTER_IGNORE
	meter.add_child(signal_lights)
	signal_lights.draw.connect(draw_signal.bind(signal_lights))
	artwork.moving.draw.connect(signal_lights.queue_redraw)

func fit():
	var area=get_viewport().get_visible_rect().size
	var ratio=minf(area.x/size.x,area.y/size.y)
	scale=Vector2.ONE*ratio
	position=((area-size*ratio)*.5).round()

func present(place: String,from: String="",crossing: bool=false):
	destination=place; origin=from; transferring=crossing
	artwork.destination=destination
	glass.visible=not STOPS.has(destination)
	progress.visible=not transferring; amount.visible=not transferring
	queue_redraw()

func targets_exit(event: InputEvent) -> bool:
	if not event is InputEventMouse or not cancel_button.is_visible_in_tree(): return false
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return false
	var point=cancel_button.make_canvas_position_local(event.position)
	return cancel_button.button_pressed or Rect2(Vector2.ZERO,cancel_button.size).has_point(point)


func draw_signal(lights: Control):
	# Do not turn time into a percentage. A passing light shows activity
	# between real work milestones and for transfers of unknown duration.
	var t=fposmod(artwork.clock*.65,1.)
	if STOPS.has(destination):
		var x=lerpf(120.,594.,t)
		lights.draw_circle(Vector2(x,421),6.,Visual.WARM)
	if transferring:
		for i in 12:
			var level=pow(1.-fposmod(t-i/12.,1.),3.)
			lights.draw_rect(Rect2(97+i*44,748,37,7),Visual.RULE.lerp(Visual.RED,level))
	elif progress.value<100:
		var at=96.+522.*progress.ratio
		lights.draw_rect(Rect2(at-2,743,4,17),Color(Visual.INK,.65+.35*sin(artwork.clock*5.)))

func transfer_slip():
	var stop=STOPS[destination]
	draw_string(Visual.INDEX,Vector2(97,211),stop[1],HORIZONTAL_ALIGNMENT_LEFT,-1,27,Visual.RED)
	draw_string(Visual.DISPLAY,Vector2(90,337),stop[0],HORIZONTAL_ALIGNMENT_LEFT,-1,106,Visual.INK)
	draw_line(Vector2(108,421),Vector2(606,421),Visual.RED,3.)
	for i in range(1,8):
		var x=108.+62.25*i
		draw_line(Vector2(x,413),Vector2(x,429),Visual.RULE,2.)
	draw_circle(Vector2(108,421),10.,Visual.INK)
	draw_circle(Vector2(108,421),6.,Visual.BASE)
	draw_circle(Vector2(606,421),11.,Visual.RED)
	draw_circle(Vector2(606,421),4.,Visual.BASE)
	draw_string(Visual.BODY,Vector2(96,469),origin,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Visual.MUTED)
	draw_string(Visual.BODY,Vector2(317,469),stop[0],HORIZONTAL_ALIGNMENT_RIGHT,301,21,Visual.INK)
	draw_rect(Rect2(96,572,4,27),Visual.RED)
	draw_string(Visual.BODY,Vector2(115,593),stop[2],HORIZONTAL_ALIGNMENT_LEFT,-1,20,Visual.WARM)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Visual.BASE)
	draw_rect(Rect2(743,82,596,736),Color("d6cec0"))
	draw_rect(Rect2(96,82,10,24),Visual.RED)
	draw_string(Visual.INDEX,Vector2(122,103),"NIGHT REGISTRY    /    07",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Visual.INK)
	if STOPS.has(destination): transfer_slip()
	else: draw_texture_rect(Visual.WORDMARK,Rect2(95,127,448,168),false)
	if meter.visible and not transferring:
		for i in 21:
			var x=96.+i*26.1
			draw_line(Vector2(x,763),Vector2(x,773 if i%5==0 else 768),Visual.RULE,1.)
	draw_line(Vector2(96,815),Vector2(617,815),Visual.RULE,1)
	if cancel_label.is_empty():
		draw_string(Visual.BODY,Vector2(96,846),"先核验，再相信。",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Visual.MUTED)
	else:
		var bright=cancel_button.is_hovered() or cancel_button.button_pressed
		if bright:
			draw_rect(Rect2(90,818,189,47),Color(Visual.RED,.32 if cancel_button.button_pressed else .13))
		draw_rect(Rect2(96,826,47,26),Visual.RED if not bright else Visual.INK)
		draw_string(Visual.INDEX,Vector2(96,846),"ESC",HORIZONTAL_ALIGNMENT_CENTER,47,18,Visual.BASE)
		draw_string(Visual.BODY,Vector2(153,846),cancel_label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Visual.INK)
