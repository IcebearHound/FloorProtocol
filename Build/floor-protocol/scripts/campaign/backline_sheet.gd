extends RefCounted
## The torn sorter's slip contains an item count, never a security number.
## The second channel is a carbon tracing, not another person's vital signs.
const Ink=preload("res://scripts/registry_skin.gd")
const Serif=preload("res://assets/fonts/汇文明朝体.otf")
const Band=preload("res://scripts/campaign/replacement.gd")
const KEYS=["five_dispatch_half","five_empty_bed","line_verified","measure:pulse","measure:relief_book"]
const Broadcast=preload("res://scripts/campaign/five_day_broadcast.gd")
const BLUE=Color("182f60")
const RUST=Color("92241f")
const PEN=Color("251d30")
const EMPTY=[8,29,46,59,77,94]
const CLINIC="res://assets/backline/twin_trace.png"
var stock: Texture2D
var under: Texture2D
var key=""
var serial=""
var glass=false
var injured=false
var peaks=[]
var lines=[]
var signature=""
var signed_part=1.

# The original can be found on the front-lift negative or on the pump
# manifest. Entering the two-bay ward lets observant parties find it earlier.
static func route(s: Dictionary) -> bool:
	if not s.get("campaign_mode",false) or not s.has("replacement"): return false
	if s.get("imprints",{}).has("bed_return") or s.get("campaign_manifest",false) or s.get("metro",{}).has("escort"): return true
	var jobs=s.get("orders",[])
	var slot=preload("res://scripts/campaign/double_entry.gd").LOCK
	return s.has("double_entry") and jobs.size()>slot and jobs[slot].get("done",false)

static func report(s: Dictionary,day: int) -> Dictionary:
	var card=Band.public_card(s)
	var line="伤卡写着前臂咬伤。另一张空白，脉搏却描得分毫不差。" if card.injured else "只查过一次腕带，两台记录仪都出了纸。"
	return {"source":"隔离区送站联 · "+card.serial,"text":line+"\n拔掉指夹，两条线都停了。\n林：病历我送南站台。给我留一张陪护票。","day":day}

func prepare(id: String,view: Dictionary,s: Dictionary):
	key=id
	match key:
		"five_dispatch_half":
			glass=view.get("five_day",{}).get("order",{}).get("glass",false)
			stock=load("res://assets/backline/dispatch.png")
			under=load("res://assets/fieldwork/cold_chain.png")
		"line_verified":
			stock=load("res://assets/backline/lineman.png")
		"measure:relief_book":
			stock=load("res://assets/backline/punch_leaf.png")
			var card=Band.public_card(s)
			serial=card.serial
			signature=card.name
			var codes=view.get("five_day",{}).get("codes",{})
			var facts=view.get("evidence",{})
			lines=[]
			if facts.has("five_aunt_sms"): lines.append(["101 短信","11:00","11:02"])
			if facts.has("five_wire_notice") and facts.has("five_correction"):
				lines.append(["有线台",Broadcast.wire_time(codes),Broadcast.correction_time(codes)])
			if facts.has("morning_return"): lines.append(["退 票" if facts.has("morning_stub") else "碗 底","08:20","08:22"])
			lines.append(["赵建新","23:17","23:29"])
		"five_empty_bed":
			stock=load(CLINIC)
			peaks=EMPTY
		"measure:pulse":
			stock=load(CLINIC)
			var card=Band.public_card(s)
			serial=card.serial
			injured=card.injured
			peaks=s.get("metro",{}).get("reference",[])
			if peaks.is_empty(): peaks=load("res://scripts/campaign/pulse_platform.gd").pattern(serial)

static func text(c: CanvasItem,at: Vector2,t: String,point: int,tint: Color=BLUE,font: Font=Ink.BODY):
	c.draw_string(font,at,t,HORIZONTAL_ALIGNMENT_LEFT,-1.,point,tint)

func render(c: Control):
	if not stock: return
	var ratio=minf(c.size.x/526.,c.size.y/354.)
	var mid=c.size*.5
	c.draw_set_transform(mid,-.051,Vector2.ONE*ratio)
	match key:
		"five_dispatch_half":
			c.draw_texture_rect(under,Rect2(-184,-139,368,238),false)
			text(c,Vector2(25,-76),"冷链  /  −18°C",19,RUST)
			text(c,Vector2(-9,-13),"速冻披萨",34,PEN,Serif)
			c.draw_set_transform(mid+Vector2(5,72)*ratio,.073,Vector2.ONE*ratio)
			c.draw_texture_rect(stock,Rect2(-225,-64,450,143),false)
			text(c,Vector2(-157,-1),"拣货联   /   摄像头 × 2",24)
			text(c,Vector2(-157,38),"玻璃另包" if glass else "单件",22,RUST)
			text(c,Vector2(104,36),"尾号",19,PEN)
			c.draw_line(Vector2(155,41),Vector2(184,41),PEN,1.3)
		"line_verified":
			c.draw_texture_rect(stock,Rect2(-216,-144,432,288),false)
			text(c,Vector2(-19,-46),"槐荫应急通信",22)
			text(c,Vector2(-20,10),"夏  禾",38,PEN,Serif)
			text(c,Vector2(-15,53),"工 04  /  接线",21)
			text(c,Vector2(-15,95),"职工通道",21,RUST)
		"measure:relief_book": original(c)
		_:
			c.draw_texture_rect(stock,Rect2(-250,-141,500,282),false)
			var ward=key=="five_empty_bed"
			text(c,Vector2(-160,-60),"转运观察   /   06" if ward else "隔离区   /   "+serial,23,PEN,Serif)
			text(c,Vector2(-220,-8),"指夹" if ward else "伤卡" if injured else "腕带",18)
			text(c,Vector2(-220,53),"空床" if ward else "副联",18,RUST)
			var trace=load("res://scripts/campaign/pulse_ticket.gd")
			trace.samples({"canvas":c},Vector2(-160,-16),358.,peaks,BLUE,25.,2.)
			trace.samples({"canvas":c},Vector2(-160,46),358.,peaks,RUST,25.,2.)
			var x=-160.+3.58*float(peaks[3])
			c.draw_arc(Vector2(x,8),46.,0.,TAU,48,Color(RUST,.64),1.3,true)
			text(c,Vector2(-185,107),"空床的第四下，也短了。" if ward else "南站台   /   林   ·   陪护一席",21,PEN,Serif)
	c.draw_set_transform(Vector2.ZERO)

func original(c: Control):
	c.draw_texture_rect(stock,Rect2(-250,-166,500,332),false)
	text(c,Vector2(-186,-102),"七楼  /  夜班底联",26,PEN,Serif)
	text(c,Vector2(97,-105),"临时 07",21,RUST)
	c.draw_line(Vector2(-211,-90),Vector2(212,-90),BLUE,1.6,true)
	text(c,Vector2(-207,-64),"回线",16)
	text(c,Vector2(-41,-64),"先收",16)
	text(c,Vector2(59,-64),"原件",16)
	for i in lines.size():
		var row=lines[i]
		var y=-33.+i*30.
		text(c,Vector2(-208,y),row[0],20,PEN)
		text(c,Vector2(-47,y),row[1],22,RUST,Ink.INDEX)
		text(c,Vector2(53,y),row[2],22,BLUE,Ink.INDEX)
		var n=6 if row[0]=="赵建新" else 1
		for slot in n: c.draw_circle(Vector2(138.+slot*12.,y-7),4.2,RUST,true,-1.,true)
	c.draw_line(Vector2(-212,72),Vector2(212,72),BLUE,1.5,true)
	text(c,Vector2(-208,114),"13  /  "+serial,24,PEN,Ink.INDEX)
	var signer=signature.left(7)+"…" if signature.length()>8 else signature
	var strokes=roundi(signer.length()*signed_part)
	text(c,Vector2(-58,114),signer.left(strokes),26 if signer.length()<6 else 21,RUST,Serif)
	if signed_part>=1.: text(c,Vector2(159,119),"代签",20,RUST)
