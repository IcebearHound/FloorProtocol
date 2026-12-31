extends RefCounted
## The two lines above the live action: what we're trying to do, and why.
## Use confirmed observations, never the next scene or a visitor's identity.
## Parallel jobs follow the local compass, not the first unfinished row.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")

static func story(f: Dictionary,focus: String="",facts: Dictionary={}) -> Array:
	var d: Dictionary=f.done
	var b: Dictionary=f.get("branches",{})
	if Rules.Work.alarm_empty(f): return ["楼下警报没电了","它们要回来了。先关门躲好。"]
	var link=f.get("world",{}).get("watch_link",{})
	if not link.is_empty():
		match f.event:
			"D4-03":
				if not f.world.get("intrusion",{}).get("inner_broken",true): return ["有人进了车库","楼下还有脚步声。\n看分给你的监控，别开门。"]
				if facts.has("five_watch_rain"): return ["脚步上楼了","车库的线断了。白天往上流的\n那道水痕又出现了。"]
				return ["脚步上楼了","车库断线了。\n驿站和卧室的镜头还亮着。"]
			"D4-04": return ["别让警报停","警报每响一声，\n手印就往中间挪一点。"]
	match f.event:
		"D1-01":
			if d.has("network"): return ["送周师傅离开","网络恢复了。等他走远再关门。"]
			if d.has("pliers"): return ["确认网络恢复","接头换好了，得试试能否上网。"]
			if d.has("admit"):
				if f.get("world",{}).get("actors",{}).get("repair",{}).get("phase","")=="entering":
					return ["请周师傅进屋","工单对上了，他要去看弱电柜。"]
				if f.get("world",{}).get("repair_tool",{}).get("requested",false):
					return ["断掉的卡扣","周师傅要换接头，\n手边还缺一把电线钳。"]
				return ["查查线路","周师傅进屋了。\n线都接在弱电柜里。"]
			if d.has("callback"): return ["确认上门预约","物业报了工单尾号，\n对得上才是这次预约。"]
			if d.has("slip"): return ["核实维修工单","看清了单号，还得问物业\n今天派来的是不是他。"]
			if d.has("ask"): return ["核实来人身份","门外的人自称老周，\n得看看他带的维修单。"]
			if d.has("repair_sms"):
				if b.get("asked_about_knock",false): return ["等一等再开门","老周说他还在路口。\n刚才敲门的是谁？"]
				return ["核实来人身份","老周答应把单号举给你看。\n隔着门就能问。"]
			if d.has("data_pack"): return ["联系周师傅","手机能发消息了。\n103 的老周就在附近。"]
			if d.has("wifi_check"): return ["先连上网","宽带断了。没流量，\n连报修消息也发不出去。"]
			return ["恢复家中网络","信号满格，网页却打不开。\n住在 103 的老周会修。"]
		"D1-02":
			if d.has("escape"): return ["替 101 保管包裹","她在短信里特地嘱咐过，\n别把箱子搁在她家门口。"]
			if b.has("invitation"):
				if b.invitation in ["enter","speaker","accuse"]: return ["脱身回家","她追上来了！"]
				return ["带包裹回家","照短信说的，先放在你家。"]
			if d.has("threshold"): return ["要进 101 吗？","往前走进屋，或退回门外。"]
			if d.has("private_call"): return ["电话接通了","电话那头的张阿姨说，\n她还在城西。"]
			if d.has("question") or d.has("pressure"): return ["听听她怎么说","她想请你去家里坐坐。"]
			if d.has("parcel"): return ["替 101 保管包裹","张阿姨不在家，\n箱子先放在你那儿。"]
			if d.has("sms"): return ["帮张阿姨取件","她在城西照顾人，今天回不来。"]
			return ["101 的消息","昨晚有人敲过 101 的门。\n那家的张阿姨发来了三条短信。"]
		"D1-03":
			if d.has("open"): return ["甩掉她","避开她的视线，躲好十秒。\n别让她看见你躲进柜子。"]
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
				var title="补上侧窗和监控" if b.get("broken_window",false) else "看清门外"
				return [title,"趁有电，先把手机充满。\n停电后就得靠充电宝了。"]
			if d.has("incoming"): return ["核实社区来电","他说自己在社区值班。\n用通讯录里的号码回拨核实。"]
			if b.get("door")=="open": return ["陌生来电","刚甩开她，手机就响了。\n这个号码没存过。"]
			if b.get("window_measured",false): return ["陌生来电","量完侧窗，手机响了。\n来电号码不在通讯录里。"]
			return ["陌生来电","屋外刚静下来，手机就响了。"]
		"D1-05":
			if d.has("store"): return ["休息到天亮","今晚的照明有了，门也关好了。"]
			if d.has("paper_map"): return ["带手电回家","地图收好了，天也黑透了。"]
			if d.has("refuse"): return ["拿上纸地图","街区还没来电，\n手机没电时得靠纸地图认路。"]
			if d.has("bag") and d.has("receipt"): return ["窗前的人","店长问完了。他在看谁？"]
			if d.has("bag"): return ["核实换货要求","这笔买卖有记录吗？"]
			if d.has("receipt"): return ["核实换货要求","他带来的是什么？"]
			if d.has("flashlight"):
				if f.get("world",{}).get("actors",{}).get("shop_customer",{}).get("shop_line",0)>0:
					return ["核实换货要求","窗外的人说刚买的手电坏了。"]
				return ["查看店外动静","手电亮了，能看清窗外了。"]
			return ["停电了","整排房子都黑了。\n北门外的便利店还亮着灯。"]
		"D2-01":
			if d.has("open") and not d.has("escape"): return ["甩掉假快递员","绕过拐角，避开视线十秒。\n别让他看见你躲进柜子。"]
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
			if d.has("station") and d.has("label"): return ["核对送货人","保温箱的面单和驿站的原话，\n能对上吗？"]
			if d.has("station"): return ["核对上门快递","驿站说摄像头装在灰纸箱里。"]
			if d.has("label"): return ["核对送货人","他说送摄像头，\n面单上却写着速冻披萨。"]
			if d.has("ask"): return ["核对上门快递","他知道你买了什么。\n先别急，订单上还有单号。"]
			return ["谁来送货","昨天订了两台摄像头。\n一早就有人来敲门。"]
		"D2-02":
			if d.has("latch"): return ["离开洗衣房","正门开了。\n别替里面的人开门。"]
			if d.has("voice"): return ["封住员工间","「帆布我等机器停了再取。」\n这话刚才只有你说过。"]
			if d.has("admin"): return ["听清门后的声音","管理员就在柜台。\n刚才是谁叫你进去的？"]
			if d.has("coat"): return ["找到管理员","衣服都取完了。\n怎么还有一件？"]
			if d.has("cloth"): return ["取回外套","帆布收好了。外套呢？"]
			if d.has("load"): return ["取走帆布","外套在洗。另一边的干衣机\n也贴着 04。"]
			if d.has("ticket"): return ["找到两台 04 号机器","湿外套要洗，帆布要带走。\n两台机器用的是同一个号。"]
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
				if not Rules.Forecourt.checked(f).is_empty(): return ["核对另一张工卡","有一人已签退。另一人呢？\n也可以直接问问司机。"]
				if facts.has("five_line_101"): return ["这是谁家的内线","价牌上的 101 不对。\n按纸单重拨，或回去问司机。"]
				return ["问问等车的人","店长指向茶壶旁的司机。\n他从下午一点等到了现在。"]
			if d.has("empty"): return ["敲玻璃的人","三号位还是那辆黄出租。\n问问店长，刚才是谁在喊。"]
			if f.get("world",{}).get("fuel",{}).has("road"):
				var road=f.world.fuel.road
				if road.wave<0.: return ["倒过来的公路","顺着逆流的雨，靠近黄出租。"]
				return ["第三声","有人在敲玻璃。" if road.called else "「来个人。」"]
			if d.has("cart"): return ["谁在喊漏气","回头看看三号位。\n黄出租旁边，好像有人在喊。"]
			if d.has("register"): return ["给送货车让路","雨棚下那车电池堵住了路。\n窗口旁倒有个空位。"]
			if "D2-01" in f.get("history",[]): return ["别让监控也断电","今晚可能又停电。\n西门外的加油站留了台电源。"]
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
			return ["老周的电话","电源刚充满，老周打来了。\n上次是你找他修网。"]
		"D3-01":
			if d.has("place"): return ["轮到他来取了","布放好了。他还在等你关门。"]
			if d.has("donate"): return ["交接帆布","说好了，等他退到小路上，\n你再开门。"]
			if d.has("hospital"): return ["要把布给他吗","H03-17 对上了。洗衣房带回的\n蓝边帆布，要留在家里吗？"]
			if d.has("ask"): return ["核实领料人","他和老周一样，说可以等。\n衣服湿透了，领条还有编号。"]
			if facts.has("five_red_cord"): return ["又有人来敲门","昨晚的红绸还在腕上。\n这回响的是前门。"]
			return ["确认访客来意","昨天带回的帆布还在。\n一早就有人敲门。"]
		"D3-02":
			if d.has("record"): return ["收好伤情卡","林护士特意空出一格。\n真伤了，得记下几点。"]
			if b.get("visit_line")=="guilan": return ["老钱听见了","他又添了一下。\n两头一直敲，谁也没挂。"]
			if b.get("visit_line")=="repeat": return ["听筒里的老钱","老钱摘下耳机，\n伸手去摸床头的照片。"]
			if Rules.prior_lesson(f): return ["收好应急包","林护士把伤情卡夹在了包里。\n时间那格，还空着。"]
			if d.has("visit_note"): return ["两通电话","两头都说是桂兰。\n她在照片底下留了句话。"]
			if d.has("extension"): return ["桂兰留了张照片","上二楼，正对楼梯的 204 窗口。\n照片底下有张留言单。"]
			if d.has("door"): return ["桂兰在哪儿？","走药房旁的侧门回大厅。\n挂号窗口旁边有部院内电话。"]
			if d.has("wheelchair"): return ["关上隔离门","轮椅上的人刚开口，\n门外就有人重复了那句话。"]
			if d.has("label"): return ["护送病人","签收牌上贴着「06 床找桂兰」。\n老钱还坐在轮椅上等着。"]
			if d.has("lane"): return ["核对签收号","担架过去了。\n车停在收货处，等人签收。"]
			if d.has("trolley"): return ["给担架让路","物资车到桌边了。\n林护士叫你往旁边让一让。"]
			if d.has("cargo"): return ["把物资送进去","蓝带底下还压着一封信。\n收信人是老钱。"]
			if b.get("donation")=="decline": return ["帮医院送货","帆布没捐。林护士还托你\n送一车密封用品进医院。"]
			if f.get("world",{}).get("hospital_visit",{}).get("collected",false):
				return ["帮医院送货","帆布交给后勤了。\n医院门口还有一车密封用品。"]
			return ["帮医院送货","林护士想请你搭把手。\n医院门口还有一车密封用品。"]
		"D3-03":
			if d.has("pack"): return ["店主接了个电话","他只问了一句：\n「你说谁进去了？」"]
			if d.has("share"): return ["给路上留一份","店主把最后一炉也端来了。"]
			if d.has("gather"): return ["一起吃晚饭","汽水倒好了。今天他请客。"]
			return ["趁热吃","忙完医院的事，小满披萨来电。\n明天歇业，窗边那桌留给你们。"]
		"D3-04":
			if d.has("close"): return ["锁好东门","大门合上了，侧门还没锁。"]
			if d.has("track"): return ["门轨空了","车挪开了。外面的人还在跑。"]
			if d.has("arrive"): return ["门卡住了","有辆车横在门轨上。"]
			return ["撤回小区","广播让大家走东门。\n街上的人都往那边跑。"]
		"D3-05":
			if focus=="rest": return ["准备过夜","门框已加固，睡前还得关好门。"]
			if focus in ["weakness","release"]: return ["找出门锁弱点","门框加固了，锁扣还露在外面。"]
			if not d.has("materials"): return ["加固四道门","东门合上了。老周昨天说过，\n配件就放在你家车库。"]
			if Rules.Work.template_ready(f): return ["加固剩下的门","照第一扇门的位置装好配件。\n听见咔哒一声，锁扣就落下了。"]
			return ["加固四道门","东门挡住了人群，\n家里的薄门未必撑得住。"]
		"D3-06":
			if d.has("rest"): return ["查明窗边异响","刚躺下，窗边就传来呼吸声。"]
			if d.has("shutter") and d.has("glass") and d.has("bolt"): return ["回卧室休息","破口堵住了，插销也换好了。"]
			if d.has("dispose"): return ["修补入口","污染物已清走，门窗还有破损。"]
			if d.has("wrap"): return ["扔掉包好的死鸡","家门口的两个垃圾桶都能用。"]
			if d.has("chicken"): return ["饮水机前","那只鸡没了头。\n车库里还剩些包装布。"]
			if d.has("breach"): return ["查看车库内门","后门玻璃碎了。\n车库那头也响了一声。"]
			return ["查明夜里异响","刚加固的是门框。\n老周说能从碎玻璃旁够到锁。"]
		"D4-01":
			if d.has("open") and not d.has("escape"): return ["甩开追兵","被盯上的人各自躲满十秒。\n别让他们看见你躲进柜子。"]
			if d.has("slit"):
				if not d.has("callback"): return ["核实入户检查","三人已经走远。\n给社区打个电话，问问今天的安排。"]
				return ["守住入口","电话断了。三个人的脚步声也远了。"]
			if b.has("visitors"):
				if f.get("world",{}).get("group_visit",{}).get("slit",false): return ["守住入口","侧窗帘拉好了，脚步还没走远。"]
				return ["守住入口","来人还在外面，把侧窗帘拉严。"]
			if d.has_all(["camera","callback"]): return ["决定是否开门","录像里的三个人已经站到门外了。"]
			if d.has("camera"): return ["核实入户检查","社区今天安排了什么？"]
			if d.has("callback"): return ["电话断了","门口的镜头拍得到来路。"]
			if d.has("ask"): return ["核实入户检查","用通讯录里的号码打给社区。"]
			if facts.has("five_hot_rice"): return ["查明访客来意","昨晚席签上写着「当值人」。\n天一亮，门前来了三个人。"]
			return ["查明访客来意","窗边的气声停了。\n天一亮，门前来了三个人。"]
		"D4-02": return ["做足准备","今晚要守在家里。\n清单在手机「邻里互助」里。"]
		"D4-03":
			if d.has("record") and facts.has("five_watch_shadow"): return ["门外还有谁","红伞一停，门上的手也停了。\n还有哪扇门没看过？"]
			if d.has("record"):
				var sound=preload("res://scripts/campaign/camera_watch_shift.gd").approach_sound(f)
				if not sound.is_empty(): return [sound,"留在卧室，看门外的实时监控。\n等人影出现，别开门。"]
				return ["确认卧室外情况","切到卧室门外的实时画面。\n看清人影，别开门。"]
			if d.has("wake") and f.world.get("intrusion",{}).get("inner_broken",false): return ["车库断线了","手机存下了断线前的画面。\n找到人影跨进车库的那一刻。"]
			if d.has("wake"): return ["楼下有敲击声","声音从车库传来。\n留在卧室，别开门。"]
			return ["床边的响声","北窗的木帘没响过。\n那声音是从哪里来的？"]
		"D4-04":
			if Rules.Work.alarm_replaced(f): return ["电池换好了","回自己的卧室，打开监控重启警报。"]
			if d.has("cache"): return ["门挡备好了","插销配前门，横杆配卷帘门。\n睡前一并装上。"]
			if d.has("repair"): return ["清点储备","驿站领的两件门挡，\n也该从箱里拿出来了。"]
			if focus in ["patch_back","patch_side"] and Rules.Work.patch_needed({"five_day":f},focus.trim_prefix("patch_")): return ["补上缺口","从一楼箱里拿一组维修材料。"]
			if d.has("repair_shutter") and d.has("repair_inner"):
				if Rules.Work.checked_room(f): return ["脚印断了","查过一间了。\n其余卧室可以不查。"]
				if d.has("sweep_lower"): return ["湿脚印上楼了","查清一间卧室就够了。"]
				return ["门修好了","楼梯那边还没看过。"]
			if d.has("signal") and d.has("close"):
				var repairs=Rules.Work.work_progress({"five_day":f}).get("bars",[[0,2]])[0]
				return ["修门并搜屋","还要 %d 组维修材料。\n一楼卫生间，洗衣机旁。"%(repairs[1]-repairs[0])]
			if d.has("signal") or focus=="close":
				return ["机器狗失联" if d.has("signal") else "关好四道门",Rules.Work.door_status(f)]
			if d.has("distance"): return ["盯住北巷","它们跟到了北巷，\n得看清它们会不会折返。"]
			if d.has("outside"): return ["把它们引到北巷","让机器狗一路响着，\n沿路标开到巷子尽头。"]
			if d.has("bot"): return ["把它们引出屋","让机器狗继续鸣笛，\n在侧院监控里盯住车库出口。"]
			if d.has("clear"): return ["遥控机器狗去侧院","先别关楼下的警报。\n让机器狗在侧院响起来。"]
			if d.has("fixed") and facts.has("five_watch_alarm"): return ["手印没了","画面里看不见，不代表它走了。\n听听脚步停在哪一层。"]
			if d.has("fixed"): return ["等脚步下楼","楼下警报响了。\n先看门前有没有人留下。"]
			return ["引开卧室外的人","人还在门外。\n楼下的警报能把他们引开。"]
		"D5-01":
			if d.has("broadcast"): return ["看看北窗外","零点半只是预计时间。\n出发前，电台还会报批次。"]
			if facts.has("five_cut_shadow"): return ["清晨的电视声","剪了红线，影子跟回了家。\n北巷的画面却始终没回来。"]
			return ["清晨的电视声","北巷的画面断了一夜。\n天刚亮，电视里响起了提示音。"]
		"D5-02":
			if d.has("route"): return ["守住入口","下井接电前，先试试盖板。\n排水道那头还能进人。"]
			if d.has("indicator"): return ["认清岔路","车站那边的铁门断电卡住了。\n右边通排水道。看图找井口。"]
			if d.has("folder"): return ["找到入口","图上通往地铁站的检修道，\n就从卫生间的地板下起头。"]
			return ["寻找地下退路","街上走不通。社区说家里\n有条检修道，能通到地铁。"]
		"D5-03":
			if d.has("rubbing"): return ["带拓印回家","井口的画面慢了两秒。\n听听舱外动静，回家等广播。"]
			if d.has("crank"): return ["带走段号","铁门修好了。带走路段编号，\n撤离时在岔路口认路。"]
			if d.has("mark"): return ["锁住铁门","把门摇到底，锁紧。\n撤离时才能从屋里开门。"]
			if d.has("module"):
				if f.get("world",{}).get("well_repair",{}).get("call_sent",false):
					return ["看检修台","「好了，上来吧。」\n可通车站的门还没锁。"]
				return ["看检修台","电通了。黄把手旁边，\n有个小窗还写着「回位」。"]
			if d.has("plate"): return ["接通备用电源","铭牌上有两个编号。\n选电源模块，看 BP 开头的。"]
			if d.has("cage"): return ["找检修台","备用电源就在井底。\n先看清台上的铭牌。"]
			return ["下井修门","铁门断了电，去不了车站。\n派一人去侧院井底接电。"]
		"D5-04":
			if d.has("bar"): return ["守住避难间","黄环横杆顶住了旧锁座。\n还差卫生间这道门。"]
			if d.has("cache"):
				var stock=f.get("world",{}).get("reserve",{}).get("goods",{})
				if int(stock.get("parts",0))<2: return ["守住避难间","剩下的材料得留给锁销。\n进卫生间，锁好内门。"]
				return ["守住避难间","旧锁座锈了。关门前还可以\n加一道黄环横杆。"]
			if d.has("delay"): return ["转移物资","排水道那边还敞着。\n盖板就在存放食水的地方。"]
			var doors=f.get("world",{}).get("refuge_pressure",{}).get("doors",{})
			for door in doors.values():
				if not door.breached and door.uses==0:
					return ["顶住两扇门","昨晚装的门挡能扛几下。\n灯全灭了就再扣一次。"]
			if f.get("world",{}).get("well_aid",{}).get("alarm_on",false):
				return ["看门外","外墙喇叭响了。\n看实时画面，等人离开门口。"]
			return ["引开门外的人","外墙喇叭离门远，\n让他们跟着声音走。"]
		"D5-05":
			if Rules.platform_sealed(f): return ["退路被封","栅栏已经落到底。"]
			if b.get("broadcast_choice")=="descend":
				if d.has("inspect"): return ["撤回避难间","没有接应列车，批次屏是空的。\n可人已经排好了队。"]
				if f.get("correction_published",false): return ["回去听新通告","蓝牌收音机有新消息。\n不必走到站台才回头。"]
				return ["核实接应列车","喇叭说车快开了。\n白线外就能看清轨道。"]
			if not d.has("wire") and f.get("correction_published",false): return ["核对两路通知","有线通知已经播完。\n收音机也收到了新通告。"]
			if not d.has("wire"): return ["提前响起的喇叭","白天说预计零点半。\n洗衣机上的喇叭却先响了。"]
			if d.has("correction"): return ["六点才走","更正只改了时间，\n还没报我们的批次。"]
			if f.get("correction_published",false): return ["核实最新通告","正式频道报时了。\n听清这次的通告编号。"]
			if d.has("back"): return ["等候正式通知","活地板又扣好了。\n蓝牌那台还在响。"]
			if d.has_all(["archive","radio"]): return ["还没报批次","白天让保持联络，电台说待命。\n只有红牌喇叭让人关机上车。"]
			if d.has("radio"): return ["出发之前","电台说「待命」，喇叭催人走。\n喇叭里的原话是什么？"]
			if d.has("archive"): return ["出发之前","白天说要保持联络。\n喇叭却让我们关机。"]
			return ["提前撤离？","这次通知是从哪儿来的？"]
		"D5-06":
			if d.has("release"): return ["锁紧活地板","手臂抽出来了，盖板还没锁。"]
			if d.has("pin"): return ["挣脱拉扯","横杆压住了，手臂却被拽住。"]
			if d.has("bar"): return ["把横杆压进去","红杆拔出来了。\n销座就在翘起的那头。"]
			if d.has("press"): return ["压住活地板","踏片能卸力，锁不住它。\n还得把红杆插进销座。"]
			if b.get("extra_bar",false): return ["压住活地板","黄环横杆还撑得住一会儿。\n旧锁座那边又往上顶了！"]
			return ["压住活地板","六点才走。\n锈掉的那一角先翘起来了！"]
		"D5-07":
			if d.has("comfort"): return ["守到天亮","伤者安顿好了，等清晨的广播。"]
			if b.get("power_priority")=="power_camera": return ["安顿伤者","门外还能看监控。\n急救台靠手电照明。"]
			if b.get("power_priority")=="power_light": return ["安顿伤者","急救台的灯保住了。\n门外得靠耳朵听。"]
			if d.has("record"):
				if float(f.get("world",{}).get("preparation",{}).get("backup_seconds",0))<=0: return ["留一盏灯","监控没电了，台灯还能用。"]
				return ["分配剩余电力","余电不够同时照明和维持监控。"]
			if d.has("dress"): return ["记录伤情","卡上留给时间的那一格，\n填的是被咬的时刻。"]
			var care=f.get("world",{}).get("medical_care",{})
			if care.has("bleed_in"):
				if int(f.get("injury",{}).get("actor",0))==0: return ["伤者离线","等伤者重新连接。"]
				var warning="伤口未止血，%d 秒后失血。"%ceili(care.bleed_in)
				if care.get("outside_voice",false): warning+="\n不要给门外的人开门。"
				return ["处理前臂咬伤",warning]
			if care.get("outside_voice",false): return ["照顾伤者","门外的人也在问「伤哪儿了」。\n门不用开。"]
			if care.get("guidance","")=="card": return ["处理前臂咬伤","医疗包里那张图示卡，\n现在用得上了。"]
			return ["处理前臂咬伤","医疗包和密封敷料在\n洗衣机右侧的储备箱盖上。"]
		"E-01":
			if d.has("sign"): return ["全员过桥","桥面有水，先扶稳。\n人和工具箱都得过到对岸。"]
			if d.has("steps"): return ["找对岔路","看井下带回的铭牌拓印，\n找到相同的路段编号。"]
			if d.has("open"):
				if f.get("world",{}).get("evacuation",{}).get("route",{}).get("gate_secured",false):
					return ["停步，回头看","铁闸落锁了。\n站着不动，听听还有几步。"]
				return ["穿过铁门","等人都过了，铁门才会锁上。\n别把工具箱留在这头。"]
			var cargo=f.get("world",{}).get("evacuation",{}).get("route",{}).get("cargo",{})
			if d.has("radio") and cargo.get("mode","")=="ground":
				return ["带上 07 号工具箱","井里拉上来那只，盖上有块黄牌。\n过桥时还要把它带到对岸。"]
			if d.has("observe"): return ["去地铁站","排水道已经封住了。\n只开昨晚修好的车站铁门。"]
			if d.has("radio"): return ["看看闸后有没有人","对准盖板上的双筒观察镜。\n左边是排水道，右边是车站。"]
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
