extends Control
## A live instrument, not a modal. The hatched portion of the lower
## rail is the cost of taking the boost to its present current limit.
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_prompt.gd")
const GREEN=Color("91e2cc")
const AMBER=Color("ffbc7a")
const FAINT=Color("bac7c7")
var power
var charge=0
var ceiling=0
var rapid=false
var available=false
var mains=false
var mains_on=false
var supply=0
var cost=0
var phase=-1
var eta=0
var title=""
var verbs=[]
var last_bank=[]

func bind_pad(p):
	name="ChargeDial"
	power=p
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(378,149)
	update_dial()

func update_dial():
	var live=power.state()
	if not power.docked():
		update_bank(live)
		return
	if not last_bank.is_empty():
		last_bank.clear(); phase=-1; custom_minimum_size.y=149.
		queue_redraw()
	var view=power.c.public
	var battery=float(live.level)
	var cap=power.rapid_limit(view,live)
	var bank=view.get("five_day",{}).get("world",{}).get("preparation",{})
	mains=power.mains(view)
	mains_on=power.chargers_powered(view)
	rapid=live.get("rapid",false)
	available=rapid or cap>=battery+1.
	charge=power.shown_percent()
	ceiling=floori(cap)
	supply=clampi(roundi(float(bank.get("backup_seconds",0))/12.),0,100)
	cost=ceili((cap-battery)*power.RAPID_PRICE/12.)
	eta=ceili((cap-battery)/power.RAPID_RATE)
	title="已充满" if charge==100 else "充电中断" if not mains_on else "应急快充" if rapid else "无线充电"
	verbs=[["E","拿回手机"]]
	if available: verbs.append(["左键","停止快充" if rapid else "快充至 %d%%"%ceiling])
	accessibility_name="手机 %d%%，%s，E 拿回手机"%[charge,title]
	if available: accessibility_name+="，左键 "+str(verbs[1][1])+"，预计消耗备用电 %d%%"%cost
	var index=Time.get_ticks_msec()/66 if mains_on and charge<100 else (charge if mains else -1-supply)
	if index!=phase:
		phase=index
		queue_redraw()

func update_bank(live: Dictionary):
	var p=power.c.game.local_player
	var running=live.get("source","")=="bank"
	available=power.ready_bank(p)
	mains=false; mains_on=running; rapid=false
	charge=power.shown_percent()
	supply=power.remaining_uses(p)
	eta=ceili((100.-float(live.level))/power.BANK_RATE)
	title="随身充电" if running else ("手机已满" if charge==100 else "充电宝")
	verbs=[["E","连接手机"]] if available else []
	accessibility_name="手机 %d%%，%s，剩余 %d 次"%[charge,title,supply]
	if available: accessibility_name+="，E 连接手机"
	var tick=Time.get_ticks_msec()/66 if running else -1
	var next=[tick,charge,supply,eta,available,title]
	if next==last_bank: return
	last_bank=next
	phase=tick
	custom_minimum_size.y=149. if available else 96.
	queue_redraw()

func draw_bank(_tint: Color):
	var at=Vector2(111,57)
	var half=Vector2(63,12)
	for i in 2:
		draw_rect(Rect2(at,half),Color("38484b"))
		if supply>=i+1: draw_rect(Rect2(at,half),GREEN)
		at.x+=68.
	text(Vector2(251,71),"余 %d 次"%supply,FAINT,17,107,true)
	if eta>0: text(Vector2(224,32),"约 %d 秒充满"%eta,Ink.INK,16,134,true)
	if available:
		var w=Key.width("E","连接手机")
		Key.paint(self,Vector2((size.x-w)*.5,103),"E","连接手机",true)

func text(at: Vector2,words: String,color: Color,px: int,width: float,right=false):
	draw_string(Ink.BODY,at,words,HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _draw():
	var tint=AMBER if rapid or not mains_on else GREEN
	var mid=Vector2(53,48)
	draw_rect(Rect2(0,0,378,96),Color("0d1418f4"))
	draw_arc(mid,33,0,TAU,64,Color("384244"),4.,true)
	if charge>0: draw_arc(mid,33,-PI/2.,-PI/2.+TAU*charge/100.,84,tint,4.,true)
	if mains_on and charge<100:
		var sweep=fmod(phase*(.29 if rapid else .11),TAU)
		draw_arc(mid,38,sweep,sweep+.62,12,Color(tint,.76),1.9,true)
	draw_string(Ink.INDEX,mid+Vector2(-29,8),str(charge)+"%",HORIZONTAL_ALIGNMENT_CENTER,58,23,Ink.INK)
	text(Vector2(109,32),title,tint,20,128)
	if not last_bank.is_empty():
		draw_bank(tint)
		return
	if available: text(Vector2(231,31),("还需 " if rapid else "快充约 ")+str(eta)+" 秒",Ink.INK,16,127,true)
	var rail=Rect2(109,47,249,7)
	draw_rect(rail,Color("333e42"))
	var until=rail.size.x*(charge if mains else supply)*.01
	var start=rail.size.x*maxi(0,supply-cost)*.01 if not mains else until
	draw_rect(Rect2(rail.position,Vector2(start,7)),tint)
	if until>start:
		draw_rect(Rect2(109+start,47,until-start,7),Color("926447"))
		for x in range(ceili(start),floori(until-3),4): draw_line(Vector2(109+x,54),Vector2(112+x,47),AMBER,1.3,true)
	text(Vector2(109,80),"市电" if mains else "备用电源   %d%%"%supply,FAINT,16,163)
	if available: text(Vector2(246,80),"预计 −%d%%"%cost,AMBER,16,112,true)
	var x=size.x*.5
	for row in verbs: x-=Key.width(row[0],row[1])*.5
	x-=4.*(verbs.size()-1)
	for row in verbs:
		Key.paint(self,Vector2(x,103),row[0],row[1],row[0]=="E")
		x+=Key.width(row[0],row[1])+8
