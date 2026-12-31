extends RefCounted
## Shared public facts for real work versus inspection. No actor truth or I/O.
const WORK_EVENTS=["D3-05","D4-02","D4-04"]
const INSPECTIONS=["front_check","back_check","shutter_check","inner_check"]
const DOORS={"front":"home_door","back":"garden_door_left","shutter":"garage_front","inner":"hall_door"}
const DOOR_KEYS=["front","back","shutter","inner"]
const CLOSE={"front":"合上前门","back":"合上后门","shutter":"降下车库卷帘","inner":"合上车库内门"}
# Close the shutter before the inner door so a solo player can work
# through the garage in one pass. The host removes already seated leaves.
const DOOR_NAMES={"front":"入户前门","back":"花园后门","shutter":"车库卷帘","inner":"车库内门"}

static func seal_seconds(crew: int) -> float:
	return 30.-4.*clampi(crew-1,0,3)

# After the handoff the siren being off is intentional. Never lead the
# driver into the house to service an alarm the team no longer needs.
static func alarm_empty(f: Dictionary) -> bool:
	if f.get("event","")!="D4-04": return false
	var done=f.get("done",{})
	if done.has("handoff") or done.has("signal") or done.has("close"): return false
	return float(f.get("world",{}).get("preparation",{}).get("alarm_energy",100))<=0.

static func alarm_replaced(f: Dictionary) -> bool:
	if f.get("event","")!="D4-04" or not f.get("done",{}).has("fixed") or f.done.has("handoff") or f.done.has("signal") or f.done.has("close"): return false
	var prep=f.get("world",{}).get("preparation",{})
	return not prep.get("alarm_on",true) and float(prep.get("alarm_energy",0))>0

static func robot_empty(f: Dictionary) -> String:
	if f.done.has("handoff"): return "机器狗没电了。先避开追兵，按 Esc 查看检查点。"
	return "机器狗没电了。等安全后，带电池靠近机身按左键更换。"

# A passed siren test does not keep the remote sounding. Keep the robot
# within the yard camera's reach until the last exit has been witnessed.
static func relay_recovery(f: Dictionary) -> String:
	if f.get("event","")!="D4-04" or not f.done.has("bot") or f.done.has("signal"): return ""
	var lure=f.world.get("lure",{})
	if lure.get("source","") not in ["fixed","bot"]: return ""
	var sounding=f.world.get("preparation",{}).get("bot_alarm",false)
	if not f.done.has("outside") and int(lure.get("route_index",3))<3:
		return "把机器狗开回侧院" if sounding else "把机器狗开回侧院，按 R 鸣笛"
	return "" if sounding else "接管机器狗，按 R 恢复鸣笛"

static func sealing(f: Dictionary) -> bool:
	return f.get("event","")=="D4-04" and f.done.has("signal") and not f.done.has("close") and not f.get("failed",false)

# Day and night both index the three yard markers and five alley bends.
# Completed legacy runs do not have turn_back; their indices still drive
# path lookups as soon as the player opens the robot feed.
static func _duration(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n>=0

static func _progress(n: Variant,limit: int) -> bool:
	return _duration(n) and n<=limit and n==floor(n)

static func valid_drill(s: Dictionary) -> bool:
	if not _progress(s.get("route_index",0),3) or not _progress(s.get("escape_index",0),5): return false
	if not _duration(s.get("bot_alarm_seconds",0)): return false
	for key in ["lure_tested","bot_alarm","escape_practiced","cargo","fetch_returned"]:
		if not s.get(key,false) is bool: return false
	for key in ["fetch_pilot","siren_pilot"]:
		if s.has(key) and (not s[key] is String or s[key].length()!=64): return false
	if s.has("fetch_pilot") and not s.get("cargo",false): return false
	# Only the markers already crossed in daylight may drive the night run.
	if not s.has("turn_back"): return _progress(s.get("return_index",0),9)
	if not _progress(s.turn_back,4) or s.turn_back!=s.get("escape_index",0) or s.get("route_index",0)!=3: return false
	if not s.get("lure_tested",false) or s.get("escape_practiced",false): return false
	return _progress(s.get("return_index",0),4+int(s.turn_back))

static func valid_seal(s: Variant) -> bool:
	if not s is Dictionary: return false
	if not _progress(s.get("route_index",0),3) or not _progress(s.get("away_index",0),5): return false
	if not _duration(s.get("bot_sound_seconds",0)): return false
	if s.has("close_limit") or s.has("close_remaining"):
		var limit=s.get("close_limit")
		var left=s.get("close_remaining")
		if not (limit is int or limit is float) or limit not in [30.,26.,22.,18.]: return false
		if not (left is int or left is float) or not is_finite(left) or left<0 or left>limit: return false
	var pending=s.get("open_doors",[])
	if not pending is Array or pending.size()>DOOR_KEYS.size(): return false
	for key in pending:
		if key not in DOOR_KEYS or pending.count(key)!=1: return false
	return true

static func unsealed(f: Dictionary) -> Array:
	if f.get("done",{}).has("close"): return []
	return f.get("world",{}).get("lure",{}).get("open_doors",DOOR_KEYS)

static func next_door(f: Dictionary) -> String:
	var pending=unsealed(f)
	return "" if pending.is_empty() else str(pending[0])

static func door_list(f: Dictionary) -> String:
	var names=[]
	for key in unsealed(f): names.append(DOOR_NAMES[key])
	return "、".join(names)

static func door_status(f: Dictionary) -> String:
	var pending=unsealed(f)
	var lines=[]
	for key in DOOR_KEYS:
		lines.append(DOOR_NAMES[key]+(" 未关" if key in pending else " 已关"))
	return "%s　%s\n%s　%s"%lines

static func seal_action(f: Dictionary) -> String:
	var next=next_door(f)
	return CLOSE[next] if next!="" else "等待门扇合实"

const BOARD_ZONES={
	"一楼":["board_east","board_north","board_entry_side"],
	"二楼":["board_west_front","board_south","board_west","board_north_room","board_bath"],
	"锁件":["board_latch","board_release"]
}

# Three spring catches per release circuit. The western witness
# pane and the bathroom are independent, as are both lock fittings.
const FRONT=["board_entry_side","board_north","board_east"]
const ROOMS=["board_west","board_south","board_north_room"]
const TRACES=["sweep_0","sweep_1","sweep_2"]

# The first seated frame gives us a reusable drilling jig. Subsequent
# surveys can happen during the fit. The player still has to hold the
# right kit against the actual leaf, with the handle in the correct state.
static func template_ready(f: Dictionary) -> bool:
	return f.get("event","")=="D3-05" and f.done.has("materials") and done_in(f.done,DOOR_KEYS)>0

static func bank_done(done: Dictionary) -> bool:
	return done_in(done,FRONT)==FRONT.size() or done_in(done,ROOMS)==ROOMS.size()

static func checked_room(f: Dictionary) -> bool:
	return done_in(f.done,TRACES)>0

static func ready(data: Dictionary,task: String) -> bool:
	var f=data.five_day
	if f.event=="D4-02" and task=="windows": return bank_done(f.done)
	if f.event=="D4-04" and task=="repair":
		if not checked_room(f): return false
		for side in ["back","side"]:
			if not f.done.has("patch_"+side) and patch_needed(data,side): return false
	return true

# A choice of floor or bedroom is a live recommendation, not a permanent
# branch. Leave all other handles and sights available to completionists.
static func recommended(data: Dictionary,task: Dictionary) -> bool:
	var f=data.five_day
	match f.event:
		"D3-05":
			if task.id in INSPECTIONS and template_ready(f): return false
		"D4-02":
			if task.id in FRONT or task.id in ROOMS: return not bank_done(f.done)
		"D4-04":
			if task.id in TRACES: return not checked_room(f)
			if task.id in ["patch_back","patch_side"]: return patch_needed(data,str(task.id).trim_prefix("patch_"))
	return task.required

static func project(data: Dictionary,task: Dictionary) -> Dictionary:
	var primary=recommended(data,task)
	if primary==task.required: return task
	var shown=task.duplicate()
	shown.required=primary
	return shown

static func circuit(task: String) -> Array:
	if task in FRONT: return FRONT
	if task in ROOMS: return ROOMS
	return []

static func count_left(f: Dictionary,task: String) -> int:
	var group=circuit(task)
	if group.is_empty(): return 1
	return group.size()-done_in(f.done,group)

static func zone(event: String,id: String) -> String:
	if event=="D3-05" and id.get_slice("_",0) in DOOR_KEYS: return "门框"
	if event=="D4-02" and id.begins_with("board_"):
		for key in BOARD_ZONES:
			if id in BOARD_ZONES[key]: return key
	return ""

static func done_in(done: Dictionary,ids: Array) -> int:
	var count=0
	for id in ids:
		if done.has(id): count+=1
	return count

# Reopening a tested leaf does not consume another kit. At bedtime
# point to the working handle until the spring has re-engaged.
static func waiting_latch(f: Dictionary) -> String:
	if f.get("event","")!="D3-05": return ""
	var doors=f.get("world",{}).get("reinforcement",{}).get("doors",{})
	for key in DOOR_KEYS:
		if f.done.has(key) and not doors.get(key,{}).get("locked",true): return key
	return ""

static func patch_needed(data: Dictionary,key: String) -> bool:
	var f=data.get("five_day",{}); var world=f.get("world",{})
	if key=="back":
		var night=world.get("night",{})
		return night.get("broken",false) and not night.get("glass_fixed",false)
	var window=world.get("window",{})
	return window.get("broken",false) and not f.get("branches",{}).get("glass_repaired",false) and not window.get("boarded",false)

static func inspection_seconds(data: Dictionary,task: String) -> float:
	var event=str(data.get("five_day",{}).get("event",""))
	if event=="D3-05" and task in INSPECTIONS: return .8
	if event=="D4-04" and task in ["patch_back","patch_side"] and not patch_needed(data,task.trim_prefix("patch_")): return .9
	return 0.0

# Only the physical jobs named alongside the bar count towards it.
static func work_progress(data: Dictionary) -> Dictionary:
	var f=data.get("five_day",{}); var done=f.get("done",{})
	if f.get("event")=="D3-05":
		var doors=done_in(done,DOOR_KEYS)
		if doors==DOOR_KEYS.size() or (doors==0 and not done.has("materials")): return {}
		return {"text":"已固定门框 %d / 4"%doors,"fraction":doors/4.0,"bars":[[doors,4]]}
	if f.get("event")=="D4-02" and done.has("pickup") and not done.has("windows"):
		var single=int(done.has("board_west_front"))
		var linked=maxi(done_in(done,FRONT),done_in(done,ROOMS))
		if linked==3 and single==1: return {}
		return {"text":"西卧北窗 %d / 1 · 同组木帘 %d / 3"%[single,linked],"fraction":(single+linked)/4.0,"bars":[[single,1],[linked,3]],
			"jobs":[["window","北窗",single,1],["window","木帘",linked,3]]}
	if sealing(f):
		var shut=4-unsealed(f).size()
		return {"text":"已关严 %d / 4"%shut,"fraction":shut/4.,"bars":[[shut,4]]}
	if f.get("event")=="D4-04" and done.has("signal"):
		var repairs=done_in(done,["repair_shutter","repair_inner"])
		var hinges=2
		var recovery=f.get("world",{}).get("recovery",{})
		for pane in ["back","side"]:
			if recovery.get("patch_"+pane,false):
				repairs+=1
				hinges+=1
			elif patch_needed(data,pane): hinges+=1
		var traces=int(done.has("sweep_lower"))+int(checked_room(f))
		if repairs==hinges and traces==2: return {}
		var label="修补" if hinges>2 else "修门"
		return {"text":"%s %d / %d · 脚印与卧室 %d / 2"%[label,repairs,hinges,traces],"fraction":(repairs+traces)/float(hinges+2),"bars":[[repairs,hinges],[traces,2]],
			"jobs":[["repair",label,repairs,hinges],["search","搜查",traces,2]]}
	return {}

static func status(data: Dictionary) -> String:
	return work_progress(data).get("text","")
