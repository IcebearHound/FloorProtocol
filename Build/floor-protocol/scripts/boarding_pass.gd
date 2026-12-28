extends RefCounted
## The perforations belong to this train, not the next one. Only copy a
## physical observation onto the ticket after the host records the check.
const STOCK=Color("e6d8b9")
const Pad=preload("res://scripts/pad_caps.gd")
const INK=Color("242621")
const STAMP=Color("943f2d")
const FADE=Color("776d58")
const WHITE=Color("f4edda")
const FIELDS=["metro_destination","metro_lights","metro_window"]
const PARTS=["终点","灯组","空窗"]
const VALID=["南出口","三盏白灯","无人影"]

static func observed(m: Dictionary,key: String) -> String:
	if not m.inspected.has(key): return ""
	match key:
		"metro_destination": return m.facts.destination
		"metro_lights": return "中灯发红" if m.facts.red_lights else "三盏白灯"
		"metro_window": return "有人影" if m.facts.window_shadow else "无人影"
	return ""

static func discrepancy(m: Dictionary) -> String:
	for i in FIELDS.size():
		var word=observed(m,FIELDS[i])
		if not word.is_empty() and word!=VALID[i]: return FIELDS[i]
	return ""

static func mismatch(m: Dictionary) -> bool:
	return not discrepancy(m).is_empty()

static func brief(m: Dictionary,key: String) -> Array:
	if m.stage=="arriving": return ["等候进站","列车还没停稳，车门尚未打开。"]
	if key in ["metro_skip","metro_depart"]:
		match discrepancy(m):
			"metro_destination": return ["车票不符","列车终点不是票上的南出口。"]
			"metro_lights": return ["车票不符","应有三盏白灯，中灯却是红的。"]
			"metro_window": return ["车票不符","本该空着的车窗里有人影。"]
		if key=="metro_skip": return ["等下一班","全员回到站台才能换车。"]
		return ["准备发车","车况已核对，所有人都要上车。"]
	if key=="metro_register":
		if m.has("escort"): return ["登记本人脉搏","得先有自己的脉搏才能比对。"]
		return ["办理登车许可","发车前每位员工都要有签章。"]
	if m.has("escort") and (key.begins_with("person_n") or key=="choose_nurse"):
		return ["辨认林护士","几个人长得一样，副票只有一张。"]
	if key.begins_with("person_"): return ["核实同行者","同名的人未必有活体签章。"]
	return ["核对列车","终点、灯组、车窗都要和票面对上。"]

static func stamp_for(m,key: String,p) -> String:
	if key in FIELDS: return observed(m,key)
	var person="p"+str(p.peer_id) if key=="metro_register" else key.trim_prefix("person_") if key.begins_with("person_") else ""
	if not m.verified.has(person): return ""
	return "签章有效" if m.verified[person] else "签章无效"

# The full ticket suspends mouse look. Both ticket variants accept Pause
# to close in that state; don't send a desk user looking for R.
static func ticket_button(open: bool) -> String:
	return Pad.token("Esc" if open and Pad.cursor else "R")

static func draw(h,m):
	var p=h.game.local_player
	if h.game.ui_block or p.monitor or h.modal!="" or m.stage=="ambush": return
	if not h.rules_visible:
		var ready=m.verified.get("p"+str(p.peer_id),false)
		h.rect(Rect2(1057,84,331,83),Color("080e12cc"))
		h.text(Vector2(1071,110),"末班车  %02d    /    "%m.cycle+("已登记" if ready else "未登记"),16,WHITE)
		if Pad.glyph(h.canvas,Rect2(1292,89,25,25),ticket_button(false),STOCK):
			h.text(Vector2(1325,110),"车票",16,STOCK)
		else: h.text(Vector2(1300,110),"R   车票",16,STOCK)
		for i in 3:
			var word=observed(m,FIELDS[i])
			var color=Color("ffa07c") if not word.is_empty() and word!=VALID[i] else WHITE
			var x=1078+i*105
			h.canvas.draw_circle(Vector2(x,140),4.5,color,not word.is_empty(),-1 if not word.is_empty() else 1.3,true)
			h.text(Vector2(x+12,146),PARTS[i] if word.is_empty() else word,16,color if not word.is_empty() else Color("b8b1a7"))
		return
	h.rect(Rect2(0,0,1440,900),Color("03070a90"))
	h.rect(Rect2(275,277,910,393),Color("00000055"))
	h.rect(Rect2(266,267,910,393),STOCK)
	h.rect(Rect2(266,267,910,8),STAMP)
	h.text(Vector2(300,328),"南 出 口",34,INK,true)
	h.text(Vector2(567,324),"槐荫里   /   末班车    %02d"%m.cycle,20,INK)
	h.line(Vector2(298,356),Vector2(934,356),FADE)
	for i in 3:
		var word=observed(m,FIELDS[i])
		var x=303+216*i
		h.text(Vector2(x,396),"0%d    /    %s"%[i+1,PARTS[i]],17,FADE)
		h.text(Vector2(x,440),VALID[i],26,INK)
		var tint=FADE if word.is_empty() else INK if word==VALID[i] else STAMP
		h.rect(Rect2(x,466,169,52),Color.TRANSPARENT,tint)
		h.text(Vector2(x+15,499),"待查" if word.is_empty() else "实见  "+word,20,tint)
	h.line(Vector2(298,549),Vector2(934,549),FADE)
	var advice="有一处不符就能换车。"
	if mismatch(m): advice="票面不符。去调度台换车。"
	elif m.inspected.size()==FIELDS.size(): advice="车况相符。别漏了同行的人。"
	h.text(Vector2(300,590),advice,21,STAMP)
	h.text(Vector2(300,628),"电梯旁办签章，逐人核验。全员上车后才能发车。",18,INK)
	for i in 22: h.line(Vector2(963,278+i*17),Vector2(963,286+i*17),FADE,1.5)
	h.text(Vector2(995,326),"活体签章",22,INK)
	var own=m.verified.get("p"+str(p.peer_id),false)
	h.canvas.draw_arc(Vector2(1068,424),61,0,TAU,64,STAMP,3.,true)
	h.canvas.draw_arc(Vector2(1068,424),55,0,TAU,64,STAMP,1.,true)
	h.text(Vector2(1032,434),"已登记" if own else "待登记",24,STAMP,true)
	h.text(Vector2(998,532),"通过    %02d"%m.verified.values().count(true),18,INK)
	h.text(Vector2(998,569),"拒绝    %02d"%m.verified.values().count(false),18,STAMP)
	if Pad.glyph(h.canvas,Rect2(998,605,28,28),ticket_button(true),INK):
		h.text(Vector2(1035,628),"收起",17,INK)
	else: h.text(Vector2(1000,628),"R   收起",17,INK)
