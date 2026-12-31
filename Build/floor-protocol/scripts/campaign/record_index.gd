extends RefCounted
## A read-only index. Stable row ids survive a sync, even when the oldest
## line is evicted. Never merge a visitor with the voice on the telephone.
const Call=preload("res://scripts/campaign/five_day_community_call.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
const Negative=preload("res://scripts/campaign/guest_negative.gd")
# These discoveries arrive with a source of their own. Keep a local
# photo if one exists from an older visit, but don't render the city
# a second time just because a resident answered their phone.
const CALLS=["five_repair_callback","five_aunt_callback","five_community_callback",
	"five_group_callback","five_hospital_callback","five_courier_station","five_evac_answer"]
const PRINT=preload("res://scripts/campaign/registry_job.gd").PROOF
const WITNESS="plate:yard"
const REPAIR_LETTER="sms:repair_reply"
const Ticket=preload("res://scripts/campaign/repair_ticket.gd")
const Trace=preload("res://scripts/campaign/return_signal.gd")
const COMPARE="compare:"
const PAPERS=["meal","medic","morning_knock","morning_echo","morning_list","morning_log"]
const MARKS=["morning_bowl","morning_stub"]
const ORIGINALS=CALLS+PAPERS+preload("res://scripts/campaign/backline_sheet.gd").KEYS+[PRINT,"exchange_carbon","exchange_101","line_brake","switchboard_leak","five_blueprint","five_group_camera",
	"five_tv_baseline","five_wire_notice","five_radio_standby","five_dawn_broadcast",
	"five_correction","five_plate","five_aunt_sms","five_factory_window","five_visit_line"]
# Within a day every scene can restart the clock. Use the route of the
# paper through the world, not JSON key order, to put the latest item first.
const LABELS={
	"five_dead_line":"断线回声","five_repair_callback":"物业回拨","exchange_carbon":"总机报号",
	"five_aunt_sms":"张阿姨的短信","five_aunt_callback":"张阿姨的电话","exchange_101":"101 回声",
	"five_parcel_recovered":"包裹退回驿站","line_parcel":"门牌","five_community_callback":"社区受理号",
	"five_dispatch_half":"撕开的分拣联","five_courier_station":"驿站回拨","line_waybill":"签收人",
	"five_laundry_escape":"员工间门后","five_fourth_drum":"负一层的门","five_drum_echo":"员工间回声","five_crew_return":"加油站回执",
	"five_empty_bed":"空床纸带","line_verified":"夏禾的工牌","measure:pulse":"隔离区送站联","measure:relief_book":"上一班的底联",
	"five_red_cord":"腕上的红绸",
	"five_hospital_callback":"帆布领条","line_canvas":"隔帘","five_find_guilan":"签收便条",
	"five_factory_window":"桂兰留言","five_visit_line":"病房电话","east_winch":"护腕纸牌",
	"five_rear_detail":"后门锁扣","five_release_detail":"卷帘锁罩","five_hot_rice":"第七席的饭",
	"five_group_callback":"回拨中断","five_group_camera":"门前录像","line_visit":"多出的一双鞋",
	"ferry_return":"四号返程票","five_cut_shadow":"剪断的红线",
	"five_tv_baseline":"电视通告","five_blueprint":"检修原图","five_bypass_indicator":"指示窗",
	"five_filament":"图外的线","five_plate":"铭牌拓印","five_wire_notice":"有线广播",
	"five_radio_standby":"电台待命","switchboard_leak":"07 回线","line_carrier":"空频","five_correction":"更正通告",
	"line_brake":"下层制动杆","five_care_guidance":"包扎图示","five_injury_record":"伤情卡",
	"five_dawn_broadcast":"六点广播","five_evac_batch":"接应员证件","five_evac_route":"入口段号",
	"five_evac_answer":"接应口令","five_train_terminal":"终端摘记","five_evac_terminal":"站内终端",
	"five_train_observed":"验车记录","five_evac_train":"车身铭牌",
	"line_receipt":"交班簿","receipt":"登记副联","medic":"体检签名","meal":"晚餐票",
	"morning_knock":"门外的声音","morning_echo":"门下的餐票","morning_bowl":"碗底的圈",
	"morning_stub":"餐票存根","morning_list":"早餐名单","morning_log":"医务门禁","morning_return":"值守台录像"
}
# Names on the strip double as Q targets. Keep the two prints distinct
# even when their full sources both start with 竣工剖面图.
const SHEETS={
	"measure:print:monthly":"月检表","measure:oct_cancel":"考勤卡","measure:oct_line":"回线架",
	"measure:asbuilt":"剖面原图","measure:asbuilt_recall":"剖面复拍",
	"measure:stub":"退号存根","measure:patchlog":"转接单","measure:voucher":"夜餐券",
	"measure:meal":"槐荫晚报","measure:personnel":"人事科","measure:pipe":"管线标高",
	"measure:rollcall":"回程复秤","measure:carbon":"留置底联","measure:palm":"掌纹",
	"measure:valve":"回水联锁","measure:step":"平台复测","measure:time":"到场复核"
}
# Q still pins the selected record. Suggest a source only if the player
# has actually found it. A/D and the strip remain free after that first turn.
const RELATED={
	"measure:oct_roll":["measure:oct_cancel","five_red_cord"],
	"measure:oct_cancel":["measure:oct_line","measure:stub","measure:print:monthly","measure:personnel","five_hot_rice"],
	"measure:oct_line":["measure:oct_cancel","measure:pipe","five_cut_shadow"],
	"measure:relief":["measure:relief_book","measure:carbon","line_receipt"],
	"measure:relief_book":["morning_return","five_wire_notice","five_aunt_sms","measure:oct_cancel"],
	"measure:pulse":["five_empty_bed","medic","five_injury_record"],
	"line_verified":["line_carrier","line_receipt"],"line_receipt":["line_verified","line_carrier"],
	"exchange_carbon":["five_aunt_sms"],"exchange_101":["five_aunt_callback","five_aunt_sms"],
	"five_dispatch_half":["five_courier_station","line_waybill"],"five_courier_station":["five_dispatch_half"],
	"five_laundry_escape":["five_drum_echo","five_fourth_drum"],"five_drum_echo":["five_laundry_escape","five_fourth_drum"],
	"five_fourth_drum":["five_drum_echo","five_laundry_escape"],
	"five_crew_return":["five_highway"],"five_highway":["five_crew_return"],
	"five_hospital_callback":["five_find_guilan"],"five_find_guilan":["five_factory_window","five_hospital_callback"],
	"five_factory_window":["five_visit_line","five_find_guilan"],"five_visit_line":["five_factory_window"],
	"five_empty_bed":["measure:pulse","five_injury_record","line_canvas"],
	"five_injury_record":["measure:pulse","five_empty_bed","medic"],
	"measure:ring":["measure:print:ring","measure:patchlog"],
	"measure:patchlog":["measure:stub","measure:pipe","measure:ring","measure:print:ring"],
	"measure:stub":["measure:patchlog","measure:voucher","measure:personnel","measure:meal","measure:refund"],
	"measure:voucher":["measure:stub","measure:personnel","measure:meal"],
	"measure:personnel":["measure:stub","measure:voucher","measure:oct_cancel","measure:print:monthly","measure:meal"],
	"measure:print:monthly":["measure:oct_cancel","measure:personnel"],
	"measure:meal":["measure:pipe","measure:voucher","measure:stub","measure:personnel"],
	"measure:time":["measure:stub","measure:oct_cancel"],
	"measure:pipe":["measure:meal","measure:carbon","measure:asbuilt","measure:step"],
	"measure:step":["measure:valve","measure:pipe"],"measure:rain":["measure:pipe"],
	"measure:end":["measure:pipe"],"measure:palm":["measure:carbon"],
	"measure:carbon":["measure:rollcall","measure:palm","measure:pipe"],
	"measure:rollcall":["measure:carbon","measure:asbuilt_recall","measure:stub"],
	"measure:asbuilt":["measure:asbuilt_recall","measure:pipe"],
	"measure:asbuilt_recall":["measure:asbuilt","measure:rollcall"],
	"measure:refund":["measure:stub","measure:print:refund"],
	"measure:valve":["measure:print:valve","measure:step"],
	"measure:sounding":["measure:print:sounding"],
	"measure:negative":["measure:print:negative"],
	"five_aunt_sms":["five_aunt_callback","five_community_callback"],
	"five_aunt_callback":["five_aunt_sms"], "five_community_callback":["five_aunt_callback","five_aunt_sms"],
	"five_red_cord":["five_cut_shadow","five_hot_rice"],"five_hot_rice":["five_red_cord"],
	"five_cut_shadow":["five_red_cord","five_hot_rice"],
	"five_group_callback":["five_group_camera"],"five_group_camera":["five_group_callback"],
	"five_blueprint":["five_plate","five_bypass_indicator"],"five_plate":["five_blueprint"],
	"five_bypass_indicator":["five_blueprint"],"five_filament":["five_blueprint"],
	"five_tv_baseline":["five_wire_notice"],"five_wire_notice":["five_tv_baseline","five_radio_standby"],
	"five_radio_standby":["five_wire_notice"],"five_correction":["five_wire_notice"],
	"five_dawn_broadcast":["five_correction"],"five_evac_batch":["five_dawn_broadcast"],
	"five_evac_route":["five_plate"],"five_evac_answer":["five_dawn_broadcast"],
	"five_train_terminal":["five_train_observed"],"five_train_observed":["five_train_terminal"],
	"five_evac_terminal":["five_evac_train"],"five_evac_train":["five_evac_terminal"],
	"medic":["morning_log","five_injury_record"],"meal":["morning_list","morning_echo"],
	"morning_knock":["morning_log","medic"],"morning_echo":["meal"],
	"morning_log":["morning_knock","medic"],"morning_list":["meal","morning_echo"],
	"morning_bowl":["morning_return","morning_list"],"morning_stub":["morning_return","morning_list"],
	"morning_return":["morning_bowl","morning_stub","morning_list"]
}
var rows={}
var reels={"facts":[],"speech":[],"activity":[]}
var work_orders=[]
var quotes={}

static func normalize(id: String) -> String:
	# Some old notification indexes serialized integral ids with a .0.
	if id.begins_with("dialogue:") and id.ends_with(".0"): return id.trim_suffix(".0")
	return id

func counterpart(id: String) -> String:
	var row=rows.get(id,{})
	if row.has("paired"): return row.paired
	if row.has("insert"): return row.insert
	var key=row.get("fact","")
	if key.begins_with("measure:print:"):
		var field="fact:measure:"+key.trim_prefix("measure:print:")
		if rows.has(field): return field
	for other in RELATED.get(key,[]):
		var target="fact:"+str(other)
		if not rows.has(target): continue
		# A directory is not yet Zhao's record. The name is only
		# legible at the far end of the room, once the paper arrives.
		if key=="measure:personnel" or other=="measure:personnel":
			if rows["fact:measure:personnel"].entry.get("cutting")!="dossier": continue
		return target
	return ""

# The station and the shelter share day 6 in the save. Zero is already
# the desk's SAFE-07 heading, not a new date in the campaign.
static func shelter_fact(key: String) -> bool:
	return key in ["receipt","medic","meal","line_receipt","line_verified"] or key.begins_with("morning_") or key.begins_with("measure:")

func collect(c):
	var facts=c.services.facts()
	var rank={}
	for key in LABELS: rank[key]=rank.size()
	var keys=facts.keys()
	keys.sort_custom(func(a,b):
		var day_a=int(facts[a].day); var day_b=int(facts[b].day)
		if day_a!=day_b: return day_a>day_b
		if a.begins_with("order:") and b.begins_with("order:"): return a<b
		if a.begins_with("order:")!=b.begins_with("order:"): return a.begins_with("order:")
		if a.begins_with("morning_")!=b.begins_with("morning_"): return a.begins_with("morning_")
		# The knock is recorded before the clock resets. Only compare
		# times within the new morning; either counter can be visited first.
		if a.begins_with("morning_"):
			if a=="morning_knock" or b=="morning_knock": return a!="morning_knock"
			var ta=float(facts[a].get("time",0.)); var tb=float(facts[b].get("time",0.))
			if ta!=tb: return ta>tb
		var left=int(rank.get(a,-1)); var right=int(rank.get(b,-1))
		return left>right if left!=right else a<b)
	for key in keys:
		var f=facts[key]
		var source=str(f.source)
		var person=int(f.get("person",-1))
		if person<0 and key.begins_with("resident_"): person=int(key.get_slice("_",1))
		if key=="five_blueprint" and source=="Day1起就在柜内的旧图纸": source="第一天就放在柜里的旧图纸"
		var title=LABELS.get(key,SHEETS.get(key,source.get_slice(" · ",0)))
		if person in range(6): title=c.State.RESIDENTS[person][0]
		var kind="记录"
		if key==PRINT: kind="底片"
		elif key.begins_with("measure:print:") and key!="measure:print:monthly": kind="规程"
		elif f.has("cutting"): kind="原件"
		elif key in Negative.FRAMES:
			title=Negative.FRAMES[key]
			kind="夹影"
		elif key.begins_with("carbon:"): kind="小票"
		elif key in ["switchboard_leak","exchange_carbon","exchange_101"]: kind="串音"
		elif key.begins_with("line_") and preload("res://scripts/campaign/night_line.gd").ROLLS.has(key.trim_prefix("line_")): kind="底带"
		elif key=="five_plate": kind="拓印"
		elif key=="five_blueprint": kind="图纸"
		elif key in ["five_rear_detail","five_release_detail"]: kind="照片"
		elif key in CALLS or key.ends_with("_callback"): kind="电话"
		elif key=="five_aunt_sms": kind="短信"
		elif key in ["five_tv_baseline","five_wire_notice","five_radio_standby","five_correction","five_dawn_broadcast"]: kind="广播"
		elif key=="five_group_camera": kind="录像"
		elif key=="five_dead_line" or key.begins_with("tape:"): kind="录音"
		elif key.begins_with("rule:"): kind="守则"
		elif key.begins_with("order:"): kind="底片" if f.has("registration") else "检修"
		var id="fact:"+key
		var reel={"title":title,"day":0 if shelter_fact(key) or f.has("registration") else int(f.day),"kind":kind,"mode":"facts","ids":[id]}
		rows[id]={"reel":reel,"source":source,"fact":key,"entry":f}
		# The first print alone does not establish the duplicate. Only
		# suggest the roll call once this shift's second print is visible.
		if f.has("registration") and f.get("exposed",false) and f.registration=="S-"+str(c.public.get("code","")) and facts.has("morning_list"):
			rows[id].paired="fact:morning_list"
		if key==PRINT:
			# Two original plates form a single piece of evidence. The earlier
			# exposure lives only in the left-hand slot when comparing it.
			rows[id]["plate"]="pane"
			rows[id]["insert"]=WITNESS
			rows[id].source="乙片  /  16:04:21"
			var witness=f.duplicate()
			witness.text="甲片背面有一行铅笔字：我还没敲门，里头就有人说了声“请进”。用的是我的嗓子。"
			rows[WITNESS]={"reel":reel,"source":"甲片  /  16:04:20","fact":key,"entry":witness,"plate":"yard"}
		reels.facts.append(id)
		if kind=="检修": work_orders.append(id)
	attach_reply(c.public.get("five_day",{}))
	add_log(c.public.get("dialogue_log",[]),false)
	if not c.active: add_log(c.game.state.get("dialogue_log",[]),true)
	reels.speech.reverse(); reels.activity.reverse()

# The phone already owns the reply. Like the back of a photograph, it
# occupies the left slot only; there is no extra fact, alert or reel.
func attach_reply(f: Dictionary):
	if not f.get("branches",{}).get("asked_about_knock",false): return
	var echo=rows.get("fact:"+Trace.KEY,{})
	if not Trace.valid_offsets(echo.get("entry",{}).get("offsets")): return
	for sms in f.get("messages",[]):
		if sms.get("from","")!=Ticket.ISSUER or not sms.has_all(["day","time"]): continue
		var number=Ticket.issued(sms)
		if number.is_empty(): continue
		var text=Ticket.words(sms)
		if text.is_empty(): return
		var source=str(sms.from).get_slice(" · ",0)+"  /  "+str(sms.time)
		var reel={"title":"报修回信","day":int(sms.day),"kind":"短信","mode":"facts","ids":[REPAIR_LETTER]}
		rows[REPAIR_LETTER]={"reel":reel,"source":source,"fact":"","entry":{"text":text},"work_order":number}
		echo.insert=REPAIR_LETTER
		return

func add_log(log: Array,facility: bool):
	var previous={}; var current={}
	var leg=""
	var at_shelter=facility
	for i in log.size():
		var entry=log[i]
		var source=Textbox.display_name(str(entry.speaker))
		var id="facility:"+str(i) if facility else "dialogue:"+str(int(entry.get("id",i)))
		var station=entry.get("station","")
		if station in ["register","medical","safe_wake","safe_meal_table","morning_log","alarm"]: at_shelter=true
		var day=0 if at_shelter else int(entry.get("day",1))
		var audible=entry.get("voice_source","")
		var activity=not facility and Rules.procedural_history(entry)
		var mode="activity" if activity else "speech"
		var call=entry.has("call_token") or audible=="phone" or (audible=="" and ("电话" in source or station=="phone"))
		var kind="行动" if activity else "通话" if call else "广播" if audible=="device" else "现场"
		if entry.has("community_call"):
			if entry.text==Call.INCOMING_OPEN: leg="incoming"
			if entry.text==Call.CALLBACK_OPEN: leg="callback"
			kind={"incoming":"来电","callback":"回拨"}.get(entry.get("call_leg",leg),"通话")
		var group=[day,kind,station,entry.get("call_token",""),int(entry.get("actor",0))]
		# Consecutive answers by the player belong to the same exchange.
		# Actions are kept in their own rolls instead of passing as speech.
		if activity: group=[day,source]
		elif station=="" or not entry.has("community_call") and call: group.append(source)
		if group!=previous.get(mode):
			var title={"来电":"陌生来电","回拨":"社区值守"}.get(kind,source)
			current[mode]={"title":title,"day":day,"kind":kind,"mode":mode,"ids":[]}
			reels[mode].append(id)
		var reel=current[mode]
		if reel.title in ["你","玩家"] and source not in ["你","玩家"]: reel.title=source
		reel.ids.append(id)
		rows[id]={"reel":reel,"source":source,"fact":"","entry":entry}
		previous[mode]=group
		if activity:
			# An action can separate two visits to the same door.
			previous.erase("speech")
		elif day==4 and entry.get("source_key","") in ["group_0","group_2"]:
			# The neighbour is an optional question. An interview with the
			# inspector alone still has a real source for ‘找到原话’.
			if not quotes.has("five_group_camera") or entry.source_key=="group_2": quotes.five_group_camera=id
		elif audible=="phone":
			if kind=="回拨" and entry.get("community_call","") in entry.text: quotes.five_community_callback=id
			elif source=="张阿姨 · 原号码": quotes.five_aunt_callback=id
			elif source=="物业值班员 · 原号码": quotes.five_repair_callback=id
			elif source=="林护士 · 医院内线" and day==3 and "H03-17" in entry.text: quotes.five_hospital_callback=id
			elif source=="快递站 · 原号码": quotes.five_courier_station=id
			elif day==4 and source=="社区值班员" and station=="phone" and (entry.text==preload("res://scripts/dialogue/after_hours.gd").BROKEN_CALL or "入户工单" in entry.text):
				quotes.five_group_callback=id
			elif entry.speaker=="周师傅 · 照片回访":
				if station=="five_frame_back": quotes.five_rear_detail=id
				elif station=="five_garage_release": quotes.five_release_detail=id

func neighbor(id: String,step: int) -> String:
	var ids=rows[id].reel.ids
	return ids[posmod(ids.find(id)+step,ids.size())]
