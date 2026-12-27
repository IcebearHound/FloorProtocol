extends Control
## Drive and spectate through the same instrument. Only the active action gets
## the E position; the video never moves when the set of verbs changes.
const Drive=preload("res://scripts/campaign/spider_drive.gd")
const Keycap=preload("res://scripts/field_key.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const ICE=Color("a7e1d7")
const AMBER=Color("ffc185")
const BAR=68
var feed: TextureRect
var status: Label
var team: Label
var route: Label
var badge: Label
var strip: Container
var legends: Drive.Steering
var horizon: Control
var buttons={}
var dead=false
var heading=0
var echo

func readout(parent: Control,caption: String,point: Vector2,width: float,px: int,color: Color,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l=Label.new()
	l.text=caption; l.position=point; l.size=Vector2(width,36)
	l.mouse_filter=MOUSE_FILTER_IGNORE; l.horizontal_alignment=align; l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",Registry.BODY); l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color); l.add_theme_color_override("font_outline_color",Color("070e10ca"))
	l.add_theme_constant_override("outline_size",5)
	parent.add_child(l)
	return l

func build(bot):
	name="SpiderConsole"; custom_minimum_size=Vector2(0,666); size_flags_vertical=SIZE_EXPAND_FILL
	feed=TextureRect.new(); feed.texture=bot.viewport.get_texture()
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; add_child(feed)
	feed.set_anchors_and_offsets_preset(PRESET_FULL_RECT); feed.offset_bottom=-BAR
	feed.mouse_filter=MOUSE_FILTER_IGNORE; feed.clip_contents=true
	horizon=Control.new(); feed.add_child(horizon); horizon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	horizon.mouse_filter=MOUSE_FILTER_IGNORE; horizon.draw.connect(instruments)
	status=readout(feed,"连接中",Vector2(46,18),360,20,ICE)
	team=readout(feed,"",Vector2(34,66),440,17,Registry.INK)
	route=readout(feed,"",Vector2.ZERO,960,22,Registry.INK,HORIZONTAL_ALIGNMENT_CENTER)
	route.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_KEEP_SIZE,24)
	var c=bot.c
	dead=bot.state().get("destroyed",false)
	if dead:
		var recorder=HBoxContainer.new()
		recorder.alignment=BoxContainer.ALIGNMENT_CENTER
		recorder.add_theme_constant_override("separation",10)
		strip=recorder
	else:
		strip=Drive.new()
	add_child(strip)
	strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); strip.offset_top=-BAR
	if not dead:
		legends=Drive.Steering.new()
		strip.add_child(legends); legends.hide()
		for item in [["Space","接入","connect"],["Space","小跳","jump"],["F","开灯","lamp"],["R","鸣笛","alarm"],["E","检修","inspect"],["Q","旁观","release"]]:
			if item[2]=="alarm" and not c.five_day.enabled(): continue
			add_key(item[0],item[1],item[2],c.request.bind("spider",item[2],""))
		if c.five_day.enabled() and c.public.five_day.event=="D4-04":
			var relay=add_key("E","关楼内警报 · 看侧院","handoff",c.five_day.lure.handoff_and_watch)
			relay.name="WatchRelay"; relay.accessibility_name="关闭固定警报，查看侧院"
			strip.move_child(relay,strip.get_child_count()-2)
	else:
		badge=readout(strip,"",Vector2.ZERO,0,19,Registry.INK)
		badge.custom_minimum_size.x=452
	if c.five_day.enabled(): c.five_day.lure.loss.page(self)
	if strip is Drive: strip.prepare(feed,buttons,legends)
	horizon.queue_redraw()

func add_key(key: String,verb: String,action: String,callback: Callable) -> Button:
	var b=Keycap.new()
	b.configure(key,verb,callback,AMBER if action in ["alarm","inspect","handoff","save"] else ICE)
	strip.add_child(b); buttons[action]=b
	return b

const INSTRUMENT=Color("071315dc")
var nav={}
var charge=0
var frame_heading=0.
var optics: Camera3D
var chassis: Node3D

func steer(bot,s: Dictionary,online: bool,joined: bool):
	var c=bot.c
	if is_instance_valid(legends):
		if not online or not joined: legends.hide()
		legends.sample(bot.sent_motion if legends.visible and c.game.pointer.focused else Vector3.ZERO)
	charge=ceili(s.battery)
	status.text="操控中" if joined else "旁观"
	if not online: status.text="已收起" if s.packed else "电量耗尽" if s.battery<=0 else "断线"
	chassis=bot.actor; optics=bot.camera
	frame_heading=-chassis.rotation.y
	heading=posmod(roundi(rad_to_deg(frame_heading)),360)
	team.visible=c.game.players.size()>1
	if team.visible: team.text=bot.team_text(s)
	route.text=""; nav={}
	if online and c.five_day.enabled() and joined:
		var f=c.public.five_day
		if f.event in ["D4-02","D4-04"]:
			if f.done.has("power" if f.event=="D4-02" else "clear"):
				nav=c.five_day.preparation.robot.navigation()
			else:
				nav={"mode":"wait","title":"等待通电" if f.event=="D4-02" else "先看卧室门前的监控"}
	horizon.accessibility_name=nav.get("title","")
	if nav.has("recorded"):
		horizon.accessibility_name+="，夜间循迹已录 %d 段，共 %d 段"%[nav.recorded,nav.points.size()]
	horizon.queue_redraw()

func line(a: Vector2,b: Vector2,color: Color,width:=2.):
	horizon.draw_line(a,b,color,width,true)

func caption(at: Vector2,value: String,color: Color,px:=20,font: Font=Registry.BODY):
	horizon.draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func triangle(at: Vector2,angle: float,r: float,color: Color):
	var arrow=PackedVector2Array()
	for pt in [Vector2(0,-1),Vector2(.7,.8),Vector2(0,.48),Vector2(-.7,.8)]: arrow.append(at+pt.rotated(angle)*r)
	horizon.draw_colored_polygon(arrow,color)

func meter():
	var tint=AMBER if charge<25 else ICE
	var at=Vector2(127,26)
	horizon.draw_rect(Rect2(at,Vector2(48,20)),tint,false,2)
	line(at+Vector2(52,6),at+Vector2(52,14),tint,4)
	for i in 5:
		horizon.draw_rect(Rect2(at+Vector2(4+8.5*i,4),Vector2(6,12)),Color(tint,1. if charge>i*20 else .18))
	caption(at+Vector2(64,18),"%d%%"%charge,tint,22,Registry.INDEX)

func receiver(center: Vector2,level: float,color: Color):
	horizon.draw_circle(center,32,INSTRUMENT)
	horizon.draw_arc(center,29,0,TAU,64,Color(color,.26),3,true)
	if level>0: horizon.draw_arc(center,29,-PI*.5,-PI*.5+TAU*minf(1,level),64,color,4,true)
	horizon.draw_circle(center,5,color)
	for r in [12,19]:
		for a in [0.,PI]: horizon.draw_arc(center,r,a-.79,a+.79,16,color,2.5,true)

# North-up inset. Connect bends in the real drive order; anchor the
# arrow to chassis heading rather than the lagging replicated yaw.
func strip_map(area: Vector2,tint: Color):
	var points: Array=nav.points
	var first: Vector3=points.front()
	var rect=Rect2(Vector2(first.x,first.z),Vector2.ZERO)
	for p in points: rect=rect.expand(Vector2(p.x,p.z))
	var here=Vector2(chassis.position.x,chassis.position.z)
	rect=rect.expand(here)
	var ratio=minf(11.,minf(164./maxf(1,rect.size.x),104./maxf(1,rect.size.y)))
	var center=area-Vector2(125,96)
	var offset=center-rect.get_center()*ratio
	horizon.draw_rect(Rect2(center-Vector2(105,72),Vector2(210,144)),Color("071315c9"))
	for i in range(-4,5):
		for j in range(-3,4): horizon.draw_circle(center+Vector2(20*i,20*j),1.1,Color(ICE,.26))
	preload("res://scripts/campaign/wayfinding.gd").stamp(horizon,center+Vector2(-92,-58),"north",17,ICE)
	var tip=offset+here*ratio
	for i in points.size():
		var at=offset+Vector2(points[i].x,points[i].z)*ratio
		var col=tint if i==nav.index else Color(ICE,.48 if i>nav.index else .27)
		if i>0:
			var prev=offset+Vector2(points[i-1].x,points[i-1].z)*ratio
			line(prev,at,col,2.5)
		if i==nav.index:
			line(at,tip,tint,2)
			horizon.draw_arc(at,9,0,TAU,32,tint,2,true)
		horizon.draw_circle(at,4,col)
	var end=offset+Vector2(points.back().x,points.back().z)*ratio
	if end.distance_to(tip)>22:
		horizon.draw_circle(end,10,INSTRUMENT,true,-1,true)
		preload("res://scripts/campaign/wayfinding.gd").stamp(horizon,end,"flag",16,tint)
	triangle(tip,frame_heading,14,Color("0b1419")); triangle(tip,frame_heading,11,Color.WHITE)

func locator(area: Vector2,range_m: float,bearing: float,tint: Color):
	var focus=chassis.get_parent().to_global(nav.target+Vector3.UP*.1)
	var screen=optics.unproject_position(focus)*area/Vector2(optics.get_viewport().size)
	if optics.is_position_behind(focus) or screen.x<54 or screen.x>area.x-54:
		var side=-1. if bearing<0 else 1.
		var edge=Vector2(42 if side<0 else area.x-42,area.y*.5)
		horizon.draw_circle(edge,26,INSTRUMENT)
		for i in [-1,1]:
			var mid=edge+Vector2(side*(i*6+5),0)
			for j in [-1,1]: line(mid,mid+Vector2(-12*side,j*12),tint,3)
		return
	# Shallow perspectives put a close cell under the lens: pin the last
	# bracket to the frame edge until the actual pickup test succeeds.
	screen.y=clampf(screen.y,96,area.y-58)
	var r=clampf(70./maxf(.4,range_m-.25),23,66)
	if nav.points.size()>1:
		for i in 2:
			var mid=screen-Vector2(0,13+12*i)
			for side in [-1,1]: line(mid,mid+Vector2(16*side,-9),tint,4.)
		horizon.draw_arc(screen,r,0,TAU,64,Color(tint,.84),2.5,true)
	else:
		for i in [-1,1]:
			for j in [-1,1]:
				var corner=screen+Vector2(i,j)*r
				for along in [Vector2(-i,0),Vector2(0,-j)]:
					line(corner,corner+along*15,INSTRUMENT,5)
					line(corner,corner+along*15,tint,3)

# Each slot represents a turn the pilot actually reached in daylight.
# Day: record as you travel. Night: only the lit section can steer for you.
func track_memory(area: Vector2):
	if not nav.has("recorded"): return
	var night=nav.get("night",false)
	var known=int(nav.recorded)
	if night and known==0: return
	var origin=area-Vector2(230,218)
	var count=nav.points.size()
	horizon.draw_rect(Rect2(origin,Vector2(210,42)),INSTRUMENT)
	var live=nav.get("auto",false)
	var label="循迹结束" if night and nav.index>=known and not live else "夜间循迹"
	var hue=ICE if night else AMBER
	caption(origin+Vector2(10,28),label,hue,17)
	for i in count:
		var x=origin+Vector2(103+i*21,21)
		var passed=night and i<nav.index
		if i>0: line(x-Vector2(16,0),x-Vector2(6,0),Color(hue,.42),2.)
		if passed: horizon.draw_circle(x,3.,Color(ICE,.47),true,-1,true)
		elif i<known:
			horizon.draw_circle(x,5.,hue,true,-1,true)
			if live and i==nav.index: horizon.draw_circle(x,8.,hue,false,1.5,true)
		else: horizon.draw_circle(x,4.,Color(Registry.INK,.64),false,1.6,true)

func guidance(area: Vector2):
	var driving=nav.mode=="road"
	var tint=ICE if nav.get("auto",false) or nav.mode in ["home","lift"] else AMBER
	var origin=Vector2(22,area.y-110)
	var center=origin+Vector2(48,44)
	var size_x=320 if nav.mode in ["shutter","wait"] else 262
	horizon.draw_rect(Rect2(origin,Vector2(size_x,88)),INSTRUMENT)
	var label: String=nav.title
	var sub=""
	if driving:
		var delta: Vector3=nav.target-chassis.position; delta.y=0
		var bearing=wrapf(atan2(delta.x,-delta.z)-frame_heading,-PI,PI)
		var dist=delta.length()
		locator(area,dist,bearing,tint)
		horizon.draw_arc(center,30,0,TAU,56,Color(tint,.5),2,true)
		triangle(center,bearing,19,tint)
		if nav.points.size()>1:
			strip_map(area,tint)
			track_memory(area)
			for i in nav.points.size():
				var width=minf(23.,139./nav.points.size())
				horizon.draw_rect(Rect2(origin+Vector2(92+width*i,76),Vector2(width-4,3)),tint if i<=nav.index else Color(ICE,.25))
		sub="%.1f m"%dist
		if nav.get("auto",false): sub+="    移动接管"
		elif nav.get("cargo",false): sub+="    已装载"
		elif nav.points.size()>1: sub+="    %02d / %02d"%[nav.index+1,nav.points.size()]
	elif nav.mode=="test":
		receiver(center,nav.elapsed/nav.duration,tint)
		sub="%.1f / %.1f s"%[nav.elapsed,nav.duration]
	elif nav.mode in ["home","lift"]:
		horizon.draw_arc(center,29,0,TAU,64,tint,2.5,true)
		line(center+Vector2(-13,0),center+Vector2(-4,9),tint,4)
		line(center+Vector2(-4,9),center+Vector2(14,-10),tint,4)
		sub=("充电中" if charge<100 else "电量已满") if nav.mode=="home" else "等待装载"
	elif nav.mode=="stay": receiver(center,1.,tint)
	else:
		for i in 4: line(center+Vector2(-19,-18+i*8),center+Vector2(19,-18+i*8),tint,3)
		if nav.mode=="shutter": sub="Esc"
	caption(origin+Vector2(92,39 if sub else 52),label,Registry.INK,22)
	if sub: caption(origin+Vector2(92,66),sub,tint,19)
	if nav.get("alarm",false):
		var tag="机载警报" if nav.get("night",false) or nav.mode in ["test","stay"] else "警报响起 · 不计时"
		var at=Vector2(area.x-62-Registry.BODY.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,43)
		horizon.draw_circle(at-Vector2(17,7),6,AMBER)
		caption(at,tag,AMBER,19)

func instruments():
	var area=horizon.size
	if area.x<200: return
	var center=area*.5
	for i in 36:
		var alpha=pow(1.-float(i)/36.,2.)*.095
		horizon.draw_rect(Rect2(0,0,area.x,30+i*3),Color(.01,.04,.04,alpha))
		horizon.draw_rect(Rect2(0,area.y-30-i*3,area.x,30+i*3),Color(.01,.04,.04,alpha))
	horizon.draw_circle(Vector2(29,36),5,AMBER if dead else ICE)
	if dead: return
	meter()
	if not nav.is_empty(): guidance(area)
	for i in range(-30,31):
		var angle=posmod(heading+i,360)
		if angle%5!=0: continue
		var x=center.x+float(i)*5.6
		var tick=11 if angle%15==0 else 5
		horizon.draw_line(Vector2(x,24),Vector2(x,24+tick),Color(ICE,.72),2.)
		if angle%90==0:
			horizon.draw_string(Registry.INDEX,Vector2(x-20,57),["N","E","S","W"][angle/90],HORIZONTAL_ALIGNMENT_CENTER,40,18,ICE)
	horizon.draw_colored_polygon(PackedVector2Array([Vector2(center.x-5,13),Vector2(center.x+5,13),Vector2(center.x,20)]),AMBER)
	if not nav.is_empty(): return
	for side in [-1,1]:
		var at=center+Vector2(side*50,0)
		horizon.draw_line(at,at+Vector2(side*34,0),Color(ICE,.63),1.5)
		horizon.draw_line(at-Vector2(0,6),at+Vector2(0,6),Color(ICE,.63),1.5)
