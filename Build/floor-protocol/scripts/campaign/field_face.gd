extends Control
## A physical insert in the existing field overlay. No parallel input or
## pointer state: the director still owns shortcuts, Escape and closing.
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_key.gd")
const AMBER=Color("ffc479")
const MINT=Color("a5dac8")
const PAPER=Color("dbcdb1")
const PEN=Color("292c29")
const SEAL=Color("943929")
const STEEL=Color("3d4845")
var c
var dock: HBoxContainer

func mount(chapter,height: float):
	c=chapter
	c.field_panel.has_dock=true
	custom_minimum_size=Vector2(592,height)
	mouse_filter=MOUSE_FILTER_IGNORE
	c.panel_body.add_child(self)
	dock=HBoxContainer.new()
	dock.add_theme_constant_override("separation",8)
	c.panel_body.add_child(dock)
	var gap=Control.new()
	gap.size_flags_horizontal=SIZE_EXPAND_FILL
	dock.add_child(gap)
	var back=Key.new()
	back.configure("Esc","放下",c.close_panel)
	dock.add_child(back)

func action(key: int,caption: String,callback: Callable,accessible: String="",tint: Color=AMBER):
	var b=Key.new()
	b.configure(OS.get_keycode_string(key),caption,callback,tint)
	if not accessible.is_empty(): b.accessibility_name=accessible
	dock.add_child(b)
	dock.move_child(b,-3)
	c.field_panel.keys[key]=b
	return b

func operate(action_id: String,value: String,station: String=""):
	c.close_panel()
	c.request(action_id,value,station)

func word(x: float,y: float,s: String,px: int=20,color: Color=Ink.INK,width: float=-1,align: int=HORIZONTAL_ALIGNMENT_LEFT,font: Font=Ink.BODY):
	draw_string(font,Vector2(x,y),s,align,width,px,color)

func rule(x: float,y: float,w: float,col: Color,h: float=1):
	draw_rect(Rect2(x,y,w,h),col)

func plate(title: String,serial: String):
	var bounds=Rect2(Vector2.ZERO,size)
	draw_rect(bounds,Color("252d2d"))
	draw_rect(bounds.grow(-1),Color("55605a"),false,2)
	draw_rect(bounds.grow(-6),Color("1b2120"),false)
	for point in [Vector2(18,18),Vector2(size.x-18,18),Vector2(18,size.y-18),size-Vector2(18,18)]:
		draw_circle(point,6,Color("141918"))
		draw_circle(point-Vector2.ONE,4,Color("75817b"))
		draw_line(point-Vector2(4,-2),point+Vector2(2,-4),PEN,2,true)
	word(40,44,title,22,PAPER)
	word(0,43,serial,19,Ink.MUTED,size.x-40,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	rule(39,60,size.x-78,Color("535d57"))

func meter(x: float,y: float,w: float,ratio: float,col: Color,segments: int=20):
	var step=w/segments
	for i in segments:
		rule(x+i*step,y,step-3,col if float(i)/segments<ratio else Color("374340"),15)

func tag(title: String,serial: String):
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	rule(0,0,size.x,Color("b6a37e"),6)
	rule(0,7,size.x,Color("f5e7c8"),2)
	for y in range(15,int(size.y),10): rule(53,y,2,Color("928469"),5)
	draw_circle(Vector2(26,size.y*.5),13,Color("9e8057"))
	draw_circle(Vector2(26,size.y*.5),8,Color("141a19"))
	word(80,54,title,26,PEN)
	word(0,53,serial,21,SEAL,size.x-26,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	rule(80,71,size.x-106,Color("827961"),2)

func entry(y: float,name_text: String,value: String,col: Color=PEN):
	word(80,y,name_text,18,Color("5d5341"))
	word(209,y,value,21,col,size.x-231)
	rule(80,y+14,size.x-106,Color("b4a68a"))
