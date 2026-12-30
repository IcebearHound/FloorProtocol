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
const MUTED=Color("c4cfd9")
const DESKTOP_SIZE=Vector2i(704,396)
const CARD=Vector2(DESKTOP_SIZE)
const TRACK=Rect2(35,329,634,6)

var meter=Control.new()
var caption=Label.new()
var amount=Label.new()
var progress=ProgressBar.new()
var clock=0.
var error=false

func _ready():
	name="IcebearPreload"
	# The game canvas shrinks to 44% in the Windows card. Include fit()'s
	# compensating scale when rasterizing glyphs, not just when drawing them.
	oversampling_with_scale=OVERSAMPLING_WITH_SCALE_ENABLED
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
		label.add_theme_font_size_override("font_size",20 if label==caption else 24)
		label.add_theme_color_override("font_color",WHITE if label==caption else MINT)
		meter.add_child(label)
	caption.position=Vector2(65,281); caption.size=Vector2(480,40)
	amount.position=Vector2(557,281); amount.size=Vector2(112,40)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	amount.text="0%"
	progress.show_percentage=false; progress.step=.01
	for key in ["background","fill"]:
		var ink=StyleBoxFlat.new()
		ink.bg_color=Color("24303d") if key=="background" else MINT
		ink.set_corner_radius_all(3)
		progress.add_theme_stylebox_override(key,ink)
	meter.add_child(progress)
	# The default percentage imposes a font-height minimum until hidden.
	progress.position=TRACK.position; progress.size=TRACK.size
	progress.value_changed.connect(func(v): amount.text="%d%%"%floori(v))

func _exit_tree():
	# A closing native window emits one last resize after its children exit.
	get_viewport().size_changed.disconnect(fit)

func fit():
	# Fit the artwork itself, with no outer mat or desktop-sized canvas.
	var view=get_viewport()
	var area=view.get_visible_rect().size
	var stretch=view.get_final_transform().get_scale()
	var pixels=area*stretch
	var zoom=minf(pixels.x/CARD.x,pixels.y/CARD.y)
	scale=Vector2.ONE*zoom/stretch
	position=((pixels-CARD*zoom)*.5).round()/stretch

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
	var center=Vector2(44,301)
	if error:
		draw_warning(center)
		return
	meter.draw_arc(center,8,0,TAU,36,Color("30434d"),2.5,true)
	meter.draw_arc(center,8,clock*4.,clock*4.+4.3,36,MINT,2.5,true)
	var hint="首次启动可能稍久，准备好后将自动进入值班室。"
	meter.draw_string(FACE,Vector2(35,365),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16,MUTED)

func draw_warning(center: Vector2):
	var ink=Color("ff9788")
	meter.draw_arc(center,11,0,TAU,36,ink,2,true)
	meter.draw_line(center-Vector2(0,6),center+Vector2(0,2),ink,2,true)
	meter.draw_circle(center+Vector2(0,6),1.4,ink,true,-1,true)

func bear(center: Vector2):
	for side in [-1,1]:
		var ear=center+Vector2(9*side,-7)
		draw_circle(ear,4.5,WHITE,true,-1,true)
		draw_circle(ear,2.2,Color("335368"),true,-1,true)
	draw_circle(center,11,WHITE,true,-1,true)
	for side in [-1,1]:
		draw_circle(center+Vector2(side*5,-1),1.4,BACK,true,-1,true)
	draw_circle(center+Vector2(0,5),5.2,Color("bcd8e2"),true,-1,true)
	draw_line(center+Vector2(-1,3),center+Vector2(1,3),BACK,3,true)
	draw_line(center+Vector2(0,4),center+Vector2(0,7),BACK,1.3,true)

func _draw():
	var shell=StyleBoxFlat.new()
	shell.bg_color=PANEL
	shell.set_corner_radius_all(19)
	var rect=Rect2(Vector2.ZERO,CARD)
	draw_style_box(shell,rect)
	# Crop the lower reflection, retaining the floor number and red umbrella.
	var outline=PackedVector2Array()
	var uv=PackedVector2Array()
	for side in 2:
		var corner=Vector2(19 if side==0 else CARD.x-19,19)
		for i in 13:
			var p=corner+Vector2.from_angle(PI+(side+i/12.)*PI*.5)*19.
			outline.append(p)
	outline.append(Vector2(CARD.x,288)); outline.append(Vector2(0,288))
	var tint=PackedColorArray()
	for p in outline:
		uv.append(p/CARD)
		tint.append(Color(BACK,.3*(1.-p.x/CARD.x)))
	draw_polygon(outline,PackedColorArray([Color.WHITE]),uv,COVER)
	draw_polygon(outline,tint)
	draw_polygon(PackedVector2Array([Vector2(0,202),Vector2(CARD.x,202),Vector2(CARD.x,288),Vector2(0,288)]),
		PackedColorArray([Color(PANEL,0),Color(PANEL,0),PANEL,PANEL]))
	bear(Vector2(48,43))
	draw_string(FACE,Vector2(70,49),"I C E B E A R",HORIZONTAL_ALIGNMENT_LEFT,-1,15,WHITE)
	draw_texture_rect(TITLE,Rect2(35,108,300,112),false)
