extends RefCounted
## The two lines above the live action: what we're trying to do, and why.
## Use confirmed observations, never the next scene or a visitor's identity.
## Parallel jobs follow the local compass, not the first unfinished row.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")

static func story(f: Dictionary,focus: String="") -> Array:
	var d: Dictionary=f.done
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
			if d.has("repair_sms"): return ["接待维修师傅","周师傅已接单。开门前，\n先弄清来的是谁。"]
			if d.has("data_pack"): return ["报修家中网络","宽带还没恢复，\n用手机流量请周师傅上门。"]
			if d.has("wifi_check"): return ["联系维修师傅","家里宽带断了，\n得用手机流量发报修消息。"]
			return ["恢复家中网络","手机信号满格，网页却打不开。"]
		"D1-02":
			if d.has("escape"): return ["替邻居保管包裹","张阿姨特意嘱咐过，\n别把箱子留在她家门口。"]
			if f.branches.has("invitation"):
				if f.branches.invitation in ["enter","speaker","accuse"]: return ["脱身回家","她逼近了，得用门隔开她。"]
				return ["带包裹回家","按短信的交代，箱子先放你家。"]
			if d.has("threshold"): return ["核实张阿姨身份","屋里有倒水声，\n桌上的杯子却倒扣着。"]
			if d.has("private_call"): return ["辨认路口的人","电话里的张阿姨说她还在城西。"]
			if d.has("question") or d.has("pressure"): return ["辨认张阿姨","短信说今天回不来，\n眼前的人却邀你进屋。"]
			if d.has("parcel"): return ["带包裹回家","张阿姨让你把箱子先放在你家。"]
			if d.has("sms"): return ["帮张阿姨取件","她在城西照顾人，今天回不来。"]
			return ["弄清邻居的委托","网络刚恢复，\n张阿姨就连发了三条短信。"]
		"D1-03":
			if d.has("open"): return ["把来人挡在屋外","她已经进屋，得把她引出去。"]
			if d.has("board"): return ["准备更换玻璃","应急板只能暂时挡住破口，\n订玻璃还缺窗框尺寸。"]
			if d.has("window"): return ["封住侧窗","玻璃碎了，锁门也挡不住人。"]
			if d.has("refuse"):
				if f.get("world",{}).get("window",{}).get("broken",false): return ["检查侧窗","前门没开，侧面却传来碎裂声。"]
				return ["留意屋外动静","你没有开门，她还在屋外。"]
			if d.has("ask"): return ["决定是否开门","短信让你代管包裹，\n门外的人却要现在取走。"]
			return ["确认谁在敲门","包裹刚放好，前门就响了。"]
		"D1-04":
			if d.has("callback"): return ["补上家中监控","社区确认张阿姨没回来。\n门口和侧窗都得看得见。"]
			if d.has("incoming"): return ["核实社区来电","对方知道包裹的事，\n但来电号码并不熟悉。"]
			return ["弄清来电缘由","门外刚出过事，\n就有陌生号码打来。"]
		"D1-05":
			if d.has("store"): return ["休息到天亮","今晚的照明有了，门也关好了。"]
			if d.has("paper_map"): return ["带手电回家","有了纸地图，摸黑也能认路。"]
			if d.has("refuse"): return ["准备回家","街区还没来电，\n手机没电时得靠纸地图认路。"]
			if d.has("bag") and d.has("receipt"): return ["留在店里","袋里只有电池，\n小票上也只有你这支手电。"]
			if d.has("bag"): return ["核实换货要求","他要换手电，袋里却只有电池。"]
			if d.has("receipt"): return ["核实换货要求","今天只卖出一支手电，\n那他带来的是什么？"]
			if d.has("flashlight"):
				if f.get("world",{}).get("actors",{}).get("shop_customer",{}).get("shop_line",0)>0:
					return ["核实换货要求","窗外的人说刚买的手电坏了。"]
				return ["查看店外动静","手电亮了，能看清窗外了。"]
			return ["准备停电照明","街区停电了，便利店还有电。"]
		"D2-01":
			if d.has("receive"):
				if d.has("entry_camera") and d.has("side_camera") and f.branches.get("broken_window",false): return ["修复侧窗","玻璃到了，可以换下应急板了。"]
				return ["装好家中监控","昨天看不清来人从哪儿走，\n今天要能回看门口和侧院。"]
			if d.has("real_label"): return ["取回订货","台阶上灰纸箱的单号对上了。"]
			if d.has("open") and not d.has("escape"): return ["摆脱闯入者","来人闯进了屋，得重新关上门。"]
			if f.branches.has("courier"): return ["找对快递箱","昨晚订的摄像头还没拿到。"]
			if d.has("station") and d.has("label"): return ["核对送货人","快递站说是灰纸箱，\n门口的人拿的却是保温箱。"]
			if d.has("station"): return ["核对上门快递","快递站说摄像头装在灰纸箱里。"]
			if d.has("label"): return ["核对送货人","他说送摄像头，\n面单上写的却是速冻披萨。"]
			return ["核对上门快递","昨晚订的摄像头今天送到，\n得先核对是不是这一单。"]
		"D2-02":
			if d.has("latch"): return ["离开洗衣房","员工间锁上了，管理员要出门。"]
			if d.has("voice"): return ["封住员工间","门后有人重复了你刚说的话。"]
			if d.has("admin"): return ["辨认门后声音","管理员还在柜台，\n员工间里却有她的声音。"]
			if d.has("cloth"): return ["找洗衣房管理员","员工间有人喊你进去取衣服。"]
			if d.has("ticket"): return ["按票洗衣取布","外套和帆布用的是同一个号码。"]
			return ["洗好湿外套","外套还在滴水，得找台洗衣机。"]
		"D2-03":
			if d.has("power"): return ["备好应急电源","今晚可能停电，监控还得用电。"]
			if d.has("isolate"): return ["领取应急电源","三号位隔开了，窗口留了电源。"]
			if d.has("tag") and d.has("empty"): return ["隔开三号位","人已走远，没插电的对讲机\n却还在喊救命。"]
			if d.has("cart"): return ["核实求救声","三号位有人呼救，\n先确认声音是从哪儿来的。"]
			if d.has("register"): return ["协助搬运电源","值班员留了应急包，\n请你先帮忙把箱子移到窗口。"]
			return ["领取应急电源","今晚可能再停电，\n加油站能凭预约领电源。"]
		"D2-04":
			if d.has("escape"): return ["回家休整","已经甩开追兵，后巷不宜久留。"]
			if d.has("wedge"): return ["逃出后巷","铁门只能挡一会儿。"]
			if d.has("light"):
				var alley=f.get("world",{}).get("alley",{})
				var cut=int(alley.get("cut",0))
				if cut>=3: return ["灯线断了","她动不了了。穿过铁门去大路。"]
				if alley.get("loose",false): return ["离开后巷","她挣开了。别让她追上！"]
				if int(alley.get("lamps",0))<3: return ["离开后巷","灯亮了，巷子尽头有人影。"]
				return ["路灯在牵着她走","用手电照住她，照断灯线 %d / 3\n或直接穿过铁门。"%cut]
			if d.has("call"): return ["修复后巷路灯","周师傅走不开，只能电话指导。"]
			return ["弄清报修情况","刚充好电，周师傅就打来电话。"]
		"D3-01":
			if d.has("donate"): return ["隔门交接帆布","护士站说只收干净帆布，\n放在门外就行。"]
			if d.has("hospital"): return ["决定是否捐布","护士站确认了领条，\n医院正在征集干净帆布。"]
			if d.has("ask"): return ["核实领料人","他说替医院取帆布，\n证件却淋湿了。"]
			return ["确认访客来意","一早就有人在前门等着。"]
		"D3-02":
			if d.has("extension"): return ["学会处理伤口","有人受了伤，林护士正示范\n在家怎么处理。"]
			if d.has("wheelchair"): return ["核实隔离区人声","病人刚问完家属在哪儿，\n门外又响起同一句话。"]
			if d.has("label"): return ["护送病人","物资已经签收，\n轮椅上的病人还在等候观察。"]
			if d.has("trolley"): return ["完成物资交接","车已推到洁净桌旁，\n交货时得给担架让路。"]
			return ["给医院送物资","林护士在等社区那箱密封用品。"]
		"D3-03":
			if d.has("pack"): return ["查看街上动静","披萨刚装好，店外响起脚步声。"]
			if d.has("share"): return ["带上路餐","店主把最后一炉分给了大家。"]
			return ["吃饭恢复体力","从医院出来，\n正赶上小满披萨的最后一炉。"]
		"D3-04":
			if d.has("close"): return ["锁好东门","主门已合上，侧门还没锁。"]
			if d.has("track"): return ["关上东门","车挪开了，门轨已经腾空。"]
			if d.has("arrive"): return ["守住东门","车卡住了门轨，门关不上。"]
			return ["撤回小区","广播让居民从东门撤回。"]
		"D3-05":
			if focus=="rest": return ["准备过夜","门框已加固，睡前还得关好门。"]
			if focus in ["weakness","release"]: return ["找出门锁弱点","门框加固了，锁扣还露在外面。"]
			return ["加固四道门","东门挡住了人群，\n家里的薄门未必撑得住。"]
		"D3-06":
			if d.has("rest"): return ["查明窗边异响","刚躺下，窗边就传来呼吸声。"]
			if d.has("shutter") and d.has("glass") and d.has("bolt"): return ["回卧室休息","破口堵住了，插销也换好了。"]
			if d.has("dispose"): return ["修补入口","污染物已清走，门窗还有破损。"]
			if d.has("wrap"): return ["清走污染物","污染物包好了，得移到屋外。"]
			if d.has("chicken"): return ["清走污染物","车库里的污染物得包好再搬。"]
			return ["查明夜里异响","门才加固过，后门又有动静。"]
		"D4-01":
			if d.has("open") and not d.has("escape"): return ["赶走闯入者","三人闯进屋，入口还开着。"]
			if f.branches.has("visitors"): return ["守住入口","来人还没走远，别留下观察缝。"]
			if d.has("callback"): return ["核实入户检查","社区说今天只在室外巡查，\n和门外三人的说法不符。"]
			if d.has("ask"): return ["核实入户检查","三个人互相作证，\n还得问问社区有没有派人。"]
			return ["查明访客来意","三个人一起来到了前门。"]
		"D4-02": return preparation(d,focus)
		"D4-03":
			if d.has("record"): return ["确认卧室外情况","车库录像中断了，\n旧画面看不出他们现在在哪。"]
			if d.has("wake"): return ["追查敲击声","醒来后敲击声还在，\n车库监控也许拍到了什么。"]
			return ["查看床边动静","床边站着一个一动不动的人。"]
		"D4-04":
			if d.has("repair"): return ["准备继续过夜","屋里查完了，物资还得清点。" if not d.has("cache") else "门窗已修好，储备也清点过了。"]
			if d.has("repair_shutter") and d.has("repair_inner"): return ["排查屋内隐患","车库两道门修好了，\n还得确认屋里是否安全。"]
			if d.has("signal") and d.has("close"): return ["修门并搜屋","门锁被撞坏了，\n还不能确定屋里有没有人。"]
			if d.has("signal"): return ["封住回头路","机器狗失联了，\n它们随时可能折返。"]
			if focus=="close": return ["封住回头路","它们出了车库，随时会折返。"]
			if d.has("distance"): return ["盯住北巷","它们跟到了北巷，\n得看清它们会不会折返。"]
			if d.has("outside"): return ["把它们引远","它们跟着响声出去了，\n还没离开住宅附近。"]
			if d.has("bot"): return ["把它们引出屋","侧院警报已响，\n得让它们跟着外面的声音走。"]
			if d.has("clear"): return ["把它们引出屋","脚步声下楼了，\n机器狗能把响声带到院外。"]
			return ["引开卧室外的人","门口有人，楼下的警报\n能把他们引下楼。"]
		"D5-01":
			if d.has("broadcast"): return ["查看撤离路线","广播说撤离还要等通知，\n先看看屋外能不能走。"]
			return ["听取应急通告","电视突然插播了防范通知。"]
		"D5-02":
			if d.has("route"): return ["检查活地板","撤离要走这条路，\n先试试锁扣还能不能用。"]
			if d.has("indicator"): return ["查清地下闸门","地铁闸没电了，\n得对照图纸找出它的位置。"]
			if d.has("folder"): return ["检查地下通道","图上通往地铁的路，\n始于一楼卫生间的活地板。"]
			return ["寻找地下退路","屋外被围住了。社区说\n家里的检修道能通到地铁。"]
		"D5-03":
			if d.has("rubbing"): return ["安全返回地面","拓印拿到了，井口未必安全。"]
			if d.has("crank"): return ["带回区段凭证","地铁闸已锁好，撤离时\n还要核对现场的区段号。"]
			if d.has("module"): return ["锁紧地铁闸","旁路接通了，最后一段得手摇。"]
			return ["恢复地铁闸供电","闸门没电，得从检修井接旁路。"]
		"D5-04":
			if d.has("cache"): return ["守住避难间","物资已搬进来，入口还得守住。"]
			return ["转移到卫生间","脚步声越来越近，\n一楼卫生间通往地下退路。"]
		"D5-05":
			if Rules.platform_sealed(f): return ["退路被封","栅栏已经落到底。"]
			if f.branches.get("broadcast_choice","")=="descend":
				if d.has("inspect"): return ["撤回避难间","轨道上没有接应列车。"]
				return ["核实接应列车","扩音器催人登车，\n还没亲眼见到列车。"]
			if not d.has("wire"): return ["听清撤离通知","扩音器响了，白天说要等通知。"]
			if f.correction_published: return ["核实最新通告","正式频道更新了，得核对编号。"]
			if d.has("radio"): return ["核实撤离时间","扩音器催人登车，\n正式频道却还在让大家待命。"]
			return ["核实提前撤离令","扩音器说可以免检登车，\n白天却要求先核验。"]
		"D5-06":
			if d.has("release"): return ["锁紧活地板","手臂抽出来了，盖板还没锁。"]
			if d.has("pin"): return ["帮同伴脱身","横杆压住了，手臂却被拽住。"]
			return ["压住活地板","有东西正从下面往上顶。"]
		"D5-07":
			if d.has("comfort"): return ["守到天亮","伤者安顿好了，等清晨的广播。"]
			if f.branches.has("power_priority"): return ["安顿伤者","伤口包好了，人还得缓一缓。"]
			if d.has("record"): return ["分配剩余电力","余电不够同时照明和维持监控。"]
			if d.has("dress"): return ["记录伤情","血止住了，交接时\n还要告诉医生受伤时间。"]
			return ["处理前臂咬伤","刚才守活地板时有人被咬伤了。"]
		"E-01":
			if d.has("sign"): return ["全员过桥","段号对上了，过桥要照应伤者。"]
			if d.has("steps"): return ["确认站台方向","地下有岔路，拓印上有段号。"]
			if d.has("open"): return ["确认身后安全","地铁闸已开，得防着有人跟上。"]
			if d.has("radio"): return ["走地下通道撤离","正式批次已公布，\n得确认通道安全才能开闸。"]
			return ["确认出发批次","天亮了，出发以正式频道为准。"]
		"E-02":
			if d.has("board"): return ["前往安全区","人已到齐，到站后还要登记。"]
			if d.has("medical") and d.has("train"): return ["全员登车","车厢和名单都对上了。"]
			if d.has("medical"): return ["核对接应列车","伤情已交接，车号和车厢\n还得跟终端上的记录对一遍。"]
			if d.has("train"): return ["交接伤情","列车核对过了，\n上车前得把伤情告诉接应员。"]
			if d.has("terminal"): return ["准备登车","终端给出了车次，\n还要对照实车并交接伤情。"]
			return ["核实接应安排","昨晚有人催大家免检上车，\n这次得逐项对照正式通告。"]
	return ["",""]

static func preparation(d: Dictionary,focus: String) -> Array:
	if focus=="route" or d.is_empty(): return ["确认补给路线","社区只开放了部分路段。"]
	match focus:
		"cameras": return ["补齐监控盲区","夜里不开门，也得看清门外。"]
		"power": return ["保障监控供电","停电时也得看得见门外。"]
		"alarm","fetch","lure": return ["演练声响诱导","夜里出门太危险，\n得先试好警报和机器狗。"]
		"cache": return ["备好过夜物资","夜里一旦被堵在屋内，\n就没法出门补给了。"]
		"rest": return ["入睡前集合","物资和设备都已备妥。"]
	if focus.begins_with("board_") or focus=="windows": return ["封好门窗","昨晚有人从门窗的薄弱处下手。"]
	return ["备齐今晚的补给","南侧人行门夜里就会关闭，\n物资和设备得趁现在带回来。"]
