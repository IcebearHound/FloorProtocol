extends RefCounted
## One reader, one question. Only the chapter's presentation clock advances
## this; opening a map or asking the notebook for a row is a pure read.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const DELAYS=[9.,12.]
# One beat at a time: an unresolved detail, a place to check, a concrete
# action. The middle line should never answer one question with another.
# Results live in the receipt and notebook, not in this table.
const CARDS={
	"D1-01/slip":["隔门来客","他说是老周。报修时约好了什么？","老周说过，会把单号举起来。","贴近猫眼，看清维修单上的尾号"],
	"D1-01/callback":["一张工单","单号有了。谁派他来的？","物业也留了一份派工记录。","回拨物业原号码，听工单尾号"],
	"D1-01/admit":["门还关着","两边报的是同一张单吗？","把物业报的尾号和门外的比一比。","核对尾号，给周师傅开门"],
	"D1-02/sms":["101 的张阿姨","昨晚有人敲她家门。今天她找我。","对一对短信的时间和手机上的钟。","打开巨信，读完张阿姨的三条短信"],
	"D1-02/question":["路口的熟人","短信说放我家。她怎么改口了？","通讯录里还存着张阿姨的号码。","私下打给张阿姨，或当面问她"],
	"D1-02/voices":["两头的声音","一个说回不来，一个就在眼前。","路口那位还没听见电话里的话。","当面问她、开免提，或找借口离开"],
	"D1-02/threshold":["一杯茶","她说请我喝茶。桌上摆了什么？","站在门外就看得见茶桌。","站在 101 门外，朝桌上的杯子看一会儿"],
	"D1-02/retreat":["101 门槛","这杯茶，还要喝吗？","不用回话。脚下就是门槛。","往前进屋，或往后退回门外"],
	"D1-03/door":["又来取件","说好让我保管，怎么又来取了？","翻翻张阿姨最后那条短信。","回到前门，隔门答复或开门"],
	"D1-03/returned":["还是那个声音","刚才她还在追我。现在只要箱子？","隔着前门就能答复，不用迎出去。","回前门，隔门拒绝或开门"],
	"D1-03/window":["一声脆响","前门没开。哪儿碎了？","沿着屋里的外墙找碎玻璃。","走到侧窗前，看看玻璃和窗框"],
	"D1-04/callback":["陌生来电","他说是值班员，却让我挂电话。","社区值守台也应该知道受理号。","挂断后，用通讯录原号码回拨社区"],
	"D1-05/window":["停电的街","手电亮了。先别急着走。","店长在跟窗外的人说话。","先留在柜台，听完他们的对话"],
	"D1-05/bag":["窗外的顾客","他说手电坏了。那支手电在哪儿？","隔着玻璃也能照清他手里的袋子。","用手电照稳窗外的透明袋"],
	"D1-05/receipt":["今天的账","店里今天卖了几支手电？","柜台留着今天每一笔生意。","到柜台查看当天的收银记录"],
	"D2-01/label":["门口的货","他说是摄像头。箱上也这么写吗？","隔着门也能读到箱子上的字。","从猫眼看清送货人手里的面单"],
	"D2-01/station":["发货记录","昨天订的那一单，谁装的箱？","驿站留着发货记录。","回拨驿站，问清包装和单号"],
	"D2-01/answer":["签收之前","门外的箱子，跟驿站说的一样吗？","对照箱上的品名和驿站的原话。","回前门，隔门拒收或开门"],
	"D2-02/ticket":["洗衣房","一件外套要洗，一块帆布要带走。","柜台的管理员留了张取衣票。","到洗衣房柜台，接过外套和取衣票"],
	"D2-02/load":["取衣票","这一排滚筒，哪台是我的？","洗衣机的号码得和票上相同。","把外套放进 04 号洗衣机"],
	"D2-02/cloth":["另一排滚筒","外套在洗。帆布呢？","对面那排也有一台同号的。","到对面的 04 号烘干机取帆布"],
	"D2-02/admin":["有人叫我","叫我进去的是管理员吗？","刚才递票给我的人站在柜台后。","转身，看清柜台后的人"],
	"D2-02/voice":["隔着一扇门","她还在柜台。刚才的声音呢？","柜台以外，还有一扇员工间的门。","朝员工间的门看一会儿，听完那句话"],
	"D2-03/empty":["一声呼救","「这儿漏了！」谁在喊？","喊声从雨棚下的车位传来。","回头看三号位的黄出租"],
	"D2-03/manager":["玻璃那头","刚才敲玻璃的人看见了什么？","领取窗里的店长一直朝这边看。","回领取窗问店长，刚才是谁在喊"],
	"D2-04/isolate":["后巷的灯","老周走不开，这回得自己修了。","便利店后巷的灯共用一个配电箱。","去后巷配电箱，按住验电直到绿灯亮"],
	"D3-01/hospital":["雨里的领条","白衣服湿透了。领条还能认吗？","护士站能查领条上的编号。","拨医院总机，转护士站核对领条"],
	"D3-01/donation":["蓝边帆布","家里只剩这一块。要捐吗？","医院收干净帆布，不强求。","隔门答复，捐出帆布或留在家里"],
	"D3-02/label":["收货处","谁签收了这车东西？","推车停下的桌边留着签收牌。","看签收牌上的编号和旁边的便条"],
	"D3-02/extension":["找桂兰","老钱还在等。他妻子在哪个区？","药房的侧门通往挂号大厅。","回大厅，在挂号窗旁拨留观区内线"],
	"D3-02/visit_note":["一张老照片","桂兰来建档那天，留下了什么？","二楼建档窗口还留着那张照片。","到二楼 204 窗口，看照片下的留言"],
	"D3-02/visit_line":["两通电话","两边都说自己是桂兰。","想想她和老钱隔着车窗怎么打招呼。","去三楼红椅旁接电话，对照留言听敲击"],
	"D3-03/gather":["最后一炉","明天歇业。店主还留了一桌。","在小满披萨，靠窗能看见街口。","等人到齐，到窗边的披萨桌前入座"],
	"D3-05/weakness":["门框稳了","隔着门，有什么还够得着？","从后门的玻璃往锁那边看。","在后门拍下玻璃旁的锁扣"],
	"D3-05/release":["车库外侧","卷帘落下了。外面的锁呢？","顺着卷帘门外侧找旧锁罩。","到车库外，拍下卷帘门的锁罩"],
	"D3-06/breach":["夜里的响声","刚加固过门，哪儿又响了？","老周看照片时提过后门的玻璃。","从屋里查看后门的玻璃和加固框"],
	"D4-01/callback":["三人上门","三个人，一张旧通告。今天呢？","社区值守台有今天的安排。","回拨通讯录里的社区号码"],
	"D4-01/camera":["门前录像","电话断了。他们是怎么走来的？","门前录像里有「运动物体识别」。","按 Tab 回放，点异常框，或隔门答复"],
	"D4-01/answer":["门还关着","门口这三人，路上也是这副模样吗？","刚才那一帧已经存下来了。","回到门边，隔门拒绝或开门"],
	"D4-04/sweep_lower":["屋里静了","他们进屋后，往哪儿走了？","楼梯上最容易留下鞋印。","低头查看楼梯上的脚印"],
	"D4-04/bedroom":["脚印的尽头","脚印上了楼，停在哪间屋？","挑一间卧室就够了，看看哪里不对。","查西卧电视、南卧床脚或北卧枕头"],
	"D5-01/siege":["电视播完了","要去车站，街上还能走吗？","客厅北边的窗户正对着街。","靠近客厅北窗，往街上看一会儿"],
	"D5-02/folder":["去车站的路","街上走不通了。去车库找旧图纸。","看看红柜最底下的抽屉。","拉开红柜下层抽屉，拿蓝色文件夹"],
	"D5-05/both":["提前撤离？","喇叭催人上车。谁发的通知？","白天的录音还在，电台也能收听。","红牌旁左键对照，或听蓝牌收音机"],
	"D5-05/radio":["另一条线","白天说保持联络。现在却要关机？","洗衣机旁还有台不接墙线的设备。","听蓝牌收音机，核对正式频道"],
	"D5-05/archive":["白天的原话","电台让待命，喇叭却催人走。","白天那份通告留了录音。","对准红牌喇叭按左键对照录音"],
	"D5-05/wait":["出发之前","还没听见自己的批次。要下去吗？","再听一遍，留意批次和集合地点。","蓝牌旁左键加速守听，或开盖下楼"],
	"D5-07/light":["备用电源耗尽","门外的画面灭了。还能留哪盏灯？","照明还有独立电源。","在急救台按 E，选台面照明"],
	"D5-07/power":["只够一路","照亮台面，还是看清门外？","洗衣机上方的分电器只够保一路。","对准急救台按 E，选照明或监控"],
	"E-01/sign":["岔路","哪条路通向接应点？","从闸门带回的拓印上有路段编号。","沿左墙找分流器，按和拓印同号的键"],
	"E-02/answer":["站台来电","人还在黄线外，电话先响了。","左桌的电话也能拨出去。","在左桌接听，再用通讯录回拨社区"],
	"E-02/train":["07 号门","来接我们的车，里面该有什么？","终端留了记录。再看看车窗和门键。","对照终端记录，选一侧开门或放行"]
}

var key=""
var age=0.
var level=0
var seed=-1
var elapsed=-1.
var count=-1
var best=-1
var focus=""

func reset():
	key=""; age=0.; level=0; seed=-1; elapsed=-1.; count=-1; best=-1; focus=""

# Use actual completed observations, not hover, frame count or a quest title.
static func select_key(f: Dictionary,task: String) -> String:
	var d=f.done
	var b=f.get("branches",{})
	var w=f.get("world",{})
	match f.event:
		"D1-02":
			if task=="sms": return "D1-02/sms"
			if b.has("invitation") or not d.has("parcel") or Rules.parcel_lost({"five_day":f}): return ""
			if d.has("threshold"): return "D1-02/retreat"
			if d.has("question"): return "D1-02/threshold"
			if d.has("pressure"): return "D1-02/voices" if d.has("private_call") else "D1-02/question"
			return ""
		"D1-03":
			if d.has("ask") and not b.has("door"): return "D1-03/returned" if b.get("aunt_exposed",false) else "D1-03/door"
			if not w.get("window",{}).get("broken",false): return ""
		"D1-05":
			if task=="bag" and w.get("actors",{}).get("shop_customer",{}).get("shop_line",0)<=0: return "D1-05/window"
		"D2-01":
			if b.has("courier"): return ""
			if d.has_all(["label","station"]): return "D2-01/answer"
		"D2-03":
			if w.get("fuel",{}).has("road"): return ""
		"D3-01":
			if d.has("hospital") and not b.has("donation"): return "D3-01/donation"
		"D4-01":
			if b.has("visitors") or not d.has("ask"): return ""
			if d.has_all(["camera","callback"]): return "D4-01/answer"
			return "D4-01/camera" if d.has("callback") else "D4-01/callback"
		"D4-04":
			if task in Rules.Work.TRACES and not Rules.Work.checked_room(f): return "D4-04/bedroom"
		"D5-05":
			if not d.has("wire") or b.has("broadcast_choice") or f.get("correction_published",false): return ""
			if not d.has("archive") and not d.has("radio"): return "D5-05/both"
			return "D5-05/"+Rules.refuge_goal(f)
		"D5-07":
			if d.has("record") and not b.has("power_priority"):
				if float(w.get("preparation",{}).get("backup_seconds",0))<=0: return "D5-07/light"
				return "D5-07/power"
		"E-02":
			var trip=w.get("evacuation",{})
			# A return ticket or a dialled number is as decisive as an
			# invitation. From here the receiver owns the live next step.
			if trip.has("knock_at") or (task=="answer" and not trip.get("line",{}).is_empty()): return ""
			if d.has("medical") and not d.has("train"): return "E-02/train"
	var id=str(f.event)+"/"+task
	return id if CARDS.has(id) else ""

func tick(view: Dictionary,task: String,delta: float,meters: int):
	var f=view.five_day
	var next=select_key(f,task)
	var now=float(f.get("elapsed",0.))
	# A partner can finish a different job while I am still following
	# the same clue. Give me time, not the riddle I already asked to skip.
	var fresh=next!=key or seed!=view.get("seed",0) or now<elapsed or f.done.size()<count
	if fresh: level=0
	if fresh or f.done.size()!=count or task!=focus:
		age=0.; best=-1
	seed=view.get("seed",0); elapsed=now; count=f.done.size(); focus=task; key=next
	if key.is_empty() or delta<=0. or level>=2: return
	if meters>0 and (best<0 or meters<=best-3):
		# Real walking progress buys time. Pacing back and forth does not.
		best=meters; age=0.
	age+=minf(delta,.25)
	if age>=DELAYS[level]: advance()

func advance():
	if not key.is_empty() and level<2:
		level+=1; age=0.

func current(view: Dictionary) -> bool:
	if key.is_empty() or not Rules.active(view): return false
	var f=view.five_day
	return f.event==key.get_slice("/",0) and f.done.size()==count and seed==view.get("seed",0) and not f.failed and select_key(f,focus)==key

func heading() -> String:
	return CARDS[key][0]

# Keep every selectable lead, but name its source rather than revealing
# what will be found on it. Explicit tracking still uses the real station.
func source_title(f: Dictionary,task: Dictionary,original: String) -> String:
	if task.has("group") or level==2: return original
	var card=CARDS.get(f.event+"/"+str(task.id),[])
	return card[0] if not card.is_empty() else original

func line() -> String:
	return CARDS[key][1+level]

func searching() -> bool:
	return level==0 and key in ["D1-02/threshold","D1-03/window","D1-05/window","D1-05/bag","D1-05/receipt","D2-02/admin","D2-02/voice","D2-03/empty","D3-02/label","D4-04/sweep_lower","D5-01/siege","D5-02/folder"]
