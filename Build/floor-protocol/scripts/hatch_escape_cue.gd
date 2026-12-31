extends Control
## A physical direction and two faint upcoming grips. The meter follows
## replicated effort, not the local key timer, including a partner’s help.
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Pad=preload("res://scripts/pad_caps.gd")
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

func switch_mode(cx: float,hold: bool,started: bool):
	var label="换成方向键" if hold else "换成长按 E"
	if Pad.active and not Pad.cursor: label="换成左摇杆" if hold else "换成长按 RT"
	if started: label+=" · 重来这一步"
	var width=FACE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var x=cx-(width+36.)*.5
	draw_rect(Rect2(x,123,25,23),DARK)
	draw_rect(Rect2(x,123,25,23),DIM,false,1.,true)
	if Pad.active and not Pad.cursor: Pad.glyph(self,Rect2(x,123,25,23),"Y",Color.WHITE)
	else:
		draw_string(FACE,Vector2(x,141),"H",HORIZONTAL_ALIGNMENT_CENTER,25,17,Color.WHITE)
	words(Vector2(cx+18,141),label,17,Color("d4d9cf"))

func load_gauge(cx: float):
	var fill=clampf(float(data.pressure)*.01,0.,1.)
	if fill<=0.: return
	var tone=WRONG if fill>=.7 else NOW
	draw_rect(Rect2(cx-153,152,306,29),DARK)
	words(Vector2(cx-106,173),"盖板压力",16,tone)
	for i in 15:
		var bar=Rect2(cx-60+i*10,163,8,8)
		draw_rect(bar,Color("464643"))
		bar.size.x*=clampf(fill*15.-i,0.,1.)
		draw_rect(bar,tone)
	words(Vector2(cx+120,173),"%d%%"%ceili(fill*100.),17,tone)

func _draw():
	if data.is_empty(): return
	if data.get("source","")=="assist":
		aid_key("E",0,"正在拉扶" if data.key=="E" else "按住拉扶同伴")
		if data.spacer:
			var action="垫片撑住了" if data.seated and data.key=="左键" else "按住撑开" if data.seated else "按住塞入垫片"
			aid_key("左键",57,action,not data.seated)
		return
	var phase=clampi(int(data.step),0,2)
	var t=clampf(float(data.progress),0.,1.)
	var wrong=data.status=="wrong"
	var supported=data.get("support","")
	var color=WRONG if wrong else DONE if not supported.is_empty() else NOW
	var hold=data.key=="E"
	var cx=size.x*.5
	if not supported.is_empty():
		draw_rect(Rect2(cx-72,-21,144,29),DARK)
		words(Vector2(cx,0),"垫片已撑开" if supported=="tool" else "同伴在拉你",18,DONE)
	elif data.get("guarded",false):
		draw_rect(Rect2(cx-84,-21,168,29),DARK)
		for y in [-12,-6]:
			for x in [-74,61]: draw_rect(Rect2(cx+x,y,13,3),NOW)
		words(Vector2(cx,0),"护腕没打滑" if wrong else "护腕挡住了",18,NOW)
	draw_line(Vector2(cx-81,49),Vector2(cx+81,49),DARK,7)
	for i in 2:
		var x=cx+(i-1)*81
		draw_line(Vector2(x,49),Vector2(x+81,49),DONE if i<phase else Color("6d7878"),2)
	for i in 3:
		var center=Vector2(cx+(i-1)*81,49)
		var ink=DONE if i<phase else color if i==phase else DIM
		var radius=32. if i==phase else 20.
		draw_circle(center,radius+5,DARK,true,-1,true)
		draw_arc(center,radius,0,TAU,64,Color("69716c"),1.6,true)
		if i==phase:
			if data.status=="active" or wrong: draw_circle(center,radius-4,Color(ink,.18),true,-1,true)
			draw_arc(center,radius,-PI/2,-PI/2+TAU*t,64,ink,5,true)
		if i<phase:
			draw_polyline(PackedVector2Array([center+Vector2(-9,0),center+Vector2(-3,6),center+Vector2(10,-7)]),ink,3.4,true)
		elif hold:
			var half=radius*.65
			if Pad.draw(self,Rect2(center-Vector2.ONE*half,Vector2.ONE*half*2.),"E",ink): continue
			words(center+Vector2(0,9 if i==phase else 6),"E",27 if i==phase else 18,ink)
		else:
			var to=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i]
			var reach=radius*.48; var end=center+to*reach
			var side=to.orthogonal()*reach*.82
			var width=4.5 if i==phase else 2.6
			draw_line(center-to*reach,end,ink,width,true)
			draw_polyline(PackedVector2Array([center+side,end,center-side]),ink,width,true)
	var instruction="按住不放" if hold else "按住方向键"
	if wrong: instruction="只按一个方向" if data.get("conflict",false) else "换方向"
	elif data.status=="active": instruction=data.title
	elif data.status=="paused": instruction="继续按住 E" if hold else "继续按住方向键"
	if Pad.active and not Pad.cursor:
		if hold: instruction="按住 RT 不放" if data.status!="active" else instruction
		else:
			var to=["向左","向上","向右"][phase]
			instruction=("松开后，" if wrong else "")+"左摇杆"+to+"推住"
	words(Vector2(cx,110),instruction,22,color)
	switch_mode(cx,hold,t>0.)
	load_gauge(cx)
