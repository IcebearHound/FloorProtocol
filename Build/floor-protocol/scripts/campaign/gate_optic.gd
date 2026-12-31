extends Button
## A focus ring on the live subviewport. Both cameras keep running and
## neither zoom nor a button press supplies a clearance receipt.
const Ink=preload("res://scripts/registry_skin.gd")
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const BLUE=Color("82d9ff")
const SHADOW=Color("081322e8")
const AMBER=Color("ffbd76")
var lens: Camera3D
var title=""
var number=1
var zoomed=false
var locked=false
var amount=0.
var cleared=false

func attach(camera: Camera3D,side: String):
	lens=camera
	number=1 if side=="municipal" else 2
	title="排水道栅栏" if number==1 else "车站铁门"
	accessibility_name=title+" · 切换放大"
	tooltip_text=str(number)+" · "+title+"，点击放大或还原"
	flat=true
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
	pressed.connect(focus_lens)
	mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)

func focus_lens():
	zoomed=not zoomed
	lens.fov=42. if zoomed else 78.
	queue_redraw()

func sync(secure: bool,t: float,confirmed: bool):
	if secure==locked and is_equal_approx(t,amount) and confirmed==cleared: return
	locked=secure; amount=t; cleared=confirmed
	queue_redraw()

func readout(at: Vector2,text_line: String,ink: Color):
	draw_string_outline(Ink.BODY,at,text_line,HORIZONTAL_ALIGNMENT_RIGHT,96,19,5,SHADOW)
	draw_string(Ink.BODY,at,text_line,HORIZONTAL_ALIGNMENT_RIGHT,96,19,ink)

func _draw():
	var col=BLUE if locked else AMBER
	var hot=has_focus() or is_hovered()
	var crop: Rect2=Enamel.PORTS[number-1]
	var pixels=Enamel.GATES.get_size()
	var width=clampf(size.x-128.,172.,226.)
	var plate=Rect2(11,9,width,width/4.8)
	draw_texture_rect_region(Enamel.GATES,plate,Rect2(crop.position*pixels,crop.size*pixels))
	var mid=plate.get_center().y
	readout(Vector2(size.x-112,mid+7),"已闭锁" if locked else "落锁中" if number==1 else "已开启",col)
	draw_circle(Vector2(size.x-87,mid),6,SHADOW)
	draw_circle(Vector2(size.x-87,mid),4,col)
	for x in [-1,1]:
		for y in [-1,1]:
			var offset=Vector2(x*size.x*.171,y*size.y*.168)
			var at=size*.5+offset
			draw_polyline(PackedVector2Array([at-Vector2(17*x,0),at,at-Vector2(0,15*y)]),Color(Ink.INK,.77),2.)
	for i in 24:
		var at=Vector2(18+i*7,size.y-22)
		var color=col if cleared or float(i+1)/24<=amount else Color("8292a3")
		var tick=at+Vector2.UP*(9 if i%8==0 else 5)
		draw_line(at+Vector2.DOWN*8,tick+Vector2.UP*2,SHADOW,6)
		draw_line(at+Vector2.DOWN*6,tick,color,3)
	readout(Vector2(size.x-112,size.y-15),"已放大" if zoomed else "全景",col if zoomed else Ink.INK)
	if hot or zoomed: draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2.),col,false,2)
