extends Control
## A left-side elevation, looking from the user's thumb. Buttons light
## locally while the cursor is free; this never sends an interaction.
const Ink=preload("res://scripts/registry_skin.gd")
const Mouse=preload("res://scripts/field_mouse.gd")
const GOLD=Color("ffc485")
const PAPER=Color("e6deca")
const EDGE=Color("87837a")
const CASE=Color("33383b")
const WELL=Color("101316")
var lights={}
var last=0
var wheel=0
var console

func attach(page: Control,driver):
	console=driver
	name="MouseStation"
	custom_minimum_size.y=223
	mouse_filter=MOUSE_FILTER_IGNORE
	page.add_child(self)
	visibility_changed.connect(sync)
	sync()

func sync():
	lights.clear()
	wheel=0
	set_process(false)
	set_process_input(is_visible_in_tree())
	update_names()

func update_names():
	var copy=[]
	for i in 2:
		copy.append("侧键 %d，%s"%[4+i,Mouse.TITLES[Mouse.KEYS.find(console.keys[i])]])
	accessibility_name="，".join(copy)
	queue_redraw()

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: sync()

func _input(event: InputEvent):
	if not event is InputEventMouseButton or not is_visible_in_tree(): return
	var id=event.button_index
	if id in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if not event.pressed: return
		last=Time.get_ticks_msec()
		wheel=1 if id==MOUSE_BUTTON_WHEEL_UP else -1
		set_process(true)
	elif event.pressed: lights[id]=true
	else: lights.erase(id)
	queue_redraw()

func _process(_dt):
	if Time.get_ticks_msec()-last<190: return
	set_process(false)
	wheel=0
	queue_redraw()

static func stroke(path: Array) -> PackedVector2Array:
	var line=PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var command=path[i]
		if command is Vector2: line.append(command)
		else:
			var anchor=line[-1]
			for j in range(1,17):
				line.append(anchor.bezier_interpolate(command[0],command[1],command[2],float(j)/16.))
	return line

func plate(nodes: Array,fill: Color,ink=EDGE,thick=1.25):
	var curve=stroke(nodes)
	draw_colored_polygon(curve,fill)
	curve.append(curve[0])
	draw_polyline(curve,ink,thick,true)

func key(index: int,at: Vector2,label: Vector2):
	var live=lights.has(Mouse.BUTTONS[index])
	var face=GOLD if live else CASE
	draw_polyline(PackedVector2Array([at,at+Vector2((-1 if index==0 else 1)*32,45),Vector2(label.x,label.y-27)]),GOLD if live else EDGE,1.55,true)
	draw_circle(at,4,GOLD,true,-1,true)
	draw_circle(label,24,face,true,-1,true)
	draw_arc(label,24,0.,TAU,36,GOLD,1.75,true)
	draw_string(Ink.INDEX,label+Vector2(-22,9),str(4+index),HORIZONTAL_ALIGNMENT_CENTER,44,27,WELL if live else GOLD)
	var what=Mouse.TITLES[Mouse.KEYS.find(console.keys[index])].get_slice("　",0)
	var corner=Vector2(label.x-80.,label.y-49.)
	draw_string(Ink.INDEX if what in ["Shift","Ctrl","Tab","Alt","E","Q","F","J","B","R"] else Ink.BODY,corner,what,HORIZONTAL_ALIGNMENT_CENTER,160,20,GOLD if live else PAPER)

func _draw():
	draw_set_transform(Vector2((size.x-692.)*.5,2.))
	# Cable, split shoe and stepped sole.
	draw_polyline(stroke([Vector2(532,117),[Vector2(602,111),Vector2(576,57),Vector2(677,67)]]),WELL,9.,true)
	draw_polyline(stroke([Vector2(532,115),[Vector2(602,109),Vector2(576,55),Vector2(677,65)]]),EDGE,1.2,true)
	draw_line(Vector2(151,162),Vector2(542,162),Color("746e66"),1.25,true)
	plate([Vector2(158,117),Vector2(534,113),Vector2(530,142),Vector2(484,157),Vector2(194,157),Vector2(158,144)],WELL)
	for start in [195,425]:
		draw_rect(Rect2(start,157,60,5),EDGE)
	# Injection-moulded shells.
	plate([Vector2(150,121),[Vector2(160,56),Vector2(238,16),Vector2(305,21)],[Vector2(381,24),Vector2(457,61),Vector2(535,91)],Vector2(539,117),Vector2(532,139),Vector2(479,152),Vector2(191,152),Vector2(150,140)],CASE,PAPER)
	plate([Vector2(155,116),[Vector2(229,47),Vector2(313,76),Vector2(414,92)],Vector2(535,111),Vector2(528,135),Vector2(477,148),Vector2(193,148),Vector2(155,137)],Color("202427"))
	draw_polyline(stroke([Vector2(169,85),[Vector2(201,36),Vector2(270,16),Vector2(329,27)]]),EDGE,2.3,true)
	var rolling=wheel!=0 or lights.has(MOUSE_BUTTON_MIDDLE)
	plate([Vector2(421,61),[Vector2(428,33),Vector2(474,42),Vector2(472,76)]],GOLD if rolling else WELL,PAPER)
	for n in 8:
		var a=-2.72+float(n)*.32
		var axis=Vector2.from_angle(a)
		draw_line(Vector2(446,69)+axis*18,Vector2(446,69)+axis*22,CASE if rolling else EDGE,2,true)
	plate([Vector2(382,38),[Vector2(443,48),Vector2(498,72),Vector2(541,87)],Vector2(541,96),Vector2(479,80),Vector2(375,55)],Color("b1a997") if lights.has(MOUSE_BUTTON_RIGHT) else WELL)
	plate([Vector2(365,37),[Vector2(426,51),Vector2(481,78),Vector2(541,91)],Vector2(541,106),Vector2(382,78),Vector2(365,66)],GOLD if lights.has(MOUSE_BUTTON_LEFT) else Color("464c50"),PAPER)
	# Recessed near-side rockers. Rear is OS back (X1), front is X2.
	for i in 2:
		var x=304+67*i; var y=76+10*i
		var lit=lights.has(Mouse.BUTTONS[i])
		plate([Vector2(x,y),Vector2(x+61,y+9),Vector2(x+56,y+26),Vector2(x-4,y+18)],GOLD if lit else WELL,GOLD,1.6)
		draw_line(Vector2(x+8,y+11),Vector2(x+45,y+16),WELL if lit else EDGE,1.4,true)
	for i in 3:
		for j in 16:
			draw_circle(Vector2(194+j*6+i*2,116+i*6),1.3,EDGE,true,-1,true)
	for j in 8:
		draw_line(Vector2(462+j*6,122),Vector2(457+j*6,133),EDGE,1.15,true)
	key(0,Vector2(332,90),Vector2(108,172))
	key(1,Vector2(398,100),Vector2(589,182))
