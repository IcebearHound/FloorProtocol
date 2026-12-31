extends Control
## A short-lived signal strip for sound heard in the room. It never
## controls the spatial player, a clock or the listening receipt.
const Ink=preload("res://scripts/registry_skin.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Band=preload("res://scripts/campaign/radio_sideband.gd")
const BARS=preload("res://scripts/campaign/broadcast_levels.gd").BARS
const WIRE=Color("ffc182")
const FM=Color("a9d7ff")
const Bell=preload("res://scripts/campaign/last_bell_art.gd")
const Pad=preload("res://scripts/pad_caps.gd")
var shell: Texture2D
var seconds=0.0
var words=Label.new()
var source=Label.new()
var kind=""
var clock=""
var progress=0.
var sound=""
var tint=FM

func install(layer):
	layer.add_child(self); name="RoomReceiver"
	mouse_filter=MOUSE_FILTER_IGNORE
	for label in [source,words]:
		add_child(label); label.mouse_filter=MOUSE_FILTER_IGNORE
		Ink.type(label,Ink.BODY,22 if label==words else 17,Ink.INK)
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_constant_override("line_spacing",-2)
	source.position=Vector2(63,9)
	words.position=Vector2(20,39)
	hide()
	get_viewport().size_changed.connect(layout)

func listen(channel: String,codes: Dictionary,line: String,amount: float):
	if line.is_empty():
		hide(); return
	var changed=kind!=channel or words.text!=line
	if changed:
		kind=channel; words.text=line
		tint=WIRE if channel=="wire" else FM
		source.add_theme_color_override("font_color",tint)
		source.text="楼内有线" if channel=="wire" else str(codes.frequency)
		if channel in ["correction","record"]: source.text+="    /    "+str(codes.update)
		clock=Film.wire_time(codes) if channel=="wire" else "待命" if channel=="radio" else Film.correction_time(codes)
		sound={"wire":"night","correction":"correction"}.get(channel,"") if Film.Media.matches(codes) else ""
		layout()
	show()
	if changed or progress!=amount:
		progress=amount; queue_redraw()

func standby(f: Dictionary,votes: int,total: int):
	var title="收音机    /    下次报时"
	if votes>0 and total>1: title="已选加速    %d / %d"%[votes,total]
	var time=Band.remaining(f)
	if kind!="wait" or clock!=time or source.text!=title:
		kind="wait"; clock=time; sound=""; tint=FM
		source.text=title; source.add_theme_color_override("font_color",tint)
		progress=clampf(-Film.correction_offset(f)/Film.correction_delay(f),0.,1.)
		layout(); queue_redraw()
	show()

func incoming(late: bool,near: bool,left: float):
	if shell==null: shell=load(Bell.SHELL)
	var text="夏禾　／　卫生间 · 收音机"
	if near and not late: text="夏禾　／　收音机　"+Pad.label("R")+"  接线"
	if kind!="ring" or source.text!=text:
		kind="ring"; tint=WIRE; sound=""; clock=""
		source.text=text; source.add_theme_color_override("font_color",WIRE)
		words.text="“天一亮，他们就要来换班了。”" if late else "“五号带在转。接得上吗？”"
		layout()
	seconds=left; queue_redraw(); show()

func layout():
	var view=get_viewport_rect().size
	words.visible=kind!="wait"
	if kind=="wait":
		size=Vector2(324,50)
		position=Vector2(roundf((view.x-size.x)*.5),42 if view.x>=1320 else 154)
		source.position=Vector2(60,11)
		return
	if kind=="ring":
		size=Vector2(minf(550.,view.x-32.),94)
		position=Vector2(roundf((view.x-size.x)*.5),37 if view.x>=1320 else 154)
		source.position=Vector2(137,9)
		words.position=Vector2(137,38); words.size=Vector2(size.x-142,48)
		return
	source.position=Vector2(63,9)
	words.position=Vector2(20,39)
	# Clear the objective and compass at narrow aspect ratios. Let the
	# speech wrap rather than squeezing the type to a single line.
	var width=minf(660.,view.x-52. if view.x<1320 else view.x-840.)
	words.size.x=width-40
	words.size.y=words.get_minimum_size().y
	var height=maxf(84.,words.position.y+words.get_minimum_size().y+14.)
	size=Vector2(width,height)
	position=Vector2(roundf((view.x-width)*.5),34 if view.x>=1320 else 154)

func _draw():
	# Ink tapers off at both ends like the pool of light over the receiver.
	var shade=PackedVector2Array([Vector2(-46,size.y*.45),Vector2(0,-2),Vector2(size.x-13,0),Vector2(size.x+53,size.y*.47),Vector2(size.x,size.y-3),Vector2(18,size.y+4)])
	var dark=Color("080e23ea")
	draw_polygon(shade,PackedColorArray([Color(dark,0),dark,dark,Color(dark,0),dark,dark]))
	if kind=="ring":
		var tap=sin(seconds*37.)*maxf(0.,cos(seconds*4.5))*2.6
		Bell.cassette(self,shell,Rect2(12+tap,11,111,71),-seconds*2.1)
		return
	if kind=="wait":
		var dial=Vector2(31,25)
		draw_arc(dial,14,0.,TAU,40,Color(FM,.19),2.,true)
		draw_arc(dial,14,-PI*.5,-PI*.5+TAU*progress,40,FM,2.,true)
		draw_line(dial,dial+Vector2(0,-8),FM,1.6,true)
		draw_line(dial,dial+Vector2(5,4),FM,1.6,true)
		draw_string(Ink.INDEX,Vector2(size.x-118,34),clock,HORIZONTAL_ALIGNMENT_RIGHT,96,25,Ink.INK)
		return
	var has_voice=BARS.has(sound)
	for i in 8:
		var height=4.
		if has_voice: height+=BARS[sound][clampi(floori(progress*112.)+i-4,0,111)]*.15
		else: height+=[0,3,8,1,5,9,1,0][i]
		draw_rect(Rect2(20+i*4,23-height*.5,2.5,height),tint)
	var face=Ink.BODY if kind=="radio" else Ink.INDEX
	draw_string(face,Vector2(size.x-104,29),clock,HORIZONTAL_ALIGNMENT_RIGHT,84,18,tint)
	if progress>0. and progress<1.:
		draw_line(Vector2(18,size.y),Vector2(18+(size.x-24)*progress,size.y-3*progress),tint,2.,true)
