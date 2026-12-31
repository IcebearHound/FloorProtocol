extends RefCounted
## The two scraps on a notebook leaf. No quest state, unlocks or event queue.
## Use the recorded wording and identifiers; never manufacture a missed clue.
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Minutes=preload("res://scripts/campaign/crossed_minutes.gd")

static func pair(title: String,first: Array,second: Array,note: String,back: String="") -> Dictionary:
	return {"title":title,"first":first,"second":second,"note":note,"back":back}

static func for_page(data: Dictionary,id: String,active: bool) -> Dictionary:
	var f: Dictionary=data.five_day
	var d: Dictionary=f.get("done",{}) if active else {}
	var b: Dictionary=f.get("branches",{})
	var w: Dictionary=f.get("world",{})
	var codes: Dictionary=f.get("codes",{})
	var facts: Dictionary=data.get("evidence",{})
	var history: Array=f.get("history",[])
	match id:
		"D1-01":
			if facts.has("five_repair_callback") and codes.has("repair"):
				var tail="维修单尾号　"+str(codes.repair)
				return pair("猫眼里的四位数",["周师傅举起的手机",tail],["回拨物业",tail],"他一直举着，等我自己看清。")
			if b.get("asked_about_knock",false):
				return pair("第一声敲门",["我家门外","有人敲过门。"],["老周的回信","不是我。我还在路口。"],"那我刚才差点给谁开了门？")
		"D1-02":
			if not facts.has("five_aunt_sms"): return {}
			if facts.has("five_aunt_callback") and d.has("question"):
				return pair("两个张阿姨",["通讯录里拨出去的电话","我今天肯定回不来。"],["回家路上","回来了呀。来，阿姨给你开门。"],"我听了好多年，两个声音我都认得。")
			var stamps=Minutes.stamps(f)
			if not stamps.is_empty():
				return pair("差了两分钟",["本机 · 收到三条短信",stamps.front()],["张阿姨 · 最后一条短信",stamps.back()],"是我的表慢了？")
		"D1-03":
			if facts.has("five_aunt_sms") and (d.has("ask") or b.has("door")):
				var plea="东西给我。" if b.get("aunt_exposed",false) else "开一下门，就拿个东西。"
				return pair("同一只箱子",["101 的短信","先放你家啊，别搁我门口。"],["我家门外",plea],"她最怕箱子留在门口。可她人呢？","D1-02")
		"D1-04":
			var number=str(w.get("community_call",{}).get("incident",""))
			if facts.has("five_community_callback") and not number.is_empty():
				return pair("挂掉，再打回去",["陌生号码来电","受理号　"+number],["通讯录 · 社区值守","受理号　"+number],"这回是对方先请我挂的。","D1-01")
		"D1-05":
			if not active or d.has("bag") and d.has("receipt"):
				return pair("退的是什么",["便利店 · 小票","手电一支，在我手里。"],["来换货的人 · 袋子里","只有电池。"],"他是来换手电，还是来叫人开门？")
		"D2-01":
			if facts.has("five_courier_station") and (d.has("label") or b.get("saw_food_label",false) or b.get("courier")=="reject"):
				return pair("两张面单",["驿站 · 订单尾号 "+str(codes.get("order","")),"摄像头，灰纸箱。"],["门口 · 保温箱","速冻披萨。"],"这次，门口的人连我买了什么都知道。","D1-03")
		"D2-02":
			if not active or d.has("voice"):
				var line="帆布我等机器停了再取。"
				return pair("第二遍",["04 号洗衣机旁 · 我",line],["员工间门后",line],"我说这话时，机器还在转。")
		"D2-03":
			if facts.has("five_line_101") and "D1-03" in history:
				var echo="东西给我。" if b.get("aunt_exposed",false) else "开一下门，就拿个东西。"
				return pair("拨回我家门外",["昨天 · 门外的人",echo],["今天 · 油岛内线 101",echo],"我明明按的是加油站的内线。","D1-03")
			if not active or d.has("manager"):
				return pair("隔着一个钟头",["下午一点 · 补胎的司机","这儿漏了！来个人！"],["下午两点 · 店长指着我","刚才喊「来个人」的……是你啊。"],"洗衣房里，我也听过自己的声音。","D2-02")
		"D2-04":
			if facts.has("five_red_cord"):
				var wash=str(w.get("backwash",""))
				if wash in ["wet","dry"]:
					var line="您有一件影子留在本机。" if wash=="dry" else "您带走的不是自己的影子。"
					return pair("回了一礼",["洗衣房 · 04 号回执",line],["楼梯转角 · 喜门","我一弯腰，腕上多了根红绸。"],"灯下，谁跟着我一起弯了腰？","D2-02")
		"D3-01":
			if facts.has("five_hospital_callback"):
				return pair("淋湿的领条",["门外 · 医院后勤","领取单　H03-17"],["总机转护士站 · 林护士","H03-17，是我们派去的。"],"他也说了那两个字。等着。","D1-01")
		"D3-02":
			if b.get("visit_line")=="guilan":
				return pair("多敲一下",["厂车窗边 · 桂兰","那一下，是说我也在。"],["一楼 · 老钱","他又添了一下。"],"门外学得会说话，学不会最后这一下。","D2-02")
			if b.get("visit_line")=="repeat":
				return pair("多敲一下",["厂车窗边 · 桂兰","末了我总要多敲一下。"],["三楼 · 我接的那条线","护士，我老婆找着没有？"],"那一声落在了没接的那条线上。","D2-02")
			if d.has("visit_note"):
				return pair("两张照片",["一楼 · 老钱膝头","厂车，靠窗的座位。"],["二楼 · 桂兰的留言","你敲几下，我就跟着敲几下。"],"门外也有人跟着他学。","D2-02")
			if d.has("wheelchair") or not active:
				return pair("隔离门两边",["轮椅上的人","护士，我老婆找着没有？"],["隔离门外","护士，我老婆找着没有？"],"这次，被学去的是一句求人帮忙的话。","D2-02")
		"D3-06":
			if facts.has("five_hot_rice") and facts.has("five_red_cord"):
				return pair("第七个座位",["昨夜 · 喜门","回了一礼，腕上多了一根红绸。"],["今夜 · 白门","饭还热着。席签上写着「当值人」。"],"他们等的究竟是谁？","D2-04")
		"D4-01":
			if facts.has_all(["five_group_callback","five_group_camera"]):
				return pair("门口那几步",["社区 · 回拨","只听清了「我是社区」。"],["门前 · 摄像头","三个人的手一度垂到了地上。"],"还好，那天把镜头朝向了台阶。","D2-01")
		"D4-02":
			if int(f.get("local_order",{}).get("loaves_received",0))>0 and b.get("donation")=="donate":
				return pair("一来一回",["昨天送出去的 · H03-17","绿箱子里，一块干净帆布。"],["今天捎回来的 · H03-17","林护士托人带的面包。"],"我还以为那张领条用完就作废了。","D3-01")
		"D4-03":
			if facts.has("five_watch_shadow") and f.get("items",{}).get("paper_map",false) and "D1-05" in history:
				return pair("同一把伞？",["第一晚 · 纸地图背面","我一回头，红伞就停。"],["今夜 · 驿站和卧室的监控","伞停了，门上的手也停了。"],"我摸到那行铅笔字。纸都快划破了。","D1-05")
		"D4-04":
			if facts.has("five_cut_shadow") and facts.has("five_red_cord"):
				return pair("它还记得",["喜门 · 红绸","我照着她的样子行礼。"],["戏门 · 剪线以前","我站直了，影子还在行礼。"],"在喜门前，是我学她。","D2-04")
		"D5-02":
			if facts.has("five_blueprint") and facts.has("five_bypass_indicator") and (d.has("route") or not active):
				return pair("岔路",["蓝图 · 去地铁站","铁门断电，升不起来。"],["蓝图 · 去排水道","另有一道铁栅栏。"],"锁住车站那边，排水道呢？")
		"D5-03":
			if facts.has("five_blueprint") and facts.has("five_plate") and codes.has("section"):
				var plate="维护段　"+str(codes.section)
				return pair("闸门上的路标",["车库红柜 · 原图",plate],["闸门手轮下 · 铭牌拓印",plate],"黑里摸路，手里总算有个准数。","D5-02")
		"D5-05":
			if not facts.has("five_wire_notice"): return {}
			if facts.has("five_correction") and not active and "D1-02" in history and facts.has("five_aunt_sms"):
				var stamps=Minutes.stamps(f)
				if not stamps.is_empty():
					return pair("又是两分钟",["第一天 · 本机和最后一条短信",stamps.front()+"     /     "+stamps.back()],["今夜 · 有线喇叭和正式更正",Film.wire_time(codes)+"     /     "+Film.correction_time(codes)],"那天，我以为是自己的表慢了。","D1-02")
			if facts.has("five_radio_standby"):
				return pair("两种声音",["红牌有线喇叭","免检上车，关闭其他通信设备。"],["电池收音机 · 正式频道","原地待命。"],"要是我听话关了它呢？","D5-01")
			if (d.has("archive") or not active) and facts.has("five_tv_baseline"):
				return pair("哪一条作准",["白天 · 电视","先核验，保持通信。"],["红牌有线喇叭","免检，关闭其他通信设备。"],"总得留一个声音，听听它怎么说。","D5-01")
		"D5-06":
			if facts.has("five_blueprint") and "D5-02" in history:
				var held=b.get("extra_bar",false)
				return pair("先动的那一角",["白天 · 三号锁座","扳一下，掉了一手锈。"],["夜里 · 盖板下沿","黄环横杆替锁座撑了一阵。" if held else "盖板从旧锁座那头翘起来。"],"从排水道进来，不经过车站铁门。","D5-02")
		"D5-07":
			if facts.has("five_injury_record") and "D3-02" in history:
				var minute=int(f.get("injury",{}).get("time",-1))
				if minute>=0:
					var cue=["第三天 · 林护士","要是真伤着了，记一下几点。"] if w.get("clinic",{}).get("recorded",true) else ["第三天 · 应急包","卡片上单留了一格，填时间。"]
					return pair("留白的那一格",cue,["伤情卡 · 时间","%02d:%02d　前臂咬伤"%[minute/60,minute%60]],"这回，我记得该填哪一格。","D3-02")
			if active and w.get("medical_care",{}).get("outside_voice",false) and "D1-03" in history:
				var knock="开一下门，就拿个东西。" if not b.get("aunt_exposed",false) else "东西给我。"
				return pair("又隔着一道门",["第一天 · 家门外",knock],["今夜 · 卫生间门外","开门，阿姨给你看看。"],"上回她站在屋外。这回只隔一道内门。","D1-03")
		"E-01":
			if facts.has("five_correction") and facts.has("five_dawn_broadcast") and codes.has("batch"):
				return pair("等到了",["夜里 · 更正通告","推迟到今天六点。"],["清晨 · 正式频道","第"+str(codes.batch)+"批，黄线后核验。"],"这回终于说到我们了。","D5-05")
		"E-02":
			var trip=w.get("evacuation",{})
			if active and d.has("route") and not d.has("answer") and facts.has("ferry_return") and trip.get("line",{}).get("returned",false) and "D4-02" in history:
				return pair("第四张",["西卧窗下 · 铁皮船","三个小人，船票打到 004。"],["黄线外 · 返程票","只剩一截票根。"],"这张票没算进我们的名额。","D4-02")
			if active and d.has("route") and not d.has("answer") and facts.has("five_evac_route") and facts.has("five_plate") and "D5-03" in history and codes.has("section"):
				return pair("末尾那一位",["闸门 · 铭牌拓印",str(codes.section)],["站台 · 入口段号",str(codes.section)],"拓印折了三回，最后一位还很清楚。","D5-03")
			if facts.has("five_injury_record") and "D5-07" in history:
				var record=preload("res://scripts/campaign/five_day_evacuation_checks.gd").returned_record(f,f.get("injury",{}).get("token",""))
				var minute=int(record.get("time",-1))
				if minute>=0 and minute<1440:
					return pair("一张传回来的卡",["昨夜 · 伤情卡","%02d:%02d　前臂咬伤"%[minute/60,minute%60]],["车上 · 交回手里","折痕还压在时间那一格上。"],"有人接过去，也有人记得还回来。","D5-07")
			if (d.has("answer") or not active) and facts.has("five_repair_callback") and "D1-01" in history:
				return pair("肯等的人",["第一天 · 我家门外","老周把单子举到猫眼前。"],["今天 · 黄线那边","接应员举起了证件。"],"两个都肯等我打完电话。","D1-01")
	return {}
