extends "res://scripts/campaign/night_engraving.gd"
## The fourth carbon copy is a view of the finished shift. Leave the
## original keepsake exactly where the player was holding it.
signal closed
const Pad=preload("res://scripts/pad_caps.gd")
const FOLD=Rect2(677,316,416,218)
const SEP=Color("9c4b39")
var old={}
var tug: Control
var turn: Button
var back: Button
var jump: Button
var opened=false
var depth=0.
var start=Vector2.INF
var origin=0.
var sound

func install(h,record: Dictionary,link: Button):
	name="FourthCopy"
	sound=h.game.sound
	old=record
	jump=link
	position=Vector2(120,93)
	size=Vector2(1200,714)
	mouse_filter=MOUSE_FILTER_STOP
	mount_paper()
	h.menu_controls.add_child(self)
	tug=Control.new()
	tug.name="CarbonPaper"
	tug.position=FOLD.position
	tug.size=FOLD.size
	tug.mouse_default_cursor_shape=Control.CURSOR_DRAG
	tug.gui_input.connect(drag)
	add_child(tug)
	turn=h.button(self,Rect2(733,559,299,49),"",peel,true)
	turn.name="LiftCarbon"
	back=h.button(self,Rect2(982,47,148,43),"",leave)
	back.name="ToCarriage"
	for b in [turn,back]:
		var other=back if b==turn else turn
		var path=b.get_path_to(other)
		b.focus_neighbor_top=path; b.focus_neighbor_bottom=path
		b.focus_neighbor_left=path; b.focus_neighbor_right=path
		b.focus_next=path; b.focus_previous=path
		b.add_theme_font_size_override("font_size",20)
	Pad.watch(prompt)
	prompt()
	hide()
	set_process(false)

func prompt():
	jump.text="水务回单" if Pad.active else "水务回单    J"
	back.text="合上    "+Pad.label("Esc")
	turn.text=("盖回复写纸" if opened else "揭开复写纸")+("    "+("A" if Pad.active else "E"))
	var text="抄表回单。上次 %s 点 %d。"%[old.black,old.red]
	if opened:
		text+="本次 %s 点 %d。一百升。"%[old.black,old.red+1]
		text+="".join(reply())
	turn.accessibility_name=text+turn.text

func open():
	show()
	turn.grab_focus()
	sound.effect("desk_paper",-14)
	queue_redraw()

func leave():
	start=Vector2.INF
	set_process(false)
	depth=1. if opened else 0.
	hide()
	sound.effect("cloth",-17)
	closed.emit()

func key(event: InputEventKey) -> bool:
	if event.is_action_pressed("pause"):
		leave()
		return true
	if event.is_action_pressed("interact"):
		peel()
		return true
	return false

func drag(event: InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			turn.grab_focus()
			start=event.position
			origin=depth
			set_process(false)
		elif start.is_finite():
			var click=absf(event.position.y-start.y)<9.
			start=Vector2.INF
			if click: peel()
			else: set_open(depth>.5)
		tug.accept_event()
	elif event is InputEventMouseMotion and start.is_finite():
		depth=clampf(origin+(start.y-event.position.y)/FOLD.size.y,0.,1.)
		queue_redraw()
		tug.accept_event()

func peel():
	start=Vector2.INF
	set_open(not opened)

func set_open(value: bool):
	if opened!=value: sound.effect("desk_paper",-15,.89 if value else 1.08)
	opened=value
	prompt()
	set_process(true)

func _process(delta):
	var to=1. if opened else 0.
	depth=move_toward(depth,to,delta*1.65)
	queue_redraw()
	if depth==to: set_process(false)

func reply() -> Array:
	if old.sealed:
		return ["我也在门闩下垫了块铜。","听见你那边也响了三声，我才明白，","咱俩都在屋里。","","那天站在外面的是谁？"]
	return ["你拆铜片那天，","我把我这片磨成了一把钥匙。","","试过了，两扇门都能开。","水声是从你那间传来的。"]

func _draw():
	grain.seed=2041
	binding()
	letter(Vector2(82,79),"值 夜 簿",24,RED,Type.DISPLAY)
	letter(Vector2(198,79),"槐荫里    /    A02",16,PALE)
	letter(Vector2(453,79),"末班车",20,BLUE,Type.DISPLAY)
	rule(80,535,99,BLUE,1.5); rule(80,535,104)
	letter(Vector2(82,162),"最后一格",38,TEXT,Type.DISPLAY)
	for i in 2: rule(83,534,217+i*35)
	letter(Vector2(85,210),"到站时，值夜簿的封皮鼓了起来。",21,BLUE)
	letter(Vector2(85,245),"两页干纸中间，夹着一张湿的。",21,BLUE)
	dial_face(Vector2(305,397),old.black,old.red)
	letter(Vector2(80,549),"自抄存根    /    红字不抄",18,PALE,Type.BODY,450,HORIZONTAL_ALIGNMENT_CENTER)
	rule(80,535,574)
	var message="黑字一个没动。" if depth<.6 else "红字跳了一格。整整一百升。"
	letter(Vector2(84,618),message,23,SEP,Type.DISPLAY)
	letter(Vector2(656,79),"门缝来信    /    第四联",20,BLUE,Type.DISPLAY)
	plate(Vector2(656,108),518,true)
	clip(Vector2(1068,113))
	letter(Vector2(701,166),"槐荫水务",29,TEXT,Type.DISPLAY)
	letter(Vector2(925,167),"搬 离 结 算 联",18,BLUE)
	rule(692,1075,184,BLUE,1.5); rule(692,1075,188)
	letter(Vector2(699,221),"住址    槐荫里  A02",20,BLUE)
	seal(Vector2(1000,223),"空 户")
	letter(Vector2(700,282),"本次读数",18,BLUE)
	for j in 5:
		var last=j==4
		var x=805+j*36
		var rect=Rect2(x,248,34,48)
		draw_rect(rect,RED if last else TEXT)
		var glyph=str(old.red+1) if last else old.black[j]
		letter(Vector2(x,284),glyph,32,PAPER,Type.INDEX,34,HORIZONTAL_ALIGNMENT_CENTER)
		rule(x,x+34.,253,Color("ffffff48"))
	letter(Vector2(1002,282),"m³",26,TEXT,Type.INDEX)
	if depth>.65:
		draw_arc(Vector2(965,271),32.,-.6,TAU-.28,38,Color(SEP,smoothstep(.65,.95,depth)),1.85,true)
	var lines=reply()
	for i in lines.size():
		rule(693,1077,362+i*36)
		letter(Vector2(701,355+i*36),lines[i],21,BLUE if i<4 else SEP,Type.DISPLAY)
	carbon()

func carbon():
	# A folded-back lip travels with the finger; the ink itself remains
	# fixed to the page. No text teleports through the sheet on a slow drag.
	var t=depth
	var end=FOLD.end.y-(FOLD.size.y-11.)*t
	var bounds=Rect2(FOLD.position,Vector2(FOLD.size.x,end-FOLD.position.y))
	draw_rect(bounds.grow_individual(1,0,4,7),Color("302b2584"))
	draw_rect(bounds,Color("2a404b"))
	for i in 530:
		var at=Vector2(grain.randf_range(FOLD.position.x,FOLD.end.x-3.),grain.randf_range(FOLD.position.y,FOLD.end.y))
		if at.y<=end: draw_line(at,at+Vector2(2.,0.),Color("859a9356"),.85)
	if t<.32:
		var opacity=1.-smoothstep(.0,.29,t)
		for i in 12:
			var x=729+i*26.
			draw_line(Vector2(x,356),Vector2(x,392),Color(PAPER,opacity*.15))
		letter(Vector2(693,384),old.black+"    /    A02",24,Color(PAPER,opacity*.45),Type.INDEX,385,HORIZONTAL_ALIGNMENT_CENTER)
		letter(Vector2(693,443),"有字透了过来。",21,Color(PAPER,opacity),Type.DISPLAY,385,HORIZONTAL_ALIGNMENT_CENTER)
	var lip=10.+sin(t*PI)*29.
	draw_rect(Rect2(677,end-lip,416,lip),Color("48606a"))
	rule(677,1093,end-lip,Color("132f39"),2.)
	rule(677,1093,end-lip+2,Color("6d817e"))
	rule(677,1093,end,Color("9aa699"))
	var tab=Vector2(1056,end)
	draw_colored_polygon(PackedVector2Array([tab,tab+Vector2(37,-29),tab+Vector2(37,0)]),Color("a5b2aa"))
	draw_line(tab,tab+Vector2(37,-29),Color("152c36"),1.7,true)
