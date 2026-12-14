extends Control
## The retry point is before the choice. Mark evidence already secured there,
## not in the failed attempt; never tell a player to press E on the closed door.
const Ink=preload("res://scripts/registry_skin.gd")
const INSIDE=Color("99deca")
var called=false
var watched=false
var age=0.

func _init(done: Dictionary):
	name="PorchLesson"
	called=done.has("callback")
	watched=done.has("camera")
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(450,88)

func _process(delta):
	age+=delta
	queue_redraw()
	if age>=1.1: set_process(false)

func figure(center: Vector2,color: Color):
	draw_circle(center+Vector2(0,-5),4.5,color,true,-1,true)
	draw_arc(center+Vector2(0,8),7,PI,TAU,15,color,3.2,true)

func evidence(at: Vector2,done: bool,video: bool):
	var ink=INSIDE if done else Ink.WARM
	if done:
		draw_polyline(PackedVector2Array([at+Vector2(-9,0),at+Vector2(-3,6),at+Vector2(9,-7)]),ink,2.6,true)
	elif video:
		draw_rect(Rect2(at-Vector2(11,7),Vector2(16,14)),ink,false,2.)
		draw_polyline(PackedVector2Array([at+Vector2(5,-2),at+Vector2(11,-6),at+Vector2(11,6),at+Vector2(5,2)]),ink,2.,true)
	else:
		draw_arc(at+Vector2(10,-11),18,PI*.52,PI*.98,18,ink,3.8,true)
		draw_line(at+Vector2(-8,-8),at+Vector2(-3,-5),ink,5.,true)
		draw_line(at+Vector2(4,2),at+Vector2(8,8),ink,5.,true)
	var text=("录像已看" if watched else "查录像") if video else ("已回拨" if called else "回拨社区")
	draw_string(Ink.BODY,at+Vector2(19,7),text,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)

func _draw():
	var shut=smoothstep(.28,.82,age)
	var hinge=Vector2(96,23)
	draw_rect(Rect2(0,3,96,82),Color("391c19ad"))
	draw_rect(Rect2(96,3,76,82),Color("14362ea8"))
	for at in [Vector2(24,28),Vector2(24,60),Vector2(57,44)]:
		figure(at+Vector2(11*shut,0),Ink.RED)
	figure(Vector2(143,44),INSIDE)
	draw_line(Vector2(96,3),hinge,Ink.MUTED,4.)
	draw_line(Vector2(96,65),Vector2(96,85),Ink.MUTED,4.)
	draw_arc(hinge,42,0,PI*.5,18,Color(INSIDE,.33),1.4,true)
	draw_line(hinge,hinge+Vector2.RIGHT.rotated(PI*.5*shut)*42,INSIDE,4.,true)
	draw_circle(hinge,3.2,Ink.INK)
	draw_string(Ink.BODY,Vector2(194,33),"隔门拒绝" if called and watched else "把三人留在门外",HORIZONTAL_ALIGNMENT_LEFT,-1,23,Ink.INK)
	evidence(Vector2(205,63),called,false)
	evidence(Vector2(330,63),watched,true)
