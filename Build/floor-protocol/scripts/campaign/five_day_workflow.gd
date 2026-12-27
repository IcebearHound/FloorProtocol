extends RefCounted
## Shared public facts for real work versus inspection. No actor truth or I/O.
const WORK_EVENTS=["D3-05","D4-02","D4-04"]
const INSPECTIONS=["front_check","back_check","shutter_check","inner_check"]
const DOORS={"front":"home_door","back":"garden_door_left","shutter":"garage_front","inner":"hall_door"}
const DOOR_KEYS=["front","back","shutter","inner"]
const CLOSE={"front":"合上前门","back":"合上后门","shutter":"降下车库卷帘","inner":"合上车库内门"}
const BOARD_ZONES={
	"一楼":["board_east","board_north","board_entry_side"],
	"二楼":["board_west_front","board_south","board_west","board_north_room","board_bath"],
	"锁件":["board_latch","board_release"]
}

# Three spring catches per release circuit. The western witness
# pane and the bathroom are independent, as are both lock fittings.
const FRONT=["board_entry_side","board_north","board_east"]
const ROOMS=["board_west","board_south","board_north_room"]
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
		var lower=done_in(done,BOARD_ZONES["一楼"])
		var upper=done_in(done,BOARD_ZONES["二楼"])
		var windows=lower+upper
		var locks=done_in(done,BOARD_ZONES["锁件"])
		if windows==8 and locks==2: return {}
		return {"text":"已封窗 %d / 8 · 锁件 %d / 2"%[windows,locks],"fraction":(windows+locks)/10.0,"bars":[[windows,8],[locks,2]],
			"jobs":[["window","一楼",lower,3],["window","二楼",upper,5],["lock","锁件",locks,2]]}
	if f.get("event")=="D4-04" and done.has("signal"):
		var repairs=0; var rooms=0
		for key in ["repair_shutter","repair_inner"]:
			if done.has(key): repairs+=1
		for key in ["sweep_lower","sweep_0","sweep_1","sweep_2"]:
			if done.has(key): rooms+=1
		if repairs==2 and rooms==4: return {}
		return {"text":"修门 %s / 2 · 搜查 %s / 4"%[repairs,rooms],"fraction":(repairs+rooms)/6.0,"bars":[[repairs,2],[rooms,4]],
			"jobs":[["repair","修门",repairs,2],["search","搜查",rooms,4]]}
	return {}

static func status(data: Dictionary) -> String:
	return work_progress(data).get("text","")
