extends Control
## A single observation station: the camera can lose power even while
## the guide line and the independently powered speaker are working.
const Ink=preload("res://scripts/registry_skin.gd")
const CREAM=Color("eae4cc")
const HULL=Color("354b4a")
const EDGE=Color("6f7970")
const SHADE=Color("121d20")
const DARK=Color("0a1215")
const MINT=Color("8efad3")
const ORANGE=Color("ffc072")
const RED=Color("ff875f")
const GLASS=Rect2(56,95,672,378)
const CAPS=["放响","静音","送出","收回"]
const ACTIONS=["on","off","send","recall"]
const VERBS=["打开外墙喇叭","关闭外墙喇叭","把工具箱送到井口","回收工具箱"]
const GUIDE={"ready":"待发","outbound":"送往井口","returning":"收回中","at_well":"已到井口","taken":"已带走","stored":"已入库","evacuated":"已转运"}
var buttons=[]
var feed: TextureRect
var caption: Label
var charge=0
var ringing=false
var latched=false
var carriage=0.
var mode=""
var jam=false
var online=false
var age=-1.
var silhouette=false
var warmup=0.
var next_refresh=0

func mount(c):
	name="WellConsole"
	custom_minimum_size=Vector2(1136,620)
	mouse_filter=MOUSE_FILTER_STOP
	feed=TextureRect.new(); add_child(feed)
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	feed.position=GLASS.position; feed.size=GLASS.size
	feed.mouse_filter=MOUSE_FILTER_IGNORE
	var glass=Control.new(); add_child(glass)
	glass.position=GLASS.position; glass.size=GLASS.size; glass.mouse_filter=MOUSE_FILTER_IGNORE
	glass.draw.connect(glaze.bind(glass))
	caption=c.label("",23); add_child(caption)
	caption.position=Vector2(74,241); caption.size=Vector2(636,48)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font",Ink.BODY)
	caption.add_theme_color_override("font_color",CREAM)
	caption.mouse_filter=MOUSE_FILTER_IGNORE
	for i in 4:
		var b=Button.new(); add_child(b)
		b.name="Switch"+str(i+1); b.accessibility_name=VERBS[i]
		b.size=Vector2(136,71); b.position=Vector2(800+146*(i%2),173 if i<2 else 424)
		b.flat=true
		for key in ["normal","hover","pressed","focus","disabled"]:
			b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
		b.mouse_entered.connect(queue_redraw); b.mouse_exited.connect(queue_redraw)
		b.focus_entered.connect(queue_redraw); b.focus_exited.connect(queue_redraw)
		b.button_down.connect(queue_redraw); b.button_up.connect(queue_redraw)
		b.pressed.connect(c.request.bind("five_well_aid" if i<2 else "five_well_tools",ACTIONS[i],""))
		c.field_panel.keys[KEY_1+i]=b
		buttons.append(b)
	var back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","离开",c.close_panel)
	add_child(back); back.position=Vector2(950,527); back.size=back.custom_minimum_size

func update_state(f,connected: bool,delay: float,people: bool,buffer: float):
	var world=f.world
	var line=world.get("well_tools",{})
	charge=ceili(float(world.get("preparation",{}).get("alarm_energy",0)))
	ringing=world.get("well_aid",{}).get("alarm_on",false)
	latched=world.get("well_repair",{}).get("latched",false)
	carriage=line.get("progress",0.)
	mode=line.get("mode","")
	jam=line.get("blocked",false)
	online=connected; age=delay; silhouette=people; warmup=buffer
	var available=f.items.get("fixed_alarm",false) and charge>0
	var enabled=[available and not ringing,ringing,mode in ["ready","returning"],mode in ["outbound","at_well"]]
	var changed=false
	for i in 4:
		var locked=not enabled[i]
		if buttons[i].disabled==locked: continue
		buttons[i].disabled=locked
		buttons[i].mouse_default_cursor_shape=CURSOR_POINTING_HAND if enabled[i] else CURSOR_ARROW
		changed=true
	var signal_text=""
	if not connected: signal_text="井口影像离线"
	elif not feed.texture: signal_text="同步井口影像" if delay<0. else "信号中断"
	if signal_text!=caption.text:
		caption.text=signal_text; changed=true
	var now=Time.get_ticks_msec()
	if changed or now>=next_refresh:
		next_refresh=now+66
		queue_redraw()

func box(x,y,width,height,color):
	draw_rect(Rect2(x,y,width,height),color)

func ink(x,y,words,pt=21,color=CREAM,font=Ink.BODY):
	draw_string(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func screw(x,y):
	var pos=Vector2(x,y)
	draw_circle(pos+Vector2(0,2),9,SHADE)
	draw_circle(pos,8,EDGE)
	draw_line(pos-Vector2(5,2),pos+Vector2(5,2),SHADE,3.,true)

func light(x,y,color):
	var pos=Vector2(x,y)
	draw_circle(pos,12,DARK)
	draw_circle(pos,8,color)
	draw_circle(pos,18,Color(color,.09))
	draw_circle(pos-Vector2(2,3),3,Color(CREAM,.58))

func glaze(layer):
	# No fabricated imagery: glass remains on top of the real camera texture.
	var ext=GLASS.size
	for y in range(0,int(ext.y),5):
		layer.draw_line(Vector2(0,y),Vector2(ext.x,y),Color("08131922"),1.)
	for i in range(1,11):
		layer.draw_rect(Rect2(Vector2.ZERO,ext).grow(-i),Color(0,0,0,.21-i*.017),false,1.)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner=ext*.5+(ext*.5-Vector2(20,20))*Vector2(x,y)
			layer.draw_polyline(PackedVector2Array([corner-Vector2(x*22,0),corner,corner-Vector2(0,y*22)]),Color("d8ebd48c"),2.)

func center_notice(y: int,line: String,pt: int,tint: Color):
	draw_string(Ink.BODY,Vector2(GLASS.position.x+16,y),line,HORIZONTAL_ALIGNMENT_CENTER,GLASS.size.x-32,pt,tint)

func monitor():
	box(31,32,723,556,SHADE)
	box(38,39,709,542,Color("232e2e"))
	box(46,85,692,398,EDGE)
	box(49,88,686,392,DARK)
	draw_rect(GLASS,Color("102121"))
	ink(62,73,"井口监视",25)
	ink(201,73,"CAM   02",23,Color("adbfad"),Ink.INDEX)
	if feed.texture:
		light(376,63,ORANGE if silhouette else MINT)
		ink(399,71,"发现身影" if silhouette else "未见人影",21,ORANGE if silhouette else CREAM)
		ink(590,72,"%.1f 秒前"%age,23,MINT)
	else:
		ink(572,71,"延时 ≥ 2 秒",21,CREAM)
		# Open contacts are a loss of bypass power, not an empty yard.
		if not online:
			for x in [332,452]:
				draw_circle(Vector2(x,202),8,ORANGE,false,3.,true)
			draw_line(Vector2(264,202),Vector2(324,202),ORANGE,3.)
			draw_line(Vector2(460,202),Vector2(520,202),ORANGE,3.)
			draw_line(Vector2(340,199),Vector2(427,168),ORANGE,4.,true)
			center_notice(330,"铁门断电卡住了，去不了车站。",25,ORANGE)
			var next="用手机或按 1 开外墙喇叭，再按 3 把工具箱送到井口。"
			if mode=="taken": next="工具箱已接走。井底接通备用电源后，监控会恢复。"
			elif jam: next="导索卡住了。经过工具箱时，靠近就能接住。"
			elif mode in ["outbound","at_well"]: next="只派一人沿车库西墙下井接电。经过箱子就能接住。"
			elif ringing or buttons[0].disabled: next="把工具箱送到井口，派一人下井接上备用电源。"
			center_notice(387,next,21,CREAM)
		else:
			for i in 16: box(265+i*16,306,12,9,MINT if i<warmup*16 else HULL)
	box(57,507,211,50,DARK)
	light(84,532,MINT if latched else RED)
	ink(109,540,"车站铁门已锁" if latched else "车站铁门未锁",24,MINT if latched else RED)
	draw_set_transform(Vector2(319,516),-.028)
	box(0,0,213,43,Color("d2c69e"))
	for x in [7,192]: box(x,4,13,35,Color("ab9b72"))
	ink(45,30,"墙后是盲区",24,SHADE)
	draw_set_transform(Vector2.ZERO)
	for i in 8:
		box(614+i*14,511,7,42,DARK); box(614+i*14,553,7,2,EDGE)

func speaker():
	ink(801,79,"外墙喇叭",25)
	light(976,68,ORANGE if ringing else Color("506764"))
	ink(999,77,"响铃" if ringing else "静音",21,ORANGE if ringing else CREAM)
	var tint=MINT if charge>35 else RED
	box(800,105,290,44,SHADE)
	ink(809,135,"共用电池",18)
	for i in 10: box(896+i*12,116,9,22,tint if i*10<charge else HULL)
	ink(1027,136,str(charge)+"%",20,CREAM,Ink.INDEX)

func guide():
	var absent=mode in ["taken","stored","evacuated"]
	ink(801,305,"工具箱",25)
	ink(985,304,"受阻" if jam else GUIDE.get(mode,"离线"),21,RED if jam else ORANGE)
	box(800,326,290,78,SHADE)
	ink(812,374,"侧院",18); ink(1041,374,"井口",18)
	box(865,346,161,3,EDGE)
	for x in [865,1026]: draw_circle(Vector2(x,347),6,CREAM)
	if absent: return
	var at=880+carriage*130
	var tint=RED if jam else ORANGE
	draw_circle(Vector2(at,347),7,tint)
	box(at-2,353,4,13,tint)
	box(at-19,365,38,23,tint)
	box(at-19,372,38,3,SHADE)
	box(at-4,371,8,8,tint)

func cap(index):
	var key=buttons[index]
	var down=[ringing,not ringing,mode=="outbound",mode=="returning"][index] or key.button_pressed
	var hot=not key.disabled and (key.is_hovered() or key.has_focus())
	var top=(ORANGE if down else CREAM if not key.disabled else EDGE)
	draw_set_transform(key.position)
	box(-2,-2,140,75,DARK)
	box(3,6,130,60,Color("777b6c"))
	var y=10 if down else 1
	box(3,y,130,57,top)
	box(3,y+1,130,3,Color("fffce396"))
	box(13,y+12,31,33,SHADE)
	ink(23,y+37,str(index+1),22,top,Ink.INDEX)
	ink(57,y+37,CAPS[index],23,SHADE)
	if hot: draw_rect(Rect2(-2,-2,140,75),ORANGE,false,4.)
	draw_set_transform(Vector2.ZERO)

func _draw():
	box(0,9,1136,611,DARK); box(0,0,1136,608,EDGE)
	box(3,4,1130,601,HULL)
	for x in [19,1117]:
		for y in [19,589]: screw(x,y)
	box(771,30,3,556,SHADE); box(774,30,2,556,EDGE)
	box(799,261,291,2,SHADE); box(799,263,291,1,EDGE)
	monitor()
	speaker()
	guide()
	for i in 4: cap(i)
	for i in 10: box(803+i*11,540,5,29,SHADE)
