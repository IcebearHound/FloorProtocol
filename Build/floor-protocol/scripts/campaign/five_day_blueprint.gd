extends Control

# A view from the bathroom doorway: two fasteners beside the toilet, the old
# seat opposite. Draw only their original layout; inspection supplies condition.
const HATCH_VIEW_SIZE=Vector2(190,132)
const HATCH_VIEW_MARKS='<path d="M55 13H175V111H55Z M82 123h66"/><rect x="12" y="19" width="27" height="13" rx="3"/><path d="M15 32v12c0 24 21 24 21 0V32"/><rect x="49" y="26" width="18" height="11" rx="2"/><rect x="49" y="88" width="18" height="11" rx="2"/><rect x="162" y="58" width="22" height="12" rx="2"/>'
const Ink=preload("res://scripts/registry_skin.gd")
const Survey=preload("res://scripts/campaign/well_survey.gd")
const GATE=Vector2(685,210)
const PAPER=Color("eee8c9")
const NAVY=Color("123a51")
const LINE=Color("afd3d9")
const DARK=Color("142934")
const GOLD=Color("ffd07b")
const RUST=Color("fb915f")
const SECTIONS=["去地铁","检修井","工具箱","两道门","活地板"]
const SYMBOLS=["metro","ladder","tools","lock","hatch"]
const NOTES=[
	"从卫生间活地板下去，向东走到岔口。左转穿过铁门去地铁站，右转是排水道。",
	"沿车库西墙去侧院。梯笼只装得下一人，只有井底能给车站铁门接上备用电源。",
	"用手机开外墙喇叭，再到卫生间指示窗送箱。下井的人路过就能接住。",
	"井底的红轮只锁通往车站的铁门。另一边的铁栅栏由接应人员控制，封的是排水道。",
	"站在卫生间门口看，马桶旁有两处固定点。靠墙的旧锁座也得试。"
]
const PINS=[Vector2(847,126),Vector2(54,126),Vector2(269,126),Vector2(654,377),Vector2(260,342)]
const HUB=Vector2(585,292)
const START=Vector2(205,292)
const WELL=Vector2(104,210)
const PATHS=[
	[START,HUB,Vector2(585,210),Vector2(994,210)],
	[START,Vector2(104,292),WELL],
	[Vector2(318,210),WELL],
	[Vector2(585,425),HUB,Vector2(585,210),Vector2(711,210)],
	[START,Vector2(205,358)]
]
var chapter
var selected=0
var note: Label
var tabs=[]
var hatch_view: Texture2D
var section=""
var module=""
var progress=-1.
var locks=[]
var power=false
var latched=false
var tracing=false

func legend(c):
	chapter=c
	custom_minimum_size=Vector2(1088,628)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var f=c.public.five_day
	section=f.codes.section; module="BP-"+str(c.five_day.underground.repair.expected(c.public))
	var u=f.world.get("underground",{})
	locks=u.get("locks",[]).duplicate(); power=u.get("metro_power",false); latched=u.get("metro_latched",false)
	var image=Image.new()
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="380" height="264" viewBox="0 0 190 132"><g fill="none" stroke="#c9e2e6" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">'+HATCH_VIEW_MARKS+'</g></svg>'
	if image.load_svg_from_string(svg)==OK: hatch_view=ImageTexture.create_from_image(image)
	for i in SECTIONS.size():
		var button=Button.new()
		button.name="MapPin"+str(i+1); button.accessibility_name=SECTIONS[i]
		button.position=PINS[i]; button.size=Vector2(151,48)
		button.toggle_mode=true; button.flat=true; button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		for state in ["normal","pressed","hover","hover_pressed","focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.pressed.connect(select.bind(i))
		button.mouse_entered.connect(queue_redraw); button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw); button.focus_exited.connect(queue_redraw)
		add_child(button); tabs.append(button); c.field_panel.keys[KEY_1+i]=button
	note=c.label("",20); note.name="MarginPencil"
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.position=Vector2(63,526); note.size=Vector2(855,70)
	note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	note.add_theme_font_override("font",Ink.BODY)
	note.add_theme_color_override("font_color",DARK)
	note.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	add_child(note)
	var back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","收起",c.close_panel)
	add_child(back); back.position=Vector2(924,535); back.size=back.custom_minimum_size
	c.field_panel.keys[KEY_R]=back
	select(0,false)
	_process(0.)

func select(index: int,manual=true):
	selected=index
	if manual and progress<1. and chapter.public.five_day.event=="D5-02":
		if index==4:
			tracing=true; chapter.request("five_archive","hatch","")
		elif index==3:
			tracing=false; chapter.request("five_archive","municipal","")
		elif index==0 and tracing: chapter.request("five_archive","metro","")
	for i in tabs.size(): tabs[i].set_pressed_no_signal(index==i)
	update_note()
	queue_redraw()

func update_note():
	note.text=NOTES[selected]
	if selected==4 and 2 in locks: note.text="03 的锁座锈穿了。先用横杆顶住，合上盖板后还得补上最后的锁销。"
	if selected!=0: return
	if not power:
		note.text="从活地板下去，向东走。左边通车站的铁门断了电，升不起来。右边是排水道。\n派一人去侧院井底接电。手机能开外墙喇叭，卫生间指示窗能送工具。"
	elif not latched: note.text="电通了。等黄把手旁的小窗显示「到位」，再转红轮把门摇到底。\n门锁紧了，撤离时才能从屋里开。"
	elif chapter.public.five_day.event in ["D5-03","D5-04"]:
		note.text="通往车站的铁门修好了，带拓印回屋等接应通知。排水道那边的栅栏还开着。"

func _process(_delta):
	if not is_instance_valid(chapter) or not is_visible_in_tree(): return
	# This is the actual per-person reading receipt. Closing mid-trace
	# pauses the same route; other readers must trace their own.
	var u=chapter.five_day.underground
	var at=1. if u.traced() else clampf(u.read_seconds()/5.,0.,1.)
	var s=chapter.public.five_day.world.get("underground",{})
	var changed=power!=s.get("metro_power",false) or latched!=s.get("metro_latched",false)
	if changed:
		power=s.get("metro_power",false); latched=s.get("metro_latched",false)
		update_note()
	if at==progress and not changed: return
	if progress>=0 and progress<1 and at>=1: chapter.game.sound.ui("confirm")
	progress=at
	queue_redraw()

func ink(pos: Vector2,text: String,pt=19,color=LINE,font=Ink.BODY):
	draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func rect(x,y,width,height,tint):
	draw_rect(Rect2(x,y,width,height),tint)

func trace(points: Array,fraction: float,color: Color,width: float):
	var length=0.
	for i in range(1,points.size()): length+=points[i].distance_to(points[i-1])
	var left=length*fraction
	for i in range(1,points.size()):
		var a=points[i-1]; var b=points[i]
		var span=a.distance_to(b)
		var tip=a.move_toward(b,left)
		draw_line(a,tip,color,width,true)
		left-=span
		if left<=.001:
			draw_circle(tip,7,color,true,-1,true)
			if fraction<1.: draw_circle(tip,14,color,false,1.6,true)
			break

func backing():
	rect(3,7,1088,627,Color("0000008d"))
	rect(0,0,1088,628,PAPER)
	draw_texture_rect(preload("res://assets/fieldwork/blue_stock.png"),Rect2(5,5,1078,618),false)
	# Cyanotype ruling, fold ridges, registration crosses and pencil wear.
	for i in 53:
		rect(24+i*20,22,1,584,Color("85e4f419") if i%5==0 else Color("85e4f40c"))
	for i in 30:
		rect(22,24+i*20,1044,1,Color("85e4f419") if i%5==0 else Color("85e4f40c"))
	for x in [25,1063]:
		for y in [25,603]:
			rect(x-9,y,19,1,LINE); rect(x,y-9,1,19,LINE)
	draw_rect(Rect2(25,25,1038,578),Color("91b8c1ab"),false,1.)
	ink(Vector2(52,79),"槐荫里  /  地下检修道",34,PAPER,Ink.DISPLAY)
	ink(Vector2(438,75),"A02     ·     住宅支线",19)
	rect(48,99,992,1,LINE)
	for i in 2:
		var x=708+171*i
		draw_rect(Rect2(x,43,160,45),LINE,false,1.)
		ink(Vector2(x+10,72),"维护段" if i==0 else "电源模块",17)
		ink(Vector2(x+82,76),section if i==0 else module,26,PAPER,Ink.INDEX)

func diagram():
	for path in PATHS.slice(0,4):
		draw_polyline(PackedVector2Array(path),LINE,14,true)
		draw_polyline(PackedVector2Array(path),NAVY,10,true)
	draw_dashed_line(Vector2(205,314),Vector2(205,369),LINE,1.6,5.)
	draw_dashed_line(Vector2(585,425),Vector2(975,425),LINE,1.6,7.)
	# Gates are independent, with a separate isolation path to the south.
	ink(Vector2(607,306),"交汇口",19)
	ink(Vector2(313,274),"检 修 道    →    东",19)
	ink(Vector2(219,197),"导索",17)
	ink(Vector2(630,156),"通往车站的铁门",20,PAPER)
	ink(Vector2(621,265),"已修好" if latched else "待锁紧" if power else "断电 · 不通",18,LINE if latched else RUST)
	ink(Vector2(793,250),"井边步道  →  核验区",19,PAPER)
	ink(Vector2(625,359),"排水道铁栅栏",19)
	ink(Vector2(829,402),"市政排水道",18)
	ink(Vector2(618,466),"两边分开上锁",18,RUST)
	draw_line(Vector2(685,165),Vector2(685,192),LINE,1.3)
	# Stop the live trace at the fault. The faint remainder is the
	# promised evacuation route, never an invitation to descend yet.
	var limit=(GATE.x-START.x+HUB.y-GATE.y)/(994.-START.x+HUB.y-GATE.y)
	trace(PATHS[0],progress if latched else minf(limit,progress),GOLD,5.)
	if not latched and progress>=limit:
		draw_dashed_line(GATE+Vector2(31,0),Vector2(987,210),GOLD,3.,10.)
	if selected!=0: trace(PATHS[selected],1.,Color("8de3d0"),5.)
	for point in [HUB,START,WELL,Vector2(318,210)]:
		draw_circle(point,12,NAVY,true,-1,true); draw_circle(point,10,PAPER,false,2.3,true)
		draw_circle(point,4,GOLD,true,-1,true)
	for i in 2:
		var at=GATE if i==0 else Vector2(585,351)
		draw_set_transform(at,0 if i==0 else PI/2)
		rect(-12,-23,24,46,DARK)
		for y in [-21,17]: rect(-17,y,34,4,PAPER)
		rect(-3,-19,6,38,RUST if i==1 or not power else GOLD)
		draw_set_transform(Vector2.ZERO)
	draw_polyline(PackedVector2Array([Vector2(972,195),Vector2(998,210),Vector2(972,225)]),GOLD,3.,true)
	if not latched:
		Survey.ring(self,GATE,Vector2(33,36),RUST,NAVY)
		Survey.ring(self,WELL,Vector2(27,26),GOLD,NAVY)
		draw_polyline(PackedVector2Array([Vector2(127,227),Vector2(152,263),Vector2(284,263)]),GOLD,1.9,true)
		ink(Vector2(160,258),"井底接电" if not power else "井底锁紧",19,GOLD)
	if hatch_view: draw_texture_rect(hatch_view,Rect2(51,351,203,141),false)
	for i in 3:
		var at=[Vector2(114,384),Vector2(114,450),Vector2(236,419)][i]
		var color=(RUST if i==2 else Color("85f0bc")) if i in locks else GOLD
		draw_circle(at,15,color,false,2,true)
		ink(at+Vector2(19,7),"0"+str(i+1),17,color,Ink.INDEX)
	ink(Vector2(291,432),"马桶侧  01   02",17)
	ink(Vector2(291,465),"旧锁座  03",17,RUST if 2 in locks else LINE)
	if progress>=1:
		ink(Vector2(835,477),"✓  路线已描好",21,GOLD)
	elif tracing:
		ink(Vector2(831,477),"再点「1 去地铁」",20,GOLD)
	else:
		ink(Vector2(807,477),"先点「5 活地板」",20,GOLD)

func _draw():
	if tabs.is_empty(): return
	backing()
	diagram()
	for i in SECTIONS.size():
		var pos=PINS[i]
		var hot=tabs[i].is_hovered() or tabs[i].has_focus()
		var tint=GOLD if i==selected or (i==4 and tracing and progress<1) else PAPER if hot else LINE
		var b=Rect2(pos,tabs[i].size)
		draw_rect(b,NAVY); draw_rect(b,tint,false,2 if hot else 1)
		draw_rect(Rect2(pos,Vector2(36,48)),tint)
		ink(pos+Vector2(13,32),str(i+1),22,DARK,Ink.INDEX)
		preload("res://scripts/campaign/wayfinding.gd").stamp(self,pos+Vector2(55,24),SYMBOLS[i],25,tint)
		ink(pos+Vector2(75,32),SECTIONS[i],21,tint)
	var tape=PackedVector2Array([Vector2(42,527),Vector2(911,523),Vector2(904,543),Vector2(912,559),Vector2(903,588),Vector2(39,595),Vector2(46,579),Vector2(38,557)])
	draw_colored_polygon(tape,PAPER)
