extends Control
## One small paper transfer, one current action. The player reads the
## actual name and lamps outside; the HUD never labels a candidate true.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Line.Capsize
const Signals=Line.Signals
const Ink=preload("res://scripts/registry_skin.gd")
const Motion=preload("res://scripts/pad_motion.gd")
const BASE=Color("091226ed")
const PAPER=Color("ecdcac")
const DARK=Color("18243c")
const JADE=Color("24548c")
const WHITE=Color("fff5db")
const DIM=Color("bccce3")
const WARN=Color("ff9371")
const COOL=Color("92dcff")
const GOLD=Color("fdc36e")
var phase=""
var title=""
var prompt=""
var rescue=""
var ticket={}
var urgent=false
var hud=true
var watching=false
var people=""
var health=0
var limit=100
var progress=-1.
var field=""
var cinema=0.

func open():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func platform(route,j,p,allowed: bool):
	if not allowed: hide(); return
	rescue=route.rescue_hint(j,p)
	if not rescue.is_empty():
		title="紧急呼叫"
		prompt=rescue
		urgent=true
	else:
		var e=route.e
		var s=route.c.public.five_day.world.evacuation
		var missing=j.crew.keys().filter(func(t): return not t in s.get("live",{}).values()).size()
		var near=p.global_position.distance_squared_to(route.c.ORIGIN+e.entry)<46.
		if not near: hide(); return
		if missing:
			title="等候重连"; prompt="缺少 %d 位原队员，不能代替他们登车。"%missing
			urgent=true
		elif not j.people.is_empty():
			var names=[]
			for key in j.people:
				var room=j.rooms.get(j.people[key].room,{})
				if not room.is_empty(): names.append(Line.TITLES[room.kind])
			title="等候归队"
			prompt="队友正在"+ "、".join(names.slice(0,2))+"找出口"
			urgent=false
		elif route.choosing(route.c.public.five_day):
			title="07 号门　·　先看车内，再回头看一次"
			var dwell=float(j.get("dwell",0.))
			urgent=j.delay<=0. and dwell>=Line.DWELL-Line.WARNING
			# Give back the view over the doorway once the doors have settled.
			if not urgent and dwell>3.6: hide(); return
			if j.delay>0. or dwell<Line.OPEN:
				prompt="请在黄线后候车"
			elif urgent:
				prompt="请勿停在门口" if dwell==Line.DWELL else "车门即将关闭"
			elif e.interior.has_point(p.global_position-route.c.ORIGIN):
				prompt="关门前可以退回站台"
			else:
				prompt="走进车厢上车　·　留在站台等下一班"
		else: hide(); return
	phase="platform"
	show(); queue_redraw()

func sync(route,j: Dictionary,token: String,row: Dictionary,room: Dictionary,p,observer: bool,t: float):
	phase=row.phase if j.film.is_empty() else "film"
	if phase=="leaving": phase="stop"
	cinema=t
	watching=observer
	ticket=Line.sign_at(j)
	people=""
	rescue=""
	hud=not p.downed and not p.revive_target and not route.c.vitals.view.busy()
	health=ceili(p.health); limit=ceili(p.max_health())
	progress=-1.; urgent=false
	var exit_key="RT" if Motion.active else "E"
	var skip_key="X" if Motion.active else "左键"
	var turn=j.get("turnback",{})
	var return_key="↑" if Motion.active else "R"
	if phase in ["gate","stop","safe"]:
		var n=j.people.values().filter(func(r): return r.phase==Line.SAFE).size()
		people="到站   %d / %d"%[n,j.crew.size()]
		if not observer: rescue=route.rescue_hint(j,p)
	if phase in ["lock","reverse"] or row.get("duty",false):
		people="出站   %d / %d"%[turn.passed.size(),turn.spurs.size()]
	match phase:
		"film": prompt=""
		"snatch","witness":
			# Leave both sides of the doorway clear until the catch.
			title=""
			prompt=""
			if phase=="witness" and row.age>1.65: prompt=route.passenger_name(turn.victim)+" 被拖下车了！"
		"call":
			title="返程救援"
			prompt="%s 在%s    ·    %s  坐车回去救人"%[route.passenger_name(turn.victim),Line.siding(turn.spurs[turn.victim]),return_key]
			urgent=true
		"reverse":
			title=Line.siding(turn.spurs[token])
			prompt="各自从错站逃出，在隔离闸会合" if row.age<4. else "到站了，准备下车"
			progress=clampf(row.age/Line.REVERSE,0.,1.)
		"lock":
			title="隔离闸内侧" if token==turn.victim else "隔离闸外侧"
			if not observer: rescue=route.rescue_hint(j,p)
			if rescue=="" and Line.shielded(j) and turn.state=="locked" and turn.rang==turn.victim and token!=turn.victim:
				rescue=route.passenger_name(turn.victim)+" 在闸内按铃求救"
			if turn.state=="released":
				prompt="闸门正在升起" if turn.lift<Line.LIFT else "穿过蓝灯门，上车找接应站"
				if rescue=="" and turn.lift>=Line.LIFT and row.age<4.:
					rescue=route.passenger_name(turn.opened_by)+" 拉开了隔离闸"
			elif not Line.lever_near(row):
				prompt="走近红色拉杆"
			elif Line.can_lift(j,token):
				prompt=exit_key+("  拉杆自救" if turn.spurs.size()==1 else "  拉杆救出 "+route.passenger_name(turn.victim))
			elif turn.passed.size()==turn.spurs.size() and token==turn.victim:
				prompt=exit_key+"  按铃请队友开闸" if turn.bell<=0. else "已通知队友，等外侧拉杆"
			elif turn.bell>0.:
				prompt="保护铃响了，站内队友暂时安全" if Line.shielded(j) else "保护铃   ·   %d 秒后可再用"%ceili(turn.bell)
				progress=1.-turn.bell/Line.BELL
			else:
				var wait="等队友从外侧开闸" if token==turn.victim else "等被拖走的队友到闸内"
				prompt="%s   ·   %s  摇铃保护闯关的队友"%[wait,exit_key]
		"stop":
			title="回头再核对" if row.phase=="stop" and row.age<4.8 else "临时停靠"
			prompt="车门关闭，驶向下一站" if row.phase=="leaving" else "开门中" if row.age<Line.OPEN else "车门即将关闭" if row.age>Line.STOP_TIME-Line.WARNING else "%s  下车    ·    留在车内续乘    ·    %s  跳过等候"%[exit_key,skip_key]
		"gate":
			title="接应通道"
			prompt="接应闸已封闭" if Line.needs_ride(j,token) else "穿过蓝灯闸，别落下同伴"
		"safe":
			title="已到站"
			prompt="等全队到齐"
		"escape":
			title=Line.siding(room.kind) if row.get("duty",false) else Line.TITLES[room.kind]
			prompt=Trial.instruction(row,room)
			if Line.shielded(j):
				rescue="%s 摇响了保护铃   ·   %d 秒"%[route.passenger_name(turn.rang),ceili(turn.bell-Line.BELL+Line.SHIELD)]
			elif row.get("duty",false) and row.age<3.41:
				rescue="逃到隔离闸内侧等接应" if token==turn.victim else "穿过这站，到闸外救人"
				if turn.spurs.size()==1: rescue="逃到隔离闸，拉杆自救"
			if Motion.active and prompt.begins_with("E  "): prompt="RT  "+prompt.substr(3)
			urgent=row.hurt>.04
			match room.kind:
				"hooks":
					match room.get("act",""):
						"swing":
							urgent=urgent or (room.beat>0. and Capsize.sealed(room))
							if room.beat>0.: progress=minf(1.,room.beat/Capsize.RELEASE)
						"behind","perch","shriek":
							urgent=true
							progress=room.focus/Capsize.STARE
						"flight":
							urgent=true
							progress=clampf((row.d-Trial.ARCH[2])/(Capsize.LAST_RACK-Trial.ARCH[2]),0.,1.)
				"print":
					progress=minf(1.,row.noise/1.17)
					urgent=urgent or not Trial.inside_light(row,room)
					if Signals.exposure(room)>=0.:
						progress=minf(1.,Signals.exposure(room)/Signals.SHUTTER)
						urgent=urgent or Trial.point(row).distance_to(Signals.second_pool(room))>Trial.LIT_RADIUS
				"switch":
					var approaching=Signals.run(room)<3 and Signals.car_offset(room,row.d)<Signals.TRAIN
					urgent=urgent or (approaching and Signals.rail_danger(room,row.x))
					if approaching: progress=minf(1.,Signals.run_time(room)/Signals.CROSSING)
				"veil":
					progress=minf(1.,Trial.lantern(room)/Signals.STILL)
					urgent=urgent or Trial.lantern(room)>Signals.BELL
				"flood":
					progress=minf(1.,Trial.depth(room)/1.59)
					urgent=urgent or progress>.74 or Capsize.charging(room)
					if room.get("act","")=="lure" and Capsize.bait(row,room):
						progress=room.focus/Capsize.STARE
					elif Capsize.charging(room):
						progress=minf(1.,room.beat/Capsize.wind(room))
				"kiln":
					progress=clampf(1.+Signals.resonance(room,row.d)/3.4,0.,1.)
					urgent=urgent or (Trial.furnace(room)>1.47 and Signals.resonance(room,row.d)<Signals.PULSE and not Trial.shelter(row,room))
				"ward":
					urgent=urgent or not Trial.watched([row],room)
					if room.round_time>0.:
						progress=minf(1.,room.round_time/(Signals.LOOK+Signals.SIREN))
						urgent=urgent or row.x*Signals.round_side(room)>=-.09
				"claim":
					if Signals.pressing(room):
						progress=minf(1.,(room.drop_time-Signals.WEIGH)/(Signals.DROP-Signals.WEIGH))
						urgent=urgent or Trial.point(row).distance_to(Signals.PRESS)<Signals.PRESS_RADIUS
					elif Signals.weighing(room):
						progress=room.drop_time/Signals.WEIGH
	show(); queue_redraw()

func text_at(at: Vector2,words: String,px: int,col: Color,width: int=-1,face=Ink.BODY):
	draw_string(face,at,words,HORIZONTAL_ALIGNMENT_CENTER if width>=0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,col)

func tag(y: float,label: String,accent: Color):
	var span=ceili(Ink.BODY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)+58
	var x=(size.x-span)*.5
	draw_rect(Rect2(x,y,span,52),BASE)
	draw_rect(Rect2(x,y,4,52),accent)
	text_at(Vector2(x,y+34),label,21,accent,span)

func draw_stub():
	var right=289.
	var path=PackedVector2Array([Vector2(0,0)])
	for n in 13: path.append(Vector2(right-5.*(n%2),n*9.))
	path.append(Vector2(0,108))
	draw_colored_polygon(path,PAPER)
	draw_rect(Rect2(0,0,6,108),JADE)
	draw_rect(Rect2(8,0,2,108),JADE)
	for n in 7: draw_line(Vector2(222,5+n*15),Vector2(222,13+n*15),JADE,1.)
	text_at(Vector2(26,26),"接 应 票     /     下 车 站",15,JADE)
	text_at(Vector2(24,64),ticket.name,30,DARK)
	text_at(Vector2(26,93),"%s盏圆灯"%["两" if ticket.count==2 else "三"],18,DARK)
	for n in ticket.count:
		draw_arc(Vector2(123+n*28,86),8,0.,TAU,32,JADE,3.,true)
	draw_rect(Rect2(233,10,37,37),JADE)
	text_at(Vector2(233,37),"07",21,PAPER,37,Ink.INDEX)
	for n in 11:
		draw_rect(Rect2(233+n*3.6,57,1. if n%3 else 2.,36),DARK)

func _draw():
	var w=size.x
	var h=size.y
	if phase=="platform":
		var accent=WARN if urgent else GOLD
		var span=maxf(478.,Ink.BODY.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+54.)
		draw_set_transform(Vector2((w-span)*.5,99))
		draw_rect(Rect2(0,0,span,83),BASE)
		draw_rect(Rect2(0,0,4,83),accent)
		text_at(Vector2(0,28),title,17,accent,int(span))
		text_at(Vector2(0,62),prompt,19,WHITE,int(span))
		return
	if phase=="film":
		draw_rect(Rect2(0,0,w,h*.106),Color.BLACK)
		draw_rect(Rect2(0,h*.894,w,h*.107),Color.BLACK)
		if not prompt.is_empty():
			text_at(Vector2(0,h*.954),prompt,22,WHITE,int(w))
		elif cinema>7.82:
			var alpha=smoothstep(7.82,8.63,cinema)*(1.-smoothstep(9.39,10.24,cinema))
			text_at(Vector2(1,h*.954+2),"SAFE-07    /    地面接应处",24,Color(Color.BLACK,alpha),int(w))
			text_at(Vector2(0,h*.954),"SAFE-07    /    地面接应处",24,Color(WHITE,alpha),int(w))
		return
	if watching: return
	if phase in ["snatch","witness"]:
		if prompt!="": tag(h-132.,prompt,WARN)
		return
	if phase=="stop":
		draw_set_transform(Vector2(38,43),-.027)
		draw_stub()
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(38,43,238,76),BASE)
		draw_rect(Rect2(38,43,4,76),WARN if urgent else COOL)
		text_at(Vector2(59,76),title,23,WHITE)
		if phase=="escape":
			draw_rect(Rect2(60,95,137,4),Color("333c54"))
			draw_rect(Rect2(60,95,137*health/float(limit),4),WARN if health<=45 else COOL)
			text_at(Vector2(205,103),str(health),16,DIM,-1,Ink.INDEX)
		else:
			var sub="返程救援" if phase in ["lock","reverse"] else "接应中断" if phase=="call" else "SAFE-07"
			text_at(Vector2(59,104),sub,17,DIM)
	if people!="":
		draw_rect(Rect2(w-216,43,178,49),BASE)
		text_at(Vector2(w-216,75),people,19,COOL,178)
	if rescue!="": tag(h*.224,rescue,WARN)
	if not hud: return
	var y=h-132.
	if phase=="stop": tag(y,"%s   ·   %s"%[title,prompt],WHITE)
	elif phase!="safe": tag(y,prompt,WARN if urgent else WHITE)
	if progress>=0.:
		draw_rect(Rect2(w*.5-129,y+58,258,4),BASE)
		draw_rect(Rect2(w*.5-129,y+58,258*progress,4),WARN if urgent else GOLD)
	draw_circle(Vector2(w*.5,h*.5),1.75,Color(1,1,.85,.68))
