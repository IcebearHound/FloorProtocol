extends Control
## What the wire claimed, against what the player could actually see.
## No timer, penalty or new menu stands between the player and Retry.
const Ink=preload("res://scripts/registry_skin.gd")
const Sign=preload("res://scripts/campaign/rainmark_sign.gd")
const Reel=preload("res://scripts/campaign/five_day_broadcast.gd")
const DARK=Color("172321")
const CREAM=Color("f0e6cd")
const GREY=Color("bdc9bc")
var face: Texture2D
var age=0.
var clock=""

func _init(f: Dictionary,reduced: bool):
	name="NoDeparture"
	face=load(Sign.TEX)
	clock=Reel.wire_time(f.codes)
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(526,106)
	size_flags_horizontal=SIZE_SHRINK_BEGIN
	accessibility_name="二号站台。有线广播："+clock+" 免检登车。核验区：没有批次。"
	if reduced:
		age=2.; set_process(false)

func _process(delta):
	age+=delta
	queue_redraw()
	if age>1.3: set_process(false)

func letters(at: Vector2,s: String,font: Font,px: int,color: Color):
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	Sign.plate(self,face,Rect2(Vector2.ZERO,size))
	draw_rect(Rect2(20,14,74,73),Sign.GOLD)
	draw_string(Ink.INDEX,Vector2(20,68),"02",HORIZONTAL_ALIGNMENT_CENTER,74,49,DARK)
	# Single loudspeaker comes from the left; break the route at the bars.
	var origin=Vector2(129,30)
	draw_colored_polygon(PackedVector2Array([Vector2(117,27),Vector2(122,27),Vector2(130,21),Vector2(130,39),Vector2(122,33),Vector2(117,33)]),Sign.GOLD)
	for r in [6.,10.]:
		draw_arc(origin,r,-.8,.8,12,Sign.GOLD,1.75,true)
	letters(Vector2(149,37),"有线广播",Ink.BODY,18,GREY)
	letters(Vector2(233,37),clock,Ink.INDEX,19,Sign.GOLD)
	letters(Vector2(116,78),"免检登车",Ink.BODY,25,CREAM)
	var ray=clampf(age*2.6,0.,1.)
	draw_line(Vector2(228,68),Vector2(228+59*ray,68),Sign.GOLD,2.2,true)
	if ray==1.:
		draw_polyline(PackedVector2Array([Vector2(280,62),Vector2(287,68),Vector2(280,74)]),Sign.GOLD,2.,true)
	var gate=smoothstep(.32,.61,age)
	for x in [299.,304.,309.]:
		draw_line(Vector2(x,17),Vector2(x,17+69*gate),Sign.REV,2.5,true)
	draw_rect(Rect2(295,16+69*gate,18,3),Sign.REV)
	letters(Vector2(335,37),"核验区",Ink.BODY,18,GREY)
	letters(Vector2(335,78),"批次",Ink.BODY,23,CREAM)
	for i in 4:
		var x=397.+i*26
		var t=clampf((age-.34-.11*i)*2.05,0.,1.)
		draw_rect(Rect2(x,51,22,32),Color("0a1415"))
		for half_index in 2:
			draw_rect(Rect2(x+1,52+half_index*15,20,14),Color("31403e") if half_index==0 else Color("1e302f"))
		# Blank vanes fold over in succession, never inventing a code.
		if t<.65:
			var height=13.*cos(PI*t/.65)
			draw_rect(Rect2(x+1,67-minf(height,0.)-absf(height),20,absf(height)),Color("57635c"))
		else:
			draw_rect(Rect2(x+5,66,12,3),Color(Sign.REV,smoothstep(.65,.92,t)))
