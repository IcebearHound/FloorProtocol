extends Control

const INK=Color("f1ede6")
const DIM=Color("b3aeaa")
const AMBER=Color("e3c6a6")
const RED=Color("f07b62")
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

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	feed=load("res://scripts/surveillance.gd").new()
	feed.game=game
	feed.position=Vector2(254,72)
	feed.size=Vector2(760,480)
	add_child(feed)
	radar=load("res://scripts/radar_panel.gd").new(); radar.game=game
	radar.position=feed.position; radar.size=feed.size; radar.visible=false; add_child(radar)
	mouse_exited.connect(func(): hover=Vector2(-1,-1); queue_redraw())

func _process(delta):
	if not visible: return
	timer+=delta
	if timer<.10: return
	timer=0
	if is_instance_valid(game.local_player):
		if previous_channel!=game.local_player.channel: task_offset=0
		previous_channel=game.local_player.channel
	queue_redraw()

func label(at: Vector2,value: String,px: int=16,color: Color=INK):
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func box(area: Rect2,bg: Color,border: Color=Color("434245")):
	draw_rect(area,bg)
	draw_rect(area,border,false,1)

func choice(area: Rect2,title: String,detail: String,command: String,value: String,enabled: bool=true,color: Color=INK):
	box(area,Color("353437") if enabled and area.has_point(hover) else Color("1f1e21"),color.darkened(.48) if enabled else Color("302f32"))
	label(area.position+Vector2(12,23),title,17,color if enabled else DIM.darkened(.35))
	if detail!="": label(area.position+Vector2(12,43),detail,13,DIM if enabled else DIM.darkened(.35))
	buttons.append({"rect":area,"command":command,"value":value,"enabled":enabled})

func _gui_input(event):
	if event is InputEventMouseMotion: hover=event.position; queue_redraw()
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
	var ch=p.channel
	var t=float(s.get("elapsed",0))
	var fixed=m.fixed(p)
	buttons.clear()
	box(Rect2(0,0,1344,716),Color("121114"),Color("686562"))
	draw_line(Vector2(0,3),Vector2(1344,3),AMBER.darkened(.3),2)
	label(Vector2(20,33),"夜 间 安 全 教 育 中 枢",22,AMBER)
	label(Vector2(315,32),"固定值守 / 外接电源" if fixed else "便携终端 / 电池供电",16,DIM)
	label(Vector2(718,32),"主时钟  %02d:%02d" % [int(t)/60,int(t)%60],17,INK)
	label(Vector2(949,32),"外接 ∞" if fixed else "%03d%%" % int(p.battery),20,AMBER if fixed or p.battery>20 else RED)
	choice(Rect2(1172,12,154,38),"Tab / 右键 收起","","close","",true,DIM)
	var rule_phase=fmod(t,48)
	if s.get("rules",[]).has("bell") and rule_phase>=36 and rule_phase<44:
		label(Vector2(550,61),"首铃预告 / 准备静止" if rule_phase<40 else "第二声铃 / 保持静止",16,AMBER)
	elif game.is_yellow(): label(Vector2(550,61),"黄灯规则 / F 关闭手电",16,AMBER)
	elif s.get("rules",[]).has("quiet") and fmod(t,72)>=52: label(Vector2(550,61),"静默时段 / 勿启用扬声器",16,RED)
	label(Vector2(20,61),"频道 / 1—8 或滚轮切换",13,DIM)
	for i in range(8):
		var sample=m.feed(i)
		var status=m.probe_status(i)
		var color=RED if status=="回灯失配" or sample.odd>0 else AMBER if i==ch else DIM
		var y=72+i*63
		box(Rect2(18,y,222,56),Color("313033") if i==ch else Color("1b1a1d"),color.darkened(.38))
		if i==ch: draw_rect(Rect2(18,y,3,56),AMBER)
		label(Vector2(30,y+23),"%02d   %s" % [i+1,m.SHORT[i]],18,color)
		label(Vector2(30,y+44),status,13,color)
		label(Vector2(153,y+23),"—" if sample.offline else "%02d 人形" % sample.count,13,INK)
		label(Vector2(153,y+44),"姿态异常" if sample.odd>0 else "%02d 待办" % m.tasks(i).size(),12,RED if sample.odd>0 else DIM)
		buttons.append({"rect":Rect2(18,y,222,56),"command":"channel","value":str(i),"enabled":true})
	label(Vector2(20,598),"最近线路记录",15,AMBER)
	var log=s.get("monitor_log",[])
	if log.is_empty():
		label(Vector2(20,639),"先选频道，再核验或派发。",13,DIM)
		label(Vector2(20,664),"举起 Q 工作证可显示姓名。",13,DIM)
	else:
		for i in range(mini(2,log.size())):
			var item=log[i]
			label(Vector2(20,623+i*37),"%02d:%02d  CH-%02d" % [int(item.time)/60,int(item.time)%60,item.ch+1],12,DIM)
			label(Vector2(20,640+i*37),str(item.message).left(16),12,INK)
	map_view(Rect2(1032,72,294,224),ch,m)
	var status=m.probe_status(ch)
	var probe=s.get("monitor_probes",{}).get(ch,{})
	var busy=not probe.is_empty() and t<float(probe.until)+2
	if radar_mode:
		var wait_scan=ceili(maxf(0,float(s.get("radar_next",{}).get(ch,0))-t))
		var scan=s.get("radar_scans",{}).get(ch,{})
		choice(Rect2(1032,309,294,55),"扫描回波", "冷却 %02d 秒" % wait_scan if wait_scan>0 else "2.5 秒采样 · "+("外接免费" if fixed else "10% 电量"),"monitor_scan",str(ch),m.available(ch) and wait_scan==0 and (fixed or p.battery>=10),AMBER)
		var reveal_wait=ceili(maxf(0,float(s.get("radar_reveal_next",0))-t))
		var hint="需先恢复主配电" if not s.get("power_done",false) else "冷却 %02d 秒" % reveal_wait if reveal_wait>0 else "命中旧点位附近 · 显形 6 秒"
		choice(Rect2(1032,372,294,55),"显形核验脉冲",hint,"monitor_reveal",str(ch),not scan.is_empty() and not scan.get("pending",true) and t<=scan.get("expires",0) and s.get("power_done",false) and reveal_wait==0 and (fixed or p.battery>=12),RED)
	else:
		choice(Rect2(1032,309,294,55),"V  回灯核验", "免费 · 比较现场灯与图像" if fixed else "8% 电量 · 3 秒后返回结果","verify",str(ch),m.available(ch) and not busy and (fixed or p.battery>=8),AMBER)
		choice(Rect2(1032,372,294,55),"C  隔离旧片 / 重接", "免费 · 6 秒重接 / 35 秒可靠" if fixed else "6% 电量 · 6 秒重接 / 35 秒可靠","monitor_purge",str(ch),status=="回灯失配" and (fixed or p.battery>=6),RED)
	choice(Rect2(1032,435,294,55),"Q  标记异常回波" if radar_mode else "Q  标记危险区域","共享采样位置 · 随回波过期" if radar_mode else "全队共享 35 秒 · 每 3 秒可更新","monitor_alert",str(ch)+(":radar" if radar_mode else ""),m.available(ch) and t>=float(s.get("monitor_ping_next",{}).get(p.peer_id,0)),INK)
	var lure_wait=ceili(maxf(0,float(s.get("monitor_lure_next",0))-t))
	var quiet=s.get("rules",[]).has("quiet") and fmod(t,72)>=52
	var lure_hint="静默规则生效 · 播放将暴露身份" if quiet else "仅吸引听声实体 · 3 秒延迟"
	if not fixed: lure_hint="需在安保室固定终端操作"
	elif not s.get("power_done",false): lure_hint="需要先恢复主配电"
	elif lure_wait>0: lure_hint="线路冷却 · %02d 秒" % lure_wait
	choice(Rect2(1032,498,294,55),"Space  扬声器诱导",lure_hint,"monitor_lure",str(ch),fixed and s.get("power_done",false) and lure_wait==0 and not s.get("noise_active",false) and s.get("noise_at",0)<=0,RED if quiet else AMBER)
	choice(Rect2(1032,569,294,43),"切换 → "+("示意影像" if radar_mode else "雷达点图"),"","radar","",true,AMBER)
	label(Vector2(1044,638),"雷达发现回波，脉冲核验隐身。",14,INK)
	label(Vector2(1044,663),"伪人会移动；点位只保留 10 秒。",14,DIM)
	label(Vector2(1044,687),"便携显形耗电 12% · 固定免费",13,AMBER)
	var jobs=m.tasks(ch)
	task_offset=clampi(task_offset,0,maxi(0,jobs.size()-2))
	label(Vector2(266,578),"本区待办  %02d    /    点击派发目标，队友获得方位提示" % jobs.size(),15,AMBER)
	if jobs.is_empty(): label(Vector2(266,623),"本区暂无必要工单。留意人员与异常动向。",18,DIM)
	for i in range(mini(2,jobs.size()-task_offset)):
		var job=jobs[task_offset+i]
		var y=590+i*45
		box(Rect2(254,y,760,41),Color("1d1c1f") if not Rect2(254,y,760,41).has_point(hover) else Color("343336"))
		label(Vector2(266,y+26),job.label,16,INK)
		label(Vector2(521,y+25),job.detail.left(24),13,DIM)
		label(Vector2(919,y+25),"派发 →",14,AMBER)
		buttons.append({"rect":Rect2(254,y,760,41),"command":"monitor_task","value":str(ch)+":"+job.key,"enabled":true})
	if jobs.size()>2:
		label(Vector2(266,700),"滚轮翻阅工单   %02d—%02d / %02d" % [task_offset+1,mini(task_offset+2,jobs.size()),jobs.size()],13,DIM)
	else: label(Vector2(266,700),"T 派发首项任务   /   离开监控后，Q 举证供同事核验",13,DIM)
	label(Vector2(20,703),"冷却过热 · 耗电增加" if s.get("overheat",false) else "Q 标记不会自动判定身份",12,RED if s.get("overheat",false) else DIM)

func map_view(area: Rect2,ch: int,m):
	box(area,Color("19181b"))
	label(area.position+Vector2(12,23),"楼层定位 / 北 ↑",15,AMBER)
	var bounds=game.world.layout.BOUNDS
	var factor=1.9
	var origin=area.position+Vector2(91,37)-bounds.position*factor
	for shape in game.world.layout.corridors:
		var points=PackedVector2Array()
		for v in shape: points.append(origin+v*factor)
		draw_colored_polygon(points,Color("2f2e31"))
	for z in game.world.layout.zones:
		var points=PackedVector2Array()
		for v in z.poly: points.append(origin+v*factor)
		draw_colored_polygon(points,Color("767370") if z.ch==ch else Color("39383b"))
		points.append(points[0]); draw_polyline(points,Color("898683"),1,true)
	var p=game.local_player
	var me=origin+Vector2(p.position.x,p.position.z)*factor
	draw_arc(me,4,0,TAU,16,AMBER,1.5,true)
	label(area.position+Vector2(12,59),"○ 终端",12,AMBER)
	label(area.position+Vector2(12,82),"亮区",12,INK)
	label(area.position+Vector2(12,100),"当前频道",12,DIM)
	label(area.position+Vector2(12,188),"位置 / 通路",12,DIM)
	label(area.position+Vector2(12,207),"按实测比例",12,DIM)
