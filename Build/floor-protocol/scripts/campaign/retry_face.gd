extends "res://scripts/campaign/field_face.gd"
## A lost passenger is a fork, not an ordinary retry. Deliberately do not
## register a hotkey that could convert a movement/inventory input to a vote.
func open(owner):
	mount(owner.c,275)
	dock.get_child(1).rename_verb("留在这里")
	var status=Label.new()
	Ink.type(status,Ink.BODY,18,Ink.WARM)
	status.position=Vector2(36,28); status.size=Vector2(544,35)
	add_child(status)
	owner.retry_status=status
	var vote=Button.new()
	vote.focus_mode=FOCUS_ALL
	vote.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	vote.custom_minimum_size=Vector2(268,52)
	vote.add_theme_font_override("font",Ink.BODY)
	vote.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","disabled"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("773e36") if state in ["hover","pressed"] else Color("322322") if state=="normal" else Color("242524")
		style.border_color=Ink.RED if state!="disabled" else STEEL
		style.border_width_left=3
		vote.add_theme_stylebox_override(state,style)
	vote.pressed.connect(c.request.bind("five_false_platform","vote",""))
	dock.add_child(vote); dock.move_child(vote,0)
	owner.retry_confirm=vote

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("191e1f"))
	rule(0,0,size.x,Ink.RED,4)
	var pivot=Vector2(size.x*.5,122)
	word(0,93,"有人没能走出站台",24,PAPER,size.x,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2:
		var x=size.x*(.25+i*.5)
		var col=Ink.RED if i==0 else MINT
		draw_polyline(PackedVector2Array([pivot,Vector2(pivot.x+(i*2-1)*41,146),Vector2(x,146)]),col,5,true)
		draw_circle(Vector2(x,146),11,col)
		draw_circle(Vector2(x,146),6,PEN)
		word(x-144,191,"广播前" if i==0 else "现在",23,col,288,HORIZONTAL_ALIGNMENT_CENTER)
		word(x-144,223,"撤销全队之后的行动" if i==0 else "幸存者保留物资",18,PAPER,288,HORIZONTAL_ALIGNMENT_CENTER)
	draw_circle(pivot,8,PAPER)
	word(0,256,"J  重新打开　 /　 队员有变，重新表决",16,Ink.MUTED,size.x,HORIZONTAL_ALIGNMENT_CENTER)
