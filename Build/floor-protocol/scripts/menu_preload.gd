extends Control
## One frame for both the engine splash and the live loader. Only the
## instruments move; the cover is recorded once, without a 3D pass.
const COVER=preload("res://assets/ui/registry/landing13.png")
const TITLE=preload("res://assets/ui/registry/floor_protocol.svg")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const BACK=Color("080e15")
const PANEL=Color("0d151f")
const MINT=Color("66f3d5")
const WHITE=Color("f3f7f9")
const MUTED=Color("b6c1cb")
const CARD=Vector2(880,494)
const TRACK=Rect2(44,411,792,7)

var meter=Control.new()
var caption=Label.new()
var amount=Label.new()
var progress=ProgressBar.new()
var clock=0.
var error=false

func _ready():
	name="IcebearPreload"
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	size=CARD
	get_viewport().size_changed.connect(fit)
	fit()
	meter.mouse_filter=MOUSE_FILTER_IGNORE
	meter.texture_filter=TEXTURE_FILTER_LINEAR
	meter.size=CARD
	add_child(meter)
	meter.draw.connect(activity)
	for label in [caption,amount]:
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",FACE)
		label.add_theme_font_size_override("font_size",21 if label==caption else 26)
		label.add_theme_color_override("font_color",WHITE if label==caption else MINT)
		meter.add_child(label)
	caption.position=Vector2(80,352); caption.size=Vector2(620,48)
	amount.position=Vector2(696,352); amount.size=Vector2(140,48)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	amount.text="0%"
	progress.show_percentage=false; progress.step=.01
	for key in ["background","fill"]:
		var ink=StyleBoxFlat.new()
		ink.bg_color=Color("24303d") if key=="background" else MINT
		ink.set_corner_radius_all(4)
		progress.add_theme_stylebox_override(key,ink)
	meter.add_child(progress)
	# The default percentage imposes a font-height minimum until hidden.
	progress.position=TRACK.position; progress.size=TRACK.size
	progress.value_changed.connect(func(v): amount.text="%d%%"%floori(v))

func fit():
	# The game stretches its canvas. Compensate on the card alone so the
	# lettering, circular lamp and cover match the aspect-fitted splash.
	var view=get_viewport()
	var area=view.get_visible_rect().size
	var stretch=view.get_final_transform().get_scale()
	var pixels=area*stretch
	scale=Vector2.ONE*minf(pixels.x/1440.,pixels.y/900.)/stretch
	position=(area-size*scale)*.5

func _process(delta):
	clock+=delta
	meter.queue_redraw()

func fail(message: String):
	error=true
	set_process(false)
	caption.text=message
	caption.add_theme_color_override("font_color",Color("ff9788"))
	progress.hide(); amount.hide()
	meter.queue_redraw()

func activity():
	# This lamp keeps turning during a single long read. Only completed
	# work can move the adjacent percentage and track.
	var center=Vector2(55,377)
	if error:
		draw_warning(center)
		return
	meter.draw_arc(center,10,0,TAU,36,Color("30434d"),3,true)
	meter.draw_arc(center,10,clock*4.,clock*4.+4.3,36,MINT,3,true)
	var hint="首次启动可能稍久，准备好后将自动进入值班室。"
	meter.draw_string(FACE,Vector2(44,455),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,17,MUTED)

func draw_warning(center: Vector2):
	var ink=Color("ff9788")
	meter.draw_arc(center,11,0,TAU,36,ink,2,true)
	meter.draw_line(center-Vector2(0,6),center+Vector2(0,2),ink,2,true)
	meter.draw_circle(center+Vector2(0,6),1.4,ink,true,-1,true)

func bear(center: Vector2):
	for side in [-1,1]:
		var ear=center+Vector2(11*side,-9)
		draw_circle(ear,5.5,WHITE,true,-1,true)
		draw_circle(ear,2.8,Color("335368"),true,-1,true)
	draw_circle(center,14,WHITE,true,-1,true)
	for side in [-1,1]:
		draw_circle(center+Vector2(side*6,-1),1.7,BACK,true,-1,true)
	draw_circle(center+Vector2(0,6),6.5,Color("bcd8e2"),true,-1,true)
	draw_line(center+Vector2(-1,4),center+Vector2(1,4),BACK,4,true)
	draw_line(center+Vector2(0,5),center+Vector2(0,9),BACK,1.6,true)

func _draw():
	var shell=StyleBoxFlat.new()
	shell.bg_color=PANEL
	shell.set_corner_radius_all(24)
	shell.shadow_size=58; shell.shadow_color=Color("00000080")
	shell.shadow_offset=Vector2(0,17)
	var rect=Rect2(Vector2.ZERO,CARD)
	draw_style_box(shell,rect)
	# Crop the lower reflection, retaining the floor number and red umbrella.
	var outline=PackedVector2Array()
	var uv=PackedVector2Array()
	for side in 2:
		var corner=Vector2(24 if side==0 else CARD.x-24,24)
		for i in 13:
			var p=corner+Vector2.from_angle(PI+(side+i/12.)*PI*.5)*24.
			outline.append(p)
	outline.append(Vector2(CARD.x,360)); outline.append(Vector2(0,360))
	var tint=PackedColorArray()
	for p in outline:
		uv.append(p/Vector2(CARD.x,495))
		tint.append(Color(BACK,.3*(1.-p.x/CARD.x)))
	draw_polygon(outline,PackedColorArray([Color.WHITE]),uv,COVER)
	draw_polygon(outline,tint)
	draw_polygon(PackedVector2Array([Vector2(0,252),Vector2(CARD.x,252),Vector2(CARD.x,360),Vector2(0,360)]),
		PackedColorArray([Color(PANEL,0),Color(PANEL,0),PANEL,PANEL]))
	bear(Vector2(60,54))
	draw_string(FACE,Vector2(88,61),"I C E B E A R",HORIZONTAL_ALIGNMENT_LEFT,-1,17,WHITE)
	draw_texture_rect(TITLE,Rect2(44,142,339,127),false)
	var edge=StyleBoxFlat.new()
	edge.draw_center=false; edge.set_corner_radius_all(24)
	edge.set_border_width_all(1); edge.border_color=Color("b5e2ff33")
	draw_style_box(edge,rect)
