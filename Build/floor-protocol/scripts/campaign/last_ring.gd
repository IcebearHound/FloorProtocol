extends Control
## Once every resident has fallen the household line goes flat. Only
## the other end answers, in the rhythm of the empty place at SAFE-07.
const Ink=preload("res://scripts/registry_skin.gd")
const Supper=preload("res://scripts/campaign/opposite_setting.gd")
const DEAD=Color("e98568")
const RETURN=Color("9be3c9")
const WAIT=.94
var age=0.
var beats=0
var chapter

func _init():
	name="LastRing"
	custom_minimum_size=Vector2(412,52)
	mouse_filter=MOUSE_FILTER_IGNORE

func _process(delta):
	if not is_visible_in_tree() or not chapter.failure: return
	age+=delta
	if beats<Supper.STROKES.size() and age>=WAIT+Supper.STROKES[beats]:
		var sound=chapter.game.sound
		if not sound.samples.has("supper_answer"): sound.samples.supper_answer=Supper.clink(863.)
		sound.effect("supper_answer",-18)
		beats+=1
	queue_redraw()
	if age>WAIT+2.2: set_process(false)

func _draw():
	var t=age-WAIT
	var pulse=0.
	draw_string(Ink.INDEX,Vector2(0,37),"07",HORIZONTAL_ALIGNMENT_LEFT,-1,31,DEAD)
	draw_string(Ink.BODY,Vector2(42,33),"断线",HORIZONTAL_ALIGNMENT_LEFT,-1,18,DEAD)
	var a=Vector2(100,26); var b=Vector2(314,26)
	draw_line(a,b,Color("755e54"),2,true)
	for i in 12:
		var u=a.lerp(b,i/11.)
		draw_line(u-Vector2(0,5),u+Vector2(0,5),Color("73594e91"),1,true)
	for i in beats:
		var elapsed=t-Supper.STROKES[i]
		pulse=maxf(pulse,exp(-elapsed*7.))
		var x=b.x-26-clampf(elapsed*154,0.,163-i*49)
		var line=PackedVector2Array()
		for q in [Vector2(-21,0),Vector2(-9,0),Vector2(-5,-5),Vector2(-1,10),Vector2(4,-17),Vector2(8,3),Vector2(12,0),Vector2(23,0)]:
			line.append(Vector2(x,26)+q)
		draw_polyline(line,Color(RETURN,.76+pulse*.24),2,true)
	if beats:
		draw_circle(b,4+pulse*8,Color(RETURN,.13+pulse*.17))
		draw_circle(b,3+pulse*2,RETURN)
		draw_string(Ink.INDEX,Vector2(334,37),"13",HORIZONTAL_ALIGNMENT_LEFT,-1,31,RETURN)
		draw_string(Ink.BODY,Vector2(373,33),"回铃",HORIZONTAL_ALIGNMENT_LEFT,-1,18,RETURN)
