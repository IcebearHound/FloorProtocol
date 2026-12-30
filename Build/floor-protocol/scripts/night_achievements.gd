extends RefCounted
## One local ledger for all three books. Never add player stamps to a
## campaign snapshot: the host can share a clue but not a personal scare.
signal changed
signal earned(id: String)

const Leaf=preload("res://scripts/campaign/save_leaf.gd")
const SECTIONS=["夜班杂事","别回头","来访登记","末班交接"]
const FIRST=["cup","line","callback","brake"]
const PER_PAGE=6
# Stable key → title, exact condition, marginal note, optional hint and cover.
const ENTRIES={
	"cup":["再来一杯","在值班室端起三次杯子。","第三次放下时，杯沿多了一圈口红。"],
	"signature":["摸黑代签","关掉值班室台灯，再碰一下笔。","我只碰到了笔帽。\n离岗时间已经填好了。","灯灭了，值班簿上还缺一个名字。","值班簿"],
	"echo":["两边都在听","在值班室的雨窗和 07 号门各敲三下，\n两处都等到第四声。","我把耳朵贴在门上。\n玻璃那边，传来我挪椅子的声音。","在窗上敲三下，等它答完。\n再去找另一处也会回答的地方。","回声"],
	"dog":["全楼最可信的住户","领养一只狗，给它喂一顿饭。","碗舔得很干净。它还是不肯背对玄关。"],
	"pizza":["世界末日也要打包","在披萨店吃完，接过店主打包的披萨。","小票上写着：堂食一位，带走一位。"],

	"line":["离线也能聊","报修前用手机测试断线，留下敲击记录。","第一个包丢了。第二个包送到了家门口。","第一天，别急着报修。试试那条断线。","断线"],
	"mirror":["电梯限乘一人","在空层盯住轿厢镜面，直到留下目击记录。","门关上了。镜子里的门还开着。\n他替我按住了开门键。","到了空层，先别急着出电梯。","镜面"],
	"landing":["薄墙那边","在楼上的 07 号门听完第四声，留下记录。","墙只有一掌厚。回声走了七层楼。","那扇门跟值班室的门，认得同一种敲法。","楼上的门"],
	"umbrella":["一二三，木头人","第一晚步行回家，回头盯住红伞直到它停稳。","站住的是她。\n积水里的倒影又走了一步。"],
	"silence":["铃响两遍","取回便携电源途中，连续躲过两轮听声搜寻。","第二遍铃响时，有人替我屏住了呼吸。","第二天步行回家。铃声停了也别忙着跑。","铃声"],
	"dodge":["借过，借过","同一次追逐中，让追兵连扑两次空后退去。","一只手擦过左耳。\n另一只手从口袋里抽了回去。","给它两次机会。别给它第三次。","雨中追逐"],

	"callback":["您是哪位","回拨物业，核实上门维修单的尾号。","接线员听见了我翻页的声音。\n她说，别翻了。停在这儿，数到七。"],
	"aunt":["阿姨在城西","用原通讯录私下回拨张阿姨，留下通话记录。","听筒里，她让我小声一点。\n门外那位也压低了嗓门。","替人取件时，听听通讯录里那位怎么说。","取件人"],
	"pane":["包安装吗","拒绝开门导致侧窗破碎后，换上新玻璃。","师傅说手印在两层玻璃中间，擦不掉。"],
	"parcel":["差评，自己走进来的","把倒在饮水机前的无头鸡包好，放进门口的垃圾桶。","商家回复：它到家的时候还好好的。","第三晚。别把每一份外送都往冰箱里塞。","特殊外送"],
	"shoes":["同行：无","取得室外巡查的回拨记录和三人的门前录像。","来访登记，三人。\n擦鞋垫上，四双脚印。","第四天，把电话里的说法和录像对一遍。","巡查单"],
	"tracks":["请在嘀声后留言","在同一卷调查中封存全部五段 07 回线。","我没留过言。\n五段带子的末尾，全是我挂电话的声音。"],

	"brake":["借来的五秒","接通下层，让夏禾按住制动杆。","下面的人替我多撑了五秒。\n第五秒，她敲的是我的床板。","回线最后一段，别让她接错班。","下层"],
	"early":["提前到站","因深入假广播指向的二号站台而遇难。","列车晚点。\n我的死亡通知倒是提前到了。","有一班车，只有广播里开过。","第二站台"],
	"proof":["眼见为实","在同一卷中留存铭牌拓印、车站终端\n和实际列车三份证据。","三份编号都对。车窗里也确实坐着我。"],
	"breakfast":["十三号，取餐","在 SAFE-07 寝室敲投递口，收到 13 号餐票。","我还没把手伸出去。\n票根那头，有人替我撕了。","在接待处睡一晚。早晨，试试用指节叫餐。","早餐"],
	"clean":["查无此人","在特别值班的设施夜班完成任务并成功撤离，\n全队零违规、零被捕。","考勤表上，连我的名字都没有。"],
	"home":["明晚不用来了","完成五日调查，走过接待处和设施，成功交班。","回家以后，我听见楼上有人拖动椅子。\n我住顶楼。","把这一班值到最后。","南出口"]
}
const FACTS={"line":"five_dead_line","mirror":"lift_reflection","landing":"duty_fourth",
	"callback":"five_repair_callback","aunt":"five_aunt_callback","brake":"line_brake","breakfast":"morning_echo"}
const TRACKS=["line_parcel","line_waybill","line_canvas","line_visit","line_carrier"]
const PROOFS=["five_plate","five_train_terminal","five_train_observed"]
var ids=ENTRIES.keys()
var unlocked={}
var cups=0
var replies=0
var best={}
var path=""
var previous=PackedByteArray()
var unsaved=false
var pending: Array[String]=[]

func first(page: int) -> int:
	return ids.size() if page==FIRST.size() else ids.find(FIRST[page])

func count(page: int) -> int:
	return first(page+1)-first(page)

func open(development: bool):
	path="user://night-stamps-dev.json" if development else "user://night-stamps.json"
	for file in [path,path+".bak"]:
		if not FileAccess.file_exists(file): continue
		var bytes=FileAccess.get_file_as_bytes(file)
		var json=JSON.new()
		if json.parse(bytes.get_string_from_utf8())!=OK or not valid(json.data): continue
		var data=json.data
		for id in ids:
			if data.stamps.has(id): unlocked[id]=data.stamps[id]
		cups=int(data.cups)
		replies=int(data.replies)
		for id in data.best: best[id]=int(data.best[id])
		if file==path: previous=bytes
		break

static func valid(data) -> bool:
	if not data is Dictionary or not data.get("stamps") is Dictionary or not data.get("best") is Dictionary: return false
	for stamp in data.stamps.values():
		if not stamp is String or stamp.length()!=16: return false
	for n in [data.get("cups"),data.get("replies")]+data.best.values():
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or n<0 or n>5 or n!=floor(n): return false
	return data.cups<=3 and data.replies<=3

func save():
	var leaf=Leaf.new(path,{"stamps":unlocked,"cups":cups,"replies":replies,"best":best},previous)
	leaf.write()
	if leaf.needs_validation:
		var json=JSON.new()
		leaf.replace(json.parse(leaf.previous.get_string_from_utf8())==OK and valid(json.data))
	unsaved=not leaf.committed
	if leaf.committed: previous=leaf.incoming
	else: push_warning("夜班成就暂未写入："+leaf.error)
	changed.emit()

func mark(id: String):
	if not unlocked.has(id) and not pending.has(id): pending.append(id)

func commit(quiet=false):
	if pending.is_empty(): return
	var now=Time.get_datetime_string_from_system(false,true).left(16)
	for id in pending: unlocked[id]=now
	save()
	if not quiet:
		for id in pending: earned.emit(id)
	pending.clear()

func desk(prop: String,lit: bool):
	if prop=="cup" and cups<3:
		cups+=1
		if cups<3: save(); return
		mark("cup")
	elif prop=="pen" and not lit: mark("signature")
	elif prop in ["door","glass"]:
		var flag=1 if prop=="door" else 2
		if replies & flag: return
		replies|=flag
		if replies!=3: save(); return
		mark("echo")
	commit()

func progress(id: String) -> String:
	match id:
		"cup": return "%d / 3"%cups
		"echo": return "%d / 2"%[int(replies>0)+int(replies==3)]
		"tracks","proof": return "%d / %d"%[best.get(id,0),TRACKS.size() if id=="tracks" else PROOFS.size()]
	return ""

# Only count distinct evidence on ONE book. Keep the best count for display,
# never union two partial campaigns into a complete recording.
func set_count(id: String,keys: Array,facts: Dictionary) -> bool:
	var n=0
	for key in keys:
		if facts.has(key): n+=1
	if n<=best.get(id,0): return false
	best[id]=n
	if n==keys.size(): mark(id)
	return true

func story(view: Dictionary,quiet=false):
	var f=view.get("five_day",{})
	if f.is_empty(): return
	var facts=view.get("evidence",{})
	for id in FACTS:
		if facts.has(FACTS[id]): mark(id)
	var dirty=set_count("tracks",TRACKS,facts)
	dirty=set_count("proof",PROOFS,facts) or dirty
	if facts.has_all(["five_group_camera","five_group_callback"]): mark("shoes")
	var b=f.get("branches",{})
	if b.get("broken_window",false) and b.get("glass_repaired",false): mark("pane")
	if b.get("chicken_disposed",false): mark("parcel")
	if (f.event=="D3-03" and f.done.has("pack")) or "D3-03" in f.history: mark("pizza")
	if not unlocked.has("dog"):
		for pet in view.get("companions",{}).values():
			if pet.get("fed_day",0)>0: mark("dog"); break
	if view.get("stage")=="complete": mark("home")
	if dirty and pending.is_empty(): save()
	commit(quiet)

func encounter(f: Dictionary,peer: int):
	var rain=f.get("world",{}).get("rain",{})
	if not rain.is_empty() and rain.event==f.event and int(rain.peer)==peer:
		if rain.event=="D1-05" and rain.mode=="held" and rain.stare>=1.: mark("umbrella")
		if rain.event=="D2-03" and rain.outcome=="silence": mark("silence")
		if rain.outcome=="sidestep": mark("dodge")
	if f.get("failed",false) and f.get("failure")=="false_platform": mark("early")
	elif f.get("event")=="D5-05":
		for row in f.world.get("false_platform",{}).get("danger",{}).values():
			if int(row.peer)==peer and row.phase=="caught": mark("early")
	commit()

func result(state: Dictionary):
	if state.get("result")!="success": return
	if state.has("campaign_closeout"): mark("home")
	elif not state.get("campaign_mode",false) and state.get("archive_done",false) and state.get("captures")==0 and state.get("violations")==0:
		mark("clean")
	commit()
