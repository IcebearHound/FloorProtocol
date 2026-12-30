extends RefCounted
const Clock=preload("res://scripts/campaign/ninth_shift.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const FontNumber=preload("res://assets/fonts/Oswald-Variable.ttf")
const Paper=Color("f1e6d0")
const Black=Color("0a0f12eb")
const Red=Color("ff825a")
const Amber=Color("ffbd6a")
const Mint=Color("88e7cb")
const Dim=Color("a2a79d")

static func line(h,word: String,y: float,tint: Color,size:=18):
	var w=h.font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var left=roundf(720.-w*.5)
	h.rect(Rect2(left-16,y-size-9,w+32,size+21),Black)
	h.text(Vector2(left,y),word,size,tint)

static func memory(view: Dictionary,key: String) -> String:
	var evidence=view.get("evidence",{})
	match key:
		"order_note_1":
			if evidence.has(preload("res://scripts/campaign/meter_record.gd").KNOCK):
				return "我在门外敲了三下。屋里那个人，替我补了第四下。"
		"order_note_3":
			var person=preload("res://scripts/campaign/replacement.gd").label(view)
			if evidence.has("morning_bowl"): return person+"。那个圈，比落笔还早了两分钟。"
			if evidence.has("morning_stub"): return person+"。那张票上，早就有退印了。"
		"order_note_4":
			if preload("res://scripts/campaign/registry_job.gd").proven(view):
				return "07 号箱的底片。那扇窗，两面都站着人。"
	return ""

static func sheet(h,key: String):
	var g=h.game
	if not Input.is_action_pressed("interact"):
		Prompt.aim(h.canvas,"E","按住细看交接簿",635.)
		return
	var echo=memory(g.campaign.public,key)
	var paper=Rect2(447,156,546,565.5)
	h.rect(Rect2(0,0,1440,900),Color("060b0c99"))
	h.rect(paper.grow(8),Color("0c0908a0"))
	g.field_devices.spare.read_page(h.canvas,key,paper)
	if echo!="": line(h,echo,757.,Paper,19)

static func draw(h,key: String):
	var g=h.game; var s=g.state; var p=g.local_player
	if not g._near(p,key,Clock.RANGE) or p.downed:
		line(h,"靠近交接簿" if key in Clock.NOTES else "靠近打卡钟",662.,Dim)
		return
	if key in Clock.NOTES:
		if Clock.facing(g,p,key): sheet(h,key)
		else: line(h,"站到交接簿正面",662.,Dim)
		return
	if s.has("spare_09"):
		line(h,"九号已签退" if Clock.used(s) else "九号在岗   ·   可替全队挡一次凝视客",662.,Dim if Clock.used(s) else Mint)
		return
	if not Clock.offered(s):
		line(h,"替班钟   /   恢复供电后打卡" if not s.power_done else "替班钟   /   已停班",662.,Paper)
		return
	if Clock.cooling(s)>0.:
		line(h,"复位中   %d"%ceili(Clock.cooling(s)),662.,Red)
		return
	if p.station_latched:
		line(h,"先松开 "+Pad.label("E"),662.,Amber)
		return
	if not Clock.permitted(g,p,key):
		if not p.inventory.busy(p): line(h,"站到打卡钟正面",662.,Dim)
		return
	if p.hold_key!=key or p.hold_progress<=0.:
		Prompt.aim(h.canvas,"E","按住打卡",617.)
		line(h,"九号灯亮就松手   ·   替全队挡一次凝视客",694.,Paper)
		return
	var count=Clock.stamps(p.hold_progress)
	var ready=count==9
	var center=Vector2(720,653)
	h.rect(Rect2(center-Vector2(162,27),Vector2(324,54)),Black)
	for i in 9:
		var at=center+Vector2((i-4)*33.,0)
		var on=i<count
		var ink=Red if i==8 else Amber if on else Dim
		if on: h.canvas.draw_circle(at,13.,ink,true,-1.,true)
		else: h.canvas.draw_arc(at,13.,0.,TAU,34,ink,1.6,true)
		h.canvas.draw_string(FontNumber,at+Vector2(-12,7),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,24,18,Black if on else ink)
	if ready:
		var left=clampf((Clock.LIMIT-p.hold_progress)/(Clock.LIMIT-Clock.NINTH),0.,1.)
		h.line(Vector2(558,680),Vector2(558+324*left,680),Red,4.)
	line(h,("松开   "+Pad.label("E")) if ready else "等九号灯亮",712.,Red if ready else Paper,21)

static func tag(h,p,s: Dictionary):
	if not s.has("spare_09"): return
	var stub=s.spare_09
	var spent=stub.has("spent")
	var age=s.elapsed-float(stub.get("spent",stub.at))
	if spent and age>6.: return
	var tint=Red if spent else Mint
	var pos=Vector2(1283,109)
	var now=age<5.
	var phrase=""
	if now:
		if spent: phrase="它松手了。柜子里有人替你喊了声「到」。" if stub.taken==p.name_tag else "九号替 %s 答了到。"%str(stub.taken).left(10)
		else: phrase="打卡人   /   "+str(stub.signed).left(10)
	var width=h.font.get_string_size(phrase,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	if now: h.rect(Rect2(1366-width,145,width+26,34),Black)
	h.rect(Rect2(pos,Vector2(109,36)),Black)
	h.canvas.draw_arc(pos+Vector2(20,18),12.,0.,TAU,36,tint,1.65,true)
	h.canvas.draw_string(FontNumber,pos+Vector2(10,24),"9",HORIZONTAL_ALIGNMENT_CENTER,20,17,tint)
	h.text(pos+Vector2(42,24),"已签退" if spent else "替班中",17,tint)
	if now: h.text(Vector2(1379-width,168),phrase,17,Paper)
