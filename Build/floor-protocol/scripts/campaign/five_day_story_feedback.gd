extends RefCounted
const EastSignal=preload("res://scripts/campaign/east_signal.gd")
const Door=preload("res://scripts/campaign/door_conversation.gd")
## Authored event/task routing. No punctuation or keyword-based speech guessing.
const Sequences=preload("res://scripts/dialogue/story_speech_sequence.gd")
const OWN_WORDS="帆布我等机器停了再取。"
const SPOKEN={
	"D1-01/ask":[["周师傅","是我，老周，住 103 的。你刚才说家里断网了，我来给你看看。"]],
	"D1-01/pliers_request":[["周师傅","扣子断了，卡不住了。换个头就行。钳子递我一下……一〇一昨晚有人说抄表，她没敢开门。我赶下去时楼道已经空了。"]],
	"D1-01/network":[["周师傅","行了。有事再找我。"]],
	"D1-02/parcel":[["驿站快递员","取件码对，101面单。箱子有点大，你用两只手抱好。"]],
	"D1-02/question":[["张阿姨？","回来了呀。来，阿姨给你开门。拿回来啦？放我家，进来喝杯茶，歇会儿。"]],
	"D1-02/pressure":[["玩家","短信不是让我放我家？"],["张阿姨？","都到这儿了，还搬回去干什么？给我吧。"]],
	"D1-02/excuse":[["张阿姨？","有什么急事？喝口水再走……那你一会儿过来啊。"]],
	"D1-02/private_call":[["张阿姨 · 原号码","拿到了？先放你那儿啊，我今天肯定回不来。"]],
	"D1-03/ask":[["张阿姨？","是我。你拿回来那个快递，给我吧。我都过来了。开一下门，就拿个东西。"]],
	"D1-04/incoming":[["社区值班员","喂，张阿姨让你帮忙拿快递，是吧？我是社区值班的。家里人都在吧？有没有伤着？你用原来存的那个号，挂了打过来，今天我值班。"]],
	"D1-04/callback":[["社区值班员","张阿姨还在城西。那边有她的登记，我刚跟她通完电话，人没回来。没有摄像头的话装两个吧，一个照门口，一个照侧边窗户。"]],
	"D1-05/flashlight":[["许店长","电池装好了，你按一下。"]],
	"D1-05/flashlight_lit":[["许店长","别照我眼睛。对，就这个。"]],
	"D1-05/refuse":[["许店长","我问他话，他怎么一直盯着你？"]],
	"D1-05/paper_map":[["许店长","认得回去的路吧？这个拿着。"]],
	"D2-01/delivery_spoken":[["真实快递员",Sequences.COURIER[2].text]],
	"D2-01/carton":[["快递员？","箱子是借的。隔着门哪看得清，你开一下。"]],
	"D2-02/ticket":[["洗衣房管理员","票给你，4号。外套放自助机，帆布就在旁边干衣机里。"]],
	"D2-02/load":[["玩家",OWN_WORDS]],
	"D2-02/machine_stop":[["员工间内 · 未核验的声音","洗好了，进来拿吧。"],["洗衣房管理员","谁在里面？"]],
	"D2-02/echo":[["员工间内 · 未核验的声音",OWN_WORDS]],
	"D2-02/leave":[["洗衣房管理员","听见声音，也先看看人在哪儿。"]],
	"D2-03/register":[["加油站值班员","应急电源给你们留着。先帮我把外头那箱移到窗口旁。价牌屏坏了，那上面的数不对。"]],
	"D2-03/cart":[["检修位 · 未核验的声音","这儿漏了！来个人！"]],
	"D2-03/manager":[
		["玩家","店长，刚才有人喊「这儿漏了，来个人」。人呢？"],
		["加油站店长","下午一点，有个开出租的来补胎，是喊过这么一声。"],
		["加油站店长","可那都过去一个钟头了。他一直在那儿喝茶呢。"],
		["加油站店长","我敲了半天玻璃，你都没理我。"],
		["加油站店长","刚才喊「来个人」的……是你啊。"]
	],
	"D2-03/power":[["加油站值班员","回去先充满。带手机、摄像头够了，大电器带不动啊。"]],
	"D2-04/call":[["周师傅 · 电话指导","灯又坏了。我这边还没弄完，走不开。换的东西都在维修箱里，你到了给我打电话，我跟你说怎么弄。"]],
	"D2-04/isolate":[["周师傅 · 电话指导","等它亮了再拆。"]],
	"D2-04/module":[["周师傅 · 电话指导","对，卡扣往你这边扳。"]],
	"D2-04/light":[["周师傅 · 电话指导","亮了吗？"]],
	"D2-04/chase_call":[["玩家","有人追我！"]],
	"D3-01/ask":[["医院后勤","来领社区预约的干净帆布。领取单 H03-17……证件淋湿了。你打总机转护士站，林护士知道，我等着。"]],
	"D3-01/hospital":[["林护士 · 医院内线","今天在征集帆布，H03-17 是我们派出的后勤人员。他早上帮忙搬伤员，衣服还没来得及换。你们方便捐的话放门外就行。"]],
	"D3-01/donate":[["医院后勤","谢谢，我退到小路上，你放门外就好。"]],
	"D3-01/close":[["林护士 · 原频道","方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"]],
	"D3-01/decline":[["医院后勤","没关系，我问问下一家。"],["林护士 · 原频道","方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"]],
	"D3-02/trolley":[["林护士","放这张桌子。那边别放，脏的还没收。谢了，正等这个。有抓伤的，也有自己摔的。你往边上让让，车要过。"]],
	"D3-02/lane":[["林护士","被咬了会怎样还不知道，现在都先留院观察。"]],
	"D3-02/wheelchair":[["轮椅病人","护士，我老婆找着没有？她知不知道我在这儿？"],["隔离门外","护士，我老婆找着没有？她知不知道我在这儿？"],["林护士","先把门拉上。"]],
	"D3-02/extension":[["内线护士","病人的妻子在另一隔离区，正在接受观察，没有到这扇门外来。"]],
	"D3-02/record":[["林护士","要是真伤着了，记一下几点。送来时给我们看。"]],
	"D3-02/kit":[["林护士","这个带上。里面有张卡，怎么用都画着，别扔。这包是给住户备的，你拿着。"]],
	"D3-03/gather":[["披萨店主","坐。汽水都倒好了，碰一个吧。"]],
	"D3-03/pack":[["披萨店主","托着底，烫。"],["披萨店主","喂？……你说谁进去了？"]],
	"D3-03/window":[["社区广播",EastSignal.ADDRESS]],
	"D3-04/survivor":[[Sequences.GATE_VOICE,Sequences.GATE_WARNING]],
	"D3-05/weakness":[["周师傅 · 照片回访","玻璃旁边也得挡一下，从这儿能伸手进去。"]],
	"D3-05/release":[["周师傅 · 照片回访","外头那锁，罩子都烂了，得换。"]],
	"D4-01/ask":[["工作人员？","社区入户检查，旧通告还在这儿。"]],
	"D4-01/ask/neighbor":[["邻居？","都是一个小区的，我认识他。"]],
	"D4-01/phone":[["登记员？","给谁打电话？我们就是社区来的，后面还有好多家。"]],
	"D4-01/callback":[["社区值班员",preload("res://scripts/dialogue/after_hours.gd").BROKEN_CALL]],
	"D4-02/route":[["社区值班员","早上的三名来人已经离开。饭店、便利店和驿站这条有限路线可通行，办好就回家。主折叠门保持关闭，巡查已开放南侧人行门，夜间收回。现货当天自取，外地订单明早才到。"]],
	"D4-02/pickup":[["驿站员",preload("res://scripts/dialogue/after_hours.gd").LOAN_READY]],
	"E-02/receiver_stop":[["槐荫站接应员","先别过线。你们几个人？"]],
	"E-02/receiver_id":[["槐荫站接应员","槐荫站接应组。这是证件，编号在下面。"]],
	"E-02/receiver_wait":[["槐荫站接应员","好，你对。后面的人也都站到灯下来。"]],
	"E-02/train_pa":[["车内广播","本次列车开往 SAFE-07 安全区。请各位坐稳，行李放在座位下。需要医护人员帮助的乘客，请举手示意。"]]
}
const MIXED_ACTIVITY={
	"D1-01/admit":"尾号和物业报的一样，这才给老周开了门。屋里多了个我认得的人，总算能喘口气了。",
	"D1-02/threshold":"她说进来喝茶。倒水声响了，桌上唯一的杯子却是倒扣的。",
	"D1-02/enter":"", # Genuine contact owns the original notice, not task commitment.
	"D1-02/private_call":"拨通了张阿姨留在通讯录里的号码。",
	"D1-05/bag":"灯光照清了店外顾客手中的两节散装电池，没有手电筒。",
	"D1-05/receipt":"许店长翻出当日收银记录。",
	"D1-05/refuse":"窗外那人一直盯着我，沿街走远了。",
	"D1-05/paper_map":"纸地图收好了，手机没电也能看。背面有一行很重的铅笔字：「我一回头，红伞就停。再转回去，它又走了。」",
	"D2-01/label":"旧食品面单：速冻披萨。",
	"D2-02/ticket":"04 号票：外套放洗衣机，帆布从对面的烘干机取。",
	"D2-02/load":"04 号洗衣机转了起来。",
	"D2-02/admin":"她还在柜台数零钱。员工间里也有人用她的声音叫我。",
	"D2-02/voice":"我刚在机器前说过的话，门里一个字也没漏。",
	"D2-02/leave":"隔着店门，我还能看见她在柜台数零钱。",
	"D2-03/register":"送奶车掉不了头。店长去找电源，让我把蓄电池推回窗口白框。\n他还提醒我，02 岛的价牌坏了。",
	"D2-03/cart":"轮子一停，三号位就有人喊漏了。",
	"D2-03/empty":"最后一声响起时，我的喉咙也震了一下。再一眨眼，店长还在敲玻璃。",
	"D2-03/manager":"来补胎的司机一点钟喊过一回。现在他还在喝茶。\n店长说，刚才喊的是我。",
	"D2-03/power":"「铃一响，就别出脚步声。」\n便携电源的提手下，字迹透过了纸胶带。\n托盘里还有测电笔、固定带和备用线路模块。\n模块后头，老周塞了两块橡胶门楔。",
	"D2-04/call":"手机地图已标记便利店东侧巷道。",
	"D2-04/isolate":"测电笔确认断路。绿灯亮了。",
	"D2-04/module":"咔哒一声，新模块扣紧了。",
	"D2-04/light":"第一盏灯亮起。",
	"D2-04/escape":"最后一声砸在门上。门外突然安静了。",
	"D3-01/close":"我把门关好，绿箱子留在外面。",
	"D3-02/lane":"急救床已通过大厅通道。",
	"D3-02/wheelchair":"老钱的轮椅已经过了隔离门。\n门外，他的声音又问了一遍：「我老婆找着没有？」",
	"D3-02/record":"林护士用手指点了点卡片上填时间的那一格。",
	"D3-02/kit":"林护士把图示卡夹进医疗包，留下了护士站的频道。",
	"D3-03/pack":"店主把最后一炉装进纸盒，每人留了一份。",
	"D3-03/window":"人群挤向东门。天上倒过来的那排窗户，也亮了。",
	"D3-04/survivor":"扶起了白衣女人。她也往东门跑了。",
	"D3-05/weakness":"后门的玻璃一破，手就够得着锁扣。明天补块板。",
	"D3-05/release":"车库外头的锁罩烂了。明天得换。",
	"D4-02/pickup":"单子上还有一行：检修工具箱已送到一楼卫生间，就在储备箱旁。"
}
const SOURCES={
	"周师傅":["actor","repair"],"张阿姨？":["actor","aunt"],
	"驿站快递员":["node","parcel_courier"],"张阿姨 · 原号码":["phone","phone"],
	"物业值班员 · 原号码":["phone","phone"],"社区值班员":["phone","phone"],
	"许店长":["node","shop_staff"],"店外顾客？":["actor","shop_customer"],
	"快递员？":["actor","fake_courier"],"真实快递员":["actor","real_courier"],"快递站 · 原号码":["phone","phone"],
	"洗衣房管理员":["actor","laundry_admin"],"员工间内 · 未核验的声音":["device","five_laundry_back"],"玩家":["player","operator"],
	"加油站值班员":["actor","fuel_staff"],"检修位 · 未核验的声音":["site","fuel_inspection"],"加油站店长":["actor","fuel_staff"],
	"周师傅 · 电话指导":["phone","phone"],"周师傅 · 照片回访":["phone","phone"],
	"医院后勤":["actor","hospital_logistics"],"林护士 · 医院内线":["phone","phone"],"林护士 · 原频道":["phone","phone"],
	"林护士":["node","clinic_nurse"],"轮椅病人":["node","clinic_patient"],"隔离门外":["site","clinic_echo"],"内线护士":["phone","five_medical_phone"],
	"披萨店主":["node","pizza_host"],"社区广播":["device","pizza_radio"],"幸存居民":["actor","camp_survivor"],
	"槐荫站接应员":["actor","evac_receiver"],"车内广播":["device","train_pa"],
	"工作人员？":["actor","group_0"],"邻居？":["actor","group_2"],"登记员？":["actor","group_1"],"驿站员":["node","parcel_courier"]
}
static func door_reply(branches: Dictionary) -> Array:
	return ["张阿姨？","东西给我。"] if branches.get("aunt_exposed",false) else SPOKEN["D1-03/ask"][0]

static func handles(event: String,task: String="") -> bool:
	return event.begins_with("D1-") or event.begins_with("D2-") or event.begins_with("D3-") or event.begins_with("D4-") or event=="E-02" and task in ["receiver_stop","receiver_id","receiver_wait","train_pa"]

static func record(model,event: String,task: String,narrative: String,who: Dictionary,station: String) -> Dictionary:
	var key=event+"/"+task
	if key in ["D1-04/incoming","D1-04/callback"]: return {"activity":"","speech":[]}
	var line_id=str(who.get("door_line",key))
	var speech=SPOKEN.get(line_id,SPOKEN.get(key,[]))
	# Only the resident who phoned from the box already heard this line.
	# Keep the receipt and a different operator's first chance to hear it.
	if key=="D2-04/onsite": speech=SPOKEN["D2-04/isolate"]
	if key=="D2-04/isolate" and who.get("token","") in model.data.five_day.world.get("alley",{}).get("callbacks",[]): speech=[]
	if key=="D3-02/kit" and not model.data.five_day.world.get("clinic",{}).get("recorded",false):
		speech=SPOKEN["D3-02/record"]+SPOKEN["D3-02/kit"]
	if key=="D3-03/share":
		var memory=model.data.five_day.world.get("pizza",{}).get("souvenir")
		var album=preload("res://scripts/campaign/booth_album.gd")
		if memory==album.EMPTY: speech=[["披萨店主","……她以前就爱坐窗边。"]]
		elif memory==album.FRIENDS: speech=[["披萨店主","开业那天，你们这桌最热闹。"]]
	if key=="D1-03/ask": speech=[door_reply(model.data.five_day.branches)]
	# Keep the true per-campaign identifier in the utterance and evidence.
	if key=="D1-01/slip": speech=[["周师傅",Sequences.sentence("repair_slip",str(model.data.five_day.codes.repair))]]
	if key=="D1-01/callback": speech=[["物业值班员 · 原号码",Sequences.sentence("repair_callback",str(model.data.five_day.codes.repair))]]
	# These existing bodies contain only the authored utterance, including the
	# current order suffix. Their routing is explicit rather than text-derived.
	var courier_speakers={"D2-01/ask":"快递员？","D2-01/station":"快递站 · 原号码"}
	if courier_speakers.has(key): speech=[[courier_speakers[key],narrative]]
	var activity=str(MIXED_ACTIVITY.get(key,"" if not speech.is_empty() else narrative))
	# Keep physical outcomes (e.g. the pen stopping) as activity. The words
	# actually chosen are speech, even when the visitor doesn't answer.
	if Door.WORDS.has(line_id): speech=[["玩家",Door.WORDS[line_id]]]+speech
	if not activity.is_empty(): model.record_activity("现场记录",activity,int(who.id),station)
	for line in speech:
		var source=SOURCES.get(str(line[0]),[])
		assert(source.size()==2,"Authored speech needs an explicit source: "+str(line[0]))
		var actor=0 if str(line[0]) in ["社区广播","车内广播","槐荫站接应员"] or key=="D2-01/delivery_spoken" else int(who.id)
		model.record_dialogue(str(line[0]),str(line[1]),actor,station,str(source[0]),str(source[1]))
		# These recordings run from the shared edit clock, including for
		# people far from the counter. Keep the replayable transcript.
		if key in ["D3-03/pack","D3-03/window"]: model.data.dialogue_log.back()["cinema"]="east"
		# The rule owner advances before recording the last spoken reply.
		# Distinguish that reply from speech inside the new assignment.
		var next=model.data.five_day.get("event",event)
		if next!=event:
			model.data.dialogue_log.back()["handoff_to"]=next
	return {"activity":activity,"speech":speech}
