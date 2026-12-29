extends RefCounted
## Separate, revisitable device records. Comparing a copied display label never
## certifies the callback, maintenance sign or the plate on the actual carriage.
static func boarding_cleared(f: Dictionary) -> bool:
	var done=f.get("done",{})
	return done.has("medical") and done.has("train")

static func create(c) -> Dictionary:
	var codes=c.model.data.five_day.codes
	var registry={}
	for id in c.game.players: registry[c.member_tokens.get(id,"")]=true
	return {
		"radio":{"source":"battery_radio","time":"06:00","batch":codes.batch,"section":codes.section,"answer":codes.answer,"destination":"SAFE-07","carriage":"01"},
		"staff":{"source":"maintenance_staff_register","time":"06:30","batch":codes.batch,"post":"槐荫站接应组 / 维护入口","credential":"HY-M07"},
		"entrance":{"source":"maintenance_wall_sign","section":codes.section,"post":"维护核验区"},
		"callback":{"source":"registered_community_callback","answer":codes.answer,"registry":registry},
		"terminal":{"source":"operable_station_terminal","car":"HY-07-"+codes.batch,"carriage":"01","destination":"SAFE-07"},
		"plate":{"source":"physical_train_plate","car":"HY-07-"+codes.batch,"carriage":"01","destination":"SAFE-07"}}
static func mismatch(task: String,s: Dictionary,f: Dictionary,tokens: Array) -> String:
	var records=s.get("sources",{})
	if records.is_empty(): return "现场独立记录尚未就绪。"
	var radio=records.radio
	if radio.batch!=f.codes.batch or radio.section!=f.codes.section or radio.answer!=f.codes.answer or not f.done.has("radio") and f.event=="E-01":
		return "独立电池频道未确认清晨当次信息，请重新核对。"
	match task:
		"batch":
			if records.staff.batch!=radio.batch or radio.time!="06:00" or records.staff.time!="06:30" or records.staff.credential!="HY-M07": return "岗位登记牌的时间、批次或证件与清晨通告不符。"
		"route":
			if not f.items.get("blueprint",false) or not f.items.get("plate_rubbing",false) or records.entrance.section!=radio.section or records.entrance.post!="维护核验区": return "现场维护入口段号与原图、拓印不一致。"
		"answer":
			if records.callback.answer!=radio.answer: return "原社区号码回拨的当次问答与清晨频道不符。"
			for token in tokens:
				if not records.callback.registry.get(token,false): return "回拨队伍登记缺少在场队员，先在原社区号码补核身份。"
		"terminal":
			if records.terminal.destination!=radio.destination or records.terminal.carriage!=radio.carriage: return "可操作终端的目的地或开放车厢与清晨频道不符。"
		"train":
			for key in ["car","carriage","destination"]:
				if records.plate[key]!=records.terminal[key]: return "实际列车铭牌与独立终端不一致，暂缓登车。"
	return ""
static func content(key: String,s: Dictionary,f: Dictionary) -> String:
	var r=s.get("sources",{})
	if r.is_empty(): return "等待独立设备记录。"
	match key:
		"pipe": return "独立电池收音机 · 正式频道\n%s · 第 %s 批 · 维护段 %s\n当次问答：%s\n维护入口黄线后先核验；目的地 %s，开放车厢 %s。"%[r.radio.time,r.radio.batch,r.radio.section,r.radio.answer,r.radio.destination,r.radio.carriage]
		"five_evac_receiver": return "工作人员现场登记牌\n%s · 第 %s 批\n%s · 证件 %s\n维护入口墙面段号：%s\n接应员：图纸给我。后面的人也站到灯下来。"%[r.staff.time,r.staff.batch,r.staff.post,r.staff.credential,r.entrance.section]
		"five_evac_phone": return "拨打此前登记的社区号码\n值守回应当次问答：%s\n已登记身份：%s\n可要求重说；反复核验不消耗物资。"%[r.callback.answer,r.callback.registry.size()]
		"five_evac_terminal": return "操作独立站内终端 · 当前停靠\n车号 %s\n开放车厢 %s\n目的地 %s\n应急供电：07 号门。若门内有人回应，立即松手。"%[r.terminal.car,r.terminal.carriage,r.terminal.destination]
		"five_evac_train": return "实际列车车身铭牌\n车号 %s · %s 车厢\n目的地 %s\n医务岗放行后，按门上的开关登车。"%[r.plate.car,r.plate.carriage,r.plate.destination]
		"five_evac_medic": return "医务交接岗\n%s · 已包扎\n请全员到灯下清点，交接完整医疗记录。"%[f.injury.get("part","")]
	return ""
static func valid(records: Variant) -> bool:
	if not records is Dictionary or records.size()!=6: return false
	var fields={"radio":["source","time","batch","section","answer","destination","carriage"],"staff":["source","time","batch","post","credential"],"entrance":["source","section","post"],"callback":["source","answer"],"terminal":["source","car","carriage","destination"],"plate":["source","car","carriage","destination"]}
	var sources=[]
	for key in fields:
		if not records.get(key) is Dictionary: return false
		for field in fields[key]:
			var value=records[key].get(field)
			if not value is String or value.is_empty() or value.length()>128: return false
		if records[key].source in sources: return false
		sources.append(records[key].source)
	var registry=records.callback.get("registry")
	if not registry is Dictionary or registry.size()>128: return false
	for token in registry:
		if not token is String or token.is_empty() or token.length()>64 or registry[token]!=true: return false
	return true
