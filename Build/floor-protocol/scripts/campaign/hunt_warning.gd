extends Control
## Only the marked resident sees the eye. The countdown is the host's
## actual uninterrupted cover, not an estimate from the local camera.
const Hunt=preload("res://scripts/campaign/door_hunt.gd")
const DANGER=Color("ffb198")
const QUIET=Color("bde3d2")
var title: Label
var hint: Label
var fraction=0.
var safe=false
var eye=Vector2.ZERO

func setup(c,screen):
	name="DoorHuntWarning"; mouse_filter=MOUSE_FILTER_IGNORE
	screen.add_child(self); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title=c.label("",28); hint=c.label("",18)
	for line in [title,hint]:
		line.mouse_filter=MOUSE_FILTER_IGNORE
		line.autowrap_mode=TextServer.AUTOWRAP_OFF
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_outline_color",Color("100e0eee"))
		line.add_theme_constant_override("outline_size",4)
		add_child(line)
	hint.add_theme_color_override("font_color",Color("f6efe3"))
	hide()

func present(c,p,shown: bool):
	if not shown or p.restrained() or p.traversing:
		hide(); return
	var current=Hunt.for_player(c.public,p.peer_id)
	if current.is_empty():
		hide(); return
	safe=not current.mode.is_empty()
	fraction=clampf(float(current.seconds)/Hunt.HIDE_SECONDS,0.,1.)
	var where="留在柜里" if current.mode=="cabinet" else "别露面"
	var left=maxi(1,ceili(Hunt.HIDE_SECONDS-float(current.seconds)))
	title.text=where+"  ·  "+str(left)+" 秒" if safe else "快躲起来"
	match current.mode:
		"cabinet": hint.text="等脚步声走远再出来"
		"corner": hint.text="露面会重新计时，别当面进柜"
		_: hint.text="绕过拐角躲满 10 秒，别当面进柜"
	title.add_theme_color_override("font_color",QUIET if safe else DANGER)
	var center=Vector2(roundf(size.x*.5),roundf(size.y*.126))
	title.size=Vector2(360,40); title.position=center+Vector2(-164,-20)
	hint.size=Vector2(420,29); hint.position=center+Vector2(-210,17)
	eye=center+Vector2(-title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x*.5-9,0)
	show(); queue_redraw()

func _draw():
	var center=title.position+Vector2(164,20)
	# Feather the backing instead of boxing the warning into a menu panel.
	for i in 16:
		var step=Vector2(103+i*7,29+i*1.65)
		draw_rect(Rect2(center+Vector2(0,14)-step,step*2),Color(.02,.019,.018,.074))
	var ink=QUIET if safe else DANGER
	var points=PackedVector2Array()
	for i in 25:
		var t=TAU*i/24.
		points.append(eye+Vector2(13.*cos(t),7.7*sin(t)*absf(sin(t))))
	draw_polyline(points,ink,1.8,true)
	if safe: draw_line(eye+Vector2(-11,-11),eye+Vector2(11,11),ink,2.4,true)
	else: draw_circle(eye,4.,ink,true,-1,true)
	if safe:
		var from=center+Vector2(-120,52)
		draw_line(from,from+Vector2(240,0),Color(.82,.88,.84,.3),2.)
		draw_line(from,from+Vector2(240*fraction,0),ink,2.)
