extends "res://scripts/campaign/field_face.gd"
## The player works directly on the two moving parts of the PA-02.
## Keys 1 / 2 still go through the director and the host still owns stock.
const Housing=preload("res://scripts/campaign/pa_box.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const GLASS=Color("111417")
const CAP=Color("cc673a")
const UNUSED=Color("a89679")
const LEVER=Rect2(268,153,136,116)
const TRAY=Rect2(414,153,156,116)
var charge=-1
var sounding=false
var spare=0
var swap: Button
var toggle: Button
var supply: Label
var next_sample=0.

func hotspot(control_name: String,code: int,box: Rect2,caption: String,callback: Callable) -> Button:
	var b=Button.new()
	b.name=control_name
	b.accessibility_name=caption
	b.flat=true; b.focus_mode=Control.FOCUS_ALL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.position=box.position; b.size=box.size
	for event in [b.mouse_entered,b.mouse_exited,b.focus_entered,b.focus_exited,b.button_down,b.button_up]:
		event.connect(queue_redraw)
	b.pressed.connect(callback)
	add_child(b)
	c.field_panel.keys[code]=b
	return b

func open(chapter):
	name="ServiceSpeaker"
	mount(chapter,296)
	size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	toggle=hotspot("OutsideCircuit",KEY_1,LEVER,"开外放",operate.bind("five_refuge","alarm",""))
	swap=hotspot("CellDrawer",KEY_2,TRAY,"更换备用电池",load_cell)
	supply=Label.new()
	Ink.type(supply,Ink.BODY,18,PAPER)
	supply.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	dock.add_child(supply); dock.move_child(supply,0)
	Caps.watch(queue_redraw)
	sample()

func load_cell():
	if not swap.visible or swap.disabled: return
	# Keep the meter in view. A refill is acknowledged by the authority's
	# energy, not by a local animation or a second client-side charge.
	c.request("five_well_aid","battery","")

func sample():
	var f=c.public.five_day
	var prep=f.world.get("preparation",{})
	charge=ceili(clampf(float(prep.get("alarm_energy",0)),0.,100.))
	sounding=f.world.get("well_aid",{}).get("alarm_on",false)
	spare=c.five_day.preparation.cells()
	toggle.accessibility_name="关外放" if sounding else "开外放"
	toggle.visible=charge>0 or sounding
	swap.visible=c.five_day.preparation.low_alarm(prep) and spare>0
	var line="室内警报与外放共用一节电池"
	if charge<=50:
		if spare>0: line="随身备用电池  × %d"%spare
		elif c.five_day.preparation.box_cells()>0: line="储备箱里还有电池"
		else: line="随身没有备用电池"
	supply.text=line
	queue_redraw()

func _process(delta: float):
	if not is_visible_in_tree(): return
	next_sample-=delta
	if next_sample>0.: return
	next_sample=.15
	sample()

func cap(box: Rect2,plate_tint: Color,depth: float):
	draw_rect(box.grow(1.5),Color("111314"))
	draw_rect(box,plate_tint.darkened(.53))
	var top=Rect2(box.position,box.size-Vector2(0,depth))
	draw_rect(top,plate_tint)
	rule(top.position.x,top.position.y,top.size.x,plate_tint.lightened(.21),2)

func under(b: Button,box: Rect2,number: String,title: String):
	var lit=b.is_hovered() or b.has_focus()
	if lit: draw_rect(box,Color("ffd399"),false,2.,true)
	var w=Ink.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	var at=Vector2(roundf(box.get_center().x-17.-w*.5),234)
	var ink=AMBER if lit else Ink.INK
	if Caps.active:
		draw_circle(at+Vector2(12,12),11,ink,false,1.7,true)
		word(at.x,at.y+18,"A",16,ink,24,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)
	else:
		draw_rect(Rect2(at,Vector2(24,24)),ink,false,1.5)
		word(at.x,at.y+18,number,17,ink,24,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)
	word(at.x+33,at.y+19,title,19,ink)

func _draw():
	draw_texture_rect(Housing.PA,Rect2(0,0,592,296),false)
	var col=Housing.tint(charge)
	var lamp=Ink.RED if sounding else Color("605043") if not charge else MINT
	draw_circle(Vector2(300,54),11,Color(lamp,.18),true,-1.,true)
	draw_circle(Vector2(300,54),6,lamp,true,-1.,true)
	word(320,63,"正在外放" if sounding else "电池耗尽" if not charge else "外放待机",22,Ink.INK)
	word(447,67,"%d%%"%charge,32,col,103,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	meter(295,87,257,charge/100.,col)
	rule(295,108,255,Color("807669"))
	for i in 21:
		rule(295+12.7*i,109,1,Color("b1a58e") if i%5==0 else STEEL,8 if i%5==0 else 4)
	# Hinged Bakelite rocker at the left, a ribbed sliding tray at right.
	cap(Rect2(292,160,89,65),GLASS,6)
	var y=166 if sounding else 174
	cap(Rect2(302,y,69,43),CAP if toggle.visible else STEEL,4 if toggle.button_pressed else 8)
	rule(321,y+10,31,Ink.INK if toggle.visible else UNUSED,4)
	if toggle.visible: under(toggle,LEVER,"1","关外放" if sounding else "开外放")
	cap(Rect2(429,160,126,65),Color("746d61"),7)
	cap(Rect2(435,165,114,52),Color("232729"),2 if swap.button_pressed else 6)
	for i in 4:
		rule(451,171+i*10,82,Color("4c5050"),3)
		rule(451,174+i*10,82,GLASS,2)
	if swap.visible: under(swap,TRAY,"2","换电池")
