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
			if not f.items.get("blueprint",false): return "缺少检修图。"
			if not f.items.get("plate_rubbing",false): return "缺少闸门铭牌的拓印。"
			if records.entrance.section!=radio.section or records.entrance.post!="维护核验区": return "窗口的段号和拓印对不上。"
		"answer":
			if records.callback.answer!=radio.answer: return "原社区号码回拨的当次问答与清晨频道不符。"
			for token in tokens:
				if not records.callback.registry.get(token,false): return "让没登记的同伴到电话旁补登记。"
		"terminal":
			if records.terminal.destination!=radio.destination or records.terminal.carriage!=radio.carriage: return "终端的终点或车厢号和广播对不上。"
		"train":
			for key in ["car","carriage","destination"]:
				if records.plate[key]!=records.terminal[key]: return "实际列车铭牌与独立终端不一致，暂缓登车。"
	return ""

# The notebook, the SAFE-07 doctor and the last train follow the same card.
static func returned_record(f: Dictionary,patient: String) -> Dictionary:
	if patient.is_empty(): return {}
	var trip=f.get("world",{}).get("evacuation",{})
	var accepted=trip.get("medical",{})
	var returned=trip.get("card_return",{})
	if not returned.get("returned",false) or returned.get("token","")!=patient: return {}
	if f.get("injury",{}).get("token","")!=patient or accepted.get("token","")!=patient or not accepted.get("treated",false): return {}
	if accepted.get("part","")=="" or not accepted.has("time"): return {}
	return accepted

# Rebuild only the display copy on Continue. The saved outcome stays verbatim.
static func departure_story(data: Dictionary) -> String:
	var original=str(data.get("outcome",""))
	var receipt=data.get("facility_closeout")
	if original.is_empty() or data.get("stage")!="complete" or not receipt is Dictionary or receipt.get("transfer_aboard")!=1: return original
	var f=data.get("five_day",{})
	var world=f.get("world",{})
	if not world.get("evacuation",{}).get("arrived",false) or not data.get("evidence",{}).has("five_injury_record"): return original
	var record=returned_record(f,f.get("injury",{}).get("token",""))
	var minute=int(record.get("time",-1))
	if minute<0 or minute>=1440: return original
	if world.get("medical_care",{}).get("outside_voice",false):
		return original+"\n\n那晚，门外的人催着开门。\n林护士没催。她等那只手自己伸过来。"
	return original+"\n\n伤情卡上写着「%02d:%02d，前臂咬伤」。\n林护士把松了的绷带重新系好。"%[minute/60,minute%60]

# Handset and notebook count people at the desk, not old registrations.
static func registered_here(s: Dictionary) -> int:
	var registry=s.get("sources",{}).get("callback",{}).get("registry",{})
	var total=0
	for token in s.get("live",{}).values():
		if registry.get(token,false): total+=1
	return total

static func content(key: String,s: Dictionary,f: Dictionary) -> String:
	var r=s.get("sources",{})
	if r.is_empty(): return "等待独立设备记录。"
	match key:
		"pipe": return "正式频道 · %s · 第%s批\n识别语：%s。黄线后先核验。\n通行抄件：维护段 %s，%s 车厢，开往 %s。"%[r.radio.time,r.radio.batch,r.radio.answer,r.radio.section,r.radio.carriage,r.radio.destination]
		"five_evac_receiver": return "接应登记牌 · %s · 第%s批\n%s\n证件号：%s。先停在黄线后。"%[r.staff.time,r.staff.batch,r.staff.post,r.staff.credential]
		"five_evac_entrance": return "墙上写着「%s」，段号 %s。\n检修图和闸门铭牌的拓印都对得上。"%[r.entrance.post,r.entrance.section]
		"five_evac_phone":
			var total=s.get("live",{}).size()
			var count="本队在场登记：%d / %d 人。"%[registered_here(s),total] if total>0 else "随行登记已核对。"
			return "按通讯录原号码回拨社区。\n值守答复：「%s」。\n%s"%[r.callback.answer,count]
		"five_evac_terminal": return "接应车信息 · 07 号门\n车号 %s · %s 车厢\n开往 %s。车停稳后再对照车身铭牌。"%[r.terminal.car,r.terminal.carriage,r.terminal.destination]
		"five_evac_train": return "车身铭牌 · 07 号门\n车号 %s · %s 车厢\n开往 %s。车号、车厢和终点都与终端一致。"%[r.plate.car,r.plate.carriage,r.plate.destination]
		"five_evac_medic": return "护士已收下伤情卡。" if f.done.has("medical") else "全员到护士身边，由持卡人递交伤情卡。"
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
