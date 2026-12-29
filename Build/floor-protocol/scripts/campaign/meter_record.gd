extends RefCounted
## The carbon copies are ordinary campaign evidence. No new quest counters,
## timers, inventory slots, wallet entries or substitutions for a main task.
const SLIP="water_reader_notice"
const COPY="water_reader_copy"
const KNOCK="water_reader_inside"
const SEAL="water_reader_seal"
const PARTS="water_reader_parts"
const DURATION=6.6
const TAPS=[.8,1.23,2.1,3.6,4.03,4.9,5.89]
const TITLE="门缝来信"
const DOOR="slot"
const METER="dial"
const APPROACH={
	"letter":["在屋内靠近前门","对准信纸"],
	"read":["出门找 A02 信箱","对准下方水表"],
}

static func digits(view: Dictionary) -> String:
	# Four black cubic-metre drums and a permanently excluded red tenth.
	# Stay deterministic across reconnects without perturbing campaign RNG.
	var base=posmod(int(view.get("seed",0)),10000)
	return "%04d"%posmod(base*173+2817,10000)

static func tenth(view: Dictionary) -> int:
	return posmod(int(view.get("seed",0)),7)+2

# Never infer a final reading from a partial contact, clock or old save.
static func closing_copy(view: Dictionary) -> Dictionary:
	if view.get("stage","")!="complete" or not view.has("seed"): return {}
	var e=view.get("evidence",{})
	if not e is Dictionary or not e.has_all([SLIP,COPY,KNOCK]) or e.has(SEAL)==e.has(PARTS): return {}
	return {"black":digits(view),"red":tenth(view),"sealed":e.has(SEAL)}

static func phase(view: Dictionary) -> String:
	var f=view.get("five_day",{})
	var past=f.get("history",[])
	if not "D1-01" in past: return "blank"
	var e=view.get("evidence",{})
	if e.has(SEAL): return "sealed"
	if e.has(PARTS): return "salvaged"
	if str(f.get("event",""))>="D4-03" or view.get("stage","")!="home": return "gone"
	if not e.has(SLIP): return "letter"
	if not e.has(COPY): return "read"
	var event=str(f.get("event",""))
	var done=f.get("done",{})
	if not e.has(KNOCK):
		if "D2-01" in past or (event=="D2-01" and done.has("receive")): return "listen"
		return "wait"
	if "D3-01" in past or (event=="D3-01" and (done.has("close") or done.has("decline"))): return "decide"
	return "carbon"

static func place(state: String) -> String:
	if state=="read": return METER
	if state in ["letter","listen","decide"]: return DOOR
	return ""

static func marker(state: String) -> String:
	match state:
		"letter": return "投信口有信"
		"read": return "核对水表"
		"listen": return "贴门听"
		"decide": return "取回第三联"
	return ""

static func next_step(state: String) -> String:
	if APPROACH.has(state): return "，".join(APPROACH[state])
	match state:
		"listen": return "在门内关掉手电，贴近投信口"
		"decide": return "回到前门内侧，查看夹在纸里的铜片"
		"wait": return "等次日门前的快递核实完毕"
		"carbon": return "等第三天早上的来访者离开"
		"sealed": return "前门插销已加垫"
		"salvaged": return "已拆得一份维修材料"
		"gone": return "投信口里没有下一封信了"
	return ""

static func page(view: Dictionary,state: String,blocked: String="") -> Dictionary:
	var number=digits(view)
	var slip={"state":state,"title":TITLE,"hint":next_step(state),"number":"","tenth":0,"edition":"01","heading":"","stamp":"","body":""}
	if not blocked.is_empty(): slip.hint=blocked
	elif APPROACH.has(state): slip["guide"]=APPROACH[state]
	if state in ["decide","sealed","salvaged"]: slip.title="多出来的一户"
	match state:
		"blank":
			slip.title="门边备忘"
			slip.heading="来访登记"
			slip.body="先问来意，再看凭据。\n回拨自己存的电话，不拨对方给的号。\n\n能对上名字，别的未必也对得上。"
			slip.hint="信件和新线索，夹在这一页。"
		"letter":
			slip.heading="前门投信口"
			slip.stamp="未取"
			slip.body="那人递进来时，没按门铃。"
		"read":
			slip.heading="住户自抄联"
			slip.stamp="不入户"
			slip.body="只抄黑字，红字不填。"
			slip.number=number; slip.tenth=tenth(view)
		"wait":
			slip.heading="住户存根"
			slip.stamp="已抄"
			slip.body="本月读数　%s 立方米\n\n一式三联。第一联留给住户，第二联\n交给水工，第三联的抬头被人刮掉了。"%number
		"listen":
			slip.edition="02"; slip.heading="水工回联"
			slip.stamp="夜班"
			slip.body="表没走，还是 %s。\n我在外面敲三下，你听里面响几下。\n\n别开门。把手电关了，站着别动。"%number
		"carbon":
			slip.edition="02"; slip.heading="纸背的字"
			slip.stamp="复写"
			slip.body="外面三下，里面四下。\n最后一下，是从我身后传来的。\n\n把底联翻过来，有人反着写了地址。\n也是 A02。"
		"decide":
			slip.edition="03"; slip.heading="空户留存联"
			slip.stamp="空户"
			slip.body="一只表，两户人。多出来的那户签了字。\n落款用的是我的笔迹。\n\n纸里包着一块折成门闩形状的铜片。"
		"sealed","salvaged":
			slip.edition="03"; slip.heading="空户留存联"
			slip.stamp="退回"
			if state=="sealed":
				slip.body="我把铜片垫在前门的插销下面。\n头一次抵门，应该能多撑三下。\n\n把剩下的纸塞回去时，另一头有人接。"
				if view.five_day.get("world",{}).get("refuge_pressure",{}).get("doors",{}).get("front",{}).get("washer",3)==0:
					slip.body="铜片扛完了三下。\n投信口里的纸，被人从外面抽走了。\n\n空户那栏，一直没划掉。"
			else:
				slip.body="我把铜片拆成了修门的材料。\n\n第三联一直夹在这本子里。\n昨夜翻到这一页，住址换到了纸的正面。"
		"gone":
			slip.edition="—"; slip.heading="投信口"
			slip.stamp="停抄"
			slip.body="我再去看时，门缝只夹着一点纸毛。\n从那以后，这里再没收到过信。"
	return slip

static func receipt(view: Dictionary,verb: String) -> Array:
	match verb:
		"take": return [SLIP,"槐荫水务 · 自抄通知","A02 信箱下有水表。只抄四个黑字。"]
		"copy": return [COPY,"自抄存根 · A02","读数 %s。第三联的抬头被刮掉了。"%digits(view)]
		"heard": return [KNOCK,"水工回联 · 纸背","门外三下，屋里四下。地址都是 A02。"]
		"seal": return [SEAL,"空户联 · 加垫","前门已加垫，首次抵门能多挡三下。"]
		"strip": return [PARTS,"空户联 · 拆取","铜片拆成了一份维修材料。"]
	return []

# Apply only after host-side range, identity, light, duration and gaze checks.
static func accepts(view: Dictionary,verb: String,value: String) -> bool:
	match phase(view):
		"letter": return verb=="take" and value==""
		"read": return verb=="copy" and value==digits(view)
		"listen": return verb in ["listen","heard"] and value==""
		"decide": return verb in ["seal","strip"] and value==""
	return false
