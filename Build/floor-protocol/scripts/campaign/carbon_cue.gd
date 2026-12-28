extends Control
## Letterbox affordances are independent of the E/Q door prompt. The
## directional impressions on the paper remain legible with sound muted.
const Record=preload("res://scripts/campaign/meter_record.gd")
const Type=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const IVORY=Color("ffebc7")
const SALT=Color("9fddcf")
const RED=Color("fb9d75")
var caption=""
var mode=""
var last=[]
var moment=-1.
var listener=false
var ticks=0
var until=0.
var notify=""
var stamp=""

func _init():
	name="CarbonCue"
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	size=Vector2(330,88)
	hide()

func present(c,state: String,near: bool,age: float,mine: bool,delta: float):
	var blank=Record.marker(state).is_empty()
	if stamp!=state:
		stamp=state
		notify="值夜簿" if state=="blank" else Record.marker(state) if not blank else ""
		until=9. if state=="blank" else 12.
		# On a resume at the gate, an old letter at the house is not the
		# thing we are looking at. Physical letterbox focus still wins.
		if c.public.five_day.event=="D3-05" and preload("res://scripts/campaign/second_handle.gd").available(c.public):
			notify="绞盘旁的纸牌"
	if c.game.ui_block or c.failure or c.paused or not c.objective_hud.visible or c.public.five_day.event=="D5-06" or c.game.phase!="playing":
		hide()
		return
	var center=get_parent().size*.5
	var urgent=age>=0.
	if not urgent and not near and (until<=0. or notify=="" or c.milestone_receipt.is_visible_in_tree() or c.instrument.compact or c.task_progress_bar.visible or c.instrument.modulate.a<.8):
		hide()
		return
	var subject=Record.marker(state) if near else notify
	if not near and not urgent:
		position=c.objective_hud.position+Vector2(88,c.instrument.size.y+1)
		mode="index"
		modulate.a=smoothstep(0.,1.1,until)
		until=maxf(0.,until-delta)
	else:
		position=Vector2(roundf(center.x-165.),roundf(center.y-(179. if urgent else 109.)))
		mode="ear" if urgent else "inspect"
		modulate.a=1.
	ticks=0
	if urgent:
		for mark in Record.TAPS:
			if age>=mark: ticks+=1
		subject="门外" if ticks<4 else "屋里" if ticks<7 else "身后"
		if ticks==0: subject="屏住呼吸"
	var key=[mode,subject,ticks,mine,Pad.active]
	if key!=last or urgent:
		last=key; caption=subject
		moment=age; listener=mine
		accessibility_name=subject+" · "+("第 %d 声"%ticks if ticks>0 else "贴门听") if urgent else Pad.label("J")+" "+caption
		queue_redraw()
	show()

func _draw():
	if mode=="ear": sounds(); return
	var center=mode=="inspect"
	var w=Type.BODY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+72.
	var x=roundf((size.x-w)*.5) if center else 0.
	if center: Ink.shade(self,Rect2(x+6,8,w-12,22))
	var color=SALT if center else IVORY
	if center:
		draw_rect(Rect2(x,0,w,38),Color("111e20d7"))
		draw_rect(Rect2(x,0,3,38),SALT)
	var key=Rect2(x+8,6,25,25)
	if not Pad.draw(self,key,"J",color,true):
		var cap=StyleBoxFlat.new()
		cap.bg_color=color; cap.border_color=Color("10191c")
		cap.set_corner_radius_all(4); cap.set_border_width_all(1)
		draw_style_box(cap,key.grow(1.))
		draw_string(Type.INDEX,Vector2(x+8,25),"J",HORIZONTAL_ALIGNMENT_CENTER,25,17,Type.BASE)
	if not center:
		draw_string_outline(Type.BODY,Vector2(x+43,25),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17,3,Color("050a0caa"))
	draw_string(Type.BODY,Vector2(x+43,25),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
	if caption!="值夜簿": draw_circle(Vector2(x+w-16,18),3.,color,true,-1,true)

func sounds():
	Ink.shade(self,Rect2(57,3,216,70))
	var ink=IVORY if ticks<4 else SALT if ticks<7 else RED
	var at=Vector2(165,27)
	draw_string(Type.BODY,Vector2(0,18),caption,HORIZONTAL_ALIGNMENT_CENTER,330,18,ink)
	for i in 7:
		var x=at.x+(i-3)*19.+(-10 if i<3 else 0 if i<6 else 10)
		var tone=IVORY if i<3 else SALT if i<6 else RED
		var weight=exp(-12.*(moment-Record.TAPS[i])) if ticks>i else 0.
		for j in range(-2,3):
			var y=(7. if j==0 else 4. if absi(j)==1 else 1.5)*(1.+weight)
			if ticks<=i: y=.85
			var point=Vector2(x+2.5*j,at.y+12)
			draw_line(point-Vector2(0,y),point+Vector2(0,y),Color(tone,1. if ticks>i else .33),1.55,true)
	draw_string(Type.BODY,Vector2(0,77),"站稳，别回头     "+Pad.label("J")+" 停听" if listener else "同伴在听",HORIZONTAL_ALIGNMENT_CENTER,330,16,IVORY)
