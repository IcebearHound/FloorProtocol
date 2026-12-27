extends Control
## Keep the cassette, reel centres, phosphor and controls in the same
## 960 x 640 coordinate system as the two scanned surfaces.
const Bank=preload("res://scripts/shift_tapes.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const BASE=Vector2(240,130)
const SHELL=Rect2(BASE,Vector2(960,640))
const MINT=Color("aff4c4")
const DIM=Color("8daf99")
const PALE=Color("f2e4c4")
const GOLD=Color("ffc380")
const DARK=Color("171b18")
const OSC=Rect2(752,378,389,68)
var deck
var tape: Texture2D
var metal: Texture2D
var mask: ColorRect
var head: Control
var run: Button
var back: Button
var slots: Array[Button]=[]

func prepare_texture():
	if not tape: tape=load("res://assets/night_round/field_tape.png")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE

func key_style(fill: Color,edge: Color,depth: int) -> StyleBoxFlat:
	var box=StyleBoxFlat.new()
	box.bg_color=fill
	box.set_corner_radius_all(4)
	box.border_color=edge
	box.set_border_width_all(1); box.border_width_bottom=depth
	box.shadow_color=Color(0,0,0,.62); box.shadow_size=2
	return box

func key(id: String,title: String,rect: Rect2,press: Callable,bright=false) -> Button:
	var b=Button.new(); b.name=id; b.text=title
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.focus_mode=FOCUS_NONE; b.accessibility_name=title
	b.add_theme_font_override("font",Ink.BODY); b.add_theme_font_size_override("font_size",18)
	var base=Color("d8c7a5") if bright else Color("333531")
	var ink=DARK if bright else PALE
	b.add_theme_color_override("font_color",ink)
	b.add_theme_color_override("font_hover_color",DARK)
	b.add_theme_color_override("font_pressed_color",DARK)
	b.add_theme_stylebox_override("normal",key_style(base,Color("71644d") if bright else Color("171810"),5))
	b.add_theme_stylebox_override("hover",key_style(Color("f6cd89"),Color("8c6837"),5))
	b.add_theme_stylebox_override("pressed",key_style(Color("e8a965"),Color("89562a"),2))
	b.position=rect.position+BASE; b.size=rect.size
	b.pressed.connect(press)
	add_child(b)
	return b

func build():
	if mask: return
	prepare_texture()
	Caps.watch(refresh_labels)
	metal=load("res://assets/night_round/reel_bridge.png")
	mask=ColorRect.new(); mask.name="TapeCaseShadow"; mask.color=Color("080807cc")
	mask.mouse_filter=MOUSE_FILTER_STOP
	mask.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not SHELL.has_point(get_global_transform_with_canvas().affine_inverse()*event.position):
			deck.close_case())
	deck.add_child(mask); deck.move_child(mask,0)
	head=Control.new(); head.name="MagneticHead"; head.mouse_default_cursor_shape=CURSOR_HSIZE
	head.mouse_filter=MOUSE_FILTER_STOP; head.mouse_force_pass_scroll_events=false
	head.position=OSC.position; head.size=OSC.size; head.accessibility_name="拖动磁头定位"
	head.gui_input.connect(deck.reel_input)
	add_child(head)
	back=key("CloseTapeCase","返回背包",Rect2(772,39,131,47),deck.close_case)
	run=key("RollTape","暂停",Rect2(170,415,146,56),deck.toggle_run,true)
	key("RunFromStart","倒回带头",Rect2(40,415,121,56),func():deck.pick(deck.selected))
	key("BackTwoSeconds","退 2 秒",Rect2(325,415,114,56),func():deck.locate(deck.elapsed-2.))
	key("SkipTwoSeconds","进 2 秒",Rect2(448,415,114,56),func():deck.locate(deck.elapsed+2.))
	for id in Bank.KEYS.size():
		var b=key("Original%02d"%(id+1),"%02d   %s"%[id+1,Bank.LABELS[id]],slot(id),deck.pick.bind(id))
		slots.append(b)

func fold():
	if mask: mask.hide()
	for control in get_children(): control.hide()

func unfold():
	mask.show()
	for control in get_children(): control.show()

func update_keys():
	if not run: return
	run.text="重播" if not deck.playing else "继续" if deck.held else "暂停"
	run.accessibility_name=run.text
	refresh_labels()
	for i in slots.size():
		var b=slots[i]
		b.visible=i in deck.originals
		var loaded=deck.selected==i
		b.accessibility_name=("当前原带 " if loaded else "听 ")+b.text
		b.add_theme_color_override("font_color",DARK if loaded else PALE)
		b.add_theme_stylebox_override("normal",key_style(Color("d6b67e") if loaded else Color("31342f"),Color("906237") if loaded else Color("161811"),2 if loaded else 5))

func refresh_labels():
	if back:
		back.text=Caps.label("Esc")+"  返回背包"
		back.accessibility_name=back.text

func slot(id: int) -> Rect2:
	return Rect2(40+178*id,534,167,60)

func line(at: Vector2,words: String,px: int,ink: Color,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT,font: Font=Ink.BODY):
	draw_string(font,at,words,align,width,px,ink)

static func stamp(value: float) -> String:
	return "%02d:%02d"%[floori(value/60.),floori(value)%60]

func cassette(rect: Rect2,big: bool):
	draw_texture_rect(tape,rect,false)
	var s=rect.size
	var id=deck.selected
	for x in [.282,.714]:
		var center=rect.position+s*Vector2(x,.454)
		var r=.047*s.x
		draw_circle(center,r,Color("171a18"),true,-1,true)
		if not big: continue
		var phase=deck.elapsed*(4.5 if x<.5 else 4.15)
		for i in 6:
			var a=Vector2.from_angle(phase+i*TAU/6.)
			draw_line(center+a*r*.63,center+a*r*.99,Color("baaf96"),4.5,true)
		draw_circle(center,r*.35,Color("080b0a"),true,-1,true)
		draw_line(center+Vector2.from_angle(phase)*r*.29,center+Vector2.from_angle(phase)*r*.62,Color("f4dbad"),2.2,true)
	if big:
		var pen=Color("493224")
		line(rect.position+Vector2(38,64),"%02d"%[id+1],35,pen,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
		line(rect.position+Vector2(106,62),Bank.LABELS[id],25,pen)
		line(rect.position+Vector2(257,60),"A",25,pen,42,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
		line(rect.position+Vector2(78,156),"槐 荫 里    /    夜 班 留 声",15,pen)
	else:
		line(rect.position+Vector2(9,18),"%02d"%(id+1),14,Color("412a22"),-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)

func paint_signal():
	var progress=deck.elapsed/maxf(.01,deck.duration)
	var middle=OSC.get_center().y
	var hot=OSC.has_point(Caps.pointer_at(self)) or deck.scrubbing
	if hot: draw_rect(OSC,Color(MINT,.065))
	for i in deck.peaks.size():
		var x=OSC.position.x+(i+.5)*OSC.size.x/deck.peaks.size()
		var amp=maxf(1.5,26.*deck.peaks[i])
		draw_line(Vector2(x,middle-amp),Vector2(x,middle+amp),MINT if x<=OSC.position.x+progress*OSC.size.x else Color("57745a"),2.5)
	for stop in Bank.CUES[deck.selected]:
		var x=OSC.position.x+OSC.size.x*stop[0]/deck.duration
		draw_rect(Rect2(x,OSC.position.y+1,2,4),Color("c4b087"))
	var cursor_x=OSC.position.x+progress*OSC.size.x
	draw_rect(Rect2(cursor_x-1,OSC.position.y,2,OSC.size.y),GOLD)
	draw_circle(Vector2(cursor_x,OSC.end.y-1),4 if hot else 3,GOLD)

func desk(subtitle: String):
	draw_texture_rect(metal,SHELL,false)
	var pilot=BASE+Vector2(55.5,65.5)
	if deck.playing and not deck.held:
		for r in [19.,15.,12.]: draw_circle(pilot,r,Color("ff612721"))
		draw_circle(pilot,7,Color("e7643a"),true,-1,true)
		draw_circle(pilot-Vector2(1,2),4.6,Color("ffce93"),true,-1,true)
	line(BASE+Vector2(89,73),"夜 班 录 音 机",27,PALE)
	line(BASE+Vector2(313,71),"07    /    FIELD  RECORDER",19,Color("d1bd92"),-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
	cassette(Rect2(BASE+Vector2(68,144),Vector2(342,228)),true)
	var label="已到带尾" if not deck.playing else "定位" if deck.scrubbing else "暂停" if deck.held else "播放"
	line(BASE+Vector2(514,189),label,17,MINT)
	line(BASE+Vector2(614,190),stamp(deck.elapsed)+"   /   "+stamp(deck.duration),23,MINT,284,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	line(BASE+Vector2(513,233),subtitle,21,Color("dff3d3"),388)
	paint_signal()
	line(BASE+Vector2(513,350),"拖动波形定位",15,DIM)
	line(BASE+Vector2(663,350),"%s  /  %s"%[Bank.LABELS[deck.selected],"老程"],16,DIM,235,HORIZONTAL_ALIGNMENT_RIGHT)
	line(BASE+Vector2(629,454),"原带",17,PALE)
	line(BASE+Vector2(681,456),"%02d"%deck.originals.size(),22,GOLD,37,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	for i in 5:
		var origin=slot(i).position+BASE
		var loaded=deck.selected==i
		if i not in deck.originals:
			draw_rect(Rect2(origin+Vector2(3,21),Vector2(156,10)),Color("14130ebf"))
			draw_rect(Rect2(origin+Vector2(3,30),Vector2(156,1)),Color("957c51bb"))
		draw_rect(Rect2(origin+Vector2(4,-10),Vector2(157,3)),GOLD if loaded else Color("140f0db4"))
		draw_rect(Rect2(BASE+Vector2(739+i*35,439),Vector2(27,9)),GOLD if i in deck.originals else Color("161510c4"))

func strip(subtitle: String):
	var left=Vector2(473,656)
	if deck.award>0.:
		draw_rect(Rect2(left-Vector2(0,35),Vector2(494,32)),Color("16332ded"))
		line(left+Vector2(0,-12),"封存三盘    /    监控净化 95 秒    ·    交接  +45 秒",16,MINT,494,HORIZONTAL_ALIGNMENT_CENTER)
	if deck.selected<0: return
	draw_rect(Rect2(left,Vector2(494,86)),Color("0c1010ed"))
	cassette(Rect2(left+Vector2(10,11),Vector2(96,64)),false)
	line(left+Vector2(121,29),"老程   /   "+Bank.LABELS[deck.selected],16,GOLD)
	line(left+Vector2(337,30),stamp(deck.elapsed)+"   /   "+stamp(deck.duration),18,DIM,139,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	line(left+Vector2(121,61),subtitle,19,Ink.INK,358)
	draw_rect(Rect2(left.x,left.y+82,494,3),Color("443f34"))
	draw_rect(Rect2(left.x,left.y+82,494.*deck.elapsed/deck.duration,3),GOLD)

func _draw():
	if not deck: return
	var subtitle=""
	if deck.selected>=0:
		subtitle=Bank.CUES[deck.selected][Bank.cue(deck.selected,deck.elapsed)][1]
	if deck.open and deck.selected>=0: desk(subtitle)
	else: strip(subtitle)
