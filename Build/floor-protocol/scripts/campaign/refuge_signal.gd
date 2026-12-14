extends Control
## A short-lived signal strip for sound heard in the room. It never
## controls the spatial player, a clock or the listening receipt.
const Ink=preload("res://scripts/registry_skin.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const BARS=preload("res://scripts/campaign/broadcast_levels.gd").BARS
const WIRE=Color("ffc182")
const FM=Color("a1e1ce")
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

func layout():
	var view=get_viewport_rect().size
	# Clear the objective and compass at narrow aspect ratios. Let the
	# speech wrap rather than squeezing the type to a single line.
	var width=minf(660.,view.x-52. if view.x<1320 else view.x-840.)
	words.size.x=width-40
	words.size.y=words.get_minimum_size().y
	var height=maxf(84.,words.position.y+words.get_minimum_size().y+14.)
	size=Vector2(width,height)
	position=Vector2(roundf((view.x-width)*.5),34 if view.x>=1320 else 154)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d1013ee"))
	draw_rect(Rect2(0,0,3,size.y),tint)
	var has_voice=BARS.has(sound)
	for i in 8:
		var height=4.
		if has_voice: height+=BARS[sound][clampi(floori(progress*112.)+i-4,0,111)]*.15
		else: height+=[0,3,8,1,5,9,1,0][i]
		draw_rect(Rect2(20+i*4,23-height*.5,2.5,height),tint)
	var face=Ink.BODY if kind=="radio" else Ink.INDEX
	draw_string(face,Vector2(size.x-104,29),clock,HORIZONTAL_ALIGNMENT_RIGHT,84,18,tint)
	if progress>0. and progress<1.:
		draw_rect(Rect2(3,size.y-2,(size.x-3)*progress,2),tint)
