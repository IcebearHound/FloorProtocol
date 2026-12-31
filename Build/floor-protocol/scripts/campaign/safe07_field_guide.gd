extends RefCounted
## Read-only local itinerary. Never use the group's all-ready flags to send
## a resident back to a desk they have already visited.
const Intake=preload("res://scripts/campaign/safe07_intake.gd")
const STAGES=["intake","safe_night","morning"]
const CARE=[
	["register","接待台","到接待台按住 E 签接待登记单","按住 E 签名，松开停笔"],
	["medical","医务台","去医务台找陈医生做体检","陈医生正在给你做检查"],
	["meal","配餐台","到配餐台领取你的热饭","配餐员正在递给你热饭"],
	["safe_meal_table","餐桌","把碗放在中排空座的蓝餐垫上","趁热吃"]
]

static func brief(view: Dictionary,key: String,patient: String="") -> Array:
	var facts=view.get("evidence",{})
	var f=view.get("five_day",{})
	if view.get("stage","")=="morning":
		match key:
			"transfer_lift":
				return ["七号梯","同批的票已被冒用。全员进梯。\n认准蓝牌，凭原件补票。"]
			"alarm":
				if facts.has("morning_bowl"): return ["问值守台","08:22 才画圈。谁端走了碗？"]
				if facts.has("morning_stub"): return ["问值守台","08:22 餐票已退。谁还在领餐？"]
				return ["联系值守台","早餐名单上有个名字写了两次。"]
			"morning_log":
				return ["核对敲门时间","08:20 陈医生真在门外吗？"]
			"meal":
				if facts.has("morning_echo"): return ["核对餐票","门下多了一张十三号票。"]
				if facts.has("morning_log"): return ["回配餐台","林护士跟进了隔离区。\n先核对同号的早餐票。"]
				return ["核对早餐名单","昨晚是十二份。配餐员说，\n早饭还按同一张单子领。"]
		if facts.has("medic"): return ["认一认门外的人","陈医生说过，八点去隔离区。\n八点二十，门外却是他的声音。"]
		return ["听听门外的动静","有人自称陈医生，想让你开门。"]
	var live=view.get("safe07",{}).get("live",{})
	match key:
		"register":
			if "E-02" in f.get("history",[]): return ["抵达 SAFE-07","清晨上的车，下车时天都黑了。\n物资在 B-07，签收后留好副联。"]
			return ["办理入住","行李要寄存，凭清单才能取回。"]
		"medical":
			if not Intake.CounterService.record_for(view,patient).is_empty():
				return ["让陈医生看伤","车上还给你的那张卡，\n记着你被咬的时间。"]
			return ["接受入区体检","去寝室前，陈医生要逐人检查。"]
		"meal":
			if facts.has("medic"): return ["先吃口热饭","今晚留观，陈医生值夜班。\n八点去隔离区，林护士接班。"]
			return ["领取晚餐","体检结束了，先吃饭再去寝室。"]
		"safe_meal_table":
			if live.size()>1: return ["吃完自己的晚餐","每人领一碗，轮流在蓝餐垫上吃。\n收好餐票，明早还得用。"]
			return ["吃完晚餐","配餐员让你把单子收好。\n明早还得用。"]
	if key.is_empty() and view.stage=="intake" and not view.get("flags",{}).get("meal",false) and Intake.dinners_finished(live)>0:
		return ["等同伴吃完","把蓝餐垫让给同伴。\n大家吃完，寝室区才开门。"]
	if view.get("sleep_scene",{}).has("safe07_points"): return ["安心过夜","门禁落锁，走廊里有人值守。"]
	if facts.has("meal"): return ["按床号找寝室","腕带和餐票上是同一个号。\n今晚这批人，一共十二位。"]
	return ["安顿下来","交接区按床号安排今晚的住处。"]

static func point(key: String,place: String,text: String) -> Dictionary:
	return {"key":key,"place":place,"text":text}

static func step(view: Dictionary,peer: int,inside: bool) -> Dictionary:
	if view.stage=="morning":
		var facts=view.get("evidence",{})
		if view.has("safe07_dispatch"):
			var call=view.safe07_dispatch
			if call.has("full_at"): return point("transfer_lift","七号梯","地下设施  ·  07")
			if call.aboard>0: return point("transfer_lift","七号梯","已进梯    %d / %d"%[call.aboard,call.party])
			return point("transfer_lift","七号梯","值守台旁  ·  七号梯")
		var bed_id=int(view.get("safe07",{}).get("live",{}).get(str(peer),{}).get("bed",-1))
		if inside and bed_id>=0 and bed_id<Intake.BED_POINTS.size():
			var key=Intake.Knock.room_for(bed_id)
			if Intake.Knock.waiting(view,bed_id,inside,key):
				var row=view.safe07.get("knocks",{}).get(key,{})
				var prompt="有人在门外" if row.get("taps",[]).is_empty() else "听……"
				if row.get("slip",false): return point("meal","配餐台","去配餐台核对票号")
				return point(key,"寝室门",prompt)
		if not facts.has("morning_list"): return point("meal","配餐台","去配餐台核对早餐名单")
		if not facts.has("morning_log"): return point("morning_log","东侧医务门禁","查陈医生的门禁记录")
		return point("alarm","入口值守台","去入口值守台接听")
	if view.stage=="safe_night" and view.get("sleep_scene",{}).has("safe07_points"):
		return point("","寝室","今夜门禁已锁，安心睡一觉")
	var safe=view.get("safe07",{})
	var row=safe.get("live",{}).get(str(peer),{})
	if row.is_empty(): return point("","交接区","等候接待员分配床位")
	if view.stage=="intake":
		var action=safe.get("activities",{}).get(str(peer),{}).get("station","")
		if row.get("needs_signer",false): return point("register","接待台","到台前核对腕带，请队友代签")
		if row.get("register",false) and not row.get("ready",false) and (not row.get("meal_taken",false) or row.get("meal",false)) and Intake.applicant(safe.live,peer)>0:
			return point("register","接待台","和伤员一起到台前，按住 E 代签")
		var fields=["register","medical","meal_taken","meal"]
		for i in fields.size():
			if not row.get(fields[i],false):
				var station=CARE[i]
				if station[0]=="safe_meal_table" and action!=station[0] and Intake.table_busy(view):
					return point(station[0],station[1],"同伴正在吃饭，等蓝餐垫空出来")
				return point(station[0],station[1],station[3] if action==station[0] else station[2])
		if not view.flags.get("meal",false): return point("","餐厅",Intake.dinner_wait(view))
	var bed=int(row.get("bed",-1))
	if bed<0 or bed>=Intake.BED_KEYS.size(): return point("","寝室","等候分配床位")
	var room="西寝室" if Intake.Knock.room_for(bed)=="safe_room_left" else "东寝室"
	var door=Intake.Knock.room_for(bed)
	var label="%s · %02d 床"%[room,bed+1]
	if row.get("ready",false): return point("",label,"你已安顿好，等同伴就寝")
	var opened=view.get("flags",{}).get(door+"_open",false)
	if inside and opened: return point(door,room,"从里面关好%s的门"%room)
	if not inside: return point(door,room,"去%s，找 %02d 号床"%[room,bed+1])
	return point(Intake.BED_KEYS[bed],label,"找亮黄灯的 %02d 号床"%(bed+1))

static func task_page(apps):
	preload("res://scripts/campaign/shelter_pass.gd").new().page(apps)
