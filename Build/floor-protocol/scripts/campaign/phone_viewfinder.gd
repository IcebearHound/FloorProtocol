extends Control
func _ready(): resized.connect(queue_redraw)
func _draw():
	draw_rect(Rect2(0,0,size.x,126),Color(0.015,.025,.04,.64))
	draw_rect(Rect2(0,size.y-110,size.x,110),Color(.015,.025,.04,.72))
	var center=size*.5; var ink=Color(.92,.98,1,.7)
	for side in [-1,1]:
		draw_line(center+Vector2(side*10,0),center+Vector2(side*26,0),ink,1.5)
		draw_line(center+Vector2(0,side*10),center+Vector2(0,side*26),ink,1.5)
	for x in [70,size.x-70]:
		for y in [152,size.y-140]:
			var sign_x=1 if x<size.x*.5 else -1; var sign_y=1 if y<size.y*.5 else -1
			draw_line(Vector2(x,y),Vector2(x+sign_x*35,y),ink,2)
			draw_line(Vector2(x,y),Vector2(x,y+sign_y*35),ink,2)
