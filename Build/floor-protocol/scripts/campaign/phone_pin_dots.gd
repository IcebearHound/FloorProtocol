extends Control
## Empty positions are outlines; entered digits are filled, including keypad edits.
var filled=0:
	set(value):
		filled=clampi(value,0,6); queue_redraw()
func _ready(): mouse_filter=Control.MOUSE_FILTER_IGNORE
func _draw():
	var gap=30.0
	for i in 6:
		var center=Vector2(size.x*.5+(i-2.5)*gap,size.y*.5)
		draw_circle(center,5.5,Color("e9f1f5"),i<filled,-1 if i<filled else 1.7,true)
