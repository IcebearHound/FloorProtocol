extends Control
## A hatched, capped region marks nutrition-limited capacity independently of
## the empty track used by recoverable stamina.
var available=1.0:
	set(value):
		value=clampf(value,0,1)
		if is_equal_approx(available,value): return
		available=value; queue_redraw()

func _ready(): mouse_filter=Control.MOUSE_FILTER_IGNORE

func _draw():
	if available>=.999: return
	var left=size.x*available
	draw_rect(Rect2(left,0,size.x-left,size.y),Color("393e42"))
	for x in range(ceili(left),int(size.x),3):
		draw_line(Vector2(x,size.y-1),Vector2(minf(x+3,size.x-1),1),Color("747c83"),1)
	draw_line(Vector2(left,0),Vector2(left,size.y),Color("aeb5ba"),1)
