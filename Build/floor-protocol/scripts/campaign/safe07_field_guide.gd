extends RefCounted
## Read-only local itinerary. Never use the group's all-ready flags to send
## a resident back to a desk they have already visited.
const Intake=preload("res://scripts/campaign/safe07_intake.gd")
const STAGES=["intake","safe_night","morning"]
const CARE=[
	["register","接待台","到接待台核对保管清单并签名","接待员正在核对你的清单"],
	["medical","医务台","去医务台找陈医生做体检","陈医生正在核对资料并检查"],
	["meal","配餐台","到配餐台领取你的热饭","配餐员正在递给你热饭"],
	["safe_meal_table","餐桌","转身，把碗放在旁边的餐垫上","趁热吃"]
]

static func heading(view: Dictionary) -> String:
	if view.get("stage","")=="morning":
		return "第十三份早餐" if view.get("evidence",{}).has("morning_list") else "门外的医生"
	return {"intake":"抵达接待区","safe_night":"安稳的一夜"}.get(view.get("stage",""),"")

static func point(key: String,place: String,text: String) -> Dictionary:
	return {"key":key,"place":place,"text":text}

static func step(view: Dictionary,peer: int,inside: bool) -> Dictionary:
	if view.stage=="morning":
		var facts=view.get("evidence",{})
		var bed_id=int(view.get("safe07",{}).get("live",{}).get(str(peer),{}).get("bed",-1))
		if inside and bed_id>=0 and bed_id<Intake.BED_POINTS.size():
			var key=Intake.Knock.room_for(bed_id)
			if Intake.Knock.waiting(view,bed_id,inside,key):
				var row=view.safe07.get("knocks",{}).get(key,{})
				var prompt="有人在门外" if row.get("taps",[]).is_empty() else "听……"
				if row.get("slip",false): return point("meal","配餐台","去配餐台核对票号")
				return point(key,"寝室门",prompt)
		if not facts.has("morning_list"): return point("meal","配餐台","到配餐台核对今早的早餐名单")
		if not facts.has("morning_log"): return point("morning_log","东侧医务门禁","查看陈医生的独立门禁记录")
		return point("alarm","入口值守台","值守台传来一段录像。去入口接听")
	if view.stage=="safe_night" and view.get("sleep_scene",{}).has("safe07_points"):
		return point("","寝室","今夜门禁已锁，安心睡一觉")
	var safe=view.get("safe07",{})
	var row=safe.get("live",{}).get(str(peer),{})
	if row.is_empty(): return point("","接待区","等候接待员分配床位")
	if view.stage=="intake":
		var action=safe.get("activities",{}).get(str(peer),{}).get("station","")
		var fields=["register","medical","meal_taken","meal"]
		for i in fields.size():
			if not row.get(fields[i],false):
				var station=CARE[i]
				return point(station[0],station[1],station[3] if action==station[0] else station[2])
	var bed=int(row.get("bed",-1))
	if bed<0 or bed>=Intake.BED_KEYS.size(): return point("","寝室","等候分配床位")
	var room="西寝室" if Intake.BED_POINTS[bed].x<0 else "东寝室"
	var door=Intake.Knock.room_for(bed)
	var label="%s · %02d 床"%[room,bed+1]
	if row.get("ready",false): return point("",label,"你已安顿好，等同伴就寝")
	var opened=view.get("flags",{}).get(door+"_open",false)
	if inside and opened: return point(door,room,"从里面关好%s的门"%room)
	if not inside: return point(door,room,"进入%s，你的床位是 %02d 号"%[room,bed+1])
	return point(Intake.BED_KEYS[bed],label,"找亮着黄灯的 %02d 号床，按 E 休息"%(bed+1))

static func task_page(apps):
	var c=apps.c; var current=c.safe_guidance()
	apps.heading(heading(c.public),"SAFE-07  /  个人接待单")
	var body=apps.card(c.panel_body)
	apps.text(body,current.place,15,apps.ACCENT)
	apps.text(body,current.text,21)
	if not current.key.is_empty():
		apps.action(body,"查看接待区平面图",apps.phone.open.bind("map"))
	if c.public.stage=="morning":
		for item in [["morning_knock","08:20 · 寝室门外"],["morning_echo","投递口"],["morning_list","早餐名单"],["morning_log","医务门禁"]]:
			var record=c.public.get("evidence",{}).get(item[0],{})
			if record.is_empty() and item[0] in ["morning_knock","morning_echo"]: continue
			apps.text(c.panel_body,("待核对　" if record.is_empty() else "")+item[1],16,apps.MUTED)
			if not record.is_empty(): apps.text(c.panel_body,record.text,18)
	else:
		var row=c.safe07.live_row(c.game.multiplayer.get_unique_id())
		var completed=[]
		for field in [["register","登记"],["medical","体检"],["meal","用餐"]]:
			if row.get(field[0],false): completed.append(field[1])
		if not completed.is_empty(): apps.text(c.panel_body,"已办妥　"+"  ·  ".join(completed),16,apps.MUTED)
