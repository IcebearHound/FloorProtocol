extends Control
## The repair slip shown in the chat and the visitor's handset are issued
## from one order. In a draft there is no order, and no number to leak.
const Ink=preload("res://scripts/registry_skin.gd")
const DARK=Color("25282a")
const PRINT=Color("8b3a28")
var code=""

func setup(serial: String):
	name="ServiceTicket"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=126
	code=serial
	accessibility_name="住宅宽带报修草稿" if code.is_empty() else "物业已登记，维修单尾号 "+code+"。开门前回拨物业核对。"

func text(at: Vector2,copy: String,px: int,col: Color):
	draw_string(Ink.BODY,at,copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _draw():
	var w=size.x
	var draft=code.is_empty()
	var paper=StyleBoxFlat.new()
	paper.bg_color=Color("e9e1ce"); paper.set_corner_radius_all(8)
	draw_style_box(paper,Rect2(0,0,w,126))
	var split=w-132.
	draw_dashed_line(Vector2(split,7),Vector2(split,119),Color("8b7e6c"),1.4,5)
	for y in [0,126]: draw_circle(Vector2(split,y),7,Color("191a1e"),true,-1,true)
	draw_rect(Rect2(16,15,28,28),DARK)
	var o=Vector2(30,27)
	draw_polyline(PackedVector2Array([o+Vector2(-10,3),o+Vector2(0,-6),o+Vector2(10,3)]),paper.bg_color,2,true)
	draw_line(o+Vector2(-6,6),o+Vector2(6,6),paper.bg_color,2,true)
	text(Vector2(53,36),"槐荫里   /   物业",16,DARK)
	text(Vector2(16,75),"住宅宽带报修",23,DARK)
	text(Vector2(16,105),"外线断开   ·   申请上门" if draft else "开门前，回拨物业核对",16,PRINT)
	if draft:
		draw_rect(Rect2(split+21,34,90,56),Color("bfb59c"),false,1.5)
		text(Vector2(split+45,69),"草稿",20,Color("796c54"))
	else:
		text(Vector2(split+26,32),"维修单尾号",16,PRINT)
		draw_string(Ink.INDEX,Vector2(split,80),code,HORIZONTAL_ALIGNMENT_CENTER,132,43,DARK)
		draw_line(Vector2(split+26,89),Vector2(w-26,89),Color("ba9b82"),1)
		text(Vector2(split+42,111),"已登记",16,PRINT)
