extends RefCounted
## The two lines above the live action: what we're trying to do, and why.
## Use confirmed observations, never the next scene or a visitor's identity.
## Parallel jobs follow the local compass, not the first unfinished row.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")

static func story(f: Dictionary,focus: String="",facts: Dictionary={}) -> Array:
	var d: Dictionary=f.done
	var b: Dictionary=f.get("branches",{})
	var link=f.get("world",{}).get("watch_link",{})
	if not link.is_empty():
		match f.event:
			"D4-02": return ["备用电接通了","门外没有窗，卧室的镜头上\n怎么也有雨？"]
			"D4-03":
				if not f.world.get("intrusion",{}).get("inner_broken",true): return ["有人进了车库","楼下还有脚步声。\n守住自己的镜头，别开门。"]
				if facts.has("five_watch_rain"): return ["脚步上楼了","车库的线断了。白天往上流的\n那道水痕又出现了。"]
				return ["脚步上楼了","车库断线了。\n驿站和卧室的镜头还亮着。"]
			"D4-04": return ["稳住楼下的警报","手印往中间挪了。\n白环缩进金圈时合闸。"]
	match f.event:
		"D1-01":
			if d.has("network"): return ["送周师傅离开","网络恢复了，前门还开着。"]
			if d.has("pliers"): return ["确认网络恢复","接头换好了，得试试能否上网。"]
			if d.has("admit"):
				if f.get("world",{}).get("repair_tool",{}).get("requested",false):
					return ["协助修网","接头的卡扣断了，\n周师傅得用电线钳换接头。"]
				return ["协助修网","周师傅进屋了，\n得让他检查弱电柜里的线路。"]
			if d.has("callback"): return ["确认上门预约","物业报了工单尾号，\n对得上才是这次预约。"]
			if d.has("slip"): return ["核实维修工单","看清了单号，还得问物业\n今天派来的是不是他。"]
			if d.has("ask"): return ["核实来人身份","门外的人自称老周，\n得看看他带的维修单。"]
			if d.has("repair_sms"):
				if b.get("asked_about_knock",false): return ["等一等再开门","老周说他还在路口。\n刚才敲门的是谁？"]
				return ["核实来人身份","老周答应把单号举给你看。\n隔着门就能问。"]
			if d.has("data_pack"): return ["报修家中网络","宽带还没恢复，\n用手机流量请周师傅上门。"]
			if d.has("wifi_check"): return ["联系维修师傅","家里宽带断了，\n得用手机流量发报修消息。"]
			return ["恢复家中网络","信号满格，网页却打不开。\n住在 103 的老周会修。"]
		"D1-02":
			if d.has("escape"): return ["替 101 保管包裹","她在短信里特地嘱咐过，\n别把箱子搁在她家门口。"]
			if b.has("invitation"):
				if b.invitation in ["enter","speaker","accuse"]: return ["脱身回家","她追上来了！"]
				return ["带包裹回家","照短信说的，先放在你家。"]
			if d.has("threshold"):
				if d.has("private_call"): return ["两位张阿姨","电话里说回不来。\n眼前这位在倒茶，杯底却朝上。"]
				return ["留在门槛外","听得见倒茶声。\n可桌上唯一的杯子倒扣着。"]
			if d.has("private_call"): return ["辨认眼前的人","原号码接通了。\n她说今天肯定回不来。"]
			if d.has("question") or d.has("pressure"): return ["听听她怎么说","短信让你把包裹带回家，\n她却要你送进 101。"]
			if d.has("parcel"): return ["替 101 保管包裹","张阿姨不在家，\n箱子先放在你那儿。"]
			if d.has("sms"): return ["帮张阿姨取件","她在城西照顾人，今天回不来。"]
			return ["101 的消息","昨晚有人敲过 101 的门。\n那家的张阿姨发来了三条短信。"]
		"D1-03":
			if d.has("open"): return ["甩掉她","避开她的视线，躲好十秒。\n别当着她的面进柜。"]
			if d.has("board"): return ["准备更换玻璃","应急板只能暂时挡住破口，\n订玻璃还缺窗框尺寸。"]
			if d.has("window"): return ["封住侧窗","玻璃碎了，锁门也挡不住人。"]
			if d.has("refuse"):
				if f.get("world",{}).get("window",{}).get("broken",false): return ["检查侧窗","前门没开，侧面却传来碎裂声。"]
				return ["留意屋外动静","你没有开门，她还在屋外。"]
			if d.has("ask"):
				if b.get("aunt_exposed",false): return ["要开门吗","又是追你的那个声音。\n这回只说了句「东西给我」。"]
				return ["要开门吗","她明明让你代管箱子，\n门外的人却说现在就要取。"]
			if b.get("aunt_exposed",false): return ["门又响了","刚才还在躲她。\n箱子才放下，外头就有人敲门。"]
			return ["门又响了","101 的箱子刚放上餐桌，\n就有人敲门。"]
		"D1-04":
			if d.has("callback"):
				var title="订玻璃和摄像头" if b.get("broken_window",false) else "补上监控"
				return [title,"趁家里有电，先把手机充满。\n备个充电宝，停电也能充。"]
			if d.has("incoming"): return ["核实社区来电","他说自己在社区值班。\n用原号码再问一次受理号。"]
			if b.get("door")=="open": return ["陌生来电","刚甩开她，手机就响了。\n这个号码没存过。"]
			if b.get("window_measured",false): return ["陌生来电","量完侧窗，手机响了。\n来电号码不在通讯录里。"]
			return ["陌生来电","屋外刚静下来，手机就响了。"]
		"D1-05":
			if d.has("store"): return ["休息到天亮","今晚的照明有了，门也关好了。"]
			if d.has("paper_map"): return ["带手电回家","地图收好了，天也黑透了。"]
			if d.has("refuse"): return ["准备回家","街区还没来电，\n手机没电时得靠纸地图认路。"]
			if d.has("bag") and d.has("receipt"): return ["留在店里","袋里只有电池，\n小票上也只有你这支手电。"]
			if d.has("bag"): return ["核实换货要求","他要换手电，袋里却只有电池。"]
			if d.has("receipt"): return ["核实换货要求","今天只卖出一支手电，\n那他带来的是什么？"]
			if d.has("flashlight"):
				if f.get("world",{}).get("actors",{}).get("shop_customer",{}).get("shop_line",0)>0:
					return ["核实换货要求","窗外的人说刚买的手电坏了。"]
				return ["查看店外动静","手电亮了，能看清窗外了。"]
			return ["停电了","底座没电，手机得用充电宝。\n照明就靠便利店的手电了。"]
		"D2-01":
			if d.has("open") and not d.has("escape"): return ["甩掉假快递员","绕过拐角，避开视线十秒。\n别当着他的面进柜。"]
			if b.has("courier") and not d.has("station"):
				return ["核实配送情况","门外的包裹没签收。\n问驿站：摄像头装在哪种箱里？"]
			if d.has("receive"):
				if b.get("broken_window",false) and not d.has("glass") and (focus in ["shards","glass"] or d.has("entry_camera") and d.has("side_camera")):
					return ["修复侧窗","玻璃到了，可以换下应急板了。"]
				if d.has("entry_camera"): return ["补上侧院盲区","前门能看见了。\n人要是绕到侧窗呢？"]
				if d.has("side_camera"): return ["补上门前盲区","侧院能看见了。\n前门还只有一只猫眼。"]
				return ["装好监控","昨天看不清来人的路。\n一台看前门，一台看侧院。"]
			if d.has("real_label"): return ["取回订货","台阶上灰纸箱的单号对上了。"]
			if b.has("courier"): return ["找对快递箱","驿站说货装在灰纸箱里。\n还要对一遍订单尾号。"]
			if d.has("station") and d.has("label"): return ["核对送货人","驿站说是灰纸箱，\n门口的人拿的却是保温箱。"]
			if d.has("station"): return ["核对上门快递","驿站说摄像头装在灰纸箱里。"]
			if d.has("label"): return ["核对送货人","他说送摄像头，\n面单上却写着速冻披萨。"]
			if d.has("ask"): return ["核对上门快递","他知道你买了什么。\n先别急，订单上还有单号。"]
			return ["谁来送货","昨天盼着摄像头快点到。\n今天，得先认清送货的人。"]
		"D2-02":
			if d.has("latch"): return ["离开洗衣房","正门开了。\n别替里面的人开门。"]
			if d.has("voice"): return ["封住员工间","「帆布我等机器停了再取。」\n这话刚才只有你说过。"]
			if d.has("admin"): return ["听清门后的声音","管理员就在柜台。\n刚才是谁叫你进去的？"]
			if d.has("coat"): return ["找到管理员","衣服都取完了。\n怎么还有一件？"]
			if d.has("cloth"): return ["取回外套","04 号洗衣机自己开了。\n衣领上缝着你的名字。"]
			if d.has("load"): return ["取走帆布","外套在洗。另一边的干衣机\n也贴着 04。"]
			if d.has("ticket"): return ["认准 04 号","湿外套要洗，帆布要带走。\n两台机器用的是同一个号。"]
			return ["洗衣房的托付","社区请你帮忙洗件外套，\n再把一块干净帆布带回家。"]
		"D2-03":
			if d.has("power"): return ["带电源回家","提手下面粘着一条胶带：\n「铃一响，就别出脚步声。」"]
			if d.has("isolate"): return ["回窗口取电源","托盘推出来了。老周的工具和\n两枚门楔也在里面。"]
			if d.has("rollcall") or Rules.Forecourt.precleared(f):
				if f.get("world",{}).get("fuel",{}).get("obstructed",false): return ["闸停了","闸下的人先退到黄线外。\n里面的人沿车身从北口出来。"]
				if Rules.Forecourt.attendant(f): return ["值班员在关闸","「是我喊的。可那是下午一点啊。」\n身后的钟已经两点了。"]
				if d.has("rollcall"): return ["帮忙关上三号闸","两位师傅早带着轮胎走了。\n别再让人循着喊声进去。"]
				return ["帮忙关上三号闸","人已经出来了。手柄在闸外。"]
			if d.has("manager"):
				if not Rules.Forecourt.checked(f).is_empty(): return ["还有一个人呢","一个人已经签退了。另一张卡呢？\n也可以直接问问司机。"]
				if facts.has("five_line_101"): return ["这是谁家的内线","价牌上的 101 不对。\n按纸单重拨，或回去问司机。"]
				return ["问问等车的人","店长指向茶壶旁的司机。\n他从下午一点等到了现在。"]
			if d.has("empty"): return ["敲玻璃的人","三号位还是那辆黄出租。\n问问店长，刚才是谁在喊。"]
			if f.get("world",{}).get("fuel",{}).has("road"):
				var road=f.world.fuel.road
				if road.wave<0.: return ["倒过来的公路","顺着逆流的雨，靠近黄出租。"]
				return ["第三声","有人在敲玻璃。" if road.called else "「来个人。」"]
			if d.has("cart"): return ["谁在喊漏气","回头看看三号位。\n黄出租旁边，好像有人在喊。"]
			if d.has("register"): return ["给送货车让条路","握住黄把手，把备用蓄电池\n推到窗口旁的白框里。"]
			if "D2-01" in f.get("history",[]): return ["别让监控也断电","今晚可能又停电。西门外的\n加油站给两个镜头备了电源。"]
			return ["领取应急电源","今晚可能停电，社区在西门外\n加油站的窗口代发电源。"]
		"D2-04":
			if d.has("escape"): return ["楼梯那边","门外没了声音。楼梯转角多了一扇门。"]
			if d.has("light"):
				var alley=f.get("world",{}).get("alley",{})
				if alley.get("arrived",false): return ["门外的脚步","她跟到了家门口。"]
				if d.has("wedge"): return ["跑回家","铁门只能挡她一会儿。"]
				if alley.get("loose",false): return ["跑回家","她还在追。冲进家门！"]
				if int(alley.get("lamps",0))<3: return ["第三盏灯","巷子尽头有人。"]
				return ["跑回家","穿过铁门，别在路口停下。"]
			if d.has("call"): return ["给后巷送电","便利店后巷又黑了。\n周师傅会教你怎么用测试器。"]
			return ["老周的电话","电源刚充满。来电是老周，\n头一天上门修网的那位。"]
		"D3-01":
			if d.has("place"): return ["交接帆布","布在绿箱里。\n等你关好门，他才会来拿。"]
			if d.has("donate"): return ["交接帆布","说好了，他把箱子放下，\n退到小路上，你再开门。"]
			if d.has("hospital"): return ["要把布给他吗","H03-17 对上了。洗衣房带回的\n蓝边帆布，要留在家里吗？"]
			if d.has("ask"): return ["核实领料人","他和老周一样，说可以等。\n衣服湿透了，领条还有编号。"]
			if facts.has("five_red_cord"): return ["又有人来敲门","昨晚的红绸还在腕上。\n这回响的是前门。"]
			return ["确认访客来意","昨天带回的帆布还在。\n一早就有人敲门。"]
		"D3-02":
			if d.has("record"): return ["收好伤情卡","林护士特意空出一格。\n真伤了，得记下几点。"]
			if b.get("visit_line")=="guilan": return ["老钱听见了","他又添了一下。林护士在楼下\n留了个应急包，走前记得拿。"]
			if b.get("visit_line")=="repeat": return ["谁在学老钱说话","先下楼找林护士。\n她还留了个应急包给你。"]
			if Rules.prior_lesson(f): return ["收好应急包","林护士把伤情卡夹在了包里。\n时间那格，还空着。"]
			if d.has("visit_note"): return ["哪头是桂兰？","三楼，红椅子旁有部病房电话。\n想想桂兰是怎么敲窗的。"]
			if d.has("extension"): return ["桂兰留了张照片","上二楼，正对楼梯的 204 窗口。\n照片底下有张留言单。"]
			if d.has("door"): return ["桂兰在哪儿？","走药房旁的侧门回大厅。\n挂号窗口旁边有部院内电话。"]
			if d.has("wheelchair"): return ["关上隔离门","轮椅上的人刚开口，\n门外就有人重复了那句话。"]
			if d.has("label"): return ["护送病人","签收牌上贴着「06 床找桂兰」。\n老钱还坐在轮椅上等着。"]
			if d.has("lane"): return ["核对签收号","担架过去了。签收牌上的\nH03-17，早上在领条上见过。"]
			if d.has("trolley"): return ["给担架让路","物资车到桌边了。\n林护士叫你往旁边让一让。"]
			if d.has("cargo"): return ["把物资送进去","蓝带底下压着封给老钱的信。\n先把车推到大厅右边的收货处。"]
			if b.get("donation")=="decline": return ["帮医院送货","帆布留在家里了。林护士还缺人\n把医院门口的密封用品推进去。"]
			if f.get("world",{}).get("hospital_visit",{}).get("collected",false):
				return ["帮医院送货","布交给后勤了。林护士另托你\n把门口那车密封用品推进去。"]
			return ["帮医院送货","林护士想请你搭把手。\n医院门口还有一车密封用品。"]
		"D3-03":
			if d.has("pack"): return ["街口传来广播声","电话响了。店主只问了一句：\n「你说谁进去了？」"]
			if d.has("share"): return ["给路上留一份","最后一炉，\n店主说要给大家带上。"]
			if d.has("gather"): return ["一起吃晚饭","汽水倒好了。今天他请客。"]
			return ["趁热吃","忙完医院的事，小满披萨来电。\n明天歇业，窗边那桌留给你们。"]
		"D3-04":
			if d.has("close"): return ["锁好东门","主门已合上，侧门还没锁。"]
			if d.has("track"): return ["关上东门","车挪开了，门轨已经腾空。"]
			if d.has("arrive"): return ["守住东门","车卡住了门轨，门关不上。"]
			return ["撤回小区","广播让大家走东门。\n街上的人都往那边跑。"]
		"D3-05":
			if focus=="rest": return ["准备过夜","门框已加固，睡前还得关好门。"]
			if focus in ["weakness","release"]: return ["找出门锁弱点","门框加固了，锁扣还露在外面。"]
			if not d.has("materials"): return ["加固四道门","东门合上了。老周昨天说过，\n配件就放在你家车库。"]
			if Rules.Work.template_ready(f): return ["套用第一扇的孔距","对好门框就能装。\n听见咔哒一声，锁扣就落下了。"]
			return ["加固四道门","东门挡住了人群，\n家里的薄门未必撑得住。"]
		"D3-06":
			if d.has("rest"): return ["查明窗边异响","刚躺下，窗边就传来呼吸声。"]
			if d.has("shutter") and d.has("glass") and d.has("bolt"): return ["回卧室休息","破口堵住了，插销也换好了。"]
			if d.has("dispose"): return ["修补入口","污染物已清走，门窗还有破损。"]
			if d.has("wrap"): return ["清走污染物","抱到家门口，两个垃圾桶都能放。"]
			if d.has("chicken"): return ["清走污染物","饮水机前那只鸡没了头。\n用车库的包装布把它裹起来。"]
			if d.has("breach"): return ["查看车库内门","后门玻璃碎了。\n车库那头也响了一声。"]
			return ["查明夜里异响","刚加固的是门框。\n老周说能从碎玻璃旁够到锁。"]
		"D4-01":
			if d.has("open") and not d.has("escape"): return ["甩开追兵","被盯上的人各自躲满十秒。\n别当着追你的人进柜。"]
			if d.has("slit"):
				if not d.has("callback"): return ["核实入户检查","三人已经走远。\n今天的工单，社区能查。"]
				return ["核对三人的来路","社区没派人来。门前录像里，\n他们从哪边过来的？"]
			if b.has("visitors"):
				if f.get("world",{}).get("group_visit",{}).get("slit",false): return ["守住入口","观察缝合上了，脚步还没走远。"]
				return ["守住入口","来人还在外面，别留下观察缝。"]
			if d.has("camera") and d.has("callback"): return ["决定是否开门","表上写独行，录像里三人同路。\n社区今天只在室外巡查。"]
			if d.has("camera"): return ["核实入户检查","登记表上写着「同行：无」。\n录像里，三人却走了同一条路。"]
			if d.has("callback"): return ["核实入户检查","社区说只在室外巡查。\n门口三个人却都要进屋。"]
			if d.has("ask"): return ["三份证词","他们都说认识对方。\n还有谁能证明？"]
			if facts.has("five_hot_rice"): return ["查明访客来意","昨晚席签上写着「当值人」。\n天一亮，门前来了三个人。"]
			return ["查明访客来意","窗边的气声停了。\n天一亮，门前来了三个人。"]
		"D4-02":
			if Rules.Run.waiting(f) and not d.has("food") and focus in ["pickup","food"]:
				return ["去驿站取面包","昨天的帆布做成了担架。\n林护士把回礼捎到驿站了。"]
			if focus=="pickup" and not f.get("world",{}).get("preparation",{}).has("supplement"): return ["这一趟能办完","驿站按 R 代购水和面包。\n按 E 领设备，不收钱。"]
			if focus=="cache" and "garage" not in f.get("world",{}).get("preparation",{}).get("viewed",[]): return ["先看车库监控","看清卷帘底下的缝。\n其他机位让它自己查。"]
			return preparation(d,focus)
		"D4-03":
			if d.has("record") and facts.has("five_watch_shadow"): return ["门外还有谁","红伞一停，门上的手也停了。\n还有哪扇门没看过？"]
			if d.has("record"): return ["确认卧室外情况","切到卧室门外的实时画面。\n看清人影，别开门。"]
			if d.has("wake") and f.world.get("intrusion",{}).get("inner_broken",false): return ["车库断线了","手机存下了断线前的画面。\n找到人影跨进车库的那一刻。"]
			if d.has("wake"): return ["追查敲击声","醒来后敲击声还在，\n车库监控也许拍到了什么。"]
			return ["床边的人","北窗的木帘没响过。\n屋里怎么还有人？"]
		"D4-04":
			if d.has("repair"): return ["准备继续过夜","脚印断了，去清点物资。" if not d.has("cache") else "破口堵好了，储备也清点过了。"]
			if focus in ["patch_back","patch_side"] and Rules.Work.patch_needed({"five_day":f},focus.trim_prefix("patch_")): return ["补上缺口","从一楼箱里拿一组维修材料。"]
			if d.has("repair_shutter") and d.has("repair_inner"): return ["湿脚印上楼了","顺着脚印，挑一间卧室看看。"]
			if d.has("signal") and d.has("close"):
				var repairs=Rules.Work.work_progress({"five_day":f}).get("bars",[[0,2]])[0]
				return ["修门并搜屋","还要 %d 组维修材料。\n一楼卫生间，洗衣机旁。"%(repairs[1]-repairs[0])]
			if d.has("signal"): return ["封住回头路","机器狗失联了。\n它们随时可能折返。"]
			if focus=="close": return ["封住回头路","它们出了车库，随时会折返。"]
			if d.has("distance"): return ["盯住北巷","它们跟到了北巷，\n得看清它们会不会折返。"]
			if d.has("outside"): return ["把它们引远","它们跟着响声出去了，\n还没离开住宅附近。"]
			if d.has("bot"): return ["把它们引出屋","侧院警报已响，\n得让它们跟着外面的声音走。"]
			if d.has("clear"): return ["把它们引出屋","脚步声下楼了，\n机器狗能把响声带到院外。"]
			if d.has("fixed") and facts.has("five_watch_alarm"): return ["手印没了","画面里看不见，不代表它走了。\n听听脚步停在哪一层。"]
			if d.has("fixed"): return ["等脚步下楼","楼下警报响了。\n先看门前有没有人留下。"]
			return ["引开卧室外的人","试响过的铃就在楼下。\n先让他们离开卧室门口。"]
		"D5-01":
			if d.has("broadcast"): return ["看看北窗外","零点半只是预计时间。\n出发前，电台还会报批次。"]
			if facts.has("five_cut_shadow"): return ["清晨的电视声","剪了红线，影子跟回了家。\n北巷的画面却始终没回来。"]
			return ["清晨的电视声","北巷的画面断了一夜。\n天刚亮，电视里响起了提示音。"]
		"D5-02":
			if d.has("route"): return ["检查活地板","两条路都通到脚下。\n盖板靠三处锁扣撑着。"]
			if d.has("indicator"): return ["查清地下闸门","地铁闸没电了，\n得对照图纸找出它的位置。"]
			if d.has("folder"): return ["检查地下通道","图上通往地铁的路，\n始于一楼卫生间的活地板。"]
			return ["寻找地下退路","街上走不通。社区说你家下面\n有一条检修道，能通到地铁。"]
		"D5-03":
			if d.has("rubbing"): return ["安全返回地面","拓印拿到了，井口未必安全。"]
			if d.has("crank"): return ["带回区段凭证","闸锁上了。地下有岔路，\n得把这里的段号带回去。"]
			if d.has("module"):
				if f.get("world",{}).get("well_repair",{}).get("call_sent",false):
					return ["锁紧地铁闸","「好了，上来吧。」\n可最后一段还没锁上。"]
				return ["锁紧地铁闸","旁路刚通电。等红针回位，\n最后一段得手摇。"]
			return ["给地铁闸送电","图上有条旁路，开关在井下。\n梯笼一次只能下去一个人。"]
		"D5-04":
			if d.has("bar"): return ["守住避难间","黄环横杆顶住了旧锁座。\n还差卫生间这道门。"]
			if d.has("cache"):
				var stock=f.get("world",{}).get("reserve",{}).get("goods",{})
				if int(stock.get("parts",0))<2: return ["守住避难间","剩下的材料得留给锁销。\n进卫生间，锁好内门。"]
				return ["守住避难间","旧锁座锈了。锁门前还可以\n加一道黄环横杆。"]
			if d.has("delay"): return ["转移物资","脚步声远了一点。\n趁现在把东西搬到活地板旁。"]
			return ["转移到卫生间","锁上的是地铁闸。\n市政那一头还通着。"]
		"D5-05":
			if Rules.platform_sealed(f): return ["退路被封","栅栏已经落到底。"]
			if b.get("broadcast_choice")=="descend":
				if d.has("inspect"): return ["撤回避难间","没有接应列车，批次屏是空的。\n可人已经排好了队。"]
				if f.get("correction_published",false): return ["回去听新通告","楼上的收音机有新消息。\n不必走到站台才回头。"]
				return ["核实接应列车","喇叭说车快开了。\n白线外就能看清轨道。"]
			if not d.has("wire") and f.get("correction_published",false): return ["核对两路通知","有线通知已经播完。\n收音机也收到了新通告。"]
			if not d.has("wire"): return ["提前响起的喇叭","白天说预计零点半。\n还没到点，墙上的喇叭就响了。"]
			if d.has("correction"): return ["留在卫生间","六点才走。盖板还扣着。"]
			if f.get("correction_published",false): return ["核实最新通告","正式频道报时了。\n听清这次的通告编号。"]
			if d.has("back"): return ["等候正式通知","活地板又扣好了。\n电池收音机还能用。"]
			if d.has("archive") and d.has("radio"): return ["第几批？","电视说会报批次，电台还在待命。\n喇叭只说了「本批人员」。"]
			if d.has("radio"): return ["核实撤离时间","墙上的喇叭催人上车，\n正式频道却还在播待命。"]
			if d.has("archive"): return ["到底听谁的","电视说先核验，喇叭说免检。\n它还让人关掉收音机。"]
			return ["提前撤离？","喇叭催人去二号站台，\n还叫大家关掉其他通信设备。"]
		"D5-06":
			if d.has("release"): return ["锁紧活地板","手臂抽出来了，盖板还没锁。"]
			if d.has("pin"): return ["挣脱拉扯","横杆压住了，手臂却被拽住。"]
			if b.get("extra_bar",false): return ["压住活地板","黄环横杆还撑得住一会儿。\n旧锁座那边又往上顶了！"]
			return ["压住活地板","六点才走。\n锈掉的那一角先翘起来了！"]
		"D5-07":
			if d.has("comfort"): return ["守到天亮","伤者安顿好了，等清晨的广播。"]
			if b.get("power_priority")=="power_camera": return ["安顿伤者","门外还能看监控。\n床边只剩一支手电。"]
			if b.get("power_priority")=="power_light": return ["安顿伤者","床边的灯保住了。\n门外得靠耳朵听。"]
			if d.has("record"): return ["分配剩余电力","余电不够同时照明和维持监控。"]
			if d.has("dress"): return ["记录伤情","卡上留给时间的那一格，\n填的是被咬的时刻。"]
			var care=f.get("world",{}).get("medical_care",{})
			if care.get("outside_voice",false): return ["照顾伤者","门外的人也在问「伤哪儿了」。\n门不用开。"]
			if care.get("guidance","")=="card": return ["处理前臂咬伤","医疗包里那张图示卡，\n现在用得上了。"]
			return ["处理前臂咬伤","守住了盖板，手臂却被咬伤。\n林护士给的医疗包就在手边。"]
		"E-01":
			if d.has("sign"): return ["全员过桥","桥面有水，先扶稳。\n人和工具箱都得过到对岸。"]
			if d.has("steps"): return ["找对岔路","脚步声留在了闸后。\n井下带回的拓印上有段号。"]
			if d.has("open"):
				if f.get("world",{}).get("evacuation",{}).get("route",{}).get("gate_secured",false):
					return ["停步，回头看","铁闸落锁了。\n站着不动，听听还有几步。"]
				return ["穿过地铁闸","最后一个人过去，闸才会落锁。\n别把工具箱留在这头。"]
			if d.has("observe"): return ["只开地铁闸","市政那头的隔离栅落下了。\n井下修好的旁路现在能用了。"]
			if d.has("radio"): return ["检查地下通道","批次记下了。昨晚还开着的\n那道市政隔离栅呢？"]
			return ["确认出发批次","六点了。昨夜只更正了时间，\n还得听清这次让谁走。"]
		"E-02":
			var trip=f.get("world",{}).get("evacuation",{})
			var call=trip.get("line",{})
			if d.has("board"):
				if not trip.get("waiting",[]).is_empty(): return ["等同伴回来","车上还给他留着座位。\n人齐了再走。"]
				if not trip.get("junction",{}).get("film",{}).is_empty(): return ["过闸了","人到齐了。前面就是 SAFE-07。"]
				if float(trip.get("ride_seconds",0))>=preload("res://scripts/campaign/five_day_train_departure.gd").DURATION:
					return ["认准下车站","站名、灯的形状和数量都要对。\n没看准就留在车上，等下一圈。"]
				if float(trip.get("watch",{}).get("gone",-1))>=0.:
					if call.get("returned",false): return ["票剪好了","剪票声停了。走道又空了。"]
					return ["车厢安静了","刚才那阵脚步声停了。\n座位上的人，一个都没少。"]
				if trip.get("card_return",{}).get("returned",false):
					return ["收好伤情卡","原来的伤情卡拿回来了。\n到 SAFE-07 还要交给医生。"]
				return ["前往安全区","人到齐了，车门正在合上。\n伤情卡还在护士手里。"]
			var missed=trip.has("knock_at")
			if d.has("medical") and d.has("train"):
				return ["带上箱子，登车","你松了手。里面那只手没有松。" if missed else "人点齐了，07 号门亮了绿灯。"]
			if d.has("medical"):
				if missed: return ["换另一侧开门","玻璃里面，有人也按了一次。"]
				return ["去 07 号门","站里的终端说，\n来接我们的应该是辆空车。"]
			if d.has("train"): return ["去医务岗点名","开关解锁了。护士还得见到伤者，\n核对那张伤情卡。"]
			if d.has("terminal"): return ["交伤情卡给护士","07 号门通了电。\n开车前，护士要当面点一次名。"]
			if d.has("answer"): return ["点亮引导灯","回拨核准了口令和人数。\n去右桌查接应车的车号。"]
			if d.has("route"):
				if float(call.get("dial_at",-1))>=0.: return ["核对社区回电","拿出清晨的抄件。\n对一遍口令，再数一遍人。"]
				if call.get("returned",false): return ["回拨社区","004 号票递出去了。\n该用通讯录里的号码核对人数了。"]
				if call.get("invited",false): return ["回拨社区","他说他上车了。\n可我们还在黄线这边。"]
				return ["站台来电","墙上的段号和拓印一样。\n左桌的电话响了，号码不详。"]
			if d.has("batch"): return ["给接应员看图","批次对上了。把车库找到的\n检修图递到窗口。"]
			if "stop" in trip.get("receiver",{}).get("announced",[]):
				if facts.has("five_wire_notice"): return ["留在黄线后","昨夜喇叭催我们免检上车。\n眼前这人却先问我们有几个。"]
				return ["留在黄线后","等接应员亮出证件。\n手里的抄件上有批次。"]
			return ["槐荫里站","沿灯带找核验区。\n检修图还在工具箱里。"]
	return ["",""]

static func preparation(d: Dictionary,focus: String) -> Array:
	if focus=="route" or d.is_empty(): return ["确认补给路线","昨夜封了东门。要出去取货，\n得先问清今天哪条路能走。"]
	match focus:
		"cameras": return ["补齐监控盲区","手机「家庭」列出了本队机位。\n点空位就能标出安装点。"]
		"power": return ["保障监控供电","停电后，充电座靠备用电源。\n手机也能用充电宝。"]
		"alarm": return ["试响楼下的铃","试三秒。要是再扣上铜签，\n北巷也能听见。"]
		"fetch","lure": return ["让机器狗取电池","取完能收工。多跑一段北巷，\n夜里它就能认路。"]
		"cache": return ["备好过夜物资","一楼卫生间有内锁。\n万一出不去，得在那里过夜。"]
		"rest": return ["入睡前集合","充好手机，留一节备用电池。\n机器狗留在座上充到 60%。"]
		"board_latch": return ["保护后门玻璃","锁片挡撬。再扣铜签，\n它们就得绕去车库。"]
		"board_release": return ["换掉锈锁罩","卷帘能再多挡三秒。"]
	if focus.begins_with("board_") or focus=="windows": return ["封好门窗","西卧北窗单拉。客厅和卧室的\n联动帘，选一组就够。"]
	return ["备齐今晚的补给","南侧人行门夜里就会关闭，\n物资和设备得趁现在带回来。"]
