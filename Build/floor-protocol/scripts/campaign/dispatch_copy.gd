extends Control
## The player's pencil copy of the morning broadcast. The pieces on the
## platform quote that same copy, never a value read off the other device.
const Ink=preload("res://scripts/registry_skin.gd")
const STOCK=preload("res://assets/platform_stub/morning.png")
const PEN=Color("123342")
const GREEN=Color("25564e")
const CRIMSON=Color("9b3e32")
const RULE=Color("365c565e")
const BUTTER=Color("f6c961")
var entry: Dictionary
var station=""
var copied=false
var started=false
var pressed=1.
var reference=""

func setup(record: Dictionary,compare: String=""):
	name="BroadcastCopy"
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	entry=record
	station=compare
	set_process(false)
	if compare.is_empty():
		size=Vector2(622,106)
		hide()
		return
	custom_minimum_size=Vector2(274,48)
	size_flags_vertical=SIZE_SHRINK_CENTER
	match station:
		"five_evac_receiver": reference="第%s批    /    %s"%[record.batch,record.section]
		"five_evac_phone": reference=str(record.answer)
		"five_evac_terminal","five_evac_train": reference="%s    /    %s 车厢"%[record.destination,record.carriage]
	accessibility_name="清晨抄件，"+reference

func reveal(saved: bool,can_read: bool):
	var show_now=saved or can_read
	if started and saved==copied and visible==show_now: return
	visible=show_now
	if started and saved and not copied:
		pressed=0.
		set_process(true)
	copied=saved
	started=true
	accessibility_name=""
	if visible:
		accessibility_name=("%s， 第%s批，维护段 %s，%s，%s 车厢。黄线后核验。识别信息：%s。"%[
			entry.time,entry.batch,entry.section,entry.destination,entry.carriage,entry.answer])+("已抄下。" if saved else "")
	queue_redraw()

func _process(delta: float):
	pressed=minf(1.,pressed+delta*5.8)
	if pressed>=1.: set_process(false)
	queue_redraw()

func field(x: float,y: float,w: float,title: String,px: int,tint: Color=PEN,font: Font=Ink.BODY):
	draw_string(font,Vector2(x,y),title,HORIZONTAL_ALIGNMENT_CENTER,w,px,tint)

func _draw():
	var bounds=Rect2(Vector2.ZERO,size)
	draw_rect(Rect2(Vector2(2,4),size),Color("020b11a0"))
	var sheet=STOCK.get_size()
	var h=sheet.x*size.y/size.x
	draw_texture_rect_region(STOCK,bounds,Rect2(0.,(sheet.y-h)*.5,sheet.x,h))
	if not station.is_empty():
		draw_rect(Rect2(0,0,75,48),Color(GREEN,.93))
		field(1,31,73,entry.time,21,Ink.INK,Ink.INDEX)
		for i in 8: draw_circle(Vector2(76.,3.+i*6.),1.26,Color("12191fc9"),true,-1.,true)
		field(82,31,size.x-90.,reference,19)
		return
	# Keep the maintenance segment and the open carriage in different
	# columns: one belongs to the rubbing, one to the incoming train.
	draw_rect(Rect2(0,0,100,106),Color(GREEN,.929))
	draw_line(Vector2(12,52),Vector2(88,52),Color("d4e3da78"),1.)
	field(0,39,100,entry.time,26,Ink.INK,Ink.INDEX)
	field(0,86,100,"第%s批"%entry.batch,20,Ink.INK)
	for i in 17: draw_circle(Vector2(101.,5.+i*6.),1.43,Color("101f27de"),true,-1.,true)
	for x in [246,428,526]:
		draw_line(Vector2(x,13),Vector2(x,57),RULE,1.)
	draw_line(Vector2(116,61),Vector2(514,61),RULE,1.4)
	for cell in [[116,122,"维护段",entry.section],[252,169,"目的地",entry.destination],[434,84,"车厢",entry.carriage]]:
		field(cell[0],23,cell[1],cell[2],16,GREEN)
		field(cell[0],53,cell[1],cell[3],28,PEN,Ink.INDEX)
	draw_rect(Rect2(116,68,122,30),Color(BUTTER,.89))
	field(116,90,122,"黄线后核验",18)
	field(250,90,76,"识别语",18,GREEN)
	field(327,92,184,entry.answer,24)
	for i in 15:
		draw_rect(Rect2(539,4+i*7,1,4),RULE)
	if copied:
		var t=1.-smoothstep(.0,.84,pressed)
		var ink=Color(CRIMSON,.96-.24*t)
		draw_set_transform(Vector2(580,53+6.*t),-.162,Vector2.ONE*(1.+.126*t))
		draw_arc(Vector2.ZERO,32.,.032,6.186,64,ink,2.7,true)
		draw_arc(Vector2.ZERO,28.,.53,6.72,64,ink,1.,true)
		field(-30,8,60,"已抄",22,ink,Ink.DISPLAY)
		draw_set_transform(Vector2.ZERO)
	else:
		field(544,60,74,"未抄",18,GREEN)
