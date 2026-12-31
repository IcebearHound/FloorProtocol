extends RefCounted
## Host-owned story state. World adapters prove reach, held inputs, geometry,
## safe routes and actor positions before submitting a task. UI owns no truth.
const VERSION=2
const Porch=preload("res://scripts/campaign/porch_motion.gd")
const Visit=preload("res://scripts/campaign/visit_line.gd")
const Work=preload("res://scripts/campaign/five_day_workflow.gd")
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const Survey=preload("res://scripts/campaign/well_survey.gd")
const Run=preload("res://scripts/campaign/last_supply_run.gd")
const Tape=preload("res://scripts/campaign/night_line.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const SkillCheck=preload("res://scripts/campaign/five_day_skill_check.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Watch=preload("res://scripts/campaign/camera_watch_relay.gd")
const Forecourt=preload("res://scripts/campaign/forecourt_shift.gd")
const EvacChecks=preload("res://scripts/campaign/five_day_evacuation_checks.gd")
const CATALOG="res://data/five_day_events.json"
const FIRST_KNOCK={1:"D1-01",2:"D2-01",3:"D3-01",4:"D4-01"}
const OTHER_EXITS=["garden_door_left","garden_door_right","garage_front","garage_rear"]
const LEGACY_TASK_HISTORY={
	"染血的领条":["隔门问他找谁","拨医院总机转护士站，核对人员与领取单","让他放下箱子，往后退","把帆布放进绿箱子","回屋关门，让他取件","留下帆布"],
	"门的两边":["扣紧箱上的绑带","把车推到洁净桌旁","退到黄线里，让担架先过","看桌上的签收牌","推病人进观察区","关上隔离门","打内线问病人的家属在哪儿","留意林护士的示范","看她拆开密封袋","在卡上记下时间","收好医疗包、图示卡与护士站联系频道"],
	"停电便利店":["照向透明袋：只有两节散装电池","查看收银记录：今天只卖出一支手电"],
	"两个快递员":["查看速冻披萨旧面单与保温箱"],
	"洗衣房：门后的人":["看见真管理员始终在柜台"],
	"加油站：断电的声音":["查看无人检修位"],
	"加油站：三号位":["在窗口出示预约","把电源箱推到窗口","看清对讲机的接线","转头看三号检修位","拉下三号位的隔离栅","从窗口接过应急包","在备餐台给电源充电",
		"到加油站的社区领取窗登记","在窗口看清三号位的人去了哪里","清点检修班：02 岛回拨或 01 岛查工卡","从外侧封住三号车道"],
	"四处门都要加固":["领取周师傅保留的最低维修材料","试开合前门","试开合后门","试开合卷帘门","试开合车库内门","拍下后门玻璃边锁扣","查看外部释放机构与旧锁罩"],
	"三人互相作证":["关闭侧边观察缝并确认他们离开"],
	"最后采购与设备演练":["关闭并封住二楼卫生间外窗","强化后门玻璃旁锁扣防护","更换车库外部紧急释放锁罩","复核全屋封窗与两处锁扣防护","测试固定警报的声域与能耗","订购社区现货机器狗、室内监控和独立警报","窗和锁件都已固定"],
	"机器狗把它们带走":["驾驶机器狗达到已标记的最低诱导距离","复核入口修复、破窗防护和全屋净空","回储备柜清点夜里用掉的物资","安全修复结束，继续休息"],
	"柜子里的图纸":["从一楼柜子下层取出旧检修图纸","查看机械失电指示窗","沿图核对活地板、干支路、两道不同闸门","检查三点固定与腐蚀旧锁座"],
	"修好撤离路上的地铁闸":["地铁闸断电，地下去不了车站。派一人去侧院井底接电","转紧红轮，让闸门在撤离时能正常开合","先看井口，带拓印回屋等正式撤离通知"],
	"单人检修井任务":["确认原图与机械指示，一人进入手动梯笼","核对实体铭牌上的维护区段号","插入与图纸对应的低压旁路模块","观察机械回位标记；近场呼叫来源不明","手摇完成末段闭锁","带走实体区段铭牌拓印","借监控与警报窗口安全返回"],
	"转移卫生间":["利用已测试的警报与可复位门挡延缓靠近","全队进入一楼卫生间，落锁并保存准备快照"],
	"把人照顾好":["稳定处理与包扎，允许中断","确认最低生存条件，全队交替休息至黎明"],
	"清晨地下出发":["检查双闸，确认通路净空","带上工具箱，只开地铁闸","复听清晨启动批次、区段与当次问答"],
	"再确认一次":["实地观察实际列车及车厢，与终端比对","列车驶向SAFE-07，进入第二幕登记"]
}
static var _events: Dictionary={}
static var _order: Array=[]

static func catalog() -> Dictionary:
	if _events.is_empty():
		var source=JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		assert(source is Dictionary and int(source.version)==VERSION)
		for entry in source.events:
			_events[entry.id]=entry; _order.append(entry.id)
	return _events

static func active(data: Dictionary) -> bool:
	return data.get("five_day",{}).get("version",0)==VERSION and data.get("stage","")=="home"

# Once the crew bolts the refuge, even a nearby door pull cannot
# operate this leaf. Morning evacuation has its own access rules.
static func refuge_door_locked(data: Dictionary,key: String) -> bool:
	if key!="bath_door" or not active(data) or not data.get("flags",{}).get("five_bath_locked",false): return false
	if data.five_day.event=="D5-04":
		var entry=data.five_day.get("world",{}).get("refuge_pressure",{})
		return entry.has("intruder") or entry.has("breach")
	return data.five_day.event in ["D5-05","D5-06","D5-07"]

static func other_exit_locked(data: Dictionary,key: String) -> bool:
	if key not in OTHER_EXITS or not active(data): return false
	var first=str(FIRST_KNOCK.get(int(data.get("day",0)),""))
	return not first.is_empty() and first not in data.five_day.get("history",[])

static func close_other_exits(data: Dictionary):
	for key in OTHER_EXITS:
		if other_exit_locked(data,key):
			data.flags[key+"_open"]=false; data.flags[key+"_angle"]=0.0

static func begin(model):
	catalog()
	var rng=RandomNumberGenerator.new(); rng.seed=int(model.data.seed)
	model.data.five_day={"version":VERSION,"event":"D1-01","done":{},"history":[],"branches":{},"items":{},"holds":{},"operator":0,"injury":{},"failed":false,"failure":"","event_seconds":0.0,"elapsed":0.0,"wire_finished_at":-1.0,"correction_published":false,"pressure":0.0,"grace":0.0,"gate_remaining":-1.0,"codes":{"repair":str(rng.randi_range(1000,9999)),"parcel":str(rng.randi_range(100000,999999)),"order":str(rng.randi_range(1000,9999)),"notice":"HY-"+str(rng.randi_range(100,799)),"update":"HY-"+str(rng.randi_range(800,899)),"batch":str(rng.randi_range(11,99)),"section":"M-"+str(rng.randi_range(21,89)),"answer":"青灯 "+str(rng.randi_range(100,999)),"frequency":"F-"+str(model.data.frequency)}}
	# These broadcast identifiers are spoken and drawn in the approved films.
	# Repair/order/parcel/section identifiers remain generated per campaign.
	model.data.five_day.codes.merge(load("res://scripts/campaign/five_day_broadcast_media.gd").codes(),true)
	# Only new investigations issue personal rations, including after a checkpoint retry.
	model.data.five_day.starter_rations=true
	model.data.stage="home"; model.data.day=1; model.data.clock=0.0
	model.data.funds=Accounts.INITIAL_CENTS/100
	model.data.home_tasks={"intro_required":false,"power_route":"balanced"}
	model.data.visitor=2; model.data.cargo={}
	close_other_exits(model.data)
	model._checkpoint()

static func current(data: Dictionary) -> Dictionary:
	return catalog().get(data.get("five_day",{}).get("event",""),{})

static func procedural_history(entry: Dictionary) -> bool:
	if entry.has("kind"): return entry.kind=="activity"
	var speaker=str(entry.get("speaker",""))
	if entry.get("text","") in LEGACY_TASK_HISTORY.get(speaker,[]): return true
	if speaker in ["接通检修井旁路","修好撤离路上的地铁闸"] and entry.get("text","") in LEGACY_TASK_HISTORY["单人检修井任务"]: return true
	# Older saves used the event/task headings as dialogue. Preserve those
	# history rows, but do not stage them as spoken lines on existing peers.
	for event in catalog().values():
		if entry.get("speaker","")!=event.title: continue
		for task in event.tasks:
			if entry.get("text","")==task.title: return true
	return false

static func boarding_seconds(f: Dictionary) -> float:
	for key in f.done:
		if str(key).begins_with("board_"): return 1.15
	return 2.25

static func find_task(data: Dictionary,task_id: String) -> Dictionary:
	for task in current(data).get("tasks",[]):
		if task.id==task_id: return resolve_task(data,task)
	return {}

# The catalog is immutable. Only project a copy for rows whose presentation
# or interaction really depends on this snapshot.
static func resolve_task(data: Dictionary,task: Dictionary) -> Dictionary:
	var event: String=data.five_day.event
	var task_id: String=task.id
	if event in Work.WORK_EVENTS: task=Work.project(data,task)
	if event=="E-02" and task_id in ["batch","route","terminal"]:
		var desk=task.duplicate()
		desk.title=ACTION_WORDS["E-02/"+task_id]
		return desk
	if event=="D4-02" and task_id=="lure":
		# The historical heading is still needed for old activity logs.
		var drill=task.duplicate()
		drill.title="选做 · 去侧院测试机器狗的警报"
		return drill
	# Keep the first installation tactile. Once a resident has done
	# one pane, repeat fittings take a single short deliberate hold.
	if event=="D4-02" and task_id.begins_with("board_"):
		var board=task.duplicate()
		board.seconds=boarding_seconds(data.five_day)
		var count=Work.count_left(data.five_day,task_id)
		if count>1:
			board.title=("客厅" if task_id in Work.FRONT else "卧室")+"木帘 · 一起拉下 %d 扇"%count
			if board.required: board.title+="（任选一组）"
		elif task_id=="board_west_front": board.title="手动拉下西卧室北窗的木帘"
		return board
	if event=="D4-04" and task_id.begins_with("sweep_"):
		var check_room=task.duplicate()
		check_room.seconds=.75
		if task_id in Work.TRACES: check_room.title=("任选一间 · " if task.required else "选看 · ")+ACTION_WORDS["D4-04/"+task_id]
		return check_room
	if event=="D4-04" and task_id in ["patch_back","patch_side"] and not Work.patch_needed(data,task_id.trim_prefix("patch_")):
		var inspection=task.duplicate(true)
		inspection.mode="interact"
		inspection.title="检查后门的木板有没有破损" if task_id=="patch_back" else "检查侧窗的木板有没有破损"
		return inspection
	if event=="D1-03" and task_id=="board":
		var physical=task.duplicate(true)
		var mode=data.five_day.get("world",{}).get("emergency_boards",{}).get("mode","cabinet")
		physical.title="固定侧窗应急板" if mode=="held" else "捡回应急板" if mode=="ground" else "去玄关柜拿应急板"
		return physical
	if event=="D3-06" and task_id in ["breach","chicken"]:
		var physical=task.duplicate(true); var night=data.five_day.get("world",{}).get("night",{})
		physical.title=("查看后门玻璃与加固框" if night.get("broken",false) else "留意后门附近的动静") if task_id=="breach" else "看着它走进客厅" if night.get("started",false) else "和队友留在屋内，查看车库内门"
		return physical
	if event=="D3-06" and task_id=="wrap":
		var wrap=task.duplicate()
		wrap.title=ACTION_WORDS["D3-06/wrap"]
		return wrap
	if event=="D4-02" and task_id=="water":
		var shortage=Run.parts_missing(data)
		if shortage<=0: return task
		var quote=task.duplicate()
		quote.title="便利店补货 · 维修件 ×%d"%shortage
		return quote
	if event=="D1-05" and task_id=="flashlight" and int(data.supplies.get("flashlight",0))>0:
		var owned=task.duplicate(true); owned.title="请店长检查现有手电并现场试亮"; return owned
	return task

# A pre-renovation save may already have the nurse's pen in mid-air.
# Only grandfather an actual lesson, never an ordinary unfinished call.
static func prior_lesson(f: Dictionary) -> bool:
	return f.event=="D3-02" and not f.done.has("visit_line") and (f.done.has("surface") or f.get("holds",{}).has("surface"))

static func applicable(data: Dictionary,task: Dictionary) -> bool:
	if task.id in ["visit_note","visit_line"] and prior_lesson(data.five_day): return false
	# Daytime viewing is voluntary. A crew can opt into the shared shift.
	if data.five_day.event=="D4-01" and task.id=="camera":
		if data.five_day.branches.has("visitors") or Porch.missed(data.five_day.world.get("group_visit",{})): return false
	if task.id=="watch": return Watch.pending(data.five_day,data.get("housing",{}).size())
	if task.id=="rollcall" and Forecourt.precleared(data.five_day): return false
	# An older third-night save can already be awake at the window.
	# Never send a resident back through the wall after they have slept.
	if task.id=="seventh" and data.five_day.done.has("rest"): return false
	var branches=data.five_day.branches
	# A chosen unsafe branch can remove a past opportunity. Do not force a
	# return to a vanished visitor or pretend the player observed that clue.
	if data.five_day.event=="D1-02" and task.id in ["question","pressure","threshold"] and branches.has("invitation"): return false
	if data.five_day.event=="D2-01" and task.id=="label" and branches.get("courier","")=="open": return false
	if task.has("when"):
		for key in task.when:
			if branches.get(key)!=task.when[key]: return false
	return true

static func available(data: Dictionary,task: Dictionary) -> bool:
	var f=data.five_day
	if f.failed or task.is_empty() or (task.id!="watch" and f.done.has(task.id)) or not applicable(data,task): return false
	if task.id in ["windows","repair"] and not Work.ready(data,task.id): return false
	if task.id=="seventh": return hall_night(f)>0
	if task.has("group") and f.branches.has(task.group): return false
	# A verified correction supersedes the optional pre-air comparisons.
	# Keep the normal closed-lid outcome, including saves made between
	# receiving the correction and registering that the team stayed put.
	if f.event=="D5-05" and f.done.has("correction") and not f.branches.has("broadcast_choice"):
		return task.id=="wait" and f.done.has("wire") and f.correction_published and not f.get("world",{}).get("false_platform",{}).get("opened",false)
	for need in task.needs:
		if f.event=="D3-05" and need in Work.INSPECTIONS and Work.template_ready(f): continue
		if need=="visit_line" and prior_lesson(f): continue
		if need=="rollcall" and Forecourt.precleared(f): continue
		if need=="watch":
			if Watch.pending(f,data.get("housing",{}).size()): return false
		elif str(need).begins_with("@"):
			if not f.branches.has(str(need).trim_prefix("@")): return false
		elif not f.done.has(need): return false
	# Real delivery waits for the wrong-door pursuit to actually be isolated.
	if f.event=="D2-01" and task.id=="real_label" and f.branches.get("courier")=="open" and not f.done.has("escape"): return false
	if f.event=="D4-01" and task.id=="slit" and f.branches.get("visitors")=="open" and not f.done.has("escape"): return false
	if f.event=="D2-04" and task.id=="wedge" and f.done.has("escape"): return false
	if f.event=="D5-05" and task.id=="correction" and not f.correction_published: return false
	return true

static func hall_night(f: Dictionary) -> int:
	var night: int=Rite.NIGHTS.get(f.get("event",""),0)
	if not night or f.done.has("seventh") or f.done.has("rest") or f.get("failed",false): return 0
	# A teammate can reopen the reserve after it passed inspection. Keep
	# the stage under the visitor's feet; the bed still needs fresh stock.
	if night==4 and not f.get("world",{}).get("seventh",{}).is_empty(): return night
	for need in find_task({"five_day":f},"seventh").needs:
		if not f.done.has(need): return 0
	return night

# Filter and order once, without looking up every matching ID again. World
# prompts can select their physical station before building dynamic titles.
static func available_rows(data: Dictionary,station: String="") -> Array:
	if not active(data): return []
	var result=[]
	for task in current(data).tasks:
		if (not station.is_empty() and task.station!=station) or not available(data,task): continue
		var row=Work.project(data,task) if data.five_day.event in Work.WORK_EVENTS else task
		# Crossing the physical line is a hazard, never a trackable errand.
		if data.five_day.event=="D5-05" and task.id=="cross": continue
		# Keep the call available at the handset for a second player, but
		# never make it the escapee's next destination.
		if (task.id=="watch" and task.required) or (station.is_empty() and data.five_day.event in ["D2-01","D4-01"] and task.id in ["escape","slit"]):
			result.push_front(row)
		else: result.append(row)
	return result

static func tasks(data: Dictionary,station: String="") -> Array:
	var result=available_rows(data,station)
	for i in result.size(): result[i]=resolve_task(data,result[i])
	return result

# A decision is one situation, not two instructions to obey in succession.
# Individual responses remain available at their original world/phone stations.
const DECISIONS={
	"invitation":"有人邀你去 101。要跟她走吗？",
	"door":"门外的人在等答复。要开门吗？",
	"courier":"核对手上的线索，决定是否收件",
	"donation":"隔门答复：把帆布给他吗？",
	"visitors":"三个人还在门外。要让他们进来吗？",
	"broadcast_choice":"在蓝牌处等通知，或打开盖板下楼",
	"power_priority":"急救台分电：照亮台面，还是保留监控？"
}
# The same wrapped prop becomes reachable again after G or a downed carrier.
# Keep the physical disposal task on the bin; only the directions change.
static func bundle_lost(f: Dictionary) -> bool:
	if f.get("event","")!="D3-06": return false
	var s=f.get("world",{}).get("night",{})
	return s.get("wrapped",false) and not s.get("disposed",false) and int(s.get("carrier",0))==0

static func parcel_lost(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	if f.get("event","")!="D1-02" or not f.done.has("parcel") or f.done.has("store"): return false
	# Restore navigation to a box set down at the post office, too. Do not
	# point back into a chase while the first priority is to get out.
	if f.branches.has("invitation") and not f.done.has("escape"): return false
	var cargo=f.get("world",{}).get("cargo",{})
	return not cargo.is_empty() and not cargo.get("stored",false) and int(cargo.get("holder",0))==0

const STATION_GESTURES=["batch","route","answer","terminal","medical","train"]
# Keep catalog titles intact: old saves use them to distinguish the activity
# ledger from actual dialogue. Before the fact, show an action, not its result.
const ACTION_WORDS={
	"D1-02/sms":"看看张阿姨的三条短信，留意时间",
	"D1-02/private_call":"拨打张阿姨的原号码",
	"D1-02/speaker":"打开免提，让她听听电话里的声音",
	"D1-02/threshold":"站在 101 门外，看她的茶桌",
	"D1-02/parcel":"核对取件码",
	"D1-02/store":"把 101 的包裹放在餐桌上",
	"D1-03/isolate":"避开她的视线，躲好十秒",
	"D1-03/window":"看看侧窗的玻璃碎在哪一边",
	"D1-04/incoming":"Tab　查看陌生来电",
	"D1-04/callback":"挂断，用通讯录里的社区号码回拨",
	"D1-05/map":"标出便利店和回家的路",
	"D1-05/rest":"回自己的卧室上床休息",
	"D2-01/station":"打给驿站，问清包装和单号",
	"D2-01/escape":"甩开假快递员，躲好十秒",
	"D2-01/real_label":"从猫眼核对台阶上纸箱的单号",
	"D2-01/glass":"拆下木板，换上新玻璃",
	"D2-02/ticket":"去洗衣房接过外套和取衣票",
	"D2-02/load":"把外套放进 04 号洗衣机",
	"D2-02/cloth":"到对面的 04 号烘干机取帆布",
	"D2-02/coat":"从 04 号洗衣机取回自己的外套",
	"D2-02/admin":"回头看柜台",
	"D2-02/voice":"转向员工间，听门后的动静",
	"D2-02/latch":"在外面扣上门闩",
	"D2-02/leave":"从正门走出洗衣房",
	"D2-03/register":"去加油站窗口报社区预约",
	"D2-03/cart":"握住黄把手，把电源车推到窗口的白框里",
	"D2-03/empty":"回头看看三号位的黄出租",
	"D2-03/manager":"到窗口问店长，刚才是谁在喊",
	"D2-03/isolate":"在 03 闸外拉下橙色手柄",
	"D2-03/power":"回窗口取电源和修灯工具",
	"D2-03/charge":"回家到厨房备餐台给电源充电",
	"D2-04/isolate":"去后巷，检查配电箱",
	"D2-04/module":"换上备用模块",
	"D2-04/cover":"扣紧盖板",
	"D2-04/light":"推上黄开关",
	"D2-04/wedge":"通过铁门，拉下黄绳",
	"D2-04/escape":"别停，跑回家！",
	"D2-04/seventh":"看看楼梯转角的喜门",
	"D2-04/rest":"上楼，躺到自己的床上",
	"D3-01/ask":"去前门，隔门问他找谁",
	"D3-01/hospital":"打医院总机，核对领条上的号码",
	"D3-01/place":"把帆布放进门外的绿箱子",
	"D3-01/close":"回屋关门，等他取走箱子",
	"D3-02/cargo":"去医院门口，扣紧物资车的绑带",
	"D3-02/trolley":"握住黄把手，把车推到大厅右边的收货处",
	"D3-02/label":"看看收货处的签收号",
	"D3-02/wheelchair":"推轮椅，送老钱去 06 床",
	"D3-02/extension":"用挂号窗口旁的院内电话问问桂兰在哪儿",
	"D3-02/visit_note":"去二楼 204 建档窗口，找桂兰的留言",
	"D3-02/visit_line":"去三楼红椅子旁接电话，听听哪边是桂兰",
	"D3-02/surface":"跟林护士收拾台面",
	"D3-02/record":"看她在哪儿记下受伤时间",
	"D3-02/kit":"回一楼收货处，找林护士拿应急包",
	"D3-03/gather":"去小满披萨，找个靠窗的座位",
	"D3-03/pack":"店主给你留了一盒披萨",
	"D3-03/window":"街口传来广播声",
	"D3-04/survivor":"扶起警车灯下的女人","D3-04/arrive":"跟着人群跑回东门",
	"D3-04/track":"从黄把手这头推开小车",
	"D3-04/close":"转动门内的绞盘","D3-04/lock":"关紧绞盘旁的小门",
	"D3-06/wrap":"用车库的包装布裹好死鸡",
	"D3-06/dispose":"把包好的死鸡扔进家门口的垃圾桶",
	"D3-06/seventh":"去楼梯转角，推开白门",
	"D3-06/face":"窗外有呼吸声，用手电照一照",
	"D4-01/callback":"回拨社区，问今天有没有人上门",
	"D4-01/camera":"按 Tab 回看门前录像，点「运动物体识别」",
	"D4-01/escape":"甩开追你的伪人，躲好十秒",
	"D4-01/slit":"拉下侧窗帘",
	"D4-02/route":"在手机上确认今天的补给路线",
	"D4-02/food":"去饭店买今晚的面包",
	"D4-02/order":"在手机首页免费预约应急设备",
	"D4-02/cameras":"打开手机「家庭」，点空位找摄像头安装点",
	"D4-02/power":"去厨房接上备用电源",
	"D4-02/windows":"确认西卧室北窗和另一组木帘都拉好了",
	"D4-02/watch":"选做 · 和同伴辨认倒雨",
	"D4-02/alarm":"测试楼下警报器 3 秒",
	"D4-02/lure":"让机器狗在侧院鸣笛三秒",
	"D4-03/wake":"床边有一道黑影",
	"D4-03/record":"看清谁进了车库",
	"D4-03/watch":"看清画面中的方向，告诉同伴",
	"D4-03/live":"看看每间住人的卧室门外",
	"D4-04/fixed":"留在卧室，用手机打开楼下警报",
	"D4-04/watch":"白环缩进金圈时按 E 接通警报",
	"D4-04/clear":"看清门外，听脚步有没有下楼",
	"D4-04/bot":"留在卧室，遥控机器狗去侧院",
	"D4-04/handoff":"关掉楼下警报，切到侧院监控",
	"D4-04/outside":"盯着车库出口，等最后一个出来",
	"D4-04/distance":"让机器狗保持鸣笛，沿路标开进北巷",
	"D4-04/signal":"继续看机器狗传回的画面",
	"D4-04/close":"关严前门、花园后门、车库卷帘和内门",
	"D4-04/repair_shutter":"扣紧卷帘轨道 · 维修材料 ×1",
	"D4-04/repair_inner":"修好车库内门锁座 · 维修材料 ×1",
	"D4-04/sweep_lower":"看看楼梯上的脚印",
	"D4-04/sweep_0":"查看西卧室的电视",
	"D4-04/sweep_1":"查看南卧室床脚",
	"D4-04/sweep_2":"看看北卧室的枕头",
	"D4-04/repair":"检查门窗是否都已修好",
	"D4-04/cache":"清点储备，取出两件门挡",
	"D4-04/seventh":"去楼梯转角，推开戏门",
	"D4-04/rest":"回卧室休息，睡到天亮",
	"D5-01/broadcast":"看客厅或卧室的电视，或按 Tab 看直播",
	"D5-01/siege":"贴近客厅北窗，看看街上",
	"D5-02/folder":"去车库，拉开红柜的下层抽屉",
	"D5-02/indicator":"看一楼卫生间墙上的指示窗",
	"D5-02/route":"在活地板旁对照蓝图找路",
	"D5-02/lock":"试试地板上的三处锁扣",
	"D5-03/breaker":"从卫生间下梯，到车站闸门右侧合闸",
	"D5-03/crank":"转动红色手轮，落闸锁紧",
	"D5-03/rubbing":"拓下手轮下方的路段编号",
	"D5-03/return":"原路回卫生间，扣好活板门",
	"D5-04/delay":"顶住两扇门，开外墙喇叭引开它们",
	"D5-04/bar":"把横杆顶在旧锁座上",
	"D5-05/wire":"听完洗衣机上方红牌喇叭的通知",
	"D5-05/archive":"对准红牌喇叭按左键，对照白天通告",
	"D5-05/inspect":"留在白线外，看轨道、批次屏和安检区",
	"D5-05/back":"回到卫生间，等人到齐再扣上盖板",
	"D5-05/correction":"到蓝牌收音机旁核对新通告",
	"D5-06/bar":"从盖板旁的杆架拔出红把横杆",
	"D5-06/pin":"把横杆压进销座",
	"D5-06/release":"抽回手臂",
	"D5-07/surface":"收走脏帆布","D5-07/kit":"拆开医疗包",
	"D5-07/light":"固定手电",
	"D5-07/record":"填好伤情卡",
	"D5-07/rest":"靠墙歇到天亮",
	"D5-07/comfort":"喝水或坐稳，缓一口气",
	"D5-07/dress":"稳住手臂，包扎伤口",
	"E-01/radio":"在蓝牌处听清批次和口令，再核对段号",
	"E-01/observe":"按 Tab 打开手机，查看双闸监控",
	"E-01/open":"只开通往车站的铁门",
	"E-01/steps":"停步，回头看铁网三秒",
	"E-01/bridge":"传过重物，扶伤者过桥",
	"E-02/batch":"在黄线后给接应员看检修图",
	"E-02/answer":"接起柜台左边的电话",
	"E-02/terminal":"核对右侧终端的车次",
	"E-02/route":"给接应员看检修图",
	"E-02/medical":"把伤情卡交给右边的护士",
	"E-02/train":"沿黄线去 07 号门",
	"E-02/arrive":"核对票上的站名和灯，再下车过蓝灯闸",
	"E-02/board":"带上工具箱走进车厢"
}

# The control prompt is a verb. A receipt should describe what changed;
# in particular it must not ask a spectator to repeat a completed action.
const RESULTS={
	"D1-01/wifi_check":"找到了断点","D1-01/data_pack":"报修短信可用","D1-01/repair_sms":"周师傅已接单",
	"D1-01/ask":"门外的人自称是老周","D1-01/slip":"看清了维修单","D1-01/callback":"物业接了电话",
	"D1-01/admit":"给周师傅开了门","D1-01/pliers":"钳子递过去了","D1-01/network":"家里重新联网了",
	"D1-01/close":"前门关好了",
	"D1-02/sms":"记下了取件码","D1-02/parcel":"101 的取件码对上了","D1-02/question":"她说她回来了",
	"D1-02/pressure":"问起了短信里的交代","D1-02/excuse":"婉拒了邀请","D1-02/private_call":"张阿姨接了电话",
	"D1-02/accuse":"当面质问了她","D1-02/speaker":"两边都能听见了","D1-02/threshold":"倒水声响起，杯子却倒扣着",
	"D1-02/enter":"跨过了门槛","D1-02/retreat":"退回了门外","D1-02/escape":"回到家，前门关好了",
	"D1-02/store":"包裹放在家里了",
	"D1-03/ask":"门外的人在要包裹","D1-03/refuse":"门锁没动","D1-03/open":"前门开了",
	"D1-03/isolate":"听不见她的脚步声了","D1-03/window":"侧窗破了","D1-03/board":"暂时封住了破口",
	"D1-03/measure":"记下了玻璃尺寸",
	"D1-04/incoming":"记下了受理号","D1-04/callback":"社区回拨已核实","D1-04/checkout":"钱付了，明早送到",
	"D1-05/map":"去路和回家路都标好了","D1-05/flashlight":"拿到了手电","D1-05/bag":"袋里只有两节电池",
	"D1-05/receipt":"小票上只有一支手电","D1-05/refuse":"他从窗前移开了","D1-05/paper_map":"收好纸地图了",
	"D1-05/store":"到家了，门已关好","D1-05/rest":"天亮了",
	"D2-01/ask":"他说送来两台摄像头","D2-01/label":"旧面单上写着速冻披萨","D2-01/station":"接通了快递站",
	"D2-01/reject":"没接他的保温箱","D2-01/open":"门开了","D2-01/escape":"甩掉假快递员了",
	"D2-01/real_label":"灰纸箱，尾号对上了","D2-01/receive":"纸箱拿回来了","D2-01/entry_camera":"门前有画面了",
	"D2-01/side_camera":"侧院有画面了","D2-01/shards":"碎玻璃扫干净了","D2-01/glass":"新玻璃装好了",
	"D2-02/ticket":"04 号 · 外套在手里","D2-02/load":"滚筒转起来了","D2-02/cloth":"04 号帆布，蓝边缝歪了",
	"D2-02/admin":"她还在柜台","D2-02/voice":"门后有人在学我说话","D2-02/latch":"门闩扣紧了",
	"D2-02/coat":"袖口里还在滴水","D2-02/leave":"走出了洗衣房",
	"D2-03/register":"预约核对好了","D2-03/cart":"备用蓄电池停进了白框",
	"D2-03/empty":"有人在敲玻璃","D2-03/manager":"下午一点 · 黄出租来补胎","D2-03/rollcall":"13:40 · 两位师傅早就走了",
	"D2-03/isolate":"补胎位已落闸","D2-03/power":"电源和修灯工具已领到",
	"D2-03/charge":"电源充满了",
	"D2-04/call":"周师傅的来电","D2-04/isolate":"绿灯亮了","D2-04/module":"模块装好了",
	"D2-04/cover":"盖板扣好了","D2-04/light":"灯亮了","D2-04/wedge":"门只能挡一会儿",
	"D2-04/escape":"门外安静了","D2-04/rest":"天亮了",
	"D2-04/seventh":"红绸系在了我的手上",
	"D3-06/seventh":"第七席撤了，碗还是热的",
	"D4-04/seventh":"红线断了，影子回来了",
	"D3-01/ask":"他说他来收帆布","D3-01/hospital":"转到了护士站","D3-01/donate":"他放下了箱子",
	"D3-01/place":"帆布已放好","D3-01/close":"前门关好了","D3-01/decline":"留下了帆布",
	"D3-02/cargo":"绑带扣好了","D3-02/trolley":"车已停稳","D3-02/lane":"担架过去了",
	"D3-02/label":"签收牌旁写着：06 床找桂兰","D3-02/wheelchair":"病人已到观察区","D3-02/door":"隔离门关好了",
	"D3-02/extension":"桂兰在另一个区，托人留了张照片",
	"D3-02/visit_note":"多敲的那一下，是说我也在","D3-02/visit_line":"替老钱接了电话",
	"D3-02/surface":"桌子清好了","D3-02/supplies":"密封袋拆开了",
	"D3-02/record":"学会了填受伤时间","D3-02/kit":"收好医疗包和护士站的图示卡",
	"D3-03/gather":"坐下了","D3-03/share":"体力恢复了","D3-03/pack":"披萨装好了",
	"D3-03/window":"广播让所有人从东门回小区",
	"D3-04/survivor":"她站起来了","D3-04/arrive":"他们来了","D3-04/track":"门轨空了",
	"D3-04/close":"主门已合拢","D3-04/lock":"锁上了",
	"D3-05/materials":"领到四套固定件","D3-05/front_check":"前门框查过了","D3-05/front_fit":"前门螺栓装好了",
	"D3-05/front_test":"前门固定件弹回来了","D3-05/front":"前门上锁了","D3-05/back_check":"后门框查过了",
	"D3-05/back_fit":"后门螺栓装好了","D3-05/back_test":"后门锁座扣上了","D3-05/back":"后门上锁了",
	"D3-05/shutter_check":"卷帘轨道查过了","D3-05/shutter_fit":"轨道螺栓装好了","D3-05/shutter_test":"夹具合紧了",
	"D3-05/shutter":"卷帘门锁好了","D3-05/inner_check":"内门框查过了","D3-05/inner_fit":"内门螺栓装好了",
	"D3-05/inner_test":"内门插销弹回来了","D3-05/inner":"车库内门锁好了","D3-05/weakness":"拍下了玻璃旁的锁扣",
	"D3-05/release":"锁罩锈穿了，留了张照片","D3-05/rest":"躺下了",
	"D3-06/breach":"后门那边有响动","D3-06/chicken":"无头鸡倒在饮水机前","D3-06/wrap":"用车库的包装布裹好了",
	"D3-06/dispose":"包裹放进了门口的垃圾桶","D3-06/shutter":"卷帘门抵住了","D3-06/glass":"后门破口暂时封住了",
	"D3-06/bolt":"断插销换好了","D3-06/rest":"重新躺下了","D3-06/face":"玻璃上留了道擦痕",
	"D4-01/ask":"门口有三个人","D4-01/callback":"电话断了，没听清答复","D4-01/camera":"已留存门前异常画面",
	"D4-01/reject":"没让他们进门","D4-01/open":"前门开了","D4-01/escape":"追来的脚步声远了",
	"D4-01/slit":"缝隙合上了",
	"D4-02/route":"巡查车旁的人行门开了","D4-02/food":"今晚的面包够了","D4-02/water":"饮水够了",
	"D4-02/order":"驿站已留货","D4-02/pickup":"驿站设备已领齐","D4-02/board_west_front":"西卧室北窗已封",
	"D4-02/board_south":"南卧室外窗已封","D4-02/board_west":"西卧室西窗已封","D4-02/board_east":"客厅东窗已封",
	"D4-02/board_north":"客厅北窗已封","D4-02/board_entry_side":"玄关侧窗已封","D4-02/board_north_room":"北卧室外窗已封",
	"D4-02/board_bath":"二楼卫生间外窗已封","D4-02/board_latch":"后门锁片扣紧了","D4-02/board_release":"外面的锁罩换好了",
	"D4-02/windows":"西卧室北窗和另一组木帘都拉好了","D4-02/cameras":"镜头已装齐","D4-02/power":"监控已接上备用电源",
	"D4-02/watch":"雨停了，监控电流稳了下来",
	"D4-02/alarm":"楼下警报器测试通过","D4-02/lure":"警报测试完成，机器狗已回到充电座",
	"D4-02/cache":"储备箱封好了","D4-02/rest":"睡下了",
	"D4-03/wake":"醒了，敲击声还在","D4-03/record":"有人进了车库","D4-03/watch":"门外的人同时抬起了头","D4-03/live":"门外有人",
	"D4-04/fixed":"楼下的警报响了","D4-04/watch":"楼下警报已恢复正常","D4-04/clear":"脚步声下楼了","D4-04/bot":"侧院响了",
	"D4-04/handoff":"楼下的警报停了","D4-04/outside":"最后一个也出去了","D4-04/distance":"它们到了北巷",
	"D4-04/signal":"机器狗失联","D4-04/close":"四道门都关上了","D4-04/repair_shutter":"卷帘已修好 · 维修材料 −1",
	"D4-04/repair_inner":"内门已修好 · 维修材料 −1","D4-04/patch_back":"后门封板没问题了","D4-04/patch_side":"侧窗没问题了",
	"D4-04/sweep_lower":"脚印还在往上走","D4-04/sweep_0":"西卧 · 手印在玻璃里面","D4-04/sweep_1":"南卧 · 床下在滴水",
	"D4-04/sweep_2":"北卧 · 枕头响了两声","D4-04/repair":"门框修好了，脚印也断了","D4-04/cache":"清点完毕，取出了插销和横杆",
	"D4-04/rest":"昨晚装好了前门插销和车库横杆",
	"D5-01/broadcast":"通告编号和频道记下了","D5-01/siege":"外面被围住了",
	"D5-02/folder":"找到了旧图纸","D5-02/indicator":"通往车站的铁门断电卡住了","D5-02/route":"沿检修道走到岔口，往北就是车站闸门",
	"D5-02/lock":"旧锁座锈了",
	"D5-03/breaker":"闸门通电了。身后的水里响起了脚步声。",
	"D5-03/crank":"闸门已锁紧，等正式接应再开",
	"D5-03/rubbing":"路段编号拓好了，原路撤回",
	"D5-03/return":"活板门扣好了",
	"D5-04/delay":"脚步声远了","D5-04/cache":"图纸和工具已装箱","D5-04/bar":"横杆已扣紧",
	"D5-04/gather":"脚步远了，听听扩音器",
	"D5-05/wire":"有线广播说提前了","D5-05/archive":"白天说要先核验","D5-05/radio":"正式频道还在待命",
	"D5-05/wait":"活地板仍然锁着","D5-05/descend":"活地板打开了","D5-05/inspect":"轨道上没车，屏上也没批次",
	"D5-05/back":"都退回卫生间了","D5-05/cross":"越过了栅栏线","D5-05/correction":"更正号已核对",
	"D5-06/press":"盖板压下去了","D5-06/bar":"横杆在手","D5-06/pin":"手被拽住了",
	"D5-06/release":"手抽出来了","D5-06/latch":"盖板扣住了",
	"D5-07/surface":"台面腾出来了","D5-07/light":"台面亮了","D5-07/kit":"封条拆开了",
	"D5-07/dress":"血没再渗出来","D5-07/record":"伤情卡已填好","D5-07/power_light":"灯亮了。门外监控已断电",
	"D5-07/power_camera":"监控有电了。床边只剩手电","D5-07/comfort":"好些了","D5-07/rest":"天亮了",
	"E-01/radio":"记下了通行信息","E-01/observe":"铁门和栅栏都关好了","E-01/open":"去车站的路通了",
	"E-01/steps":"脚步声停在闸后","E-01/bridge":"人和工具箱都过桥了",
	"E-02/batch":"接应牌和清晨批次一致","E-02/route":"段号对上了，左桌的电话响了","E-02/answer":"回拨社区，口令和人数都对上了",
	"E-02/terminal":"终端核准了接应车次","E-02/medical":"护士收下了伤情卡","E-02/train":"接应车已停靠",
	"E-02/board":"全员到齐","E-02/arrive":"抵达 SAFE-07"
}

static func task_receipt(event: String,task: Dictionary,story: Dictionary={}) -> String:
	if event=="D3-02" and task.id=="visit_line":
		var answer=Visit.reply(story)
		if not answer.is_empty(): return answer
	if event=="D2-03" and Forecourt.attendant(story):
		if task.id=="rollcall": return "司机：「是我喊的。可那是下午一点啊。」"
		if task.id=="isolate": return "值班员关了闸，回窗口取电源"
	if event=="D4-02" and task.id=="lure" and story.get("event","")==event:
		var prep=story.get("world",{}).get("preparation",{})
		if prep.get("lure_tested",false):
			var turns=int(prep.get("escape_index",0))
			return "机器狗已归位 · 记住 %d 段路"%turns if turns>0 else "机器狗已归位 · 今晚手动驾驶"
	return RESULTS.get(event+"/"+str(task.id),task.title)

static func action_words(data: Dictionary,task: Dictionary) -> String:
	if Work.alarm_empty(data.five_day): return "楼下警报没电了。等门外安全后，带一节电池到警报器旁按左键。"
	if Work.alarm_replaced(data.five_day): return "回自己的卧室，按 Tab 打开监控，按 E 重启警报"
	if data.five_day.event=="D4-04" and task.id=="close":
		return Work.seal_action(data.five_day)
	if data.five_day.event=="D2-03":
		if task.id=="isolate" and Forecourt.attendant(data.five_day): return "回窗口等值班员关闸"
		if task.id=="rollcall": return Forecourt.inquiry(data.five_day,Forecourt.first_contact(data.five_day))
	if data.five_day.event=="D1-04" and task.id=="checkout":
		return "订两台摄像头和量好的侧窗玻璃" if data.five_day.branches.get("broken_window",false) else "订两台摄像头，一台照前门，一台照侧院"
	if (data.five_day.event=="D4-02" and task.id=="lure") or (data.five_day.event=="D4-04" and task.id in ["bot","handoff","outside","distance","signal"]):
		var device=data.get("spiderbot",{})
		if device.get("packed",false): return "到车库充电座放下机器狗"
		if not device.get("destroyed",false) and float(device.get("battery",100))<=0:
			return Work.robot_empty(data.five_day) if data.five_day.event=="D4-04" else "带电池靠近机器狗，按左键更换"
		var restart=Work.relay_recovery(data.five_day)
		if not restart.is_empty(): return restart
	if data.five_day.event=="D4-02":
		if task.id=="rest": return preload("res://scripts/campaign/house_priority.gd").bedtime(data.five_day)
		if task.id=="pickup" and data.five_day.world.get("preparation",{}).has("supplement"):
			return "到驿站补领摄像头 ×%d"%int(data.five_day.world.preparation.supplement)
		if task.id=="pickup" and Run.waiting(data.five_day) and not data.five_day.done.has("food"):
			return "到驿站领设备包和面包"
		if task.id=="pickup" and (not data.five_day.done.has("food") or not data.five_day.done.has("water")): return "到驿站领设备 · 可一起买口粮"
		if task.id=="lure":
			var s=data.five_day.get("world",{}).get("preparation",{})
			if s.get("escape_practiced",false) or s.has("turn_back"): return "把机器狗开回充电座"
			if s.get("lure_tested",false): return "回充，或沿北巷录制夜间路线"
			if not data.get("flags",{}).get("garage_front_open",false) and int(s.get("route_index",0))<2: return "遥控机器狗靠近卷帘，按 E 升起"
		if task.id=="board_bath" and data.get("flags",{}).get("bath_window_open",false): return "合上二楼卫生间外窗"
		if task.id=="board_latch" and data.get("flags",{}).get("garden_door_left_open",false): return "合上后门"
	if data.five_day.event=="D3-05" and task.id=="rest":
		var door=Work.waiting_latch(data.five_day)
		if not door.is_empty(): return Work.CLOSE[door]+"，再上楼休息"
	if data.five_day.event=="D3-05" and str(task.id).ends_with("_fit"):
		var frame=str(task.id).get_slice("_",0)
		var door=data.five_day.get("world",{}).get("reinforcement",{}).get("doors",{}).get(frame,{})
		var second=int(door.get("work",{}).get("stage",0))>0
		var flags=data.get("flags",{})
		match frame:
			"back": return "装好后门锁座护片" if flags.get("garden_door_left_open",false) else "打开后门，露出锁座"
			"shutter":
				if not flags.get("garage_front_open",false): return "升起卷帘门，露出两侧轨道"
				return "扣紧左侧轨道上的夹子" if second else "扣紧右侧轨道上的夹子"
			"front":
				if flags.get("home_door_open",false): return "关上前门，对齐固定件"
				return "拧紧前门左边的固定件" if second else "拧紧前门右边的固定件"
			"inner":
				if flags.get("hall_door_open",false): return "关上车库内门，对齐插销"
				return "把插销推到底" if second else "装上车库内门的插销座"
	if data.five_day.event=="D4-04" and task.id in Work.TRACES: return task.title
	if data.five_day.event=="D5-01" and task.id=="broadcast" and data.five_day.get("world",{}).get("broadcast",{}).get("finished",false):
		return "用电视或手机回放漏看的通告"
	if data.five_day.event=="D5-02" and task.id=="lock":
		return Survey.lock_hint(data.five_day.get("world",{}).get("underground",{}).get("locks",[]))
	return ACTION_WORDS.get(str(data.five_day.event)+"/"+str(task.id),task.title)

# The same real leaf can be shut during the repair or in an older save.
# Ask for a close only after the worker has actually left.
static func repair_passage(data: Dictionary) -> String:
	var f=data.get("five_day",{})
	if f.get("event","")!="D1-01": return ""
	var phase=f.get("world",{}).get("actors",{}).get("repair",{}).get("phase","")
	if phase not in ["entering","leaving"]: return ""
	var direction="进屋" if phase=="entering" else "出去"
	return ("让开门口，等周师傅" if data.get("flags",{}).get("home_door_open",false) else "打开前门，让周师傅")+direction

static func field_action(data: Dictionary,task: Dictionary,peer: int=0) -> String:
	if data.five_day.event=="D2-02" and task.id=="coat":
		return preload("res://scripts/campaign/drum_rhythm.gd").instruction(data,peer)
	if data.five_day.event=="D2-02" and task.id=="leave" and data.get("physical_items",{}).get("members",{}).size()>1:
		return "所有人从正门离开洗衣房"
	if data.five_day.event=="D3-06" and task.id in ["glass","bolt"]:
		var door="garden_door_left" if task.id=="glass" else "hall_door"
		if data.get("flags",{}).get(door+"_open",false):
			return "先合上后门，再封住玻璃缺口" if task.id=="glass" else "先合上车库内门，再换插销"
	if data.five_day.event=="D1-02" and task.id=="parcel": return "去驿站取 101 的包裹"
	if data.five_day.event=="D4-01" and task.id=="slit":
		return "留在屋里，等他们走远" if data.five_day.get("world",{}).get("group_visit",{}).get("slit",false) else "把侧窗帘拉严"
	if data.five_day.event=="D5-07":
		var care=data.five_day.world.get("medical_care",{})
		if task.id=="record" and peer>0 and care.has("recorder"):
			if int(care.recorder)!=peer: return "等队友填好伤情卡"
			return "拿好图示卡，对准急救台按住 E 填写"
		if task.id=="comfort":
			if not care.get("comfort_support",{}).is_empty(): return "别动，等坐稳"
			if int(data.five_day.injury.get("actor",0))!=peer: return "给伤者递水，或扶他坐稳"
		if task.id=="rest":
			if not care.get("lamp_fixed",false): return "睡前把手电架好"
			if float(care.get("light_seconds",0))<=0: return "给手电换电池"
			if care.get("rotation",{}).get("active",false): return "守到天亮"
	if task.id=="dispose" and bundle_lost(data.five_day): return "捡回地上包好的死鸡"
	if task.id=="store" and parcel_lost(data): return "包裹掉了。跟着标记走，按 E 捡起"
	if data.five_day.event=="D1-02" and task.id=="escape":
		var scene=data.five_day.get("world",{})
		var contact=scene.get("invitation",{})
		var caught=int(contact.get("grabbed",0))
		if caught>0:
			return "往门外挣，别被她拉进去" if peer==0 or peer==caught else "让开门口，给同伴留条退路"
		if contact.get("contact_phase","")=="approach" and int(contact.get("pending",0))>0:
			return "快退到门外"
		if scene.get("actors",{}).get("aunt",{}).get("chasing",false):
			return "回家关上前门，把她挡在屋外\n拐弯后用 Ctrl 蹲行"
		var holder=int(scene.get("cargo",{}).get("holder",0))
		if holder==0 or (peer>0 and holder!=peer): return "先回家，关好前门"
		return "带包裹回家，关好前门"
	if data.five_day.event=="D5-05" and task.id=="radio": return "核对蓝牌收音机的频道和报时"
	if data.five_day.event=="E-01" and task.id=="steps":
		var route=data.five_day.get("world",{}).get("evacuation",{}).get("route",{})
		if not route.get("gate_secured",false): return "带上工具箱过闸，等铁闸落锁"
	if data.five_day.event=="E-02":
		var trip=data.five_day.get("world",{}).get("evacuation",{})
		if task.id=="answer" and not trip.is_empty():
			var phase=preload("res://scripts/campaign/yellow_line_call.gd").phase(data.five_day,float(data.get("total_time",0)))
			match phase:
				"accepted","returned": return "用左边的电话回拨社区"
				"redial": return "等社区接听"
				"reply":
					if trip.has("sources") and EvacChecks.registered_here(trip)<trip.get("live",{}).size():
						var token=trip.live.get(str(peer),"")
						if not token.is_empty() and not trip.sources.callback.registry.get(token,false):
							return "去左边的电话补登记"
						return "等同伴到左边的电话补登记"
					return "接起左边的电话听社区回电"
		if task.id=="arrive":
			if not trip.get("waiting",[]).is_empty(): return "等已登车的同伴重连"
			if not trip.get("junction",{}).get("film",{}).is_empty(): return "全员已过闸，等待接应"
			if float(trip.get("ride_seconds",0))<preload("res://scripts/campaign/five_day_train_departure.gd").DURATION:
				if trip.get("card_return",{}).has("visit"): return "请伤员坐到林医生面前的座位"
				return "坐稳，收好伤情卡，等车停靠" if trip.get("card_return",{}).get("returned",false) else "坐稳，等伤情卡传回来"
	if data.five_day.event=="D1-01":
		var passage=repair_passage(data)
		if not passage.is_empty(): return passage
		match task.id:
			"admit": return "核对尾号，再给周师傅开门"
			"wifi_check": return "Tab 打开手机，检查住处的网络"
			"data_pack": return "开通临时流量，联系维修师傅"
			"repair_sms": return "给周师傅发报修短信"
			"pliers":
				var tool=data.five_day.get("world",{}).get("repair_tool",{})
				var opened=data.get("flags",{}).get("cabinets",{}).get("cabinet_housea_side",{}).get("open",false)
				if tool.get("mode","")=="repairing":
					return "周师傅正在换接头，保持柜门敞开" if opened else "打开弱电柜，让周师傅继续维修"
				if peer>0 and not preload("res://scripts/campaign/physical_items.gd").loose(data,peer,"repair_pliers").is_empty():
					return "先捡回你放下的电线钳"
				return "把背包里的电线钳递给周师傅" if opened else "打开弱电柜，给周师傅留出维修位置"
	return action_words(data,task)

static func primary(options: Array) -> Dictionary:
	for task in options:
		if task.required or task.has("group"): return task
	return options[0] if not options.is_empty() else {}

# An old checkpoint can already be committed with the 2.05 m leaf still
# descending. Use its actual replicated height, not the group flag alone.
static func platform_sealed(f: Dictionary) -> bool:
	var platform=f.get("world",{}).get("false_platform",{})
	return platform.get("group",false) and 2.05*(1.-float(platform.get("gate",0)))<=.025

# The hatch is where the host verifies that the route has stayed closed.
# A player choosing to wait should be directed to the receiver, not the
# handle whose primary input is to open it.
static func guide_station(f: Dictionary,task: Dictionary) -> String:
	if f.event=="D1-01" and task.get("id","")=="pliers" and f.get("world",{}).get("actors",{}).get("repair",{}).get("phase","")=="entering":
		return "home_door"
	if f.event=="D2-03":
		if task.get("id","")=="rollcall": return Forecourt.WITNESSES[Forecourt.first_contact(f)]
		if task.get("id","")=="isolate" and Forecourt.attendant(f): return "fuel_counter"
	if task.get("id","")=="dispose" and bundle_lost(f): return "chicken"
	if f.event=="D3-05" and task.get("id","")=="rest":
		var leaf=Work.waiting_latch(f)
		if not leaf.is_empty(): return Work.DOORS[leaf]
	# These stations identify the physical target of the live link, not
	# a safe place for the player to stand during the fourth night.
	if Work.alarm_empty(f): return "fixed_alarm"
	if f.event=="D4-04" and task.get("id","") in ["bot","handoff","outside","distance","signal"]: return "phone"
	# Stops have their own ticket and gate. Do not pin the empty platform
	# where the train stood at boarding.
	if f.event=="E-02" and task.get("id","")=="arrive": return ""
	if f.event=="D5-05":
		# A pin set before the bulletin must not keep leading the crew
		# towards the platform. The actual devices still allow replays.
		if platform_sealed(f) or (f.correction_published and task.get("id","")!=refuge_goal(f)): return ""
		if task.get("id","")=="wait": return "portable_radio"
	return str(task.get("station",""))

static func refuge_goal(f: Dictionary) -> String:
	if not f.done.has("wire"): return "wire"
	if f.branches.get("broadcast_choice","")=="descend":
		return "back" if f.done.has("inspect") or f.correction_published else "inspect"
	if f.correction_published: return "wait" if f.done.has("correction") else "correction"
	if f.branches.has("broadcast_choice"): return "radio"
	if not f.done.has("archive"): return "archive"
	if not f.done.has("radio"): return "radio"
	return "wait"

static func running_home(f: Dictionary) -> bool:
	return f.get("event","")=="D2-04" and f.done.has("light") and not f.done.has("escape")

static func instruction(data: Dictionary,options: Array,peer: int=0) -> String:
	return task_instruction(data,primary(options),peer)

static func task_instruction(data: Dictionary,task: Dictionary,peer: int) -> String:
	var f=data.five_day
	if f.event=="D2-03":
		var fuel=f.get("world",{}).get("fuel",{})
		match task.get("id",""):
			"cart":
				if int(fuel.get("cart_owner",0))==0: return "回黄把手后面，继续推到白框" if fuel.get("moved",false) else "去雨棚下找带黄把手的备用蓄电池"
				if int(fuel.cart_owner)!=peer and peer>0: return "让开白线，给同伴腾出车道"
			"empty":
				var road=fuel.get("road",{})
				if not road.is_empty():
					if road.called: return "有人在敲玻璃"
					return "走近公路上的黄出租" if road.wave<0 else "听……"
			"isolate":
				if int(fuel.get("inside",0))>0:
					return "沿车身从北侧小口出去" if peer==int(fuel.inside) else "等同伴从车旁的小口出来"
				if fuel.get("obstructed",false): return "闸下有人，先退到黄线外"
				if Forecourt.attendant(f): return "值班员在关闸，回窗口等他"
	if f.event=="D1-02" and f.done.has("parcel") and not f.branches.has("invitation") and not f.done.has("pressure") and not f.done.has("question"):
		var holder=int(f.get("world",{}).get("cargo",{}).get("holder",0))
		if holder==0: return "捡起 101 的包裹"
		if holder!=peer and peer>0: return "在回家路口接应同伴"
		return "抱着包裹走到回家路口"
	if f.event=="D1-02" and f.done.has("question") and not f.branches.has("invitation"):
		var waiting=f.get("world",{}).get("actors",{}).get("aunt",{}).get("phase","")
		if f.done.has("threshold"):
			var witness=int(f.get("world",{}).get("invitation",{}).get("observer",-1))
			if witness==0: return "回到 101 门外，重新看清茶杯"
			if 0<peer and witness>0 and witness!=peer: return "在 101 门外接应同伴"
			return "跨进去，还是往后退？"
		if waiting in ["invitation_wait","invitation_approach"] and data.get("flags",{}).get("npc_302_open",false):
			return ACTION_WORDS["D1-02/threshold"]
	if f.event=="D3-01" and f.done.has("donate") and not f.done.has("place"):
		var courier=f.get("world",{}).get("actors",{}).get("hospital_logistics",{})
		if courier.get("phase","")=="backing_off": return "等他退到台阶外"
		if courier.get("phase","")=="backed_off" and not data.get("flags",{}).get("home_door_open",false):
			return "打开前门，把帆布放进门外的绿箱子"
	if data.get("physical_items",{}).get("members",{}).size()>1:
		if f.event=="D1-05" and task.get("id","")=="store": return "带上手电，全员回屋，关好前门"
		if f.event=="D3-01" and task.get("id","")=="close": return "全员回屋，关好前门再让他取箱"
	if running_home(f):
		var actor=f.get("world",{}).get("actors",{}).get("alley_figure",{})
		if actor.get("phase","")=="pounding": return "别开门！"
		if actor.get("phase","") in ["wall","turn","rush"] and int(actor.get("target",0))==peer: return "等她靠近，转身跑回家！"
		if f.world.get("alley",{}).get("arrived",false):
			return "关上前门！" if data.get("flags",{}).get("home_door_open",false) else "留在屋里，别开门"
		return "别停，跑回家！"
	if f.event=="D5-05":
		var platform=f.get("world",{}).get("false_platform",{})
		if platform_sealed(f): return "栅栏落下了"
		for row in platform.get("danger",{}).values():
			if peer>0 and int(row.get("peer",0))==peer and row.phase!="caught" and (row.phase=="chase" or row.elapsed>.12): return "趁栅栏还开着，退回白线外！"
		match refuge_goal(f):
			"wire":
				if f.correction_published: return "到红牌喇叭旁补看有线通知\n再到蓝牌收音机核对新通告"
				return ACTION_WORDS["D5-05/wire"]
			"inspect": return "在白线外核对列车与批次\n也可以沿原路返回"
			"back":
				if float(f.get("world",{}).get("underground",{}).get("gates",{}).get("metro",0))>=.01: return "沿原路返回，最后一人过门后\n关好通往车站的铁门"
				return "沿梯道回到卫生间\n全员到齐后关好活地板"
			"archive": return "对准红牌喇叭按左键对照录音\n也可以在蓝牌处等通知"
			"radio": return "守在蓝牌收音机旁，等正式通告" if f.branches.has("broadcast_choice") else "对准蓝牌收音机，核对正式频道"
			"wait": return "让盖板保持锁紧" if f.done.has("correction") else DECISIONS.broadcast_choice
			"correction": return ACTION_WORDS["D5-05/correction"]
	if not task.is_empty():
		if task.required: return field_action(data,task,peer)
		if task.get("group","")=="visitors" and f.done.has("callback") and not f.done.has("camera"):
			if Porch.missed(f.world.get("group_visit",{})): return Porch.GAP
			return "按 Tab 查门前录像，或隔门答复"
		if task.has("group"): return DECISIONS.get(task.group,task.title)
		return action_words(data,task)
	return ""

static func field_title(data: Dictionary) -> String:
	var event=current(data)
	if event.get("id","")=="D2-03":
		var d=data.five_day.get("done",{})
		if d.has("cart") and not d.has("isolate"): return "谁在喊漏气"
	# The old chapter name is the clue. Earn it by actually connecting
	# the line; the other recording and pre-relay saves have no such ending.
	if event.get("id","")=="D3-02":
		match data.five_day.get("branches",{}).get("visit_line",""):
			Visit.HOME: return "多敲一下"
			Visit.ECHO: return "两通电话"
		return "老钱的照片"
	if event.get("id","")=="D4-04" and data.five_day.done.has("signal"):
		return "屋里还有谁" if data.five_day.done.has("close") else "赶在它们回来前"
	if event.get("id","")=="D5-03":
		# The sound plays when the breaker closes. Finished notebook
		# pages retain the repair branch, not the live task receipts.
		if data.five_day.get("done",{}).has("breaker") or data.five_day.get("branches",{}).get("bypass_restored",false): return "身后的脚步"
		return "卡住的铁门"
	const TITLES={
		"D1-01":"断线","D1-02":"101 的委托","D1-03":"门外的人","D1-04":"第二通电话","D1-05":"最后一支手电",
		"D2-01":"另一张面单","D2-02":"洗衣房","D2-03":"备用电源","D2-04":"后巷的三盏灯",
		"D3-01":"蓝布边","D3-03":"趁热吃","D3-04":"最后过门的人","D3-05":"四道门","D3-06":"车库异响",
		"D4-01":"三份证词","D4-02":"做足准备","D4-03":"枕边","D4-04":"楼下的警报",
		"D5-01":"紧急插播","D5-02":"蓝色文件夹","D5-04":"最后一间房",
		"D5-05":"浴室里的广播","D5-06":"脚下的敲门声","D5-07":"等天亮",
		"E-01":"清晨六点","E-02":"黄线那边"
	}
	return TITLES.get(event.get("id",""),event.get("title",""))

static func objective(data: Dictionary,peer: int=0) -> String:
	if not active(data): return ""
	var row=primary(available_rows(data))
	return task_instruction(data,resolve_task(data,row) if not row.is_empty() else {},peer)

static func minute(data: Dictionary) -> int:
	var base=int(current(data).get("minute",480))
	var f=data.get("five_day",{})
	# Cut to dusk as we leave the booth. Time must not jump two hours
	# while we watch the same pedestrian cross a single pane of glass.
	if f.get("event")=="D3-03" and f.get("done",{}).has("share"):
		return int(catalog()["D3-04"].minute)-(1 if f.done.has("pack") else 2)
	if f.get("event")!="D5-05": return base
	var ready=preload("res://scripts/campaign/five_day_broadcast_media.gd").matches(f.get("codes",{}))
	if float(f.get("wire_finished_at",-1))>=0:
		var delay=Film.correction_delay(f)
		return (8 if ready else 1428)+mini(3,int((float(f.elapsed)-float(f.wire_finished_at))/(delay*.5)))
	return 8 if ready else base

static func result(ok: bool,text: String,effects: Array=[]) -> Dictionary:
	return {"ok":ok,"text":text,"effects":effects}

static func guard(model,event_id: String,task_id: String,who: Dictionary) -> Dictionary:
	if not active(model.data): return result(false,"此处暂时无法操作。")
	var f=model.data.five_day
	if f.event!=event_id: return result(false,"目标已更新，请按当前目标操作。")
	var task=find_task(model.data,task_id)
	if not available(model.data,task): return result(false,"此操作已完成或前置条件尚未满足。")
	var phone_replay=event_id=="D4-01" and task_id=="camera" and who.get("station","")=="phone"
	var proof=event_id=="D2-03" and task_id=="rollcall" and who.get("station","") in ["fuel_clock","fuel_owner"]
	if event_id=="D2-03" and task_id=="empty": return result(false,"回头看三号位。")
	if event_id=="D2-03" and task_id=="isolate" and Forecourt.attendant(f): return result(false,"值班员正在关闸。")
	if int(who.get("id",0))<=0 or (who.get("station","")!=task.station and not phone_replay and not proof): return result(false,"请到操作位置。")
	var online=who.get("online",[int(who.id)])
	if int(who.id) not in online: return result(false,"操作者已经离线。")
	if event_id=="D5-07" and task_id=="record":
		var patient=str(f.injury.get("token",""))
		var self_care=patient==who.get("token","") if not patient.is_empty() and not str(who.get("token","")).is_empty() else int(f.injury.get("actor",0))==int(who.id)
		if online.size()>1 and self_care: return result(false,"稳住手臂，伤情卡由队友填写。")
	return result(true,"")

# These jobs preserve work at the fixture, not a permanent claim by a peer.
# Moving props, helper teams and patient work have their own handoff rules.
static func shared_work(event_id: String,task_id: String) -> bool:
	if event_id=="D3-02": return task_id in ["surface","supplies","record"]
	return event_id+"/"+task_id in ["D1-03/board","D2-01/glass","D2-02/latch","D2-03/charge","D3-06/wrap","D3-06/glass","D3-06/bolt"]

# A saved partial job still names its last operator. Only a live claim
# occupies that hand. Other jobs retain their own custody rules.
static func hands_busy(f: Dictionary,id: int) -> bool:
	var holds=f.get("holds",{})
	for task in holds:
		var job=holds[task]
		if int(job.get("actor",0))!=id: continue
		if job.get("released",false) and shared_work(f.event,task): continue
		if f.event=="D3-04" and task in ["track","close","lock"] and not job.get("working",true): continue
		return true
	return false

static func start_hold(model,event_id: String,task_id: String,who: Dictionary) -> Dictionary:
	var checked=guard(model,event_id,task_id,who)
	if not checked.ok: return checked
	var task=find_task(model.data,task_id)
	if task.get("mode","interact")=="interact": return result(false,"此处不需要持续操作。")
	var holds=model.data.five_day.holds
	if shared_work(event_id,task_id) and holds.get(task_id,{}).get("released",false):
		holds[task_id].actor=int(who.id)
		holds[task_id].released=false
	# Bandage work stays on the patient and ink on the card. A caregiver can resume
	# with their new peer, or another online caregiver can take over safely.
	if event_id=="D5-07" and task_id in ["dress","record"] and holds.has(task_id):
		var hold=holds[task_id]; var token=str(who.get("token",""))
		if hold.get("released",false) or int(hold.actor) not in who.get("online",[]) or (not token.is_empty() and hold.get("token","!")==token): hold.actor=int(who.id)
	if holds.has(task_id) and int(holds[task_id].actor)!=int(who.id): return result(false,"同伴正在操作这个位置。")
	if not holds.has(task_id): holds[task_id]={"actor":int(who.id),"progress":0.0,"station":str(task.station)}
	if SkillCheck.retired(event_id,task_id): holds[task_id].erase("skill_check")
	if event_id=="D5-07" and task_id in ["dress","record"]:
		# Older saves may carry the retired needle; keep their bedside progress.
		holds[task_id].erase("skill_check")
		holds[task_id]["released"]=false
		if str(who.get("token","")).length()==64: holds[task_id]["token"]=str(who.token)
	if SkillCheck.selected(event_id,task_id): SkillCheck.ensure(holds[task_id],str(who.get("token","")))
	return result(true,"保持操作，可随时中断。")

static func hold_tick(model,delta: float,validated_inputs: Dictionary):
	# Inputs are reconstructed by the server from live reach and input state.
	# Neither a client duration nor a UI callback can fill this progress.
	if not active(model.data) or model.data.five_day.failed: return
	var f=model.data.five_day
	for key in f.holds.keys():
		var hold=f.holds[key]; var who=validated_inputs.get(int(hold.actor),{})
		if SkillCheck.retired(str(f.event),str(key)): hold.erase("skill_check")
		if hold.get("released",false): continue
		var engaged=who.get("task","")==key and who.get("station","")==hold.station and who.get("held",false)
		# Taking a hand off a rod keeps the work, not a suspended rod
		# or a frozen operator. Observers use the same validated signal.
		if f.event=="D5-06" and key in ["bar","pin"]: hold.engaged=engaged
		if not engaged:
			if shared_work(f.event,key) or (f.event=="D5-07" and key=="record"): hold.released=true
			continue
		var task=find_task(model.data,key)
		if not available(model.data,task): f.holds.erase(key); continue
		var seconds=float(task.get("seconds",1)); var dt=clampf(delta,0,.25)
		var limit=seconds
		if SkillCheck.selected(str(f.event),str(key)):
			SkillCheck.ensure(hold,str(who.get("token","")))
			if not SkillCheck.advance(hold,seconds,dt): continue
			if not SkillCheck.complete(hold): limit=seconds*SkillCheck.TRIGGER
		if f.event=="D3-04" and who.has("travel_ratio"):
			# Server-side camp.inputs measures the actual cart, aperture and
			# side hinge. No duration or displacement comes from the player.
			hold.progress=seconds*clampf(float(who.travel_ratio),0.,1.)
		else: hold.progress=minf(limit,float(hold.progress)+dt)

static func slit_departure_proven(data: Dictionary,event_id: String,task_id: String) -> bool:
	if event_id!="D4-01" or task_id!="slit": return false
	var world=data.get("five_day",{}).get("world",{})
	if not world.get("group_visit",{}).get("slit",false): return false
	var actors=world.get("actors",{})
	var visitors=actors.keys().filter(func(key): return str(key).begins_with("group_"))
	return visitors.size()==3 and visitors.all(func(key): return actors[key].get("phase","")=="left")

static func act(model,event_id: String,task_id: String,who: Dictionary) -> Dictionary:
	if task_id=="watch": return result(false,"要看实时画面，等同伴一起确认。")
	var checked=guard(model,event_id,task_id,who)
	if not checked.ok: return checked
	var f=model.data.five_day; var task=find_task(model.data,task_id)
	if event_id=="D4-02" and task_id in ["food","water"] and Run.quote(model.data,task_id,who.get("online",[1]).size(),int(model.data.funds)).goods.is_empty():
		return result(false,"存货已够，不必再买。")
	var slit_proven=slit_departure_proven(model.data,event_id,task_id)
	if event_id=="D4-01" and task_id=="slit" and not slit_proven: return result(false,"先合上观察缝，等三名来人沿来路离开。")
	# A physically sealed slit plus all three real departures is durable world
	# proof. It survives key release, loading and the original closer leaving.
	if task.get("mode","interact")!="interact" and not slit_proven:
		var hold=f.holds.get(task_id,{})
		if int(hold.get("actor",0))!=int(who.id) or float(hold.get("progress",0))<float(task.seconds): return result(false,"操作尚未完成。")
		if SkillCheck.selected(event_id,task_id) and not SkillCheck.complete(hold): return result(false,"先完成操作中的空格检定。")
	var specific=special_guard(model,event_id,task_id,who)
	if not specific.ok: return specific
	return _apply_task(model,event_id,task,who)

# A phone tap cannot file this task. Its only source is the host's
# simultaneous, still-live set of answers, never the replicated snapshot.
static func settle_watch(model) -> bool:
	var link=model.watch_link
	var f=model.data.five_day
	if link.get("phase","")!="sealed" or link.event!=f.event: return false
	var task=find_task(model.data,"watch")
	if not available(model.data,task): return false
	var seats=model.data.housing
	if link.posts.size()!=seats.size() or link.live.size()!=seats.size() or link.answers.size()!=seats.size(): return false
	for peer in seats:
		if not link.posts.has(peer) or peer not in link.live or not link.answers.has(peer): return false
	var prep=f.world.preparation
	if not prep.has("watch"): prep.watch={}
	prep.watch[f.event]=seats.size()
	_apply_task(model,f.event,task,{"id":0,"station":task.station})
	return true

# The spring catches the first time the fitted leaf comes fully home.
# Keep both historical milestones (including saves between them) but write
# them together, without inventing a player hold or requiring the fitter online.
static func settle_latch(model,key: String) -> bool:
	if not active(model.data): return false
	var f=model.data.five_day
	if f.event!="D3-05" or f.failed or f.done.has(key) or not f.done.has(key+"_fit"): return false
	var door=f.world.get("reinforcement",{}).get("doors",{}).get(key,{})
	if not door.get("fitted",false) or door.get("phase","")!="seated": return false
	var test=find_task(model.data,key+"_test")
	if not f.done.has(key+"_test"):
		if not available(model.data,test): return false
		_apply_task(model,"D3-05",test,{"id":0,"station":test.station})
	var latch=find_task(model.data,key)
	if not available(model.data,latch): return false
	_apply_task(model,"D3-05",latch,{"id":0,"station":latch.station})
	door.tested=true; door.locked=true; door.phase="tested"; door.erase("seating")
	return true

# This is a world outcome. A station action, sight packet or held input
# must never skip the return, including during reconnect.
static func settle_road(model) -> Dictionary:
	if not active(model.data): return {}
	var f=model.data.five_day
	if f.event!="D2-03": return {}
	var fuel=f.world.get("fuel",{})
	var road=fuel.get("road",{})
	if not road.get("called",false) or road.wave<0 or f.event_seconds-road.wave<Forecourt.AWAKE: return {}
	var task=find_task(model.data,"empty")
	if not available(model.data,task): return {}
	fuel.erase("road")
	return _apply_task(model,"D2-03",task,{"id":0,"station":"fuel_bay"})

# The community callback authorizes the station, not the train itself.
# Keep the independent terminal record and both old save milestones.
static func settle_station_signal(model) -> bool:
	if not active(model.data): return false
	var f=model.data.five_day
	if f.event!="E-02" or not f.done.has("answer") or f.done.has("terminal"): return false
	var task=find_task(model.data,"terminal")
	if not available(model.data,task): return false
	if not EvacChecks.mismatch("terminal",f.world.evacuation,f,[]).is_empty(): return false
	_apply_task(model,"E-02",task,{"id":0,"station":task.station})
	return true

# The driver showed his copy at the shop. The attendant closes the shutter
# himself. Never synthesize a player hold, require the witness to stay online,
# or pay the optional manual-work bounty for a motor started at the window.
static func settle_forecourt(model) -> Dictionary:
	if not active(model.data): return {}
	var f=model.data.five_day
	if not Forecourt.attendant(f) or f.done.has("isolate"): return {}
	var state=f.world.fuel
	if float(state.get("gate",0.))<1. or state.get("obstructed",false) or int(state.get("inside",0))!=0: return {}
	var task=find_task(model.data,"isolate")
	if not available(model.data,task): return {}
	return _apply_task(model,"D2-03",task,{"id":0,"station":"fuel_counter"})

# The host may settle the existing report from saved, on-site team evidence
# without pretending a connected player is standing at the frame again.
static func settle_rear_photo(model) -> Dictionary:
	if not active(model.data): return {}
	var f=model.data.five_day
	if f.event!="D3-05" or f.world.get("reinforcement",{}).get("rear_photo_pending",false)!=true: return {}
	var task=find_task(model.data,"weakness")
	if not available(model.data,task): return {}
	return _apply_task(model,"D3-05",task,{"id":0,"station":task.station})

# Label the action for teammates who didn't see the interaction. In
# particular a tick confirms a question was asked, not a caller's identity.
const TASK_LABELS={
	"D1-01/wifi_check":"检查住宅网络","D1-01/data_pack":"开通报修流量","D1-01/repair_sms":"联系周师傅报修",
}
const UNSAFE_CHOICES=["D1-02/enter","D1-02/accuse","D1-02/speaker","D1-03/open","D2-01/open","D4-01/open","D5-05/cross"]

# One-off bounties ride on existing discoveries and dangerous encounters.
const BOUNTIES={
	"D1-02/private_call":["回拨张阿姨的原号码",180],
	"D2-02/leave":["协助封住洗衣房员工间",340],
	"D2-03/isolate":["帮站里关上补胎位的闸",600],
	"D3-03/window":["目击披萨店外的人群异动",240],
	"D3-05/release":["锁罩照片稿酬",460],
	"D4-02/lure":["远程诱离测试",780]
}

static func reward_terms(key: String) -> Array:
	return ["协助修复住宅网络",20] if key=="D1-01/network" else BOUNTIES.get(key,[])

# The player who can confirm a world outcome may be the first resident
# in the roster. The operator who ran the siren earned this bounty, even
# if another resident parked the robot or the original peer disconnected.
static func task_wallet(data: Dictionary,event: String,task: String,witness: String) -> String:
	if event=="D4-02" and task=="lure":
		return data.five_day.world.get("preparation",{}).get("siren_pilot",witness)
	return witness

static func _apply_task(model,event_id: String,task: Dictionary,who: Dictionary) -> Dictionary:
	var f=model.data.five_day; var task_id=str(task.id)
	f.done[task_id]=true
	if task.has("group"): f.branches[task.group]=task_id
	f.holds.erase(task_id)
	var effects=apply_effects(model,event_id,task_id,who)
	var outcome=task_receipt(event_id,task,f)
	var message=outcome
	var actor=int(who.id)
	if event_id=="D4-02" and task_id=="lure":
		var drill=f.world.get("preparation",{})
		if drill.has("siren_pilot"):
			var pilot=model.connected_members.find_key(drill.siren_pilot)
			actor=int(pilot) if pilot!=null else 0
			drill.erase("siren_pilot")
	var path=event_id+"/"+task_id
	var bounty=BOUNTIES.get(path,[])
	if not bounty.is_empty() and not f.failed and int(who.id)>0 and not model.wallet_actor.is_empty():
		if model.issue_story_reward(path):
			message+="  ·  "+bounty[0]+" +¥"+str(bounty[1])
		elif model.data.story_rewards[path]=="paid":
			message+="  ·  悬赏已结清"
		else:
			message+="  ·  悬赏 ¥%d 待补发，原收款人腾出钱包额度后再操作。"%bounty[1]
	if event_id=="D4-02" and task_id in ["food","water"]:
		message=f.counter_sale.text
	model.record_activity(field_title(model.data),message,actor,str(who.station) if event_id=="D2-03" and task_id=="rollcall" else str(task.station))
	var finished=not f.failed and complete(model.data)
	if finished:
		var next=advance_event(model)
		effects.append("event:"+next)
	# Commit, not the HUD snapshot, is the common edge for phone, physical
	# and automatic tasks. An unsafe choice starts a chase, not a success.
	# Send the actual outcome before a new beat can replace its context.
	# The ringing handset, moving pool of light and door are the feedback.
	# Keep the activity log without broadcasting each half of one gesture.
	var station=event_id=="E-02" and task_id in STATION_GESTURES
	if not station and not f.failed and path not in UNSAFE_CHOICES:
		model.task_completed.emit(TASK_LABELS.get(path,message if bounty.is_empty() else outcome),actor)
	return result(true,message,effects)

static func advance_event(model) -> String:
	var f=model.data.five_day
	var next=str(current(model.data).next)
	f.history.append(f.event)
	if next=="intake":
		# The staged bathroom reserve travels with the manifest, retaining all
		# unspent quantities and gear for reception custody and later reclaim.
		var reserve=f.get("world",{}).get("reserve",{})
		for key in reserve.get("goods",{}):
			model.data.supplies[key]=int(model.data.supplies.get(key,0))+int(reserve.goods[key]); reserve.goods[key]=0
		model.data.custody=model.data.supplies.duplicate(true)
		model.data.flags.custody_receipt=true
		model.transition("intake")
	else: enter(model,next)
	return next

static func first_order_total(data: Dictionary) -> int:
	return 2*preload("res://scripts/campaign/item_catalog.gd").DEFINITIONS.camera.price+(180 if data.five_day.branches.get("broken_window",false) else 0)

# Coverage is a direct payment to these two vendors, never a grant to a
# wallet. The personal wallet adapter trades whole yuan and keeps the fen.
static func night_quote(data: Dictionary,task: String,balance: int) -> Dictionary:
	var f=data.five_day
	var lamp=task=="flashlight"
	var total=preload("res://scripts/campaign/item_catalog.gd").DEFINITIONS.flashlight.price if lamp else first_order_total(data)
	var due=clampi(balance,0,total)
	# A callback predating the incident numbers still has the original
	# household repair number. Never mint a new number while drawing a page.
	var incident=str(f.get("world",{}).get("community_call",{}).get("incident",""))
	if incident.is_empty(): incident="WX-"+str(f.codes.repair)
	var claim=""
	if due<total and not lamp: claim="%s:%d:%d"%[incident,total,due]
	return {"total":total,"due":due,"cover":total-due,"ref":incident,"claim":claim}

static func pay_night_vendor(data: Dictionary,task: String):
	var quote=night_quote(data,task,int(data.funds))
	var title="便利店 · 手电筒" if task=="flashlight" else "槐荫驿站 · 住宅防护"
	if quote.cover>0: title+="（社区补 ¥%d）"%quote.cover
	data.funds-=quote.due
	Accounts.record_yuan(data,-quote.due,title)

static func special_guard(model,event_id: String,task_id: String,who: Dictionary) -> Dictionary:
	var f=model.data.five_day
	if task_id=="seventh" and not Rite.all_home(model.data,who.get("online",[])):
		return result(false,"还有人没从门里回来。")
	var all_here=["D1-05/rest","D2-04/rest","D3-03/gather","D3-04/lock","D3-05/rest","D3-06/chicken","D3-06/rest","D4-02/rest","D4-04/rest","D5-04/gather","D5-05/back","D5-07/rest","E-02/medical","E-02/board"]
	var key=event_id+"/"+task_id
	if key=="D3-02/visit_line" and not Visit.patchable(model.data,who):
		return result(false,"两条线都听完，再替老钱接。")
	if key=="D2-03/rollcall":
		if who.station=="fuel_owner":
			if not f.get("world",{}).has("fuel") or who.get("claim","")!=Forecourt.PLATE: return result(false,"看清司机递来的取车联。")
		elif who.station=="fuel_clock":
			if not Forecourt.counted(f): return result(false,"两个人的签退栏都要看。")
		elif who.get("extension","")!=Forecourt.crew(f):
			return result(false,"派工单上有补胎师傅的内线。")
	if key=="D1-04/checkout":
		var quote=night_quote(model.data,task_id,int(model.data.funds))
		if who.get("counterfoil","")!=quote.claim:
			return result(false,"先在社区受理联上盖章，再确认自付金额。" if quote.cover>0 else "余额已变化，请重新核对订单。")
	if key=="D1-05/flashlight" and not owns_flashlight(model.data,who) and int(model.data.funds)<39:
		var order=f.get("order",{})
		if order.get("status","")!="paid" or order.get("number","")!=f.codes.order:
			return result(false,"先核对驿站的防护订单。")
	if key in all_here and not who.get("all_here",false): return result(false,"还有同伴未到达安全集合位置。")
	if key=="D5-05/cross" and not who.get("all_here",false): return result(false,"身后栅栏即将落下。可以立即退回；独自深入需由全队确认重试。",["local_danger"])
	if key=="D5-05/correction" and (f.branches.get("broadcast_choice")=="descend" or f.get("world",{}).get("false_platform",{}).get("opened",false)):
		return result(false,"新通告已收到。等全员退回卫生间，扣好活地板。")
	if key=="D5-06/bar" and not who.get("pressure_held",false): return result(false,"先压稳盖板，单人可踩住止挡再取横杆。")
	if key=="D5-06/release" and int(who.id)!=int(f.injury.get("actor",0)) and not who.get("assisting",false): return result(false,"靠近伤者肩侧才能协助挣脱。")
	if event_id=="E-02" and f.world.get("evacuation",{}).has("junction"):
		var trip=f.world.evacuation
		var line=preload("res://scripts/campaign/night_junction.gd")
		if task_id=="train" and (trip.junction.delay>0. or line.train(trip.junction)!=line.SAFE): return result(false,"接应车还没停稳。")
		if task_id=="board" and not trip.junction.people.is_empty(): return result(false,"等队员回站台。")
		if task_id=="arrive" and not line.projected(trip.junction,trip.manifest): return result(false,"等全员通过接应闸。")
	if key=="E-02/board" and not f.items.get("medical_record",false): return result(false,"先将伤情记录交给医务人员。")
	return result(true,"")

static func complete(data: Dictionary) -> bool:
	var f=data.five_day; var event=current(data)
	for group in event.groups:
		if not f.branches.has(group): return false
	for task in event.tasks:
		if task.required and applicable(data,task) and (task.id=="watch" or not f.done.has(task.id)): return false
	return true

static func publish_story_sms(model,message_id: String,sender: String,body: String):
	if not active(model.data): return
	var f=model.data.five_day; var messages=f.get("messages",[])
	for item in messages:
		if item.get("message_id","")==message_id: return
	var at=minute(model.data)
	# Capture once; sorted keys and integers survive save normalization/hash.
	messages.append({"day":int(model.data.day),"from":sender,"message_id":message_id,"published_at_ms":int(roundf(maxf(0,float(model.data.total_time))*1000)),"text":body,"time":"%02d:%02d"%[at/60,at%60]})
	f["messages"]=messages

static func event_day(event: Dictionary,codes: Dictionary) -> int:
	return 6 if event.id=="D5-05" and load("res://scripts/campaign/five_day_broadcast_media.gd").matches(codes) else int(event.day)

static func enter(model,event_id: String):
	var f=model.data.five_day; var event=catalog()[event_id]
	f.get("world",{}).erase("seventh")
	f.event=event_id; f.done={}; f.holds={}; f.event_seconds=0.0; f.gate_remaining=-1.0
	model.data.day=event_day(event,f.codes); model.data.clock=0.0
	# Only event-specific choice names are cleared; durable damage survives days.
	for group in event.groups: f.branches.erase(group)
	if event_id=="D5-05" and model.data.day==6:
		f.correction_delay=Film.COMPACT_CORRECTION_DELAY
	if event_id=="D5-06":
		f.pressure=0.0; f.grace=5.0+(Tape.EXTRA_SECONDS if Tape.rescued(f) else 0.0)
	if event_id=="D1-05": model.data.home_tasks.evening_blackout=true; model.data.home_tasks.blackout_at=model.data.total_time
	match event_id:
		"D1-02":
			# Append to the original exchange with Zhou. These are the three
			# sender stamps, not the time the messages arrived on this handset.
			var inbox: Array=f.get("messages",[])
			var sender="张阿姨 · 通讯录"
			if not inbox.any(func(note): return note.get("from","")==sender):
				inbox.append_array([
					{"from":sender,"day":1,"time":"11:00","text":"在家吗？帮阿姨拿个快递好不好，我还在城西这边照顾人，今天回不去了"},
					{"from":sender,"day":1,"time":"11:01","text":"取件码 "+f.codes.parcel},
					{"from":sender,"day":1,"time":"11:02","text":"先放你家啊，别搁我门口。谢谢啦"}
				])
				f.messages=inbox
		"D1-05":
			if "D1-04" in f.history: publish_story_sms(model,"D1-05/zhou_blackout","周师傅 · 通讯录","别摸电闸，咱这一排都黑了。\n北门外，许店长那儿还亮着灯。\n趁没打烊，去备支手电吧。")
			publish_story_sms(model,"D1-05/watch_light","社区值守","自愿巡线 · 北门到便利店\n在商店「社区用车」订平衡车。\n取车：101 车库的无线充电位。\n在便利店前停稳，凭回执领巡线费。")
		"D2-02":
			if "D2-01" in f.history: publish_story_sms(model,"D2-02/laundry","社区值守","洗衣房缺人，能帮忙洗件外套吗？\n还有块干净帆布，想请你先收着。\n医院也在找布。肯捐的话，先看领条。")
		"D2-03":
			if "D2-02" in f.history: publish_story_sms(model,"D2-03/community_power_forecast","社区值守","西门外的加油站留了台备用电源。\n今晚可能停电。先充好手机，备个充电宝。\n到窗口找店长，捎上老周的修灯工具。\n电源拿回家先充满，监控和充电座都靠它。")
			publish_story_sms(model,"D2-03/watch_power","社区值守","自愿巡线 · 西门到加油站\n商店「社区用车」可订双座摩托。\n在加油站外场的蓝色 P 位停稳，\n凭回执领巡线费。")
		"D3-05":
			if "D3-04" in f.history: publish_story_sms(model,"D3-05/community_tomorrow_local_stock","社区值守","东门今晚不开了。守好自家的门。\n明早驿站能留货。等我们确认哪条路能走，再出门。")
		"D5-02":
			if "D5-01" in f.history: publish_story_sms(model,"D5-02/community_blue_folder","社区值守","你家地板下有条路通地铁站。\n图纸在车库红柜最底下。\n先试试卫生间活板门的锁扣。\n等接应通知再去车站。")
	close_other_exits(model.data)
	model._checkpoint()

static func apply_effects(model,event_id: String,task_id: String,who: Dictionary) -> Array:
	var f=model.data.five_day; var items=f.items; var effects=[]; var key=event_id+"/"+task_id
	match key:
		"D1-01/callback":
			var site={"five_hall_set":"玄关座机","five_bed_set":"床头分机"}.get(who.get("extension",""),"")
			var label="物业登记号码回拨" if site.is_empty() else site+" · 总机 07"
			evidence(model,"repair_callback",label,"维修单尾号 "+f.codes.repair+"，周师傅今天上门查宽带。")
		"D1-01/network":
			f.branches.network_repaired=true
			if model.wallet_actor.is_empty():
				var terms=reward_terms(key)
				model.data.funds+=terms[1]
				Accounts.record_yuan(model.data,terms[1],terms[0])
			else: model.issue_story_reward(key)
		"D1-01/pliers": f.branches.network_repaired=true
		"D1-02/sms":
			evidence(model,"aunt_sms","通讯录：张阿姨 · 三条带时间戳短信","我在城西，今天回不去。取件码 "+f.codes.parcel+"。先放你家，别放101门口。")
		"D1-02/parcel": items.parcel=true
		# The optional inspection can precede several different choices.
		# A later journal entry must not infer what we saw from how we left.
		"D1-02/threshold": f.branches.saw_cup=true
		"D2-01/label": f.branches.saw_food_label=true
		"D1-02/private_call": evidence(model,"aunt_callback","拨打原通讯录号码","张阿姨在城西，今天回不来。她让你先把包裹放在自己家。")
		"D1-02/accuse","D1-02/speaker","D1-02/enter": f.branches.aunt_exposed=true; effects.append("pursuit:aunt")
		"D1-02/store": items.parcel_stored=true
		"D1-03/refuse": f.branches.broken_window=true; effects.append("door_hits_then_window_break")
		"D1-03/open","D4-01/open": effects.append("pursuit:intrusion")
		"D2-01/open": effects.append("contact:receipt")
		"D1-03/measure": f.branches.window_measured=true
		"D1-04/callback": evidence(model,"community_callback","原登记社区号码","受理号 "+str(f.world.get("community_call",{}).get("incident",""))+"。城西有张阿姨登记，值班员刚刚通话确认其未返回。")
		"D1-04/checkout":
			f["order"]={"number":f.codes.order,"camera":2,"glass":f.branches.get("broken_window",false),"due_day":2,"delivery":"door","status":"paid"}
			pay_night_vendor(model.data,task_id)
		"D1-05/flashlight":
			if not owns_flashlight(model.data,who):
				model.data.supplies["flashlight"]=int(model.data.supplies.get("flashlight",0))+1
				pay_night_vendor(model.data,task_id)
				model.settle_wallet(true)
		"D1-05/paper_map": items.paper_map=true
		"D2-01/station": evidence(model,"courier_station","原登记快递站号码","送件员刚从站点出发，灰纸箱，尾号 "+f.codes.order+"，与首单订单一致。")
		"D2-01/receive": f.order.status="received"; model.data.supplies.camera+=2
		"D2-01/entry_camera","D2-01/side_camera":
			var channel="entry" if task_id=="entry_camera" else "backyard"
			model.spend("camera"); model.data.cameras[channel]={"battery":120.0,"online":true,"installed_at":model.data.total_time}
			model.data.flags.terminal_unlocked=true
		"D2-01/glass": f.branches.glass_repaired=true
		"D2-02/voice":
			evidence(model,"drum_echo","04 号机 · 员工间","「帆布我等机器停了再取。」我刚说过的话，门里一个字也没漏。")
		"D2-02/leave": items.cloth=true
		"D2-03/manager":
			publish_story_sms(model,"D2-03/check_crew","社区值守","先别进车道。\n窗口旁边喝茶的那位就是司机。\n问问他，刚才是谁在喊。")
		"D2-03/rollcall":
			if who.station=="fuel_owner":
				f.world.fuel["claim_at"]=float(model.data.total_time)
				evidence(model,"crew_return","加油站 · 司机的取车联",Forecourt.PLATE+" · 左前胎扎钉\n13:40　拆下外送。\n司机说他一点喊过一回，之后一直在喝茶。\n我抬头看了眼钟。两点了。")
				publish_story_sms(model,"D2-03/crew_return","社区值守","值班员来关闸，你在窗口等就行。\n闸一关，他就把电源递给你。")
			else:
				var cards=who.station=="fuel_clock"
				var proof="17 号和 24 号工卡都盖了签退章。" if cards else "补胎铺内线 "+Forecourt.crew(f)+"，回执上有两个人的工号。"
				evidence(model,"crew_return","加油站 · 01 岛工卡" if cards else "加油站 · 02 岛回执",proof+"\n13:40　两位师傅带着黄车的前胎离站。")
				publish_story_sms(model,"D2-03/crew_return","社区值守","两位师傅都在补胎铺。\n司机说，他一点钟喊过那句话。\n麻烦你从外面拉上三号闸，别让人钻进去。")
		"D2-03/power": items.portable_power=true; items.tester=true; items.strap=true; items.wedge=true
		"D2-03/charge": f.branches.backup_charged=true
		"D2-04/light": effects.append("pursuit:alley")
		"D2-04/seventh": evidence(model,"red_cord","楼梯转角 · 喜门","她先低头。我学着她的样子，弯腰回了一礼。再抬头，她已经站在面前了。手腕上多了一根红绸。")
		"D3-06/seventh": evidence(model,"hot_rice","第七席 · 白门","两碗饭，一碗还是热的。把筷子横放回去，我才看清第七席的席签。没写名字，只写了「当值人」。")
		"D4-04/seventh":
			var bow="和我在喜门回的那一礼，一模一样。" if model.has_fact("five_red_cord") else ""
			evidence(model,"cut_shadow","灯影戏 · 戏门","我走开以后，影子还在幕上行礼。"+bow+"剪断红线，它才肯走。")
		"D3-01/hospital": evidence(model,"hospital_callback","医院总机转护士站","林护士认得 H03-17。来人早上搬过伤员，白衣服还没换。她说，只收干净帆布，放在门外就行。")
		"D3-01/place": items.cloth=false
		"D3-01/close","D3-01/decline":
			var cloth="后勤说看见蓝布边了，谢谢。" if task_id=="close" else "帆布你留着，不碍事。"
			publish_story_sms(model,"D3-01/transfer","林护士",cloth+"\n医院门口那车东西，麻烦你推到大厅右边的收货处。\n有位大叔坐着轮椅，手里攥着张老照片。\n见了叫他一声老钱，别让他一个人等。")
		"D3-02/label":
			evidence(model,"find_guilan","收货处 · 签收牌边的便条","H03-17　已签收\n林护士在边上写了几个字：「06 床，找桂兰。」\n轮椅上的人还捏着那张照片。")
		"D3-02/extension":
			publish_story_sms(model,"D3-02/window","林护士","老钱听完信，想起一张照片。\n桂兰来建档那天，特意留给他的。\n去二楼 204 窗口瞧瞧，照片底下还压着张纸。")
		"D3-02/visit_note":
			publish_story_sms(model,"D3-02/phone","林护士","两通电话，都说自己是桂兰。\n三楼红椅子旁有部电话。\n替老钱听听，哪头是她？")
			evidence(model,"factory_window","204 · 家属留言单 006",Visit.MESSAGE)
		"D3-02/visit_line":
			f.branches.visit_line=Visit.HOME if int(who.circuit)==Visit.original(f) else Visit.ECHO
			evidence(model,"visit_line","三楼病房电话 · 06 床",Visit.receipt(f))
		"D3-02/kit": items.medical_kit=true; items.medical_card=true; items.nurse_channel=true
		"D3-03/share": effects.append("meal:all")
		"D3-03/pack":
			# Keep the covers from dinner if somebody reconnects at the till.
			# The uninvited place is on the receipt, never in the inventory.
			var portions=int(f.world.get("pizza",{}).get("covers",who.get("online",[1]).size()))
			model.data.supplies["pizza"]=int(model.data.supplies.get("pizza",0))+clampi(portions,1,8)
		"D3-04/arrive": f.gate_remaining=45.0
		"D3-04/lock": f.branches.compound_locked=true; f.gate_remaining=-1.0
		"D3-05/materials": items.repair_stock=4
		"D3-05/front_fit","D3-05/back_fit","D3-05/shutter_fit","D3-05/inner_fit":
			# The jig checks alignment on the same validated stroke. A
			# previously inspected frame never asks for a second survey.
			f.done[task_id.trim_suffix("_fit")+"_check"]=true
		"D3-05/front","D3-05/back","D3-05/shutter","D3-05/inner":
			if not f.has("doors"): f.doors={}
			f.doors[task_id]={"reinforced":true,"damage":"none"}; items.repair_stock-=1
		"D3-06/breach": f.doors.back.damage="glass"; f.doors.shutter.damage="release"
		"D3-06/wrap": items.contaminated_parcel=true # Never insert into edible inventory.
		"D3-06/dispose": items.contaminated_parcel=false; f.branches.chicken_disposed=true
		"D3-06/shutter": f.doors.shutter.damage="none"
		"D3-06/glass": f.doors.back.damage="temporary_board"
		"D3-06/bolt": f.doors.inner.damage="none"
		"D4-01/callback": evidence(model,"group_callback","社区回拨录音","「我是社区……」\n听筒里只剩电流声。没听清答复。")
		"D4-01/camera": evidence(model,"group_camera","门前摄像头录像","路上，三个人的脖子同时拉长，手垂到了地上。\n走到我家门前，三个人又都好好的。")
		"D4-02/route":
			Run.refresh(model.data,who.get("online",[1]).size())
			if not Visit.result(f).is_empty(): publish_story_sms(model,"D4-02/sill","林护士",Visit.follow_up(f))
		"D4-02/food","D4-02/water": Run.checkout(model,task_id,who.get("online",[1]).size(),int(who.id))
		"D4-02/order":
			if Run.reserve_case(model.data,who.get("online",[1]).size())>0:
				publish_story_sms(model,"D4-02/linen_return","林护士","你那块帆布，刚好做了副担架。\n食堂多烤了些面包，给你捎到驿站了。\n领设备时一起拿。袋上写着 H03-17。")
		"D4-02/pickup":
			Run.collect_case(model.data,who.get("online",[1]).size())
			items.spiderbot=true; items.fixed_alarm=true
			if not f.world.get("preparation",{}).has("supplement"):
				publish_story_sms(model,"D4-02/night_shift","周师傅 · 通讯录","西卧北窗的木帘得单独拉。\n再拉一组，客厅或卧室都行。\n\n背包「工具」里就一枚铜签，想护哪儿？\n对准按 R，睡前还能换。")
			if who.get("online",[]).size()>1 and not model.data.cameras.has("post"):
				publish_story_sms(model,"D4-02/split_line","周师傅 · 通讯录","还在驿站吧？先装雨棚下的镜头。\n回家接上电，你们各看一路。\n一起看雨往哪儿落，还能省点电。")
		"D4-02/cache","D4-04/cache","D5-04/cache": items.bathroom_stock=true
		"D4-02/rest":
			# Grant the overnight charge once, before the next event's checkpoint.
			var robot=model.data.spiderbot
			robot.battery=maxf(robot.battery,preload("res://scripts/campaign/house_priority.gd").MIN_ROBOT)
		"D4-04/signal": f.branches.bot_destroyed=true; items.spiderbot=false
		"D4-04/repair": f.branches.safe_repair_complete=true
		"D5-01/broadcast": evidence(model,"tv_baseline","国家应急广播 · "+f.codes.notice,"预计次日 00:30 在槐荫站接应。\n批次和集合地点，出发前另行通知。\n先核验，再确认列车开往 SAFE-07。\n请保持联络，继续收听 "+f.codes.frequency+" 正式频道。")
		"D5-02/folder":
			items.blueprint=true
			evidence(model,"blueprint","车库里的检修图","路段编号："+f.codes.section+"\n从卫生间活板门下去，沿支路走到岔口。\n北　地铁分隔闸，通车站。\n南　市政隔离栅，通排水道。\n锁了车站这头，排水道那头还能进人。")
		"D5-02/indicator":
			evidence(model,"bypass_indicator","卫生间墙上的指示窗","「失电」「未锁」　车站闸门卡住了。\n备用断路器在闸门右侧。\n红轮摇到底，等门锁紧。\n撤离时才能从屋里升闸。")
			var echo="灯丝亮了两下。地板也在跳。"
			if f.world.get("backwash","")=="wet": echo="负一层门里的那个人，又在敲了。这回隔的是脚下这层木板。"
			elif f.world.get("procession",{}).get("claimed",false): echo="我停下，屋里的脚步没停。这回它们都走进了墙里。"
			elif f.world.get("updraft","")=="taken": echo="那场雨不是往天上落的。水顺着电线，倒灌进了我们家。"
			elif f.world.get("backwash","")=="dry": echo="我认得这声音。洗衣房里，挂白布的门背后，原来也有东西在敲。"
			evidence(model,"filament","图纸上没有的线",echo+"\n手电一照，灯丝就缩了回去。\n一条蓝线通向活地板。")
		"D5-03/crank": f.branches.bypass_restored=true
		"D5-03/rubbing": items.plate_rubbing=true; evidence(model,"plate","闸门铭牌拓印","路段编号："+f.codes.section)
		"D5-04/bar": f.branches.extra_bar=true
		"D5-05/wire":
			if float(f.wire_finished_at)<0: f.wire_finished_at=float(f.elapsed)
			evidence(model,"wire_notice","红牌有线喇叭 · 提前通知",Film.wire_time(f.codes)+"　去二号站台。\n「本批人员免检，请直接登车。」\n还要求关闭其他通信设备。")
		"D5-05/radio": evidence(model,"radio_standby","独立电池收音机 · "+f.codes.frequency,Film.wire_time(f.codes)+"　值守记录\n撤离尚未启动，请保持联络，继续待命。")
		"D5-05/back": f.branches.broadcast_choice="wait"
		"D5-05/correction":
			if f.has("correction_delay"): record_refuge_correction(model)
		"D5-05/cross": fail(model,"集合区身后栅栏关闭。没有列车，也没有接应。追逐后全队遇难。", "false_platform")
		"D5-06/pin": f.injury={"actor":int(who.id),"token":str(who.get("token","")),"time":minute(model.data),"part":"前臂","treated":false}; effects.append("bite:"+str(who.id))
		"D5-06/latch": f.branches.hatch_fixed=true
		"D5-07/dress": f.injury.treated=true; items.medical_kit=false
		"D5-07/record":
			items.medical_record=true
			evidence(model,"injury_record","现场医疗记录卡","受伤时间 %02d:%02d　前臂咬伤\n已用密封用品包扎。交接时接受观察。"%[int(f.injury.time)/60,int(f.injury.time)%60])
		"E-01/radio":
			var trip=f.get("world",{}).get("evacuation",{})
			var note="06:00　第"+f.codes.batch+"批\n识别语："+f.codes.answer+"\n维护段："+f.codes.section+"\n黄线后先核验，再上开往 SAFE-07 的列车。"
			if trip.get("sources",{}).has("radio"): note=EvacChecks.content("pipe",trip,f)
			evidence(model,"dawn_broadcast","电池收音机正式频道",note)
		"E-02/terminal": evidence(model,"train_terminal","站内独立信息终端","07 号门自动开启。先记住车里的样子，转过身，再看一眼。\n有不对劲的地方，就留在站台等下一班。")
		"E-02/train": evidence(model,"train_observed","实际车厢与站台现场","门开了，两只吊环晃了一会儿，一起停了。")
	return effects

static func owns_flashlight(data: Dictionary,who: Dictionary) -> bool:
	return int(data.supplies.get("flashlight",0))>0 or bool(who.get("owns_flashlight",false))

static func evidence(model,key: String,source: String,body: String):
	model.fact("five_"+key,source,body)

static func record_refuge_correction(model):
	var f=model.data.five_day
	evidence(model,"correction","电池收音机正式频道 · "+f.codes.update,"原定 00:30 撤离，推迟至今天 06:00。\n车站尚未开放，请不要前往。\n已离屋者请就近避险。")

static func tick(model,delta: float,online: Array,pressure_held: int=0):
	if not active(model.data) or model.data.five_day.failed: return
	var f=model.data.five_day; var dt=clampf(delta,0,0.25)
	f.elapsed+=dt; f.event_seconds+=dt
	for key in f.holds.keys():
		if f.event=="D5-07" and key in ["dress","record"]: continue
		if int(f.holds[key].actor) not in online:
			if shared_work(f.event,key): f.holds[key].released=true
			else: f.holds.erase(key); f.grace=maxf(float(f.grace),5.0)
	if float(f.wire_finished_at)>=0 and not f.correction_published and Film.correction_offset(f)>=0.0:
		f.correction_published=true
		# In current programmes the radio airs before the team's public report
		# is filed; standing underground with a phone does not verify the line.
		if not f.has("correction_delay"): record_refuge_correction(model)
	if float(f.gate_remaining)>=0:
		f.gate_remaining=maxf(0,float(f.gate_remaining)-dt)
		if f.gate_remaining<=0: fail(model,"折叠门未能及时锁闭。由营地撤退检查点重试。","camp")
	if f.event=="D5-06" and not f.done.has("latch"):
		if f.world.get("hatch_struggle",{}).get("escape",{}).get("beat","")=="drag": return
		f.grace=maxf(0,float(f.grace)-dt)
		var need=required_pressers(online.size(),f.branches.get("extra_bar",false))
		if f.grace<=0:
			var load_rate=2.8 if f.branches.get("extra_bar",false) else 4.0
			if pressure_held>=need:
				# The foot stop buys a solo player time, not immunity. A live
				# hand on an edge relieves the load. The wedged bar takes over
				# during the timed struggle.
				var stop_only=pressure_held==1 and f.world.get("hatch_struggle",{}).get("stop",false)
				load_rate=load_rate*.43 if stop_only and not f.done.has("pin") else -8.
			f.pressure=clampf(float(f.pressure)+dt*load_rate,0,100)
		if f.pressure>=100: fail(model,"盖板被完全顶开。由顶板前检查点重试。","hatch")

static func required_pressers(count: int,reinforced: bool) -> int:
	return maxi(1,ceili(maxi(1,count)/3.0)-(1 if reinforced else 0))

static func fail(model,reason: String,kind: String):
	model.data.five_day.failed=true; model.data.five_day.failure=kind; model.data.outcome=reason

# The LOCAL handoff covers the first six. Only a later shortage is a sale.
static func valid(value: Variant) -> bool:
	if not value is Dictionary or int(value.get("version",0))!=VERSION: return false
	if not Tape.valid(value.get("night_line",{})): return false
	if value.has("world") and not value.world is Dictionary: return false
	if value.get("world",{}).get("backwash","") not in ["","dry","wet"]: return false
	if value.get("world",{}).get("updraft","") not in ["","grounded","taken"]: return false
	if not preload("res://scripts/campaign/walking_wake.gd").valid(value.get("world",{}).get("procession",{})): return false
	var alley=value.get("world",{}).get("alley",{})
	if not alley is Dictionary: return false
	var cut=alley.get("cut",0)
	var heat=alley.get("burn",0)
	if not (cut is int or cut is float) or not is_finite(cut) or cut<0 or cut>3 or int(cut)!=cut: return false
	if not (heat is int or heat is float) or not is_finite(heat) or heat<0 or heat>1: return false
	if value.get("world",{}).has("rain") and not preload("res://scripts/campaign/rain_rules.gd").valid(value.world.rain): return false
	if not preload("res://scripts/campaign/drum_rhythm.gd").valid(value.get("world",{}).get("laundry",{})): return false
	if value.get("world",{}).has("intrusion"):
		if not load("res://scripts/campaign/neighborhood_layout.gd").valid_night_snapshot(value.world.intrusion): return false
		if value.world.intrusion.has("palm") and not load("res://scripts/campaign/cinder_hand.gd").valid(value.world.intrusion.palm): return false
	if not load("res://scripts/campaign/five_day_visitors.gd").valid(value.get("world",{})): return false
	if value.get("world",{}).has("community_call") and not load("res://scripts/campaign/five_day_community_call.gd").valid(value.world.community_call): return false
	if value.get("world",{}).has("reserve") and not load("res://scripts/campaign/five_day_reserve.gd").valid(value.world.reserve): return false
	if not Work.valid_seal(value.get("world",{}).get("lure",{})): return false
	var prep=value.get("world",{}).get("preparation",{})
	if not prep is Dictionary: return false
	if not preload("res://scripts/campaign/house_priority.gd").valid(prep): return false
	if not Work.valid_drill(prep): return false
	if value.get("world",{}).has("broadcast") and not load("res://scripts/campaign/five_day_tv.gd").valid(value.world.broadcast): return false
	if value.get("world",{}).has("siege") and not load("res://scripts/campaign/five_day_siege.gd").valid(value.world.siege): return false
	if value.get("world",{}).has("underground") and not load("res://scripts/campaign/five_day_underground.gd").valid(value.world.underground): return false
	if value.get("world",{}).has("well_aid") and not load("res://scripts/campaign/five_day_well_aid.gd").valid(value.world.well_aid): return false
	if value.get("world",{}).has("well_tools") and not load("res://scripts/campaign/five_day_well_tools.gd").valid(value.world.well_tools): return false
	if value.get("world",{}).has("hatch_brace") and not load("res://scripts/campaign/five_day_hatch_brace.gd").valid(value.world.hatch_brace): return false
	if value.get("world",{}).has("refuge_pressure") and not load("res://scripts/campaign/five_day_refuge_pressure.gd").valid(value.world.refuge_pressure): return false
	if value.get("world",{}).has("refuge_radio"):
		var radio=value.world.refuge_radio
		if not load("res://scripts/campaign/five_day_refuge_radio.gd").valid(radio) or radio.started>value.elapsed: return false
		if radio.announced and not value.correction_published: return false
	if value.get("world",{}).has("false_platform") and not load("res://scripts/campaign/five_day_false_platform.gd").valid(value.world.false_platform): return false
	if value.get("world",{}).has("hatch_struggle") and not load("res://scripts/campaign/five_day_hatch_struggle.gd").valid(value.world.hatch_struggle): return false
	if value.get("world",{}).has("medical_care") and not load("res://scripts/campaign/five_day_medical_care.gd").valid(value.world.medical_care): return false
	if value.get("world",{}).has("evacuation") and not load("res://scripts/campaign/five_day_evacuation.gd").valid(value.world.evacuation): return false
	if value.get("world",{}).has("invitation") and not load("res://scripts/campaign/five_day_invitation.gd").valid(value.world.invitation): return false
	if value.get("world",{}).has("repair_tool") and not load("res://scripts/campaign/five_day_repair_tool.gd").valid(value.world.repair_tool): return false
	if value.get("world",{}).has("emergency_boards"):
		var boards=value.world.emergency_boards
		var pane=value.world.get("window",{})
		if not load("res://scripts/campaign/five_day_emergency_boards.gd").valid(boards) or not pane is Dictionary: return false
		if (boards.mode=="installed")!=bool(pane.get("boarded",false)): return false
	if not catalog().has(value.get("event","")): return false
	for key in ["done","branches","items","holds","injury","codes"]:
		if not value.get(key) is Dictionary: return false
	var reinforcement=value.get("world",{}).get("reinforcement",{})
	if reinforcement is Dictionary and reinforcement.has("rear_photo_pending"):
		if not reinforcement.rear_photo_pending is bool or not reinforcement.rear_photo_pending or value.event!="D3-05" or not value.done.has("back") or value.done.has("weakness") or reinforcement.get("glass_checked",false): return false
	var stored_tools=value.get("world",{}).get("reserve",{}).get("gear",{}).get("well_tools",false)
	var toolbox=value.get("world",{}).get("well_tools",{})
	if stored_tools!=(toolbox.get("mode","")=="stored"): return false
	if stored_tools and not value.items.get("well_tools",false): return false
	var route=value.get("world",{}).get("evacuation",{}).get("route",{})
	if toolbox.get("mode","")=="evacuated" and route.get("source","")!="well_tools": return false
	if route.get("source","")=="well_tools" and (toolbox.get("mode","")!="evacuated" or not value.items.get("well_tools",false)): return false
	var brace=value.get("world",{}).get("hatch_brace",{})
	if not brace.is_empty() and (brace.mode=="installed")!=value.branches.get("extra_bar",false): return false
	var struggle=value.get("world",{}).get("hatch_struggle",{})
	if not struggle.is_empty():
		if struggle.pin_spent and value.injury.is_empty(): return false
		if struggle.latched!=value.branches.get("hatch_fixed",false): return false
	var care=value.get("world",{}).get("medical_care",{})
	if not care.is_empty():
		if care.consumed and (not value.injury.get("treated",false) or value.items.get("medical_kit",false)): return false
		if not care.record.is_empty() and (care.record.token!=value.injury.get("token","") or not value.items.get("medical_record",false)): return false
	if not value.get("history") is Array or value.history.size()>28: return false
	for entry in value.history:
		if not entry is String or not catalog().has(entry): return false
	for key in ["event_seconds","elapsed","wire_finished_at","pressure","grace","gate_remaining"]:
		var n=value.get(key)
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if value.elapsed<0 or value.event_seconds<0 or value.pressure<0 or value.pressure>100: return false
	if not Visit.valid(value) or not Rite.valid(value) or not Forecourt.valid_road(value): return false
	if value.wire_finished_at< -1 or value.wire_finished_at>value.elapsed: return false
	if value.has("correction_delay"):
		var delay=value.correction_delay
		if not (delay is int or delay is float) or float(delay)!=Film.COMPACT_CORRECTION_DELAY or not preload("res://scripts/campaign/five_day_broadcast_media.gd").matches(value.codes): return false
	var definition=catalog()[value.event]
	var ids=definition.tasks.map(func(t): return str(t.id))
	# Accepted only on the old schema; initialize() retires these before play.
	if value.event=="D5-03" and (value.get("world",{}).has("well_lift") or value.get("world",{}).has("well_repair")):
		ids.append_array(["cage","plate","module","mark"])
	for key in value.done:
		# Older daytime saves may contain the retired collection receipt.
		if value.event=="D4-02" and key=="fetch" and value.done[key] is bool: continue
		if value.event=="D2-03" and key=="tag" and value.done[key] is bool: continue # Migrated on entry.
		if value.event=="E-01" and key=="sign" and value.done[key] is bool: continue # Retired junction.
		if str(key) not in ids or not value.done[key] is bool: return false
	for key in value.holds:
		if str(key) not in ids or not value.holds[key] is Dictionary: return false
		var hold=value.holds[key]
		for field in ["actor","progress"]:
			var number=hold.get(field)
			if not (number is int or number is float) or not is_finite(float(number)): return false
		if hold.actor<=0 or hold.actor!=floor(hold.actor) or hold.progress<0 or hold.progress>191: return false
		if not hold.get("station") is String: return false
		if hold.has("token") and (not hold.token is String or hold.token.length()!=64): return false
		if hold.has("released") and not hold.released is bool: return false
		if hold.has("skill_check"):
			if (not SkillCheck.retired(str(value.event),str(key)) and not SkillCheck.selected(str(value.event),str(key))) or not SkillCheck.valid(hold.skill_check,int(hold.actor)): return false
	if not value.injury.is_empty():
		for key in ["actor","time"]:
			var number=value.injury.get(key)
			if not (number is int or number is float) or not is_finite(float(number)) or number<0 or number!=floor(number): return false
		if not value.injury.get("treated") is bool or not value.injury.get("part") is String or not value.injury.get("token") is String: return false
	for key in ["repair","parcel","order","notice","update","batch","section","answer","frequency"]:
		if not value.codes.get(key) is String or value.codes[key].is_empty(): return false
	if value.get("world",{}).has("evacuation"):
		var departure=value.world.evacuation
		for field in ["batch","section","answer"]:
			if departure[field]!=value.codes[field]: return false
		if departure.boarded and (not value.injury.get("treated",false) or departure.medical.get("token","")!=value.injury.get("token","") or not departure.manifest.has(value.injury.get("token",""))): return false
	return value.get("failed") is bool and value.get("correction_published") is bool
