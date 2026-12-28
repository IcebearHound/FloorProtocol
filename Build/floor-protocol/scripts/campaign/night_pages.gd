extends RefCounted
## Working notes, never an independent quest log. A visit only exists once
## the story has actually entered it. All earlier leaves are read-only.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const START={
	"D1-01":"早上八点，床头的电话没响。\n信号倒是满格，一个网页也打不开。",
	"D1-02":"周师傅走的时候，提起昨晚有人来抄表。\n楼下那位阿姨没给开门。",
	"D1-03":"包裹放好了。我故意把面单朝下。\n她再来，我得贴着猫眼看仔细。",
	"D1-04":"电话响了。现在连我自己报出名字，\n听起来都像在冒充谁。",
	"D1-05":"灯灭了。窗户上只剩我的脸。\n得找个亮着灯的地方，买支手电。",
	"D2-01":"睡前我把订单号写在手背上。\n早上一看，枕套上也印了一份，反的。",
	"D2-02":"外套搭在胳膊上，袖子还在滴水。\n洗衣房门上写着：请勿混洗。",
	"D2-03":"预约单上，领取地点是加油站。\n不知道那里还有没有电。",
	"D2-04":"客厅东窗正对着职工宿舍。\n小时候停电，她闪两下手电，我回一下。",
	"D3-01":"门把手上缠的那一圈布，夜里没动过。\n至少我这边没动过。",
	"D3-02":"医院里连地板上都有线。\n从前来看病，从来没注意过。",
	"D3-03":"小店里飘出一点焦面粉味。\n有一会儿，我真把今天当成了星期天。",
	"D3-04":"街上有人在跑。有人在喊慢一点。\n我站在原地，想听清他们在喊谁。",
	"D3-05":"东门关上那一下，我肩膀都震麻了。\n家里那几扇薄门，经得起几下？",
	"D3-06":"屋里一静，冰箱的声音就特别大。\n刚才压缩机停了。还有一个声音。",
	"D4-01":"我把昨天的事从头写了一遍。\n光凭一个人说的话，什么都能说通。",
	"D4-02":"社区说还能出门一趟。\n我把要带回来的东西写在鞋盒盖上。",
	"D4-03":"醒来以后我不敢马上转身。\n床边那块地板，平时踩上去会响。",
	"D4-04":"我在脑子里把车库到侧院的路走了三遍。\n哪儿能拐弯，哪儿只能往前。",
	"D5-01":"天刚亮，电视里传来一串短音。\n我把笔握得太紧，纸都扎破了。",
	"D5-02":"住了这么久，家里的每一扇门我都认得。\n可我从来没数过脚下的。",
	"D5-03":"纸上的线很细，画到一半还断了。\n底下的人靠什么认路？",
	"D5-04":"这次收拾东西，我只带能用上的。\n照片背面写着日期，我又看了一眼。",
	"D5-05":"我把收音机的音量拧小一格。\n要能听清里面的话，也要听得见门外。",
	"D5-06":"这张纸蹭了一手灰。\n顾不上写字了。",
	"D5-07":"还没天亮。手一直在抖。\n先把要用的东西一样样摆开。",
	"E-01":"闹钟没响，天还是亮了。\n出发前再核一遍手里的东西。",
	"E-02":"到了这儿，所有人都在往前挤。\n我想起第一天，周师傅还站在门外。",
}
const END={
	"D1-01":"周师傅把钳子还给我，问昨晚有人来抄表没有。楼下那位阿姨没敢开门。",
	"D1-02":"她用右手举起钥匙，右边衣领上别着一朵白花。我看得很清楚，有一瓣短了一截。",
	"D1-03":"量完窗框，铅笔头断在了木头里。夜里得离那块板远点。",
	"D1-04":"接电话和自己拨出去，原来是两件事。订单留在手机里，明天照着收。",
	"D1-05":"我把手电放在伸手就够得着的地方。关门时，特意又往外看了一眼。",
	"D2-01":"门口和侧院都装了摄像头。屏幕上那一小块台阶，我现在闭眼都能画。",
	"D2-02":"机器停下来的时候，我还以为是自己耳朵聋了。门楔我收下了。",
	"D2-03":"充电时我盯着最后一格灯。它亮起来，我才想起该眨眼。",
	"D2-04":"三盏灯都亮了。跑到大路上，我才敢回头去数。",
	"D3-01":"护士站的电话接通以后，我又让对方把领取单从头念了一遍。",
	"D3-02":"我把伤情记录卡夹在医疗包里。林护士教的顺序，趁还记得先写下来。",
	"D3-03":"纸盒底洇了一个油圈。最后一炉出炉的时候，店里谁也没催。",
	"D3-04":"东门关上了。我贴着门喘了好一会儿才听清，另一边也有人在喘。",
	"D3-05":"四处门都亲手试过了。我把最后一枚螺丝拧紧，又多拧了半圈。",
	"D3-06":"天快亮的时候，后门暂时堵住了。窗边的气声还黏在我耳朵里。",
	"D4-01":"三个人的话能对上。可一个人说完，另外两个才开口。",
	"D4-02":"东西收进了一楼卫生间。夜里从床到门要走几步，我也试了一遍。",
	"D4-03":"录像有尽头。切到实时画面，人还站在卧室门外。",
	"D4-04":"机器狗的画面再没回来。屋里一间一间看过了，我还是不敢喊名字。",
	"D5-01":"我把广播编号抄了两遍。那段声音停了很久，外面还没散。",
	"D5-02":"房子底下藏着另一条路。纸在折痕上快断了，我拿胶带粘了一遍。",
	"D5-03":"手摇到最后几圈，掌心磨破了。拓印和原图放在一起，回去再看。",
	"D5-04":"横杆扣上了。浴室里每个人的呼吸声都很近。",
	"D5-05":"更正通告到了。最早叫人往下走的，偏偏说得最像真的。",
	"D5-06":"闩扣住了。松开手以后，还能看见把手的形状印在掌心里。",
	"D5-07":"伤情卡上的时间是我写的。后来眯了一会儿，再睁眼，天就亮了。",
	"E-01":"走过桥，我把拓印又摸了一遍。还在。",
	"E-02":"登记处问住址。我差一点说成了门牌背面那个倒着的号码。",
}
const CHOICES={
	"invitation":{"excuse":"没跟她进门","accuse":"当面质问了她","speaker":"让她听了电话外放","enter":"跟她进了屋","retreat":"在门槛前退了回来"},
	"door":{"open":"给来人开过门","refuse":"没开前门"},
	"courier":{"open":"放行了送货人","reject":"拒收保温箱"},
	"donation":{"donate":"捐出了帆布","decline":"把帆布留在了家里"},
	"visitors":{"open":"给三人开了门","reject":"没有放行"},
	"broadcast_choice":{"wait":"等了更正通告","descend":"下去核实过"},
	"power_priority":{"power_light":"把电留给了灯","power_camera":"优先保住监控"},
}

static func pages(data: Dictionary,signal_note: String="",reader: String="") -> Array:
	var f=data.five_day
	var marks=0
	var again=false
	if not reader.is_empty():
		var world=f.get("world",{})
		marks=preload("res://scripts/campaign/near_callers.gd").mark(world.get("siege",{}),reader)
		again=float(world.get("false_platform",{}).get("seen",{}).get(reader,0.))>=3.
	const Handle=preload("res://scripts/campaign/second_handle.gd")
	var took=Handle.collected(data)
	const Fare=preload("res://scripts/campaign/river_fare.gd")
	var fare=Fare.kept(data)
	var returned=Fare.sent(f.get("world",{}).get("evacuation",{}))
	var reached=Handle.home_safe(f)
	var scored=Handle.TOOL in f.get("injury",{}).get("used",[])
	var result=[]
	for id in f.get("history",[])+[f.event]:
		if not START.has(id) or not Rules.catalog().has(id): continue
		var definition=Rules.catalog()[id]
		var active=id==f.event
		var entry={"id":id,"day":int(definition.day),"live":active,"choice":"",
			"clock":Clock.text(data) if active else "%02d:%02d"%[int(definition.minute)/60,int(definition.minute)%60],
			"heading":Rules.field_title(data) if active else Rules.field_title({"five_day":{"event":id,"done":{}}}),
			"body":START[id] if active else END[id]}
		for group in definition.get("groups",[]):
			entry.choice=CHOICES.get(group,{}).get(f.branches.get(group,""),"")
		if id=="D4-03":
			var palm=f.get("world",{}).get("intrusion",{}).get("palm",{})
			if palm.get("released",-1.)>=0:
				entry.body="照着它，它才松手。那节电池\n滚出来的时候，还是热的。"
			elif active and not palm.is_empty():
				entry.body="谁在西卧床尾敲地板？\n把手电拿来，照久一点。"
		if id=="D3-04" and not active and reached:
			entry.body="她过来了。路边、绞盘、铁门外，\n我见了三次那两道黑杠。"
		if active and id=="D3-05" and Handle.available(data):
			entry.body="门里门外，怎么会是同一张脸？\n回去看看。副把手上拴了张纸。"
		if took and (entry.day==4 or id in ["D3-04","D3-05","D3-06"] or (id=="D5-07" and not marks)):
			entry["east_tag"]=true
			entry["tooth"]=scored
		if fare and (id in ["D4-02","D4-03","D4-04","E-02"]):
			entry["fare"]=true
			entry["returned"]=returned
			if id=="D4-02": entry.body="敲了三下。船上站起来三个小人。\n我来回数了两遍。票是四号。"
			if id=="E-02" and returned: entry.body="黄线外那个人没上前。\n他看着我的脚，像在等我踮起来。"
		if marks and entry.day>=5:
			entry["portraits"]=marks
			entry["again"]=again
			if id=="D5-01" and not active:
				entry.body="那条缝只够一只眼睛往外看。\n他们倒是都看见我了。"
		if active:
			if id=="D2-04" and not signal_note.is_empty(): entry.body=signal_note
			var done=f.get("done",{})
			entry["done"]=done.size()
			for action in definition.tasks:
				if done.has(action.id): entry["previous"]=str(action.title)
		result.append(entry)
	return result

static func options(c) -> Array:
	var result=[]
	var view=c.public
	var f=view.five_day
	var inventory=c.campaign_inventory
	var peer=c.game.local_player.peer_id
	var stock=inventory.contents()
	for task in c.task_focus.ordered(c):
		var station=Rules.guide_station(f,task)
		var key=c.five_day.physical_key(station) if not station in c.five_day.phone.STATIONS and station!="" else ""
		var needed=Physical.errand_item(str(f.event),str(task.id))
		var gear=""
		var have=false
		if not needed.is_empty():
			have=int(stock.get(needed,0))>0
			gear=inventory.item_title(needed)
		var reserved=int(f.get("holds",{}).get(task.id,{}).get("actor",0)) not in [0,peer]
		var route=key if not task.has("group") and not reserved and c.targets.has(key) and c.handbook.task_uses_route_key(task,key) else ""
		var goal=c.goal_text() if result.is_empty() else Rules.field_action(view,task,peer)
		var location=""
		if station in c.five_day.phone.STATIONS:
			location={"phone":"手机","phone_shop":"手机商店","phone_map":"手机地图","bedroom_monitor":"卧室监控"}.get(station,"")
		elif is_instance_valid(c.targets.get(key)):
			location=str(c.targets[key].get_meta("title","")).get_slice("/",0)
		var placed=not route.is_empty() and not have and not Physical.loose(view,peer,needed).is_empty()
		result.append({"id":task.id,"placed":placed,"title":str(goal).strip_edges().replace("\n","　"),"route":route,
			"place":location,"phone":station in ["phone","phone_shop","phone_map"],
			"tracked":route!="" and c.handbook.tracked_place==route and c.handbook.tracked_event==f.event,
			"label":gear,"gear":needed,"have":have,"busy":reserved,"choice":task.has("group")})
	preload("res://scripts/campaign/registry_job.gd").add_note(c,result,peer)
	return result
