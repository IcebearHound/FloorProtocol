extends Control
## The three lobes are thirds of the host's actual hold. The patient can
## answer each once. Misses cost time only; there is no extra fail state.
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

func _init():
	name="EchoStrip"
	Pad.watch(queue_redraw)
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func clear():
	hide(); mode=""; observed=0; reply=-1; beat=0; receipt_until=0

func _process(_delta):
	if visible and is_instance_valid(guide) and (guide.game.phase!="playing" or not guide.enabled or guide.game.campaign_loading.busy): clear()

func present(c,p):
	guide=c
	var g=c.game
	var v=c.vitals
	var now=Time.get_ticks_msec()
	tick=now*.001
	var patient=p if p.downed else g.players.get(p.revive_target)
	if not patient and g.players.size()>1: patient=v.target(p)
	if patient and c.five_day.enabled() and c.five_day.false_platform.caught(patient.peer_id):
		clear(); return
	var helper=v.caller(patient)
	if patient and helper:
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
	elif observed and mode=="active" and g.players.has(observed) and not g.players[observed].downed:
		restored=ceili(g.players[observed].health)
		observed=0; mode="safe"; receipt_until=now+1600
		g.sound.skill_check_sound("great")
	elif p.downed:
		observed=0; mode="wipe" if v.team_downed() else "down"
		var closest=null
		for ally in g.players.values():
			if ally.downed: continue
			if not closest or p.position.distance_to(ally.position)<p.position.distance_to(closest.position): closest=ally
		if closest:
			other=closest.name_tag; distance=p.position.distance_to(closest.position)
	elif patient:
		observed=0; mode="choice"; other=patient.name_tag
		can_offer=v.can_offer(p); cost=int(v.LOAN)
		var source=v.device_source(c.public,p,patient)
		stock=1 if source!=0 else 0
		theirs=source==patient.peer_id
	elif mode!="safe" or now>=receipt_until:
		var nearest=null
		for ally in g.players.values():
			if not ally.downed: continue
			if c.five_day.enabled() and c.five_day.false_platform.caught(ally.peer_id): continue
			if not nearest or p.position.distance_to(ally.position)<p.position.distance_to(nearest.position): nearest=ally
		if not nearest:
			if visible: clear()
			return
		var diff=nearest.position-p.position
		mode="find"; observed=0; other=nearest.name_tag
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
	if mode=="find":
		tray(310,56,102,CORAL)
		var at=Vector2(32,28)
		draw_arc(at,19,0,TAU,32,Color(CORAL,.45),1.5,true)
		plus(at,CORAL)
		var arrow=Vector2.UP.rotated(heading)
		var edge=at+arrow*26.
		draw_colored_polygon(PackedVector2Array([edge,edge-arrow*10+arrow.orthogonal()*6,edge-arrow*10-arrow.orthogonal()*6]),WHITE)
		text_at(short(other),66,35,18,WHITE)
		var floor_hint="↑ " if elevation>2 else "↓ " if elevation< -2 else ""
		text_at(floor_hint+"%.0f m"%ceilf(distance),229,35,18,AMBER)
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
	if mode in ["down","wipe"]:
		tray(410,78,y,CORAL)
		draw_arc(Vector2(46,39),20+4*sin(tick*4),0,TAU,48,Color(CORAL,.6),2,true)
		plus(Vector2(46,39),CORAL)
		if mode=="wipe":
			text_at("回线中断" if guide.game.practice else "全员失去回应",89,48,23,WHITE)
		else:
			text_at("等待同伴",89,32,21,WHITE)
			text_at(short(other),89,61,17,DIM)
			text_at("%.1f m"%distance,319,55,22,AMBER,Ink.INDEX)
		return
	if mode=="choice":
		var both=can_offer and stock>0
		var w=458 if both else 312
		if can_offer and Pad.active and not Pad.cursor: w=542 if both else 342
		tray(w,115,y,CORAL)
		plus(Vector2(30,29),CORAL)
		text_at(short(other),55,37,21,WHITE)
		text_at("倒地",w-63,36,17,CORAL)
		draw_line(Vector2(22,54),Vector2(w-21,54),Color("494b49"))
		if stock>0:
			keycap("E",23,68,MINT)
			text_at("按住 · 对方起搏器" if theirs else "按住 · 起搏器",68,92,17,WHITE)
		if can_offer:
			var x=223 if both else 23
			keycap("H",x,68,AMBER)
			text_at(offer_text(),x+45,92,18,AMBER)
		elif not stock: text_at("需要起搏器或超过 %d 生命"%cost,25,91,18,DIM)
		return
	if mode!="active": return
	var loan=reply>=0
	var answer=loan and recipient and beat>reply
	var tint=AMBER if loan else MINT
	tray(458,134,y,tint)
	var title="回应 "+short(other) if recipient and loan else "唤回 "+short(other) if loan else short(other)+" 使用起搏器" if recipient else "起搏器  /  "+short(other)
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
		text_at("生命  −%d"%cost if loan else "起搏器  −1",315,117,18,tint)
