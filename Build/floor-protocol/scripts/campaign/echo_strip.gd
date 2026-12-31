extends Control
## The three lobes are thirds of the host's actual hold. The patient can
## answer each once. Misses cost time only; there is no extra fail state.
const Life=preload("res://scripts/campaign/lifeline.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const WHITE=Color("f6ead4")
const AMBER=Color("ffc283")
const CORAL=Color("ff9176")
const MINT=Color("8df3cd")
const DIM=Color("bdbdb5")
const BASE=Color("0b1115ed")
var mode=""
var other=""
var donor=""
var recipient=false
var progress=0.
var beat=0
var reply=-1
var can_offer=false
var stock=0
var theirs=false
var cost=20
var restored=0
var heading=0.
var distance=0.
var elevation=0.
var observed=0
var receipt_until=0
var tick=0.
var guide=null
var left=0
var let_go=0.
var fallen=false
var spent=false
var dials=[]
var fault_until=0

func _init():
	name="EchoStrip"
	Pad.watch(queue_redraw)
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func clear():
	hide(); mode=""; observed=0; reply=-1; beat=0; receipt_until=0

func _process(_delta):
	if visible and is_instance_valid(guide) and (guide.game.phase!="playing" or guide.game.campaign_loading.busy): clear()

func present(c,p):
	guide=c
	var g=c.game
	var v=c.vitals
	var now=Time.get_ticks_msec()
	tick=now*.001
	var patient=p if p.downed else g.players.get(p.revive_target)
	if not patient and g.players.size()>1: patient=v.target(p)
	fallen=p.downed
	spent=patient!=null and patient.fully_dead()
	left=ceili(patient.rescue_left) if patient else 0
	let_go=p.release_progress
	var helper=v.caller(patient)
	if helper and helper==p and not p.recall_dials.is_empty():
		if mode!="tune": fault_until=0; g.sound.skill_check_sound("warning")
		elif dials[3]!=p.recall_dials[3]: g.sound.skill_check_sound("great"); fault_until=0
		elif dials[4]!=p.recall_dials[4]: g.sound.skill_check_sound("warning"); fault_until=now+500
		elif dials!=p.recall_dials: g.sound.effect("switch",-23)
		dials=p.recall_dials.duplicate()
		mode="tune"; other=patient.name_tag; observed=patient.peer_id; recipient=false
	elif patient and helper:
		if helper!=p and patient!=p:
			mode="watch"; other=patient.name_tag; donor=helper.name_tag
			progress=helper.revive_progress
			observed=0
		else:
			var was=mode=="active" and observed==patient.peer_id
			mode="active"; recipient=p==patient; observed=patient.peer_id
			other=helper.name_tag if recipient else patient.name_tag
			progress=helper.revive_progress
			var next=v.beat(helper) if helper.revive_echo>=0 else 1+floori(progress*3.)
			if next!=beat or not was: g.sound.skill_check_sound("good" if recipient else "warning")
			if was and helper.revive_echo>reply: g.sound.skill_check_sound("great")
			beat=next; reply=helper.revive_echo
			cost=int(v.LOAN)
		receipt_until=0
	elif observed and mode in ["active","tune"] and g.players.has(observed) and not g.players[observed].downed:
		restored=ceili(g.players[observed].health)
		observed=0; mode="safe"; receipt_until=now+1600
		g.sound.skill_check_sound("great")
	elif p.downed:
		observed=0; mode="wipe" if v.team_downed() else "down"
		var closest=null
		for ally in g.players.values():
			if ally.downed or not v.offset(p,ally).is_finite(): continue
			if not closest or v.offset(p,ally).length()<v.offset(p,closest).length(): closest=ally
		if closest:
			other=closest.name_tag; distance=v.offset(p,closest).length()
		else: distance=-1.
	elif patient:
		observed=0; mode="recall" if spent else "choice"; other=patient.name_tag
		can_offer=v.can_offer(p); cost=int(v.LOAN)
		var source=v.device_source(c.public,p,patient)
		stock=1 if source!=0 else 0
		theirs=source==patient.peer_id
	elif mode!="safe" or now>=receipt_until:
		var nearest=null
		for ally in g.players.values():
			if not ally.downed or not v.offset(p,ally).is_finite(): continue
			if not nearest or v.offset(p,ally).length()<v.offset(p,nearest).length(): nearest=ally
		if not nearest:
			if visible: clear()
			return
		var diff=v.offset(p,nearest)
		mode="find"; observed=0; other=nearest.name_tag
		spent=nearest.fully_dead(); left=ceili(nearest.rescue_left)
		distance=diff.length(); elevation=diff.y
		var local=diff.rotated(Vector3.UP,-p.yaw)
		heading=atan2(local.x,-local.z)
	show()
	queue_redraw()

func text_at(words: String,x: float,y: float,px: int,tint: Color,face=Ink.BODY):
	draw_string(face,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func short(value: String) -> String:
	return value if value.length()<=8 else value.left(7)+"…"

func keycap(key: String,x: float,y: float,tint: Color):
	if Pad.draw(self,Rect2(x,y,33,33),key,tint,true): return
	draw_rect(Rect2(x,y,33,33),tint)
	draw_string(Ink.INDEX,Vector2(x,y+25),key,HORIZONTAL_ALIGNMENT_CENTER,33,22,BASE)

func offer_text() -> String:
	if Pad.active and not Pad.cursor: return "View 选 H，按住 A 分出 %d 生命"%cost
	return "按住 · 分出 %d 生命"%cost

func plus(pos: Vector2,tint: Color):
	draw_rect(Rect2(pos-Vector2(3,10),Vector2(6,20)),tint)
	draw_rect(Rect2(pos-Vector2(10,3),Vector2(20,6)),tint)

func tray(w: int,h: int,y: float,tint: Color):
	draw_set_transform(Vector2((size.x-w)*.5,y))
	draw_rect(Rect2(-4,4,w+8,h+1),Color(0,0,0,.26))
	draw_rect(Rect2(0,0,w,h),BASE)
	draw_rect(Rect2(0,0,4,h),tint)

func _draw():
	if fallen:
		tray(458,74,size.y*.605,CORAL)
		draw_circle(Vector2(42,37),24,Color(CORAL,.08))
		draw_arc(Vector2(42,37),24,-PI/2,-PI/2+TAU*left/Life.WINDOW,64,CORAL,2.,true)
		draw_string(Ink.INDEX,Vector2(12,44),str(left),HORIZONTAL_ALIGNMENT_CENTER,60,20,WHITE)
		var key="Y" if Pad.active and not Pad.cursor else "X"
		text_at("秒  /  等待救援",80,31,19,WHITE)
		text_at("按住 %s 放弃，进入观战"%key,80,57,17,DIM)
		text_at("仅队友能复活",329,46,16,AMBER)
		draw_rect(Rect2(4,70,454*let_go,4),AMBER)
	if mode=="tune":
		draw_tuner(); return
	if mode=="find":
		tray(418,56,102,CORAL)
		var at=Vector2(32,28)
		draw_arc(at,19,0,TAU,32,Color(CORAL,.45),1.5,true)
		plus(at,CORAL)
		var arrow=Vector2.UP.rotated(heading)
		var edge=at+arrow*26.
		draw_colored_polygon(PackedVector2Array([edge,edge-arrow*10+arrow.orthogonal()*6,edge-arrow*10-arrow.orthogonal()*6]),WHITE)
		text_at(short(other),66,35,18,WHITE)
		var floor_hint="↑ " if elevation>2 else "↓ " if elevation< -2 else ""
		text_at(floor_hint+"%.0f m"%ceilf(distance),229,35,18,AMBER)
		text_at("待复活" if spent else "%d 秒"%left,334,35,18,CORAL)
		return
	var y=size.y*.719
	if mode=="safe":
		tray(350,54,size.y*.64,MINT)
		plus(Vector2(30,27),MINT)
		text_at("已站稳" if recipient else short(other)+" 已站稳",55,35,18,WHITE)
		text_at("%d HP"%restored,271,35,19,MINT,Ink.INDEX)
		return
	if mode=="watch":
		tray(464,66,y,MINT)
		text_at(short(donor)+" 正在唤回 "+short(other),24,32,19,WHITE)
		draw_rect(Rect2(24,49,416*progress,4),MINT)
		return
	if mode=="recall":
		tray(458,99,y,AMBER)
		text_at(short(other)+"  ·  生命信号中断",24,34,20,WHITE)
		keycap("E",22,49,AMBER)
		text_at("接通三环，复活队友",70,73,18,AMBER)
		return
	if mode in ["down","wipe"]:
		tray(458,78,y,CORAL)
		draw_arc(Vector2(46,39),20+4*sin(tick*4),0,TAU,48,Color(CORAL,.6),2,true)
		plus(Vector2(46,39),CORAL)
		if mode=="wipe":
			text_at("无人可救援  ·  放弃后可重试",89,47,19,WHITE)
		elif distance<0.:
			text_at("已向其他站台发出救援信号",89,47,19,WHITE)
		else:
			text_at("最近的同伴",89,32,21,WHITE)
			text_at(short(other),89,61,17,DIM)
			text_at("%.1f m"%distance,319,55,22,AMBER,Ink.INDEX)
		return
	if mode=="choice":
		var both=can_offer
		var w=458 if both else 312
		if can_offer and Pad.active and not Pad.cursor: w=542 if both else 342
		tray(w,115,y,CORAL)
		plus(Vector2(30,29),CORAL)
		text_at(short(other),55,37,21,WHITE)
		text_at("%d 秒"%left,w-83,36,17,CORAL)
		draw_line(Vector2(22,54),Vector2(w-21,54),Color("494b49"))
		keycap("E",23,68,MINT)
		text_at("按住 · 徒手 8 秒" if not stock else "按住 · 对方起搏器" if theirs else "按住 · 起搏器",68,92,17,WHITE)
		if can_offer:
			var x=223 if both else 23
			keycap("H",x,68,AMBER)
			text_at(offer_text(),x+45,92,18,AMBER)
		return
	if mode!="active": return
	var loan=reply>=0
	var answer=loan and recipient and beat>reply
	var tint=AMBER if loan else MINT
	tray(458,134,y,tint)
	var title="回应 "+short(other) if recipient and loan else "唤回 "+short(other) if loan else short(other)+" 使用起搏器" if recipient else "起搏器  /  "+short(other)
	if reply==Life.COMPRESS: title=short(other)+" 正在抢救" if recipient else "徒手抢救  /  "+short(other)
	text_at(title,24,34,20,WHITE)
	text_at("%d%%"%floori(progress*100),381,35,24,tint,Ink.INDEX)
	for i in 3:
		var x=23+140*i
		var part=clampf(progress*3-i,0.,1.)
		var end=x+132*part
		var trace=PackedVector2Array()
		for pt in [Vector2(0,0),Vector2(31,0),Vector2(42,-5),Vector2(51,5),Vector2(59,-18),Vector2(68,13),Vector2(75,0),Vector2(91,0),Vector2(99,-5),Vector2(107,0),Vector2(131,0)]:
			trace.append(Vector2(x,63)+pt)
		draw_polyline(trace,tint if part>=1 else Color(tint,.24),2,true)
		draw_rect(Rect2(x,81,132,3),Color(tint,.24))
		if part>0: draw_rect(Rect2(x,81,end-x,3),tint)
		if part>0 and part<1:
			draw_line(Vector2(end,45),Vector2(end,80),tint,2,true)
			draw_circle(Vector2(end,81),3,WHITE)
	if recipient:
		if answer:
			keycap("E",23,93,AMBER.lightened(.2+.2*sin(tick*8)))
			text_at("应一声 · 加快唤回",68,117,18,WHITE)
		else: text_at("已应声" if loan else "正在恢复",24,117,18,MINT)
	else:
		keycap("H" if loan else "E",23,93,tint)
		text_at("继续按住",68,117,18,WHITE)
		text_at("生命  −%d"%cost if loan else "徒手抢救" if reply==Life.COMPRESS else "起搏器  −1",315,117,18,tint)

# The break in the live copper ring must meet the input lead at twelve.
# Already tuned circles close from the outside in, carrying the pulse.
func draw_tuner():
	var warn=Time.get_ticks_msec()<fault_until
	var current=dials[3]
	var on=dials[current]==0
	var link_tint=CORAL if warn else MINT if on else AMBER
	tray(652,352,(size.y-352.)*.5,link_tint)
	var m=Vector2(177,182)
	draw_rect(Rect2(16,14,622,324),Color("29383a"),false,1.)
	draw_line(Vector2(333,32),Vector2(333,320),Color("344447"),1.)
	for i in 8:
		var d=Vector2.UP.rotated(i*PI/4.)
		draw_line(m+d*42.,m+d*137.,Color("203034"),1.)
		draw_line(m+d*130.,m+d*137.,MINT if i==0 else Color("839893"),2.)
	draw_line(m+Vector2.UP*149,m+Vector2.UP*(129-34*current),MINT,3.,true)
	draw_colored_polygon(PackedVector2Array([m+Vector2(-7,-151),m+Vector2(7,-151),m+Vector2(0,-140)]),MINT)
	for ring in 3:
		var radius=114.-34.*ring
		var angle=dials[ring]*PI/4.-PI/2
		var ray=Vector2.from_angle(angle)
		var color=MINT if ring<current else link_tint if ring==current else Color("49595a")
		draw_arc(m,radius,0,TAU,88,Color(color,.14),17.,true)
		draw_arc(m,radius,angle+.145,angle+TAU-.145,88,color,4.,true)
		for k in [-1,1]:
			draw_circle(m+ray.rotated(.14*k)*radius,4.,color)
		var lead=m+ray*radius
		if ring<=current:
			draw_line(lead-ray*15.,lead+ray*15.,color,5.,true)
			draw_circle(lead,8.,color)
			draw_circle(lead,3.,BASE)
			if ring==current: draw_circle(lead,13.+sin(tick*5)*2.,Color(color,.5),false,2.,true)
	plus(m,Color(MINT,.46+.2*current))
	text_at("回线  /  "+short(other),363,61,20,WHITE)
	text_at("%02d    /    03"%(current+1),363,111,31,link_tint,Ink.INDEX)
	text_at("把亮点转到正上方",363,156,22,WHITE)
	text_at("没有接通，再转一下" if warn else "已对准，接通这一环" if on else "接通三环，找回心跳",363,188,17,link_tint)
	draw_line(Vector2(362,211),Vector2(607,211),Color("334245"))
	var pad=Pad.active and not Pad.cursor
	text_at("LB / RB    转动" if pad else "A / D    转动",363,245,18,DIM)
	text_at("A    接通" if pad else "E    接通",363,282,19,MINT if on else WHITE)
	text_at("B    退出" if pad else "Esc    退出",512,282,18,DIM)
	for i in 3: draw_rect(Rect2(363+83*i,306,76,4),MINT if i<current else Color("3c4847"))
