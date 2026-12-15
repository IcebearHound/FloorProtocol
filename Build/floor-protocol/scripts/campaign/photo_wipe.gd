extends Control
## Reveal the same area of two real exposures. Keep pixels registered even
## when the album letterboxes its preview or changes size mid-drag.
const Registry=preload("res://scripts/registry_skin.gd")
const DARK=Color("#101116ed")
const LIGHT=Color("#f9ecda")
var visible_light: Texture2D
var infrared: Texture2D
var split=.5
var dragging=false

func _init():
	name="PhotoWipe"
	focus_mode=FOCUS_ALL
	accessibility_name="照片与热成像对照，使用左右方向键调整分界线"
	mouse_default_cursor_shape=CURSOR_HSIZE
	hide()

func open(photo: Texture2D,heat: Texture2D):
	visible_light=photo; infrared=heat
	split=.5
	show(); grab_focus(); queue_redraw()

func close():
	hide(); dragging=false
	visible_light=null; infrared=null

func bounds() -> Rect2:
	var natural=visible_light.get_size()
	var extent=natural*minf(size.x/natural.x,size.y/natural.y)
	return Rect2((size-extent)*.5,extent)

func _gui_input(event: InputEvent):
	if event is InputEventKey and event.pressed:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key not in [KEY_LEFT,KEY_RIGHT]: return
		split=clampf(split+(.04 if key==KEY_RIGHT else -.04),0.,1.)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed and bounds().has_point(event.position)
		if dragging: move_to(event.position.x)
	elif event is InputEventMouseMotion and dragging:
		move_to(event.position.x)
	else: return
	accept_event()
	queue_redraw()

func move_to(x: float):
	var rect=bounds()
	split=clampf((x-rect.position.x)/maxf(1.,rect.size.x),0.,1.)

func tag(at: Vector2,width: int,caption: String,tint: Color):
	draw_rect(Rect2(at,Vector2(width,34)),DARK)
	draw_rect(Rect2(at,Vector2(4,34)),tint)
	draw_string(Registry.BODY,at+Vector2(2,24),caption,HORIZONTAL_ALIGNMENT_CENTER,width,18,LIGHT)

func _draw():
	if not visible_light or size.x<=0. or size.y<=0.: return
	var rect=bounds()
	var x=roundf(rect.position.x+rect.size.x*split)
	draw_texture_rect(visible_light,rect,false)
	if x<rect.end.x:
		var dst=Rect2(Vector2(maxf(x,rect.position.x),rect.position.y),Vector2(minf(rect.size.x,rect.end.x-x),rect.size.y))
		var scale_to_image=infrared.get_size()/rect.size
		draw_texture_rect_region(infrared,dst,Rect2((dst.position-rect.position)*scale_to_image,dst.size*scale_to_image))
	var start=Vector2(x,rect.position.y)
	var end=Vector2(x,rect.end.y)
	draw_line(start,end,DARK,5.)
	draw_line(start,end,LIGHT,2.)
	if x-rect.position.x>104.: tag(rect.position+Vector2(16,16),72,"照片",Color("#b0d5e0"))
	if rect.end.x-x>122.: tag(Vector2(rect.end.x-106,rect.position.y+16),90,"热成像",Color("#ff975f"))
	var handle=Vector2(clampf(x,rect.position.x+24,rect.end.x-24),rect.position.y+rect.size.y*.74)
	draw_circle(handle,23.,DARK,true,-1.,true)
	draw_circle(handle,21.,LIGHT,false,2.,true)
	for sign_x in [-1,1]:
		var tip=handle+Vector2(12*sign_x,0)
		draw_polyline(PackedVector2Array([tip+Vector2(-6*sign_x,-6),tip,tip+Vector2(-6*sign_x,6)]),LIGHT,2.,true)
