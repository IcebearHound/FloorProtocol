extends Control
## The enlarger projects exposure 甲. The movable lens sits on 乙. Manual
## marks are local until the resident files the pair at the physical bench.
const Job=preload("res://scripts/campaign/registry_job.gd")
const Type=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Serif=preload("res://assets/fonts/汇文明朝体.otf")
const BORDER=Color("111514")
const BAKELITE=Color("23322e")
const BONE=Color("faeacf")
const INK=Color("283832")
const RUST=Color("99382a")
const GOLD=Color("ffc479")
const SLATE=Color("244643")
const CARD=Color("e6d7b9")
const EXTENT=Vector2(1200,714)
const FRAME=Rect2(46,87,864,540)
const SUBJECTS=["门外   /   朝右看","窗内   /   正看着我"]
const RAD=94.
var marks=[false,false]
var crops=PackedStringArray()
var focus=FRAME.size*.5
var comparing=false
var filed=false
var help=false
var click_note=""
var c
var print_a: TextureRect
var rim: Control
var shader: ShaderMaterial
var save: Button
var assist: Button
var back: Button

func install(chapter):
	c=chapter
	name="PhotoBench"; custom_minimum_size=EXTENT
	size=EXTENT
	mouse_filter=MOUSE_FILTER_STOP
	c.panel_body.add_child(self)
	print_a=TextureRect.new()
	print_a.name="Film"
	print_a.texture=load("res://assets/cast_detail/registry/yard.res")
	print_a.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	print_a.position=FRAME.position; print_a.size=FRAME.size
	print_a.mouse_filter=MOUSE_FILTER_STOP
	print_a.clip_contents=true
	print_a.mouse_default_cursor_shape=CURSOR_CROSS
	print_a.gui_input.connect(on_plate)
	shader=ShaderMaterial.new()
	shader.shader=preload("res://shaders/inspection_loupe.gdshader")
	shader.set_shader_parameter("second",load("res://assets/cast_detail/registry/pane.res"))
	shader.set_shader_parameter("plate_size",FRAME.size)
	print_a.material=shader
	add_child(print_a)
	rim=Control.new()
	rim.mouse_filter=MOUSE_FILTER_IGNORE; rim.size=FRAME.size
	print_a.add_child(rim)
	rim.draw.connect(engrave_lens)
	back=keytop("Back",Rect2(1053,21,116,43),false,c.close_panel)
	assist=keytop("Assist",Rect2(958,570,195,48),false,suggest)
	save=keytop("File",Rect2(958,570,195,48),true,commit)
	Pad.watch(refresh)
	filed=Job.proven(c.public)
	if filed: marks=[true,true]
	refresh()

func keytop(key: String,extent: Rect2,brass: bool,callback: Callable) -> Button:
	var b=Button.new()
	b.name=key
	b.focus_mode=Control.FOCUS_ALL
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_override("font",Type.BODY)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",BORDER if brass else BONE)
	for mode in ["normal","hover","pressed","focus"]:
		var trim=StyleBoxFlat.new()
		trim.bg_color=GOLD if brass else Color("374942")
		trim.set_corner_radius_all(3)
		trim.border_width_bottom=3; trim.border_color=Color("100e0b94")
		if mode=="focus":
			trim.bg_color=Color.TRANSPARENT
			trim.border_color=BONE; trim.set_border_width_all(2)
		elif mode!="normal":
			b.add_theme_color_override("font_"+mode+"_color",BONE)
			trim.bg_color=RUST if mode=="pressed" else Color("406860")
		b.add_theme_stylebox_override(mode,trim)
	b.size=extent.size; b.position=extent.position
	b.pressed.connect(callback)
	add_child(b)
	return b

func refresh():
	if not is_instance_valid(save): return
	var marked=marks.count(true)
	var complete=marked==2
	save.visible=complete and not filed; assist.visible=not complete
	back.text="收起   "+Pad.label("Esc")
	save.text="收进证据册" if Pad.active else "收进证据册   E"
	assist.text="收起提示" if help else "找不到？"
	shader.set_shader_parameter("revealed",complete)
	shader.set_shader_parameter("comparing",comparing)
	accessibility_name="槐荫照相馆，07 号底片。镜内是晚一秒的曝光。找到并标出两张脸。已标出 %d 处。"%marked
	for i in 2:
		if marks[i]: accessibility_name+=SUBJECTS[i]+"。"
	if not click_note.is_empty(): accessibility_name+=click_note
	queue_redraw()
	rim.queue_redraw()

func look(point: Vector2):
	focus=point.clamp(Vector2.ZERO,FRAME.size)
	shader.set_shader_parameter("center",focus/FRAME.size)
	rim.queue_redraw()

func suggest():
	help=not help; click_note=""
	if help:
		# Point to the panels, not a solved mark. Faces still require inspection.
		look(Vector2(FRAME.size.x*.50,236.))
	refresh()

func match_face() -> int:
	return Job.face_at(focus.round())

func mark():
	if comparing or marks.count(true)==2: return
	var i=match_face()
	if i<0: click_note="把镜心移到脸上。"
	elif marks[i]: click_note="这张脸已经圈过了。"
	else:
		marks[i]=true
		crops.append("%d,%d"%[roundi(focus.x),roundi(focus.y)])
		click_note=""
		c.game.sound.ui("confirm")
	refresh()

func compare(on: bool):
	if comparing==on: return
	comparing=on; refresh()

func on_plate(event: InputEvent):
	if event is InputEventMouseMotion: look(event.position)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			look(event.position); mark()
		elif event.button_index==MOUSE_BUTTON_RIGHT: compare(event.pressed)
		else: return
	else: return
	print_a.accept_event()

func key_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed: compare(false)
	if not event is InputEventKey or event.is_command_or_control_pressed() or event.alt_pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_SPACE:
		if not event.echo: compare(event.pressed)
		return true
	if not event.pressed: return false
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
		if not event.echo and not comparing:
			if marks.count(true)==2:
				if filed: c.close_panel()
				else: commit()
			else: mark()
		return true
	match code:
		KEY_LEFT,KEY_A: look(focus+Vector2.LEFT*26)
		KEY_RIGHT,KEY_D: look(focus+Vector2.RIGHT*26)
		KEY_UP,KEY_W: look(focus+Vector2.UP*26)
		KEY_DOWN,KEY_S: look(focus+Vector2.DOWN*26)
		_: return false
	return true

func commit():
	if filed or not marks[0] or not marks[1] or not is_visible_in_tree() or c.modal_key!=Job.MODAL: return
	var director=c
	director.close_panel()
	# Drive the original ray and room validation after releasing the pointer.
	if not Job.proven(director.public): director.request(Job.ACTION,",".join(crops),Job.ROOM)

func letter(x: float,y: float,value: String,px=18,tone=BONE,face=Type.BODY):
	draw_string(face,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func screw(at: Vector2):
	draw_circle(at+Vector2(0,1),6.,BORDER,true,-1,true)
	draw_circle(at-Vector2(0,.6),5.,Color("ac8b60"),true,-1,true)
	draw_line(at+Vector2(-3,2),at+Vector2(3,-3),BORDER,1.7,true)

func machine():
	var end=EXTENT
	draw_rect(Rect2(Vector2(-1100,-800),Vector2(3400,2390)),Color("070906bb"))
	draw_rect(Rect2(1,6,end.x-2,end.y-5),Color("080b0a"))
	draw_rect(Rect2(0,0,end.x,end.y-7),BAKELITE)
	draw_rect(Rect2(4,4,end.x-8,end.y-15),Color("534e3f"),false,2)
	for i in 98:
		var y=7.2+7.*i
		draw_line(Vector2(7,y),Vector2(1192,y),Color("0a18130d"))
	for x in [17.,1182.]:
		for y in [18.,690.]: screw(Vector2(x,y))
	draw_rect(FRAME.grow(14),Color("0d1210"))
	draw_rect(FRAME.grow(17),Color("716d54"),false,1.)
	for y in [73.,632.]:
		for i in 38:
			draw_rect(Rect2(49.+i*22.9,y,11,7),Color("d2c49d"))
	var lamp=GOLD if comparing else Color("96f2d0")
	draw_circle(Vector2(421,44),9.,BORDER,true,-1,true)
	draw_circle(Vector2(421,43),5.,lamp,true,-1,true)
	letter(45,54,"槐荫照相馆",29,BONE,Serif)
	letter(220,53,"07     /     A02",21,GOLD,Type.INDEX)
	letter(445,53,"镜内   甲" if comparing else "镜内   乙",19,lamp)
	letter(536,53,"16 : 04 : 20" if comparing else "16 : 04 : 21",22,lamp,Type.INDEX)
	var changed=marks.count(true)==2 and not comparing
	letter(708,53,"底片   乙" if changed else "底片   甲",19)
	letter(796,53,"16 : 04 : 21" if changed else "16 : 04 : 20",22,BONE,Type.INDEX)
	if Pad.active:
		letter(47,681,"左摇杆   移动放大镜            A   标记人脸            按住 LT   对照甲片",18)
	else:
		letter(47,681,"移动鼠标或方向键   移镜           左键 / E   标记人脸           按住右键或空格   对照甲片",18)
	letter(946,681,"两次曝光    /    间隔一秒",17,GOLD)

func record():
	var at=Vector2(949,91)
	draw_rect(Rect2(950,94,217,457),BORDER)
	draw_colored_polygon(PackedVector2Array([at,Vector2(1162,88),Vector2(1162,539),Vector2(1146,546),Vector2(1102,540),Vector2(1031,546),Vector2(997,541),Vector2(947,546)]),CARD)
	for i in 9:
		draw_circle(Vector2(967+22*i,103),3.4,Color("35433a"),true,-1.,true)
	letter(970,158,"洗印单",33,INK,Serif)
	letter(1091,157,"№ 07",20,RUST,Serif)
	draw_line(Vector2(967,172),Vector2(1142,172),INK,1.7)
	draw_line(Vector2(967,177),Vector2(1142,177),INK)
	letter(967,211,"圈出乙片里的人脸",19,INK)
	letter(968,245,"松开再看乙片。" if comparing else "两张脸同时出现。" if marks.count(true)==2 else "镜外是前一秒。",17,SLATE)
	for i in 2:
		var y=297.+i*50
		if marks[i]:
			draw_arc(Vector2(982,y-6),13.,.32,TAU+.7,48,RUST,1.8,true)
			letter(978,y,str(i+1),17,RUST,Type.INDEX)
		else:
			draw_rect(Rect2(973,y-16,18,18),Color("80765b"),false,1.)
		letter(1006,y,SUBJECTS[i] if marks[i] else "待核对",17,INK if marks[i] else Color("726752"))
		draw_dashed_line(Vector2(969,y+17),Vector2(1140,y+17),Color("715b448a"),1.,5.)
	if marks.count(true)==2:
		letter(968,404,"门一直关着。",22,INK,Serif)
		letter(968,438,"两个都是他。",22,RUST,Serif)
		draw_set_transform(Vector2(1068,493),-.112)
		for border in [0.,4.]: draw_rect(Rect2(-73+border,-25+border,146-2*border,50-2*border),RUST,false,1.8 if border<2 else 1.)
		draw_string(Serif,Vector2(-65,8),"已  归  档" if filed else "一 式 两 份",HORIZONTAL_ALIGNMENT_CENTER,130,22,RUST)
		draw_set_transform(Vector2.ZERO)
	else:
		letter(968,407,click_note if not click_note.is_empty() else "只收了一个人的钱。",17,RUST)
		letter(968,449,"看门口和窗后。" if help else "蜡封还是温的。",18,INK)
		letter(968,509,"已圈出",17,SLATE)
		letter(1075,509,str(marks.count(true))+"   /   2",22,RUST,Type.INDEX)
	if filed: letter(973,600,"两张底片已留存",19,GOLD)

func _draw():
	machine()
	record()

func engrave_lens():
	for i in 2:
		var at=Job.EYES[i]*FRAME.size
		if marks[i]:
			rim.draw_arc(at,34.,-.41,TAU-.24,56,Color("561818"),3.,true)
			rim.draw_arc(at+Vector2(1,1),32.,2.38,TAU+2.16,54,Color("ff6f46"),2.,true)
		elif help:
			rim.draw_dashed_line(Vector2(at.x-76,336),Vector2(at.x+76,336),GOLD,2.,8.)
			rim.draw_line(Vector2(at.x-76,336),Vector2(at.x-76,311),GOLD,2.)
			rim.draw_line(Vector2(at.x+76,336),Vector2(at.x+76,311),GOLD,2.)
	var shaft=Vector2(.783,.622)
	if focus.x>FRAME.size.x*.56: shaft.x=-shaft.x
	var stem=focus+shaft*(RAD-1.)
	var handle=focus+shaft*(RAD+98.)
	rim.draw_line(stem,handle,BORDER,24.,true)
	rim.draw_line(stem,handle,Color("4f3426"),18.,true)
	rim.draw_line(stem+shaft*15,handle,Color("86614b"),5.,true)
	rim.draw_line(stem,stem+shaft*22,Color("c09963"),20.,true)
	for t in [27.,32.,36.,87.]: rim.draw_line(stem+shaft*t,stem+shaft*(t+2),BORDER,22.,true)
	rim.draw_arc(focus,97.,0.,TAU,100,BORDER,11.,true)
	rim.draw_arc(focus,97.,0.,TAU,100,Color("876944"),6.5,true)
	rim.draw_arc(focus,99.,2.32,5.93,75,Color("f3d69f"),2.6,true)
	rim.draw_arc(focus,94.,-.24,2.14,56,Color("ceb079"),2.,true)
	rim.draw_arc(focus,93.,0.,TAU,100,Color("1c211e"),1.7,true)
	var hot=match_face()
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
		var a=focus+dir*24; var b=a+dir*11
		rim.draw_line(a,b,BORDER,3.,true)
		rim.draw_line(a,b,GOLD if hot>=0 and not comparing else BONE,1.5,true)
