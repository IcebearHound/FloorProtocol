extends Control
## Eight latching selectors around the facility's original 760 × 480 glass.
## Channel readouts see the sampled feed (including its recorded timestamp),
## never the real occupants behind a replay.
const Pad=preload("res://scripts/pad_caps.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const Signals=preload("res://scripts/facility_signals.gd")
const PAINT=preload("res://assets/fieldwork/hammertone.png")
const INK=Color("e9e6d8")
const DIM=Color("9bb1a8")
const MINT=Signals.SAFE
const AMBER=Signals.WAIT
const RED=Signals.STOP
const WELL=Color("091619")
const GLASS=Color("102426")
const TICKET=Color("d9d2b7")
const PENCIL=Color("253131")
const KEYS={"verify":"V","monitor_scan":"V","monitor_purge":"C","monitor_reveal":"C","monitor_alert":"Q","monitor_lure":"空格"}

var game: Node
var feed: Control
var radar: Control
var radar_mode=false
var font: Font
var timer=0.0
var buttons: Array=[]
var task_offset=0
var previous_channel=-1
var hover=Vector2(-1,-1)

var rim=StyleBoxFlat.new()
var icons={}

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	font=Registry.BODY
	Pad.watch(queue_redraw)
	feed=load("res://scripts/surveillance.gd").new()
	feed.game=game
	feed.position=Vector2(254,72)
	feed.size=Vector2(760,480)
	add_child(feed)
	radar=load("res://scripts/radar_panel.gd").new(); radar.game=game
	radar.position=feed.position; radar.size=feed.size; radar.visible=false; add_child(radar)
	mouse_exited.connect(cursor.bind(Vector2(-1,-1)))

func reset_shift():
	hide()
	radar_mode=false; radar.hide()
	feed.channel=0; feed.hide()
	task_offset=0; previous_channel=-1
	buttons.clear()
	cursor(Vector2(-1,-1))

func _process(delta):
	if not visible: return
	timer+=delta
	var p=game.local_player
	if is_instance_valid(p) and p.channel!=previous_channel:
		# Number keys change the player directly. Don't leave an old
		# dispatch slip under the pointer until the next clock tick.
		task_offset=0; previous_channel=p.channel
		feed.channel=p.channel; feed.queue_redraw()
	elif timer<.10: return
	timer=0
	queue_redraw()

func label(at: Vector2,value: String,px: int=16,color: Color=INK):
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func digits(at: Vector2,value: String,px: int,color: Color):
	draw_string(Registry.INDEX,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func inset(area: Rect2,color: Color,radius=4):
	rim.bg_color=color; rim.set_corner_radius_all(radius)
	draw_style_box(rim,area)

func box(area: Rect2,bg: Color,border: Color=Color("5d7468")):
	inset(area.grow(3.),border,7)
	inset(area.grow(3.).grow_side(SIDE_BOTTOM,-2.),Color("071110"),7)
	inset(area,bg)

func cap(area: Rect2,color: Color,down=false):
	inset(area.grow(2.),Color("071111"),5)
	inset(area,color.darkened(.45))
	var face=area.grow_side(SIDE_BOTTOM,-1. if down else -4.)
	inset(face,color.lightened(.22))
	inset(face.grow_side(SIDE_TOP,-1.5),color)

func pilot(at: Vector2,tint: Color,on=true):
	draw_circle(at,7,WELL,true,-1,true)
	if on: draw_circle(at,9,Color(tint,.105),true,-1,true)
	draw_circle(at,5,tint if on else Color("44524e"),true,-1,true)
	draw_circle(at-Vector2(1,1),2,INK if on else Color("606963"),true,-1,true)

func cursor(at: Vector2):
	for b in buttons:
		if b.enabled and b.rect.has_point(at):
			mouse_default_cursor_shape=CURSOR_POINTING_HAND
			if not b.rect.has_point(hover): queue_redraw()
			hover=at
			return
	if mouse_default_cursor_shape!=CURSOR_ARROW: queue_redraw()
	mouse_default_cursor_shape=CURSOR_ARROW
	hover=at

func _gui_input(event):
	if not is_instance_valid(game.local_player) or not game.local_player.monitor: return
	if event is InputEventMouseMotion: cursor(event.position)
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		game.toggle_monitor(); accept_event(); return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if event.position.y>562 and event.position.x>254 and event.position.x<1014:
			var count=game.monitoring.tasks(game.local_player.channel).size()
			task_offset=clampi(task_offset+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,maxi(0,count-2))
		else: select_channel(posmod(game.local_player.channel+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),8))
		accept_event(); queue_redraw(); return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	for b in buttons:
		if b.enabled and b.rect.has_point(event.position):
			if b.command=="channel": select_channel(int(b.value))
			elif b.command=="radar":
				radar_mode=not radar_mode; radar.visible=radar_mode; feed.visible=not radar_mode
			elif b.command=="close": game.toggle_monitor()
			elif b.command=="scroll": task_offset+=int(b.value)
			else: game.request_action(b.command,b.value)
			if b.command not in ["channel","close"]: game.sound.ui("confirm")
			accept_event(); queue_redraw(); return

func select_channel(ch: int):
	game.local_player.channel=ch
	feed.channel=ch
	task_offset=0
	game.sound.ui("tab")

func _draw():
	if not font or not is_instance_valid(game.local_player): return
	var p=game.local_player
	var m=game.monitoring
	var s=game.state
	var t=float(s.get("elapsed",0))
	var fixed=m.fixed(p)
	var ch=p.channel
	var jobs=m.tasks(ch)
	buttons.clear()
	hover=Pad.pointer_at(self)
	draw_rect(Rect2(0,0,1344,716),WELL)
	draw_texture_rect(PAINT,Rect2(3,3,1338,708),false,Color("9caab2"))
	draw_rect(Rect2(4,4,1336,706),Color("0d181b55"))
	draw_rect(Rect2(4,4,1336,2),Color("78928a"))
	box(Rect2(251,69,766,486),WELL)
	header(s,ch,t,fixed,p.battery)
	for i in 8:
		channel_key(i,i==ch,m.feed(i),jobs.size() if i==ch else m.tasks(i).size())
	history(s.get("monitor_log",[]))
	map_view(Rect2(1032,72,294,224),ch,m)
	var wait=ceili(maxf(0.,float(s.get("monitor_ping_next",{}).get(p.peer_id,0))-t))
	controls(s,ch,t,fixed,p.battery,wait)
	tickets(jobs,ch,wait,s.get("monitor_marks",{}).get(p.peer_id,{}),t)
	cursor(hover)

func header(s,ch: int,t: float,fixed: bool,battery: float):
	# Lens stamped into the fascia; the green window is the independent clock.
	var lens=Vector2(40,35)
	draw_circle(lens,18,INK,false,1.6,true)
	for i in 6:
		var axis=Vector2.from_angle(i*PI/3.)
		draw_line(lens+axis*17.,lens+axis.orthogonal()*7.,INK,2.,true)
	label(Vector2(72,33),"夜间安全教育中枢",19)
	label(Vector2(72,54),"左杆指向   A 点按" if Pad.active else "1–8 或滚轮换台",14,INK)
	box(Rect2(254,16,760,39),WELL)
	label(Vector2(270,41),"主时钟",15,DIM)
	digits(Vector2(331,46),"%02d:%02d" % [int(t)/60,int(t)%60],27,MINT)
	for x in [422,804]: draw_rect(Rect2(x,23,1,25),Color("435857"))
	alarms(s,ch,t)
	if fixed:
		pilot(Vector2(829,35),MINT)
		label(Vector2(846,41),"安保室  ·  外接供电",16,MINT)
	else:
		var color=MINT if battery>20 else RED
		label(Vector2(821,41),"便携",15,DIM)
		digits(Vector2(865,44),"%03d%%"%int(battery),22,color)
		draw_rect(Rect2(931,26,63,19),color,false,1.5)
		draw_rect(Rect2(996,31,3,9),color)
		for i in 8:
			draw_rect(Rect2(935+7*i,30,5,11),color if battery>i*12.5 else Color("273b39"))
	if s.get("overheat",false): label(Vector2(1034,42),"过热 · 耗电加快",16,RED)
	else:
		for i in 12:
			inset(Rect2(1039+i*10,23,5,27),Color("789389"),2)
			inset(Rect2(1039+i*10,22,5,26),WELL,2)
	var area=Rect2(1172,14,154,43)
	cap(area,Color("f5ddb1") if area.has_point(hover) else TICKET)
	if Pad.active:
		Pad.glyph(self,Rect2(1192,20,28,28),"B",WELL)
		Pad.glyph(self,Rect2(1226,19,30,30),"LB",WELL)
	else: label(Vector2(1188,40),"Tab / 右键",15,WELL)
	label(Vector2(1272,41),"收起",17,WELL)
	buttons.append({"rect":area,"command":"close","value":"","enabled":true})

func alarms(s,ch: int,t: float):
	var alerts=[]
	var phase=fmod(t,48.)
	var rules=s.get("rules",[])
	if rules.has("bell") and phase>=36. and phase<44.:
		alerts.append(["bell","准备停步" if phase<40. else "保持静止",AMBER if phase<40. else RED,(40. if phase<40. else 44.)-phase])
	if game.is_yellow(): alerts.append(["light",Pad.label("F")+" 关手电",AMBER,39.-phase])
	if rules.has("quiet") and fmod(t,72.)>=52.: alerts.append(["quiet","禁用喇叭",RED,72.-fmod(t,72.)])
	if not alerts.is_empty():
		var x=443 if alerts.size()>1 else 533
		for a in alerts:
			if not icons.has(a[0]): icons[a[0]]=Signals.icon(a[0])
			draw_texture_rect(icons[a[0]],Rect2(x,22,27,27),false,a[2])
			label(Vector2(x+36,42),a[1],17,a[2])
			digits(Vector2(x+127,44),"%02d"%ceili(a[3]),22,a[2])
			x+=182
		return
	var m=game.monitoring
	var state=m.probe_status(ch)
	var info="留意影像时钟"
	var color=AMBER
	if state=="回灯失配": info="隔离旧片，再看现场"; color=RED
	elif not m.available(ch): info="画面中断"
	elif m.feed(ch).odd>0: state="姿态异常"; info="留意影像中的人形"; color=RED
	elif state=="回灯一致": info="仍需现场核对身份"; color=MINT
	elif state.begins_with("核验中"): info="观察白色回灯"
	pilot(Vector2(450,35),color)
	label(Vector2(468,41),state+"    /    "+info,17,color)

func channel_key(i: int,selected: bool,sample,jobs: int):
	var area=Rect2(18,72+i*63,222,56)
	var y=area.position.y
	var m=game.monitoring
	var status=m.probe_status(i)
	var danger=status=="回灯失配" or sample.odd>0
	var lit=selected or danger or status!="未核验"
	var color=RED if danger else MINT if status=="回灯一致" else AMBER
	var hot=area.has_point(hover)
	inset(area,Color("305154") if hot else Color("244240") if selected else GLASS)
	if selected: draw_rect(Rect2(236,y+4,4,48),MINT)
	cap(Rect2(22,y+4,45,48),INK if hot else MINT if selected else Color("425856"),selected)
	digits(Vector2(31,y+36),"%02d"%(i+1),25,WELL if selected or hot else INK)
	pilot(Vector2(83,y+17),color,lit)
	label(Vector2(96,y+23),m.SHORT[i],17,INK)
	label(Vector2(77,y+45),status,14,color if lit else DIM)
	label(Vector2(177,y+22),"离线" if sample.offline else "人形 %02d"%sample.count,14,AMBER if sample.offline else INK)
	label(Vector2(177,y+45),"姿态异常" if sample.odd>0 else "工单 %02d"%jobs,14,RED if sample.odd>0 else DIM)
	buttons.append({"rect":area,"command":"channel","value":str(i),"enabled":true})

func history(log):
	box(Rect2(18,579,222,119),GLASS)
	label(Vector2(30,601),"线路记录",16,INK)
	draw_rect(Rect2(105,594,122,1),Color("5f7368"))
	if log.is_empty():
		label(Vector2(30,637),"尚无线路记录",15,DIM)
		label(Vector2(30,669),"收起监控后，按住 "+Pad.label("Q")+" 举证",14,MINT)
	for i in mini(2,log.size()):
		var item=log[i]
		var y=620+i*42
		digits(Vector2(30,y),"%02d:%02d     CH-%02d" % [int(item.time)/60,int(item.time)%60,item.ch+1],15,DIM)
		label(Vector2(30,y+19),str(item.message).left(16),13,MINT)

func map_view(area: Rect2,ch: int,m):
	box(area,WELL)
	var base=area.position
	var plan=game.world.layout
	var factor=2.2
	var origin=area.position+Vector2(198,112)-plan.BOUNDS.get_center()*factor
	for i in 9: draw_rect(Rect2(base+Vector2(110+22*i,7),Vector2(1,210)),GLASS)
	for i in 10: draw_rect(Rect2(base+Vector2(104,13+22*i),Vector2(186,1)),GLASS)
	var map=Transform2D(0.,Vector2.ONE*factor,0.,origin)
	for z in plan.zones:
		if z.level!=m.DECKS[ch] or z.title=="07-乙": continue
		var points=map*z.poly
		draw_colored_polygon(points,MINT if z.ch==ch else Color("30435b"))
		points.append(points[0]); draw_polyline(points,INK if z.ch==ch else Color("79918c"),1,true)
	var operator=game.local_player
	var p=operator.position
	if m.Passage.lane(game.state,operator)<0 and m.region(p)>=0 and m.Levels.number(p)==m.DECKS[ch]:
		var me=map*Vector2(p.x,p.z)
		draw_circle(me,6,WELL,true,-1,true)
		draw_circle(me,7,AMBER,false,2,true)
		draw_circle(me,2,AMBER,true,-1,true)
	label(base+Vector2(13,29),"B%d 定位"%m.DECKS[ch],16)
	digits(base+Vector2(13,69),"CH-%02d"%(ch+1),28,MINT)
	label(base+Vector2(13,92),m.SHORT[ch],16,MINT)
	draw_circle(base+Vector2(20,119),5,AMBER,false,2,true)
	label(base+Vector2(36,125),"本机",14,AMBER)
	draw_rect(Rect2(base+Vector2(15,139),Vector2(11,11)),MINT)
	label(base+Vector2(36,150),"选区",14,INK)
	label(base+Vector2(13,177),"北 ↑",14,DIM)
	draw_rect(Rect2(base+Vector2(14,197),Vector2(44,3)),DIM)
	draw_rect(Rect2(base+Vector2(14,197),Vector2(22,3)),INK)
	digits(base+Vector2(64,204),"20 m",14,DIM)

func choice(area: Rect2,title: String,detail: String,command: String,value: String,enabled: bool=true,color: Color=INK):
	var hot=enabled and area.has_point(hover)
	var at=area.position
	var tint=color if enabled else DIM
	inset(area,Color("35534f") if hot else Color("19302f") if enabled else Color("162325"))
	var key=Rect2(at+Vector2(6,6),Vector2(43,43))
	var face=tint.lightened(.25) if hot else tint
	if enabled: cap(key,face)
	else: inset(key,WELL)
	var text=WELL if enabled else DIM
	# In desk mode A/RT mean click, NOT Space. X and D-left still send
	# Q and C directly. V and T are optional on the View remote.
	var binding=KEYS.get(command,"")
	if Pad.active:
		var button=Pad.label("Q") if binding=="Q" else "十字←" if binding=="C" else "A"
		Pad.glyph(self,key.grow(-6.),button,text)
	elif binding=="":
		var a=at+Vector2(27,25)
		draw_arc(a-Vector2(0,4),9,PI,TAU,15,text,2.,true)
		draw_arc(a+Vector2(0,4),9,0,PI,15,text,2.,true)
		for dx in [-9,9]: draw_line(a+Vector2(dx,-5),a+Vector2(dx,5),text,2.,true)
		draw_line(a-Vector2(8,2),a+Vector2(8,-2),text,1.5,true)
		draw_line(a-Vector2(0,13),a-Vector2(0,2),text,1.5,true)
		draw_circle(a-Vector2(4,6),3,text,true,-1,true)
	elif binding=="空格": label(at+Vector2(12,32),binding,15,text)
	else: digits(at+Vector2(21,34),binding,22,text)
	label(at+Vector2(61,23),title,18,INK if enabled else DIM)
	label(at+Vector2(61,44),detail,14,tint)
	pilot(at+Vector2(275,17),tint,enabled)
	buttons.append({"rect":area,"command":command,"value":value,"enabled":enabled})

func controls(s,ch: int,t: float,fixed: bool,battery: float,wait: int):
	var m=game.monitoring
	var online=m.available(ch)
	var id=str(ch)
	var scan=s.get("radar_scans",{}).get(ch,{})
	var valid=not scan.get("pending",true) and t<=scan.get("expires",0)
	var echo=valid and scan.contacts.any(func(e):return not e.registered)
	var first=Rect2(1032,309,294,55)
	var second=Rect2(1032,372,294,55)
	var alert="共享 35 秒 · 不判定身份"
	if radar_mode:
		var cool=ceili(maxf(0.,float(s.get("radar_next",{}).get(ch,0))-t))
		var hint="采样 2.5 秒" + (" · 外接免费" if fixed else " · 耗电 10%")
		if not online: hint="等待线路重接"
		elif cool: hint="冷却 %02d 秒"%cool
		elif not fixed and battery<10: hint="电量不足 · 需要 10%"
		choice(first,"扫描回波",hint,"monitor_scan",id,online and cool==0 and (fixed or battery>=10),MINT)
		var lock=ceili(maxf(0.,float(s.get("radar_reveal_next",0))-t))
		var powered=s.get("power_done",false)
		hint="命中显形 6 秒" + (" · 外接免费" if fixed else " · 耗电 12%")
		if not powered: hint="先恢复主配电"
		elif not online: hint="等待线路重接"
		elif lock: hint="冷却 %02d 秒"%lock
		elif not valid: hint="等待扫描结果" if scan.get("pending",false) else "先扫描本区"
		elif not fixed and battery<12: hint="电量不足 · 需要 12%"
		choice(second,"显形脉冲",hint,"monitor_reveal",id,online and valid and powered and lock==0 and (fixed or battery>=12),AMBER)
		alert="共享采样位置 · 随回波过期" if echo else "没有未登记回波" if valid else "等待有效采样"
	else:
		var probe=s.get("monitor_probes",{}).get(ch,{})
		var busy=ceili(maxf(0.,float(probe.until)+2.-t)) if not probe.is_empty() else 0
		var hint="3 秒比对回灯" + (" · 外接免费" if fixed else " · 耗电 8%")
		if not online: hint="等待线路重接"
		elif busy: hint="再次核验还需 %02d 秒"%busy
		elif not fixed and battery<8: hint="电量不足 · 需要 8%"
		choice(first,"回灯核验",hint,"verify",id,online and busy==0 and (fixed or battery>=8),MINT)
		var replay=m.probe_status(ch)=="回灯失配"
		hint="回灯失配时可重接"
		if not online: hint=m.probe_status(ch)+" 秒"
		elif replay: hint="6 秒重接 · 可靠 35 秒"+("" if fixed else " · 6%")
		if replay and not fixed and battery<6: hint="电量不足 · 需要 6%"
		choice(second,"隔离旧片",hint,"monitor_purge",id,replay and (fixed or battery>=6),RED)
		if not online: alert="等待线路重接"
	if wait: alert="标记更新还需 %02d 秒"%wait
	choice(Rect2(1032,435,294,55),"标记异常回波" if radar_mode else "标记危险区域",alert,"monitor_alert",id+(":radar" if radar_mode else ""),(echo if radar_mode else online) and wait==0,AMBER)
	var quiet=s.get("rules",[]).has("quiet") and fmod(t,72.)>=52.
	var delay=ceili(maxf(0.,float(s.get("monitor_lure_next",0))-t))
	var mute=""
	if not fixed: mute="仅安保室固定台可用"
	elif not s.get("power_done",false): mute="先恢复主配电"
	elif delay: mute="线路冷却 %02d 秒"%delay
	elif s.get("noise_active",false) or s.get("noise_at",0)>0: mute="有声设备正在占线"
	var risk="静默中 · 播放会暴露身份" if quiet else "延迟 3 秒 · 吸引听声实体"
	choice(Rect2(1032,498,294,55),"扬声器诱导",risk if mute=="" else mute,"monitor_lure",id,mute=="",RED if quiet else AMBER)
	var area=Rect2(1032,569,294,46)
	cap(area,Color("446462") if area.has_point(hover) else Color("273f3d"))
	inset(Rect2(1047,580,73,21),WELL,9)
	var tab=Rect2(1084 if radar_mode else 1049,581,34,19)
	cap(tab,AMBER if radar_mode else MINT)
	for i in 3: draw_rect(Rect2(tab.position+Vector2(11+i*5,3),Vector2(2,10)),Color("456360"))
	label(Vector2(1141,596),"切回示意影像" if radar_mode else "切至雷达点图",18)
	buttons.append({"rect":area,"command":"radar","value":"","enabled":true})
	memory(scan,t,valid,echo)

func memory(scan,t: float,valid: bool,echo: bool):
	# The storage dial continues after switching back to video; the hand
	# counts down the shared snapshot, not the scanner’s longer cooldown.
	var pending=scan.get("pending",false)
	var left=clampf((float(scan.until) if pending else float(scan.get("expires",0)))-t,0.,10.)
	var fraction=1.-left/2.5 if pending else left/10.
	var tint=AMBER if echo or pending else MINT if valid else DIM
	var centre=Vector2(1067,663)
	box(Rect2(1032,628,294,70),GLASS)
	draw_circle(centre,26,WELL,true,-1,true)
	draw_circle(centre,22,Color("344a46"),false,2.,true)
	if fraction>.001: draw_arc(centre,22,-PI/2.,TAU*fraction-PI/2.,40,tint,3.,true)
	for i in 10:
		var axis=Vector2.UP.rotated(i*TAU/10.)
		draw_line(centre+axis*16.,centre+axis*19.,tint,1.,true)
	digits(centre-Vector2(9,-7),"%02d"%ceili(left),19,tint)
	var title="扫描可发现隐身回波" if scan.is_empty() else "回波已过期"
	var detail="采样位置只保留 10 秒"
	if pending: title="正在采样"; detail="等待回波返回"
	elif valid:
		title="收到未登记回波" if echo else "没有可标记的回波"
		detail="采样点不会跟随移动"
	label(Vector2(1110,657),title,17,tint if valid or pending else INK)
	label(Vector2(1110,681),detail,14,DIM)

func tickets(jobs,ch: int,wait: int,mark,t: float):
	task_offset=clampi(task_offset,0,maxi(0,jobs.size()-2))
	label(Vector2(256,584),"本区工单   %02d"%jobs.size(),17)
	var hint="选中工单，向队友派发方位" if Pad.active else "T  派发首项    /    点击工单共享方位"
	if jobs.is_empty(): hint=""
	elif wait: hint="标记线路冷却   %02d 秒"%wait
	label(Vector2(409,584),hint,15,AMBER if wait else INK)
	if jobs.size()>2:
		label(Vector2(802,584),("右杆" if Pad.active else "滚轮")+"翻阅    %02d–%02d / %02d"%[task_offset+1,task_offset+2,jobs.size()],15)
	elif Pad.active: label(Vector2(830,584),"在画面上用右杆换台",15)
	box(Rect2(254,595,760,100),TICKET)
	for x in [266,1002]:
		for i in 6: draw_circle(Vector2(x,605+i*16),3.5,WELL,true,-1,true)
	draw_dashed_line(Vector2(281,645),Vector2(985,645),Color("958f77"),1.,5.)
	if jobs.is_empty():
		draw_set_transform(Vector2(633,645),-.055)
		var seal=Color("863e30")
		draw_rect(Rect2(-83,-25,166,50),TICKET)
		draw_rect(Rect2(-76,-21,152,42),seal,false,2.)
		label(Vector2(-55,7),"本区无待办",22,seal)
		draw_set_transform(Vector2.ZERO)
		return
	for i in mini(2,jobs.size()-task_offset):
		var job=jobs[task_offset+i]
		var y=595+i*50
		var area=Rect2(254,y,760,49)
		var sent=mark.get("target","")==job.key and t<mark.get("until",0)
		if not wait and area.has_point(hover): draw_rect(Rect2(279,y+1,710,47),Color("fff1cb"))
		digits(Vector2(290,y+32),"%02d"%(task_offset+i+1),20,Color("655642"))
		label(Vector2(332,y+31),job.label,17,PENCIL)
		var detail=job.detail
		if Pad.active: detail=detail.replace("长按 E ","长按 RT ").replace("按住 E ","按住 RT ").replace(" G 放下交接"," 十字→ 放下交接")
		label(Vector2(566,y+30),detail,15,PENCIL)
		var stamp=Color("265c4f") if sent else Color("746c5c") if wait else Color("85382a")
		draw_rect(Rect2(892,y+10,86,29),stamp,not wait and not sent,1.5 if wait or sent else -1.)
		label(Vector2(911,y+31),"已派发" if sent else "等待中" if wait else "派发 →",16,stamp if wait or sent else INK)
		buttons.append({"rect":area,"command":"monitor_task","value":str(ch)+":"+job.key,"enabled":not wait})
