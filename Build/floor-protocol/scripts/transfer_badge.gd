extends Control
## Diegetic copies frame the speaker. No green/red correctness oracle:
## compare the UV stamp with the shift rule and the two appointments.
const INK=Color("2e3532")
const FADE=Color("5e655b")
const RED=Color("913d31")
const PAPER=Color("ded6bd")
const UV=Color("b7eaff")
const MILK=Color("f3ecd8")
const NUM=preload("res://assets/fonts/Oswald-Variable.ttf")
var g
var last=[]
var begun=0
var printed=0

func _ready():
	position=Vector2.ZERO
	size=Vector2(1440,900)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(false)

func display(game):
	g=game
	var s=g.state
	var snap=[s.visitor_serial,s.visitor_checked,s.visitor_crosschecked]
	if not visible or last!=snap:
		if not visible or last.is_empty() or last[0]!=snap[0]: begun=Time.get_ticks_msec()
		printed=Time.get_ticks_msec()
		last=snap
		show(); set_process(true); queue_redraw()

func _process(_delta):
	if not visible or Time.get_ticks_msec()-printed>460: set_process(false)
	queue_redraw()

func word(at: Vector2,string: String,pt: int,color: Color,width: float=0.,numbers: bool=false):
	draw_string(NUM if numbers else g.hud.font,at,string,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width if width>0 else -1,pt,color)

func box(x: float,y: float,w: float,h: float,tint: Color):
	draw_rect(Rect2(x,y,w,h),tint)

func _draw():
	if not is_instance_valid(g) or not g.state.has("double_entry"): return
	var s=g.state
	var z=clampf((Time.get_ticks_msec()-begun)/280.,0,1)
	var copy=clampf((Time.get_ticks_msec()-printed)/400.,0,1)
	var shift=42.*pow(1.-z,3)
	draw_set_transform(Vector2(103,171+shift),-.043)
	box(7,11,345,300,Color("00000077"))
	box(0,0,345,300,Color("cbc5af"))
	box(0,0,345,66,Color("254748"))
	box(144,8,57,10,Color("142524"))
	box(153,10,39,2,Color("697e74"))
	word(Vector2(20,48),"来访工牌",23,MILK)
	word(Vector2(212,49),"FP   /   07",22,Color("9bc9bd"),110,true)
	word(Vector2(21,103),"预约",17,FADE)
	word(Vector2(92,104),g.director.APPOINTMENTS[s.visitor_claim],23,INK)
	box(19,124,307,97,Color("343a52") if s.visitor_checked else Color("b7b59c"))
	for i in 27:
		draw_line(Vector2(20+i*10,216),Vector2(60+i*10,129),Color("90b7ed26") if s.visitor_checked else Color("7b817332"),1)
	if s.visitor_checked:
		word(Vector2(35,166),"紫外",18,UV)
		word(Vector2(35,194),"签章",18,UV)
		var stamp="%03d"%s.visitor_number
		for i in 3: word(Vector2(112+i*60,201),stamp[i],63,UV if i<2 else MILK,61,true)
		if copy<1.: box(19,124+copy*94,307,3,UV)
	else:
		word(Vector2(20,180),"签章不可见",20,FADE,305)
	for i in 70:
		var x=20+i*3
		box(x,245,2. if (i*7)%9>3 else 1.,28 if i%4 else 32,INK)
	word(Vector2(245,270),"0"+str(s.visitor_index+1)+" / 02",19,INK,82,true)
	draw_set_transform(Vector2(997,171+shift+(52.*pow(1.-copy,3) if s.visitor_crosschecked else 0.)),.035)
	box(6,9,345,295,Color("00000066"))
	box(0,0,345,295,PAPER)
	box(14,14,317,267,Color("c8c1ab"))
	box(15,15,315,265,PAPER)
	word(Vector2(25,58),"夜班预约",25,INK)
	word(Vector2(225,57),"存根联",18,RED,93)
	for i in 26: box(23+i*12,75,7,1,FADE)
	if s.visitor_crosschecked:
		word(Vector2(26,112),"登记",17,FADE)
		word(Vector2(95,113),g.director.APPOINTMENTS[s.visitor_expected],23,INK)
		box(27,135,290,1,Color("aa9e86"))
		word(Vector2(26,178),"签章尾号",18,FADE)
		word(Vector2(154,181),"仅收偶数" if s.parity==0 else "仅收奇数",25,RED,151)
		box(27,202,290,1,Color("aa9e86"))
	else:
		for y in [115,159,203]: box(26,y,291,1,Color("b8af9a"))
		word(Vector2(26,149),"底联未取出",21,FADE,291)
		box(156,79,33,14,Color("a19a87"))
	word(Vector2(26,252),"上联" if s.visitor_index else "交档处",16,FADE)
	if s.visitor_index:
		draw_set_transform(Vector2(1163,406+shift),-.082)
		draw_rect(Rect2(0,0,137,44),RED,false,2.)
		word(Vector2(0,31),s.double_entry.first,22,RED,137)
	else: word(Vector2(125,254),"06    /    档案室",20,INK,183)
