extends Control
## A physical direction and two faint upcoming grips. The meter follows
## replicated effort, not the local key timer, including a partner’s help.
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const DONE=Color("92e3c5")
const NOW=Color("ffd193")
const DIM=Color("a8b4ae")
const WRONG=Color("ff745d")
const DARK=Color("101417e8")
var data={}

func sync(row: Dictionary):
	data=row; queue_redraw()

func words(at: Vector2,value: String,px: int,color: Color):
	var start=at-Vector2(FACE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0)
	draw_string_outline(FACE,start,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("060b0de0"))
	draw_string(FACE,start,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	if data.is_empty(): return
	var phase=clampi(int(data.step),0,2)
	var t=clampf(float(data.progress),0.,1.)
	var color=WRONG if data.status=="wrong" else NOW
	var hold=data.key=="E"
	var cx=size.x*.5
	for i in 3:
		var center=Vector2(cx+(i-1)*81,49)
		var ink=DONE if i<phase else color if i==phase else DIM
		var radius=32. if i==phase else 20.
		draw_circle(center,radius+5,DARK,true,-1,true)
		draw_arc(center,radius,0,TAU,64,Color("69716c"),1.6,true)
		if i==phase:
			draw_arc(center,radius,-PI/2,-PI/2+TAU*t,64,ink,5,true)
		if i<phase:
			draw_polyline(PackedVector2Array([center+Vector2(-9,0),center+Vector2(-3,6),center+Vector2(10,-7)]),ink,3.4,true)
		elif hold:
			words(center+Vector2(0,9 if i==phase else 6),"E",27 if i==phase else 18,ink)
		else:
			var to=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i]
			var reach=radius*.48; var end=center+to*reach
			var side=to.orthogonal()*reach*.82
			var width=4.5 if i==phase else 2.6
			draw_line(center-to*reach,end,ink,width,true)
			draw_polyline(PackedVector2Array([center+side,end,center-side]),ink,width,true)
	var instruction="按住不放" if hold else "换方向" if data.status=="wrong" else "按住方向键" if data.status!="active" else data.title
	words(Vector2(cx,114),instruction,23,color)
	words(Vector2(cx,145),("H   改用方向键" if hold else "H   改用长按 E")+("  ·  切换会重置这一步" if t>0. else ""),17,Color("e1e1d6"))
	if float(data.pressure)>0:
		var fill=clampf(float(data.pressure)*.01,0.,1.)
		draw_line(Vector2(cx-116,165),Vector2(cx+116,165),DARK,7)
		draw_line(Vector2(cx-116,165),Vector2(cx-116+232*fill,165),WRONG if fill>.65 else NOW,4)
