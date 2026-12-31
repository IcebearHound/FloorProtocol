extends Control
## The needle is read from the same turn fraction as the host's timing arc.
const Dial=preload("res://scripts/campaign/hatch_dial.gd")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Pad=preload("res://scripts/pad_caps.gd")
const DONE=Color("fff3d6")
const NOW=Color("ffd193")
const DIM=Color("c4bec0")
const WRONG=Color("ff745d")
const DARK=Color("101417e8")
var data={}

func sync(row: Dictionary):
	data=row; queue_redraw()

func words(at: Vector2,value: String,px: int,color: Color):
	var start=at-Vector2(FACE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0)
	draw_string_outline(FACE,start,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("060b0de0"))
	draw_string(FACE,start,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func aid_key(key: String,y: float,action: String,cost: bool=false):
	var pressed=data.key==key
	var ink=DONE if pressed else NOW
	draw_rect(Rect2(0,y,295 if cost else 226,51),DARK)
	var cap=Rect2(10,y+8,35,35)
	if not Pad.draw(self,cap,key,ink,pressed):
		if pressed: draw_rect(cap,ink)
		else: draw_rect(cap,ink,false,1.5,true)
		draw_string(FACE,Vector2(10,y+33),key,HORIZONTAL_ALIGNMENT_CENTER,35,16 if key=="左键" else 20,DARK if pressed else ink)
	draw_string(FACE,Vector2(59,y+32),action,HORIZONTAL_ALIGNMENT_LEFT,-1,19,ink if pressed else Color("edece3"))
	if cost:
		preload("res://scripts/item_icons.gd").draw(self,"parts",Rect2(217,y+8,35,35))
		draw_string(FACE,Vector2(254,y+32),"×1",HORIZONTAL_ALIGNMENT_LEFT,-1,18,NOW)

func dial(center: Vector2):
	var gold=Color("ffc04e")
	var ink=WRONG if data.beat=="miss" else DONE if data.beat=="hit" else gold
	draw_circle(center,95.,Color("0d0808a6"),true,-1.,true)
	draw_circle(center,88.,Color("190e10e6"),true,-1.,true)
	draw_arc(center,87.,0.,TAU,128,Color("765043"),1.5,true)
	for i in 48:
		var axis=Vector2.UP.rotated(i*TAU/48.)
		var major=i%4==0
		draw_line(center+axis*(68. if major else 74.),center+axis*80.,DIM if major else Color("7d6763"),2. if major else 1.,true)
	var a=TAU*(data.target-data.width*.5)-PI*.5
	var b=a+TAU*data.width
	draw_arc(center,75.,a,b,32,Color("ffab4136"),34.,true)
	draw_arc(center,75.,a,b,32,ink,17.,true)
	for angle in [a,b]:
		var axis=Vector2.from_angle(angle)
		draw_line(center+axis*61.,center+axis*89.,Color.WHITE,2.5,true)
	var needle=Vector2.UP.rotated(TAU*data.needle)
	var tip=center+needle*94.
	draw_line(center+needle*48.,tip,Color("250708"),8.,true)
	draw_line(center+needle*48.,tip,Color("ff3b29"),5.,true)
	draw_line(center+needle*55.,tip,Color.WHITE,1.4,true)
	var tail=tip-needle*11.
	var side=needle.orthogonal()*7.
	draw_colored_polygon(PackedVector2Array([tip,tail-side,tail+side]),Color("ff352a"))
	if data.beat in ["hit","miss"]:
		words(center+Vector2(0,8),"命中" if data.beat=="hit" else "失手",24,ink)
	elif not Pad.draw(self,Rect2(center-Vector2(21,21),Vector2(42,42)),"空格",DONE):
		words(center+Vector2(0,9),"空格",25,DONE)

func progress(cx: float):
	var hits=int(data.step)+int(data.beat=="hit")
	var danger=data.misses>0
	var ink=WRONG if danger else DONE
	words(Vector2(cx,53),"挣脱   %d / 3"%hits,23,DONE)
	for i in 3:
		var x=cx+float(i-1)*47.
		var y=70.
		var pts=PackedVector2Array([Vector2(x-17,y+3),Vector2(x-13,y-3),Vector2(x+17,y-3),Vector2(x+13,y+3)])
		draw_colored_polygon(pts,Color("ffbd58") if i<hits else Color("362229"))
		pts.append(pts[0])
		draw_polyline(pts,NOW,1.25,true)
	words(Vector2(cx,105),"指针进金区时点按",21,NOW)
	words(Vector2(cx,135),"再失误一次就会被拖走" if danger else "失误两次会被拖走",18,ink)
	var aid="垫片撑开" if data.support=="tool" else "同伴拉扶" if data.support=="shoulder" else "护腕保护" if data.guarded else ""
	var load="压力 %d%%"%ceili(data.pressure)
	words(Vector2(cx,165),load if aid.is_empty() else aid+"  ·  "+load,16,WRONG if data.pressure>=70. else DIM)

func _draw():
	if data.is_empty(): return
	if data.get("source","")=="assist":
		aid_key("E",0,"正在拉扶" if data.key=="E" else "按住拉扶同伴")
		if data.spacer:
			var action="垫片撑住了" if data.seated and data.key=="左键" else "按住撑开" if data.seated else "按住塞入垫片"
			aid_key("左键",57,action,not data.seated)
		return
	if data.beat=="drag":
		var area=get_viewport_rect()
		var corner=get_global_transform_with_canvas().affine_inverse()*area.position
		draw_rect(Rect2(corner,area.size),Color(.055,0.,.006,.94*smoothstep(.64,1.,data.descent)))
		if data.descent<.32: words(Vector2(size.x*.5,105),"失手  2 / 2",24,WRONG)
		return
	if data.beat=="sweep" and data.clock < -Dial.WARNING: return
	dial(Vector2(106,105))
	progress(317.)
