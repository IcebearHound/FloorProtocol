extends Control
## The ten planks correspond to the walkable geometry; dots follow the two
## bodies independently, not a timer or a target movement packet.
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const BONE=Color("f4eee3")
const ME=Color("ffca8b")
const MATE=Color("93e2c5")
const INK=Color("0a1014ed")
var data={}

func sync(row: Dictionary):
	data=row
	queue_redraw()

func label(x: float,y: float,value: String,px: int=18,color: Color=BONE):
	draw_string(FACE,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func key(x: float,letter: String,active: bool):
	draw_rect(Rect2(x,72,28,26),ME,active,-1 if active else 1.3,true)
	draw_string(FACE,Vector2(x,92),letter,HORIZONTAL_ALIGNMENT_CENTER,28,17,INK if active else ME)

func _draw():
	if data.is_empty(): return
	var link=data.crossing
	draw_rect(Rect2(0,0,314,110),INK)
	# Two shoulders meeting under one arm.
	for i in 2:
		var x=21.+i*16.
		var ink=ME if i==0 else MATE
		draw_circle(Vector2(x,17),5.,ink,true,-1,true)
		draw_arc(Vector2(x,32),8.,PI,TAU,16,ink,3,true)
	label(55,30,data.title,20)
	label(232,29,"%.1f m"%((1.-data.progress)*6.),18,ME)
	for i in 10:
		var tint=Color("3f6058") if i+1<=minf(data.progress,link.mate)*10. else Color("293339")
		draw_rect(Rect2(18+i*28,40,25,22),tint)
	draw_line(Vector2(17,51),Vector2(296,51),INK,1.5)
	draw_circle(Vector2(18+277*link.mate,45.5),5,MATE,true,-1,true)
	draw_circle(Vector2(18+277*data.progress,56.5),5,ME,true,-1,true)
	if not link.linked:
		key(18,"Q",true)
		label(57,92,"搭住肩膀和前臂")
		return
	key(18,"W",link.axis<0.)
	key(52,"S",link.axis>0.)
	label(91,92,"前进 / 后退")
	if link.helper:
		key(218,"Q",false)
		label(256,92,"松手")
