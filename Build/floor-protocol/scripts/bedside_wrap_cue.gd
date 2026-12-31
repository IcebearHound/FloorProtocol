extends Control
## Six passes of cloth correspond to the visible wraps on the patient's
## forearm. Progress comes from the shared hold, never a local countdown.
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Pad=preload("res://scripts/pad_caps.gd")
const CLOTH=Color("f2efde")
const ACCENT=Color("ffca8b")
const MINT=Color("a4dec9")
const DARK=Color("0c1115ec")
const WIDTH=326.
var data={}

func sync(row: Dictionary):
	data=row
	queue_redraw()

func words(x: float,y: float,value: String,color: Color,px: int=19):
	draw_string(FACE,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func keycap(x: float,letter: String,pressed: bool):
	var box=Rect2(x,60,28,28)
	if Pad.draw(self,box,letter,ACCENT,pressed): return
	draw_rect(box,ACCENT,pressed,-1. if pressed else 1.3,true)
	draw_string(FACE,Vector2(x,81),letter,HORIZONTAL_ALIGNMENT_CENTER,28,13 if letter=="左键" else 18,DARK if pressed else ACCENT)

func tape(at: float,fraction: float,ink: Color):
	if fraction<=0.: return
	var end=at+45.*fraction
	draw_colored_polygon(PackedVector2Array([Vector2(at+5,39),Vector2(end+5,39),Vector2(end,50),Vector2(at,50)]),ink)
	if fraction>.3:
		draw_dashed_line(Vector2(at+5,44.5),Vector2(end-.5,44.5),Color("14202065"),1.,2.)

func point_to_wound(turn: Dictionary):
	if not turn.has("focus"): return
	var local=get_global_transform_with_canvas().affine_inverse()
	var center: Vector2=local*turn.focus
	var radius:=clampf(local.basis_xform(Vector2(turn.radius,0)).length(),21.,110.)
	# Four small curved ticks around the measured skin, not a cross over it.
	for i in 4:
		var angle=PI*(.25+.5*i)
		draw_arc(center,radius,angle-.21,angle+.21,9,DARK,4.,true)
		draw_arc(center,radius,angle-.21,angle+.21,9,ACCENT,1.8,true)

func _draw():
	if data.is_empty(): return
	var turn=data.wrap; var status=data.status
	var active=status=="active"
	var progress=clampf(data.progress,0.,1.)*6.
	var color=MINT if turn.waiting or status=="complete" else ACCENT
	draw_rect(Rect2(0,0,WIDTH,99),DARK)
	# Gauze roll and the free end of the bandage.
	draw_circle(Vector2(25,21),10,CLOTH,true,-1,true)
	draw_circle(Vector2(25,21),5,DARK,true,-1,true)
	draw_rect(Rect2(25,26,17,5),CLOTH)
	if status in ["idle","paused"]: point_to_wound(turn)
	var title="自己的右前臂" if turn.patient else "队友的右前臂"
	if active: title="包扎右前臂"
	elif status=="complete": title="包扎完成"
	elif turn.waiting: title=turn.who+"在包扎"
	elif turn.offered: title="绷带已递出" if turn.mine else "同伴递来绷带"
	elif status=="paused": title="包扎暂停"
	words(51,28,title,CLOTH,20)
	words(265,28,"%d / 6"%floori(progress),color)
	for i in 6:
		var x=15.+49.*i
		tape(x,1.,Color("374144"))
		tape(x,clampf(progress-i,0.,1.),MINT if progress>=i+1 else ACCENT)
	if status=="complete": words(16,81,"血止住了",MINT)
	elif status=="blocked" or status=="failed": words(16,81,str(data.tip).left(17),ACCENT,17)
	elif turn.waiting: words(16,81,"保持手臂不动" if turn.patient else "等同伴递出绷带",MINT)
	elif status=="pending": words(16,81,"稳住手臂…",ACCENT)
	else:
		if active:
			keycap(16,"E",true)
			words(54,81,"松开暂停",CLOTH)
		else:
			keycap(16,"R",false)
			words(54,81,"看伤情卡",CLOTH)
		if turn.handoff:
			keycap(174,"左键",false)
			words(212,81,"交给同伴",CLOTH)
