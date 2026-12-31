extends RefCounted
## One local ledger for all three books. Never add player stamps to a
## campaign snapshot: the host can share a clue but not a personal scare.
signal changed
signal earned(id: String)

const Leaf=preload("res://scripts/campaign/save_leaf.gd")
const Visit=preload("res://scripts/campaign/visit_line.gd")
const Fare=preload("res://scripts/campaign/river_fare.gd")
const Meter=preload("res://scripts/campaign/meter_record.gd")
const SECTIONS=["夜班杂事","别回头","来访登记","末班交接","街头巷尾","余音未散","提车以后"]
const FIRST=["cup","line","callback","brake","leaves","dry","just_looking"]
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
	"shoes":["敲门前一秒","回拨社区后，在门前录像里识别三名来人的异常。","来访登记，三人。\n擦鞋垫上，四双脚印。","第四天，回拨断线后，回看门前监控。","巡查单"],
	"tracks":["请在嘀声后留言","在同一卷调查中封存全部五段 07 回线。","我没留过言。\n五段带子的末尾，全是我挂电话的声音。"],

	"brake":["借来的五秒","接通下层，让夏禾按住制动杆。","下面的人替我多撑了五秒。\n第五秒，她敲的是我的床板。","回线最后一段，别让她接错班。","下层"],
	"early":["提前到站","因深入假广播指向的二号站台而遇难。","列车晚点。\n我的死亡通知倒是提前到了。","有一班车，只有广播里开过。","第二站台"],
	"proof":["眼见为实","在同一卷中留存铭牌拓印、车站终端\n和实际列车三份证据。","三份编号都对。车窗里也确实坐着我。"],
	"breakfast":["十三号，取餐","在 SAFE-07 寝室敲投递口，收到 13 号餐票。","我还没把手伸出去。\n票根那头，有人替我撕了。","在接待处睡一晚。早晨，试试用指节叫餐。","早餐"],
	"clean":["查无此人","在特别值班的设施夜班完成任务并成功撤离，\n全队零违规、零被捕。","考勤表上，连我的名字都没有。"],
	"home":["明晚不用来了","完成五日调查，走过接待处和设施，成功交班。","回家以后，我听见楼上有人拖动椅子。\n我住顶楼。","把这一班值到最后。","南出口"],

	"leaves":["扫完这一片","收好公园里的两袋落叶，找园艺管理员领报酬。","他从我肩上摘下一片叶子。\n「这棵树，去年就砍了。」"],
	"rounds":["一路绿灯","在同一卷里完成门岗和水塔两处巡检，\n领到两份报酬。","两处都亮了绿灯。门卫打来电话，\n问我为什么还在门口按铃。"],
	"negative":["一秒钟的路","在照相馆查验两次曝光，认出两处的看护人。","我把底片叠在一起。两个人没重合，\n倒是都伸手来挡我的眼睛。","送回底片箱以后，借放大镜找找看护人。","第二张底片"],
	"slips":["请收好小票","在同一卷里翻看便利店、餐馆、医院药房\n和加油站四张小票的背面。","四张小票摊开，背面拼成一条街。\n我在街的两头同时出门。"],
	"meter":["一表两户","抄下水表读数，听完门内的回声，\n决定第三联里铜片的去处。","水工把账单撕成两半。\n我和空户各付了一半水费。","第一天报修以后，看看前门的投信口。\n这封信要分三天读。","水务存根"],
	"guard":["有人肯回头","救下东门外的幸存者，取走绞盘上的护腕。","我照着纸条，把厚的那面朝外。\n这回拽住绳子，手心没破。","第三天关东门前，看看谁还没起来。\n事后再去一趟绞盘。","绞盘"],

	"dry":["干洗服务","在洗衣房的负一层，全员从安静的门回来。","袖口是干的。拧了拧衣服的影子，\n接了满满一盆水。","三扇门都写着 04。先听，别敲。","取衣单"],
	"guilan":["我也在","替老钱接通桂兰打来的电话。","林护士说，他俩聊了一下午。\n可谁也没开口。","去二楼 204 翻翻那张老照片。\n两边都有人应，哪边才是桂兰？","病房电话"],
	"rites":["三晚一席","在同一卷里走完喜门、白门和戏门，\n留下红绸、热饭与断线的记录。","席签上的「当值人」被划掉了。\n底下写着「明晚照旧」。","第二、三、四晚睡前，去楼梯转角看看。","第七席"],
	"ferry":["第四位乘客","第四天封好西卧的窗，取走铁皮船吐出的\n004 号返程票。","三个小人站了起来。\n第四个人正低头读票。","第四天，西卧。钉好窗板别急着走。","发条声"],
	"sideband":["串台了","在避难处调准三个频点，听完夹在电台里的电话。","我把音量拧到零。\n听筒里的人也改成了耳语。","第五晚，等正式通知时，\n在收音机的杂音里找三段人声。","杂音"],
	"passage":["这站我下","把西卧的返程票带到槐荫里站，\n在柜台接电话时交还。","票上多了三个孔。第四个圆点，\n是从孔里朝这边看的瞳仁。","带着那张船票去搭地铁。\n柜台电话响起时，还有另一种回答。","票根"],

	"just_looking":["我就看看","在弧光 4S 店或手机上买下第一辆车。","来时说这话的人，走时问了两遍：\n「备用钥匙呢？」"],
	"cash_keys":["不分了，就这期","在弧光一次付清整辆车的价款。","我把分期表锁进了抽屉。\n那张纸自己又往外爬了两寸。"],
	"six_wheels":["六轮驱动","在同一卷里从弧光买下汽车和摩托车。","两把钥匙挂在一起。\n每晚，它们轮流叫我下楼。"],
	"fuel_money":["油钱呢？","在弧光付完首付，零钱还不到 200 元。","我问加油站收不收分期。\n他把油枪递给我，说，按秒算。","提车时，还记得给油箱留一份吗？","零钱包"],
	"twice_due":["负负得正？","在同一卷里同时有两笔未结清的弧光车款。","两个数字倒是对齐了。\n下面画了一条横线，旁边是加号。"],
	"outpace":["跑赢尾款","还剩至少两期时，在手机上提前结清一笔车款。","后视镜里，追了我一路的那张账单\n在红灯前停住了。","后视镜里跟着你的东西，\n可以在手机的「我的车」里甩掉。","尾款"]
}
const FACTS={"line":"five_dead_line","mirror":"lift_reflection","landing":"duty_fourth",
	"callback":"five_repair_callback","aunt":"five_aunt_callback","brake":"line_brake","breakfast":"morning_echo",
	"leaves":"civic_park","negative":"civic_second_plate","guard":"east_winch","ferry":Fare.FARE,"sideband":"switchboard_leak"}
const SETS={
	"tracks":["line_parcel","line_waybill","line_canvas","line_visit","line_carrier"],
	"proof":["five_plate","five_train_terminal","five_train_observed"],
	"rounds":["civic_security","civic_water"],
	"slips":["carbon:shop","carbon:diner_service","carbon:hospital_pharmacy","carbon:gas_service"],
	"rites":["five_red_cord","five_hot_rice","five_cut_shadow"]
}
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

func page_for(index: int) -> int:
	for page in SECTIONS.size():
		if index<first(page+1): return page
	return 0

func tally(page: int) -> int:
	var n=0
	for i in range(first(page),first(page+1)):
		if unlocked.has(ids[i]): n+=1
	return n

func sealed(id: String) -> bool:
	return not unlocked.has(id) and ENTRIES[id].size()>3

func title(id: String) -> String:
	return "封存 · "+ENTRIES[id][4] if sealed(id) else ENTRIES[id][0]

func description(id: String) -> String:
	return ENTRIES[id][3 if sealed(id) else 1]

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

# Only the owner's confirmed wallet is visible here, never ride_frames
# or the shared fleet. The delivery receipt survives resprays and reloads.
func motors(wallet: Dictionary,quiet=false):
	var wheels=0
	var open_bills=0
	for unit in wallet.get("auto_orders",{}):
		if not unit in wallet.get("garage",[]): continue
		var order=wallet.auto_orders[unit]
		mark("just_looking")
		wheels|=1 if order.sku=="motorcycle" else 2
		if order.terms==0: mark("cash_keys")
		else:
			if order.get("after_sale",20000)<20000: mark("fuel_money")
			if order.completed<order.terms: open_bills+=1
			elif order.get("early",false): mark("outpace")
	if wheels==3: mark("six_wheels")
	if open_bills>=2: mark("twice_due")
	commit(quiet)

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
	if SETS.has(id): return "%d / %d"%[best.get(id,0),SETS[id].size()]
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

func story(view: Dictionary,quiet=false,peer: int=0):
	var f=view.get("five_day",{})
	if f.is_empty(): return
	var facts=view.get("evidence",{})
	for id in FACTS:
		if facts.has(FACTS[id]): mark(id)
	var dirty=false
	for id in SETS:
		if set_count(id,SETS[id],facts): dirty=true
	if facts.has_all([Meter.SLIP,Meter.COPY,Meter.KNOCK]) and facts.has(Meter.SEAL)!=facts.has(Meter.PARTS): mark("meter")
	if facts.has("five_visit_line") and Visit.result(f)==Visit.HOME: mark("guilan")
	var world=f.get("world",{})
	if facts.has("five_fourth_drum") and world.get("backwash")=="dry": mark("dry")
	if Fare.kept(view) and Fare.sent(world.get("evacuation",{})): mark("passage")
	if facts.has_all(["five_group_camera","five_group_callback"]): mark("shoes")
	var b=f.get("branches",{})
	if b.get("broken_window",false) and b.get("glass_repaired",false): mark("pane")
	if b.get("chicken_disposed",false): mark("parcel")
	if (f.event=="D3-03" and f.done.has("pack")) or "D3-03" in f.history: mark("pizza")
	if peer>0 and not unlocked.has("dog"):
		for pet in view.get("companions",{}).values():
			if pet.get("owner_peer",0)==peer and pet.get("owner_meal",false): mark("dog"); break
	if view.get("stage")=="complete": mark("home")
	if dirty and pending.is_empty(): save()
	commit(quiet)

func encounter(f: Dictionary,peer: int):
	var rain=f.get("world",{}).get("rain",{})
	if not rain.is_empty() and rain.event==f.event and peer>0:
		if rain.event=="D1-05" and peer in rain.get("witnesses",[]): mark("umbrella")
		if int(rain.get("runner_peer",0))==peer:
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
