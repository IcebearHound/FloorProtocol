extends Button
## A focus ring on the live subviewport. Both cameras keep running and
## neither zoom nor a button press supplies a clearance receipt.
const Ink=preload("res://scripts/registry_skin.gd")
const GREEN=Color("99e7c5")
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
	title="市政隔离栅" if number==1 else "地铁分隔闸"
	accessibility_name=title+" · 切换放大"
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

func _draw():
	var col=GREEN if locked else AMBER
	var hot=has_focus() or is_hovered()
	draw_rect(Rect2(Vector2.ZERO,size),Color("a7d6c108"))
	var face=Color("071313d9")
	draw_rect(Rect2(0,0,size.x,44),face)
	draw_rect(Rect2(0,size.y-42,size.x,42),face)
	draw_rect(Rect2(14,8,31,28),Ink.INK if hot else Color("2e4140"))
	draw_string(Ink.INDEX,Vector2(14,30),str(number),HORIZONTAL_ALIGNMENT_CENTER,31,20,face if hot else Ink.INK)
	draw_string(Ink.BODY,Vector2(57,30),title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
	draw_string(Ink.BODY,Vector2(size.x-124,30),"已闭锁" if locked else "落锁中" if number==1 else "已开启",HORIZONTAL_ALIGNMENT_RIGHT,104,19,col)
	draw_circle(Vector2(size.x-109,23),5,col)
	for x in [-1,1]:
		for y in [-1,1]:
			var offset=Vector2(x*size.x*.171,y*size.y*.168)
			var at=size*.5+offset
			draw_polyline(PackedVector2Array([at-Vector2(17*x,0),at,at-Vector2(0,15*y)]),Color(Ink.INK,.77),2.)
	for i in 24:
		var at=Vector2(18+i*7,size.y-22)
		var color=col if cleared or float(i+1)/24<=amount else Color("3c4c49")
		draw_line(at+Vector2.DOWN*6,at+Vector2.UP*(9 if i%8==0 else 5),color,4)
	draw_string(Ink.BODY,Vector2(size.x-136,size.y-14),"还原" if zoomed else "放大",HORIZONTAL_ALIGNMENT_RIGHT,116,18,Ink.INK)
	var focus=Vector2(size.x-81,size.y-23)
	draw_circle(focus,7,Ink.INK,false,1.8,true)
	draw_line(focus+Vector2(5,5),focus+Vector2(12,12),Ink.INK,2.)
	draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2.),col if hot or zoomed else Color("415350"),false,2)
