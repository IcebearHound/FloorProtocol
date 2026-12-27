extends Control
## A passive instrument. Listen ahead of the game's normal dispatch, but
## never claim a press, move focus, write a preference or drive a motor.
const Ink=preload("res://scripts/registry_skin.gd")
const Thumb=preload("res://scripts/campaign/thumbstick.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const GOLD=Color("ffc485")
const GREEN=Color("98dfc6")
const WELL=Color("101316")
const RIM=Color("817d73")
const BASE=Vector2(360,232)
const ROWS=9
const HANDSET_WIDTH=638.
const DESK_HEIGHT=287.
const DESK_FONT=21
const BUTTONS={
	JOY_BUTTON_BACK:"View",JOY_BUTTON_START:"Menu",
	JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",
	JOY_BUTTON_LEFT_STICK:"L3",JOY_BUTTON_RIGHT_STICK:"R3",
	JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",
	JOY_BUTTON_DPAD_UP:"↑",JOY_BUTTON_DPAD_DOWN:"↓",JOY_BUTTON_DPAD_LEFT:"←",JOY_BUTTON_DPAD_RIGHT:"→"
}
const PARTS={
	"LT":Vector2(92,15),"RT":Vector2(268,15),"LB":Vector2(85,42),"RB":Vector2(275,42),
	"左杆":Vector2(82,102),"右杆":Vector2(226,151),"View":Vector2(143,91),"Menu":Vector2(217,91),
	"X":Vector2(250,103),"Y":Vector2(278,75),"A":Vector2(278,131),"B":Vector2(306,103),
	"←":Vector2(112,151),"→":Vector2(154,151),"↑":Vector2(133,130),"↓":Vector2(133,172)
}
const COLOURS={"A":GREEN,"B":Color("ffa08f"),"Y":Color("ffd888"),"X":Color("a4ccfa")}
const KEYS=["LT","LB","左杆","L3","↑","←","→","↓","View","RT","RB","右杆","R3","Y","X","B","A","Menu"]
# Full-size type and controls are drawn above this inert moulding. The
# grips have their own rubber insets and the face has an inset metal seam.
const MOULD="""<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="696" viewBox="0 0 360 232">
<defs>
<linearGradient id="body" x1="0" y1="0" x2=".05" y2="1">
<stop stop-color="#767775"/><stop offset=".08" stop-color="#505459"/><stop offset=".39" stop-color="#363b41"/><stop offset="1" stop-color="#171c21"/></linearGradient>
<linearGradient id="grip" x1="0" y1="0" x2="1" y2=".3">
<stop stop-color="#414547"/><stop offset=".22" stop-color="#23282c"/><stop offset="1" stop-color="#14181b"/></linearGradient>
<g id="left">
<path d="M31 103Q33 160 82 172L58 207C41 236 10 225 13 199Q16 146 31 103Z" fill="url(#grip)" stroke="#16191c" stroke-width="2"/>
<path d="M32 112Q37 157 80 173M54 206Q39 228 23 211" stroke="#969287" fill="none" opacity=".65"/>
<path d="M26 151l11-6m-13 14 17-9m-18 17 23-12m-24 20 29-15m-30 23 35-18m-36 26 41-21m-40 28 39-20m-37 27 31-16m-26 21 20-10" stroke="#5b5c5d" stroke-width="2" stroke-linecap="round" opacity=".4"/>
<path d="M43 73Q58 54 85 54L115 54" stroke="#b8ad94" fill="none" stroke-width="1.4"/>
<circle cx="90" cy="159" r="4" fill="#17191b"/><circle cx="90" cy="159" r="2.7" fill="#948776"/><path d="M88 160l4-2" stroke="#221f1c" stroke-width="1.2"/>
</g></defs>
<path d="M57 37Q89 27 122 45L238 45Q271 27 303 37L310 78H50Z" fill="#151819" stroke="#6b655e"/>
<path d="M180 54L91 47C48 43 35 75 24 112Q9 162 9 197C9 230 45 240 63 213L94 172Q132 194 160 173H200Q228 194 266 172L297 213C315 240 351 230 351 197Q351 162 336 112C325 75 312 43 269 47Z" fill="url(#body)" stroke="#aba494" stroke-width="2" stroke-linejoin="round"/>
<use href="#left" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#left"/>
<use href="#left" transform="translate(360 0) scale(-1 1)" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#left"/>
<path d="M124 52L145 67H215L236 52M163 169H197" stroke="#7b776f" stroke-width="1.5" fill="none"/>
<path d="M168 129h24m-24 6h24m-24 6h24" stroke="#1a1e21" stroke-linecap="round" stroke-width="3"/>
<circle cx="180" cy="88" r="18" fill="#181a1d" stroke="#8d7c68" stroke-width="1.7"/>
<circle cx="180" cy="88" r="14" fill="#22272a" stroke="#544739"/>
</svg>"""
static var shell: Texture2D
var game
var route=false
var portable=false
var held={}
var left=Vector2.ZERO
var right=Vector2.ZERO
var triggers={"LT":0.,"RT":0.}
var hover=""
var trial=""
var drag_axis=Vector2.ZERO
var device=-1
var words={}

func attach(parent: Control,g,phone=false):
	game=g
	route=is_instance_valid(g.campaign) and (g.campaign.enabled or g.phase=="menu")
	portable=phone
	name="PadStation"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_PASS
	focus_mode=FOCUS_NONE
	custom_minimum_size.y=DESK_HEIGHT
	parent.add_child(self)
	resized.connect(arrange)
	visibility_changed.connect(sync)
	mouse_exited.connect(clear_pointer)
	Input.joy_connection_changed.connect(connection)
	arrange()
	sync()

func sync():
	reset()
	set_process_input(is_visible_in_tree())
	if is_visible_in_tree():
		if not shell:
			var image=Image.new()
			if image.load_svg_from_string(MOULD)==OK: shell=ImageTexture.create_from_image(image)
		refresh()

func refresh():
	words={
		"左杆":"移动","右杆":"转动视角","L3":"点按奔跑" if game.tap_to_run else "按住奔跑",
		"R3":"按住回望" if route else "—","LT":"按住细看" if route else "使用物品","RT":"互动",
		"LB":"手机" if route else "终端","RB":"背包","View":"辅助遥控器","Menu":"暂停",
		"↑":"监控" if route else "值班簿","↓":"按住补给" if route else "—",
		"←":"收回 / 关闭" if route else "转身","→":"放下一件",
		"A":"跳跃","B":"点按蹲下" if game.tap_to_crouch else "按住蹲下",
		"X":"次要操作" if route else "出示证件","Y":"手电"
	}
	if route and game.phase=="playing" and not game.campaign.active and game.guidance.campaign_facility():
		words.merge({"左杆":"移动 / 侧闪","R3":"推开","LT":"使用物品","↑":"路线图","↓":"—","←":"转身","→":"放下一件","X":"出示证件","Y":"手电"},true)
	var labels=PackedStringArray()
	for key in KEYS:
		if words[key]!="—": labels.append(key+" "+words[key])
	accessibility_name="，".join(labels)
	queue_redraw()

func reset():
	device=-1
	clear_pointer()
	held.clear()
	left=Vector2.ZERO; right=Vector2.ZERO
	triggers.LT=0.; triggers.RT=0.
	queue_redraw()

func connection(id: int,connected: bool):
	if not connected and device==id: reset()

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: reset()

func _input(event: InputEvent):
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton): return
	if device!=event.device:
		if event is InputEventJoypadButton and not event.pressed: return
		if event is InputEventJoypadMotion and absf(event.axis_value)<.32: return
		reset()
		device=event.device
	if event is InputEventJoypadButton:
		if not BUTTONS.has(event.button_index): return
		var code=BUTTONS[event.button_index]
		if event.pressed: held[code]=true
		else: held.erase(code)
	else:
		var value=clampf(event.axis_value,-1.,1.)
		match event.axis:
			JOY_AXIS_LEFT_X: left.x=value
			JOY_AXIS_LEFT_Y: left.y=value
			JOY_AXIS_RIGHT_X: right.x=value
			JOY_AXIS_RIGHT_Y: right.y=value
			JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT:
				var code="LT" if event.axis==JOY_AXIS_TRIGGER_LEFT else "RT"
				triggers[code]=maxf(0.,value)
				if value>(.28 if held.has(code) else .52): held[code]=true
				else: held.erase(code)
			_: return
	queue_redraw()

func narrow() -> bool: return portable or size.x<HANDSET_WIDTH

func plate() -> Rect2:
	var width=minf(340.,size.x-8.) if narrow() else minf(435.,size.x-348.)
	var extent=BASE*maxf(width/BASE.x,0.)
	return Rect2((size.x-extent.x)*.5,2. if narrow() else (DESK_HEIGHT-extent.y)*.5,extent.x,extent.y)

func arrange():
	if size.x<=0.: return
	custom_minimum_size.y=ceilf(plate().end.y)+ROWS*29.+9. if narrow() else DESK_HEIGHT
	queue_redraw()

func lane(index: int) -> Rect2:
	var compact=narrow()
	var stride=29. if compact else (DESK_HEIGHT-8.)/ROWS
	var width=floorf(size.x*.5 if compact else plate().position.x-2.)
	var y=(ceilf(plate().end.y)+6. if compact else 4.)+(index%ROWS)*stride
	return Rect2(0. if index<ROWS else size.x-width,y,width,stride)

func piece(at: Vector2) -> String:
	var rect=plate()
	if rect.has_point(at):
		var local=(at-rect.position)*BASE.x/rect.size.x
		for key in PARTS:
			var diff=local-PARTS[key]
			if key in ["LB","RB","LT","RT"]:
				if absf(diff.x)<=34. and absf(diff.y)<=13.: return key
			elif key in ["左杆","右杆"]:
				if diff.length()<=30.: return key if diff.length()>15. else ("L3" if key=="左杆" else "R3")
			elif diff.length()<=15.: return key
	else:
		for i in KEYS.size():
			if lane(i).has_point(at): return KEYS[i]
	return ""

func _gui_input(event):
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var part=piece(event.position)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		trial=part if event.pressed and not Caps.active else ""
		drag_axis=Vector2.ZERO
		queue_redraw()
	elif trial in ["左杆","右杆","L3","R3"] and event is InputEventMouseMotion:
		var side="左杆" if trial in ["左杆","L3"] else "右杆"
		var body=plate()
		drag_axis=(((event.position-body.position)*BASE.x/body.size.x-PARTS[side])/28.).limit_length()
		if drag_axis.length()>.2: trial=side
		queue_redraw()
	point(part if trial.is_empty() else trial)

func clear_pointer():
	trial=""; hover=""; drag_axis=Vector2.ZERO
	queue_redraw()

func point(key: String):
	if key==hover: return
	hover=key
	queue_redraw()

func active(key: String) -> bool:
	if trial==key: return true
	if key=="左杆": return left.length()>Thumb.WALK_DEAD
	if key=="右杆": return right.length()>Thumb.LOOK_DEAD
	return held.has(key)

func ink(key: String) -> Color:
	if active(key): return GOLD
	if hover==key: return GREEN
	return COLOURS.get(key,Ink.INK)

func middle(at: Vector2,value: String,px: int,colour: Color,font: Font=Ink.INDEX):
	var half=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	var rise=(font.get_ascent(px)-font.get_descent(px))*.5
	draw_string(font,(at+Vector2(-half,rise)).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,colour)

func shoulder(key: String):
	var p=PARTS[key]
	var trigger=triggers.has(key)
	var span=28. if trigger else 34.
	var lit=active(key)
	var shape=PackedVector2Array([p+Vector2(-span,-5),p+Vector2(-span+7,-12),p+Vector2(span-7,-12),p+Vector2(span,-5),p+Vector2(span,10),p+Vector2(-span,10)])
	draw_colored_polygon(shape,GOLD if lit else WELL)
	shape.append(shape[0])
	draw_polyline(shape,ink(key) if lit or hover==key else RIM,1.55,true)
	middle(p-Vector2.DOWN*2.,key,16,WELL if lit else ink(key))
	if trigger:
		draw_rect(Rect2(p.x-span+2,p.y+7,(2*span-4)*triggers[key],3),WELL if lit else GOLD)

func stick(key: String,cap: String,raw: Vector2):
	var p=PARTS[key]
	if trial==key: raw=drag_axis
	var lit=active(key)
	var selected=hover==key or hover==cap
	draw_circle(p,31,WELL,true,-1,true)
	draw_circle(p,31,GOLD if lit else GREEN if selected else RIM,false,1.6,true)
	var at=p+(raw.limit_length()*10. if lit else Vector2.ZERO)
	if lit and not raw.is_zero_approx(): draw_arc(p,28,raw.angle()-.46,raw.angle()+.46,24,GOLD,3.,true)
	draw_circle(at,21.,Color("505357"),true,-1,true)
	draw_circle(at,19.,GOLD if active(cap) else Color("222629"),true,-1,true)
	draw_circle(at,16.,ink(cap) if active(cap) or selected else Color("626462"),false,1.3,true)
	middle(at,cap,17,WELL if active(cap) else ink(cap))

func cross():
	var center=Vector2(133,151)
	draw_circle(center,33.,WELL,true,-1,true)
	draw_circle(center,33.,RIM,false,1.3,true)
	draw_rect(Rect2(center-Vector2(10,10),Vector2(20,20)),Color("3a4045"))
	for key in ["↑","→","↓","←"]:
		var pos=PARTS[key]
		var axis=(pos-center).normalized()
		var side=axis.orthogonal()
		var lit=active(key) or hover==key
		draw_rect(Rect2(pos-axis*2-Vector2(10,10),Vector2(20,20)),ink(key) if lit else Color("3a4045"))
		draw_polyline(PackedVector2Array([pos-axis*3-side*5,pos+axis*2,pos-axis*3+side*5]),WELL if lit else Ink.INK,2,true)

func face():
	if shell: draw_texture_rect(shell,Rect2(Vector2.ZERO,BASE),false)
	for key in ["LT","RT","LB","RB"]: shoulder(key)
	middle(Vector2(180,87),"07",19,GOLD)
	draw_circle(Vector2(180,116),3.,GREEN if device!=-1 else RIM,true,-1,true)
	stick("左杆","L3",left); stick("右杆","R3",right)
	cross()
	for key in COLOURS:
		var pos=PARTS[key]
		draw_circle(pos+Vector2.DOWN*2,16.,WELL,true,-1,true)
		draw_circle(pos,14.5,GOLD if active(key) else Color("161b1e"),true,-1,true)
		draw_circle(pos,14.5,ink(key) if active(key) or hover==key else Color(COLOURS[key],.55),false,1.55,true)
		middle(pos,key,19,WELL if active(key) else ink(key))
	for key in ["Menu","View"]:
		var pos=PARTS[key]
		var fg=WELL if active(key) else ink(key)
		draw_circle(pos,13.,GOLD if active(key) else WELL,true,-1,true)
		draw_circle(pos,13.,ink(key) if hover==key else RIM,false,1.,true)
		if key=="Menu":
			for y in [-4,0,4]: draw_line(pos+Vector2(-6,y),pos+Vector2(6,y),fg,1.7,true)
		else:
			draw_rect(Rect2(pos-Vector2(7,5),Vector2(10,8)),fg,false,1.5,true)
			draw_rect(Rect2(pos-Vector2(3,2),Vector2(10,8)),GOLD if active(key) else WELL)
			draw_rect(Rect2(pos-Vector2(3,2),Vector2(10,8)),fg,false,1.5,true)

# The chart is for the house; the key under the live monitor is for
# operating this panel. They share the same live axes, trigger hysteresis
# and disconnect behaviour, rather than two handlers reading the device.
class PanelKeys extends Control:
	# The instrument column is as wide as the preview. Pair the active
	# shortcut with its verb rather than condensing them into four initials.
	const DESK_KEYS=[["左杆","LS",0,0],["右杆","RS",1,0],["A","A",0,1],["RT","RT",0,1],["B","B",1,1]]
	const VERBS=["移动指针","滚动","点按","返回"]
	var chart
	func attach(station,instruments):
		name="PadDeskGuide"
		custom_minimum_size=Vector2(384,108)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		accessibility_name="面板操作。左摇杆移动指针，右摇杆滚动，A 或 RT 点按，B 返回"
		chart=station
		instruments.add_child(self)
		chart.draw.connect(queue_redraw)

	func _draw():
		var center=roundf(size.x*.5)
		var px=22
		var baseline=roundf((Ink.BODY.get_ascent(px)-Ink.BODY.get_descent(px))*.5)
		for side in [-1.,1.]:
			draw_line(Vector2(center+side*66.,17.),Vector2(center+side*(center-14.),17.),Ink.RULE,1.)
		draw_string(Ink.BODY,Vector2(0.,17.+baseline),"面板操作",HORIZONTAL_ALIGNMENT_CENTER,size.x,px,Ink.WARM)
		for hint in DESK_KEYS:
			var key=hint[0]
			var on=chart.active(key)
			var colour=chart.ink(key) if on or key==chart.hover or key in ["A","B"] else Ink.WARM
			var x=hint[2]*center+(54. if key=="RT" else 13.)
			Caps.glyph(self,Rect2(x,31.+hint[3]*41.,34.,34.),hint[1],colour,on)
		for i in VERBS.size():
			var x=(i%2)*center+(100. if i==2 else 62.)
			var y=48.+(41. if i>=2 else 0.)
			draw_string(Ink.BODY,Vector2(x,y+baseline),VERBS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,Ink.INK)

func readout() -> String:
	var key=trial
	if key.is_empty() and not held.is_empty(): key=held.keys().back()
	if key.is_empty(): key=hover
	if key.is_empty():
		if active("右杆"): key="右杆"
		elif active("左杆"): key="左杆"
		else: return "现场按键"
	var verb=words[key]
	if words.R3=="按住回望" and key=="LT" and held.has("R3"): verb="转向身后"
	var value=""
	if trial.is_empty() and triggers.has(key) and triggers[key]>.01: value="  %d%%"%roundi(100*triggers[key])
	return key+"   "+verb+value

func _draw():
	var box=plate()
	if box.size.x<1 or words.is_empty(): return
	draw_set_transform(box.position,0.,box.size/BASE)
	face()
	draw_set_transform(Vector2.ZERO)
	middle(box.position+box.size*Vector2(.5,.895),readout(),15 if narrow() else 18,Ink.INK,Ink.BODY)
	var small=narrow()
	var px=15 if small else DESK_FONT
	for i in KEYS.size():
		var key=KEYS[i]
		var area=lane(i)
		var row=area.get_center()
		var lit=active(key) or hover==key
		var color=ink(key)
		if lit:
			draw_rect(area.grow(-1),Color(color,.135))
			draw_rect(Rect2(area.position+Vector2(0,2),Vector2(3,area.size.y-4)),color)
		elif i%ROWS in [2,4,8]:
			draw_line(area.position+Vector2(7,0),area.position+Vector2(area.size.x-8,0),Color("ffffff23"))
		var font=Ink.BODY if key in ["↑","←","→","↓","左杆","右杆"] else Ink.INDEX
		middle(Vector2(area.position.x+26,row.y),key,px if font==Ink.BODY or key.length()>2 else px+1,color if lit or COLOURS.has(key) else GOLD,font)
		draw_string(Ink.BODY,Vector2(area.position.x+51,roundf(row.y+(Ink.BODY.get_ascent(px)-Ink.BODY.get_descent(px))*.5)),words[key],HORIZONTAL_ALIGNMENT_LEFT,-1,px,color if lit else Ink.INK)
