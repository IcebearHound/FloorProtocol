extends RefCounted
## One reader, one question. Only the chapter's presentation clock advances
## this; opening a map or asking the notebook for a row is a pure read.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const DELAYS=[9.,12.]
# Heading, open question, source to check, physical way to check it.
# Never pick a dialogue reply, announce a suspect or certify a safe door.
const CARDS={
	"D1-01/slip":["隔门来客","怎么知道他是来修这户的？","他带了什么凭据？","贴近猫眼，细看他举起的维修单"],
	"D1-01/callback":["一张工单","还有谁知道这次预约？","派工的人也该留了底。","用物业原号码回拨，听清工单尾号"],
	"D1-01/admit":["等在门外","是同一趟预约吗？","再看一眼手里和门外的单子。","核对两边的尾号，再回前门应答"],
	"D1-02/sms":["101 的委托","张阿姨留了什么话？","她发来的消息不止一条。","打开手机，在巨信里读完三条短信"],
	"D1-02/question":["路口的熟人","这箱东西该交给谁？","她出门前，最后嘱咐了什么？","翻出原短信，或从通讯录打给她"],
	"D1-02/voices":["两头的声音","这两句话接得上吗？","想想刚才电话里的原话。","回到路口，当面问她或告辞离开"],
	"D1-02/threshold":["去她家坐坐？","她说要请你喝茶。","不进屋，也能看见她在忙什么。","站在门外，盯着茶桌上的杯子看一会儿"],
	"D1-02/retreat":["要进 101 吗？","跨进去，还是往后退？","她还在等你。脚下就是门槛。","往前走进屋，或退回门外"],
	"D1-03/door":["又来取件","现在要把箱子交出去吗？","对照一下她原来留的口信。","回前门，隔门答复或开门"],
	"D1-03/window":["门外的响声","声音从哪边来？","沿屋里的外墙找一圈。","走到侧窗前，看看玻璃和窗框"],
	"D1-04/callback":["来电没存过","怎么核实这通电话？","对方报了几位数。还记得吗？","挂断后回拨通讯录里的社区号码"],
	"D1-05/window":["停电的店面","手电亮了。","窗外还有动静。","留在柜台，听听店长在跟谁说话"],
	"D1-05/bag":["最后一支手电","他要换的东西在哪儿？","隔着玻璃，看清他手里的东西。","用手电照住窗外的透明袋，别晃"],
	"D1-05/receipt":["今天的生意","店里还卖过几支？","收钱的地方会留一份底。","到柜台看清当天的收银记录"],
	"D2-01/label":["门口有件货","是昨天订的那一单吗？","箱子上也有寄件人留下的字。","从猫眼细看箱子上的面单"],
	"D2-01/station":["查一查这单","谁经手过这件货？","除了送货的人，还有发货的人。","回拨驿站，问包装和单号"],
	"D2-01/answer":["签收之前","现在要收下吗？","把眼前的面单和电话原话对一遍。","回前门，隔门答复或开门收货"],
	"D2-02/ticket":["洗衣房的托付","谁在等我去取东西？","洗衣房柜台上有一张取衣票。","到洗衣房柜台，接过外套和取衣票"],
	"D2-02/load":["取衣票","该把外套放在哪儿？","找和票上同号的机器。","把外套放进 04 号洗衣机"],
	"D2-02/cloth":["另一件托付","还要替社区捎点什么？","看看对面那排机器的号码。","在 04 号烘干机取走帆布"],
	"D2-02/admin":["有人叫我","刚才跟我说话的人在哪儿？","回想进门时是谁递的取衣票。","转身看清柜台后的人"],
	"D2-02/voice":["隔着一扇门","再听一次，谁在说话？","从柜台看向声音传来的地方。","朝员工间的门看一会儿，听完那句话"],
	"D2-03/empty":["谁在喊","声音从哪边传来的？","看看雨棚下的车位。","回头，看三号位的黄出租"],
	"D2-03/manager":["玻璃那头","还有谁看见了刚才的事？","窗里的人一直看着这边。","回领取窗问店长，刚才是谁在喊"],
	"D2-04/isolate":["灯没亮","哪一段出了问题？","路灯共用的开关在巷子里。","去后巷配电箱，按住验电到绿灯亮"],
	"D3-01/hospital":["雨里的领条","这批帆布是给谁的？","凭条上还有个能查的编号。","拨医院总机，向护士站核对领条"],
	"D3-01/donation":["一块蓝布","这块帆布要留给谁？","洗衣房带回来的只有这一块。","隔门答复，送出去或留在家里"],
	"D3-02/label":["物资签收","这批物资谁收的？","推车停下的地方留了字。","看看收货台的签收牌和旁边的便条"],
	"D3-02/extension":["找桂兰","院里谁知道她的去向？","挂号窗口旁有一部院内电话。","从药房侧门回大厅，拨留观区内线"],
	"D3-02/visit_note":["家属留言","她还留下了什么？","找一找楼上的建档窗口。","到二楼 204 窗口，看照片下的留言"],
	"D3-02/visit_line":["另一头是谁","老钱能认出哪一种回应？","再看一眼桂兰写的那段往事。","去三楼红椅旁接电话，对照留言听敲击声"],
	"D3-03/gather":["最后一炉","小满披萨留了哪一桌？","从座位上应该能看见街口。","人齐后，到窗边的披萨桌前入座"],
	"D3-05/weakness":["锁住了吗","门框加固了，还有哪处够得着？","沿后门的玻璃边看看。","在后门拍下玻璃旁的锁扣"],
	"D3-05/release":["另一把锁","从外面看，哪儿最旧？","看看车库朝外的那一面。","到车库外，拍下卷帘门的锁罩"],
	"D3-06/breach":["夜里那声响","哪里传来的动静？","想想老周看照片时说了什么。","从屋里查看后门的玻璃和加固框"],
	"D4-01/sources":["三份证词","除了他们三个，谁能作证？","有人安排巡查，也有人拍下来路。","回拨社区，或回看门前录像"],
	"D4-01/camera":["来时的路","他们是怎么走到这里的？","门口的镜头还留着来路。","回看门前录像，在三人同框时点人影"],
	"D4-01/callback":["今天的安排","这趟检查是谁安排的？","有没有一份独立的派工记录？","用通讯录回拨社区，问今天的工单"],
	"D4-01/answer":["门还关着","现在要请他们进来吗？","把登记表和录像放在一起看。","回到门边，隔门答复或开门"],
	"D4-02/route":["出门之前","今天能从哪里出去？","巡查员说的路，现在还能走吗？","对照巡查消息和监控，确认出门路线"],
	"D4-04/sweep_lower":["屋里静了","它们走过哪些地方？","地上还有水迹吗？","低头查看楼梯上的脚印"],
	"D4-04/bedroom":["脚印的尽头","最后一步落在哪间屋？","挑一间卧室，找找和平时不同的地方。","看看西卧的电视、南卧床脚或北卧枕头"],
	"D5-01/siege":["电视播完了","街上现在是什么样？","从楼上找一扇看得见街道的窗。","到北窗往外看，停一会儿"],
	"D5-02/folder":["地下的路","屋里还有别的出口吗？","车库里收着旧的检修资料。","打开车库的柜子，拿走蓝色文件夹"],
	"D5-02/indicator":["图上的起点","图上那条线从家里哪里开始？","找找和图纸上相同的指示窗。","查看一楼卫生间活地板旁的指示窗"],
	"D5-02/route":["两条线","哪条线通向车站？","图纸上的记号能和实物对上吗？","到活地板旁展开蓝图，核对闸门"],
	"D5-03/plate":["井下检修台","这是图上的哪一段？","找一找工人留下的编号。","在检修台前看清铭牌上的段号"],
	"D5-05/both":["该动身了吗","出发前还差什么消息？","白天那段播报还留着。","在扩音器旁对照录音，或查电池收音机"],
	"D5-05/radio":["另一条线","还有哪一路能收消息？","不接墙上那根线的那台呢？","到洗衣机旁，听电池收音机的正式频道"],
	"D5-05/archive":["白天的原话","电视里当时是怎么说的？","墙边还能回听白天的通告。","在扩音器旁调出白天的录音作对照"],
	"D5-05/wait":["出发之前","哪一句能决定出发时间？","再听一次，留意批次和集合地点。","在收音机旁等通知，或打开盖板下去看看"],
	"D5-07/power":["只够一路","想把最后的电留在哪里？","看一眼床边，再看看门口。","在分电器上选床边照明或门外监控"],
	"E-01/sign":["岔路","哪条路通向接应点？","井下带回来的纸上还有印子。","看拓印上的路段编号，按下同号的键"],
	"E-02/answer":["站台来电","电话里的人知道我们来了？","听完以后，找个熟悉的号码。","在左桌接听，再用通讯录回拨社区"],
	"E-02/train":["07 号门","这一班接的是我们吗？","把车窗和开门键都看一遍。","比对终端记录，选一侧开门或放行"]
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
			if d.has("ask") and not b.has("door"): return "D1-03/door"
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
			if not d.has("camera") and not d.has("callback"): return "D4-01/sources"
		"D4-04":
			if task in Rules.Work.TRACES: return "D4-04/bedroom"
		"D5-05":
			if not d.has("wire") or b.has("broadcast_choice") or f.get("correction_published",false): return ""
			if not d.has("archive") and not d.has("radio"): return "D5-05/both"
			return "D5-05/"+Rules.refuge_goal(f)
		"D5-07":
			if d.has("record") and not b.has("power_priority"): return "D5-07/power"
		"E-02":
			var trip=w.get("evacuation",{})
			if trip.has("knock_at") or (task=="answer" and trip.get("line",{}).get("invited",false)): return ""
			if d.has("medical") and not d.has("train"): return "E-02/train"
	var id=str(f.event)+"/"+task
	return id if CARDS.has(id) else ""

func tick(view: Dictionary,task: String,delta: float,meters: int):
	var f=view.five_day
	var next=select_key(f,task)
	var now=float(f.get("elapsed",0.))
	var changed=next!=key or seed!=view.get("seed",0) or now<elapsed or f.done.size()!=count or task!=focus
	seed=view.get("seed",0); elapsed=now; count=f.done.size(); focus=task; key=next
	if changed:
		level=0; age=0.; best=-1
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
	return level==0 and key in ["D1-02/threshold","D1-03/window","D1-05/window","D1-05/bag","D1-05/receipt","D2-02/admin","D2-02/voice","D2-03/empty","D3-02/label","D4-04/sweep_lower","D5-01/siege","D5-02/folder","D5-03/plate"]
