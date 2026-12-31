extends RefCounted
## The two sets are an electrically paired exhibit. Only the host can
## advance the detents; a photograph is issued at the END of the stroke.
const Hands=preload("res://scripts/campaign/physical_items.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const TAGS=["oct_roll","oct_cancel","oct_line"]
const COPIES=["oct_roll_copy","oct_cancel_copy","oct_line_copy"]
const DOORS=["喜门   应答","白门   注销","戏门   替班"]
const RECORDS=[
	["点名器 · 1988 年 10 月 12 日","联调合影里八个人，签到簿上八笔。\n我又按了一下。\n「到。」\n声音是从空椅子上传来的。","oct_roll"],
	["考勤钟 · 赵建新","23:17 签收。23:29 赵建新才到。\n两张 S-07 叠在一起，卡孔严丝合缝。\n10 月 12 日 23:31，按下注销。\n吞了两张，只退回来一张。还是赵建新。","oct_cancel"],
	["回线架 · 07-乙","从 23:29 往回拨。每亮一盏，早两分钟。\n第六盏亮了。23:17。\n替赵建新答「到」的那头在 −18.90 米，\n比图上最深的地方还低一层。","patchlog"]
]
const REACH=2.12
const HOLD=[2.76,1.12,2.61]
const SECOND=.54
const RUNOUT=[1.04,2.58,.47]
const ACTIONS=["压住点名簧片","转动分针，叠齐卡孔","压住回线，倒拨六格"]
const CLUES=["数到第八声再松手","签收 23:17　到场 23:29","每亮一盏，早两分钟"]
const RESPONSE=["再叫一次","注销冒名卡"]
const RESULT=["第九声「到」，从空椅子上传来的。","两张都吞了。退出来的，还是赵建新的卡。","第六盏，23:17。07-乙 比本人早到了十二分钟。"]

static func band(s: Dictionary) -> String:
	return str(s.get("replacement",{}).get("serial",s.get("double_entry",{}).get("stamp","")))

static func resident(s: Dictionary) -> String:
	var serial=band(s)
	var title=str(s.get("replacement",{}).get("name","")).strip_edges()
	if title.is_empty(): title="住户"
	return title if serial.is_empty() else title+" · "+serial

static func index(key: String) -> int:
	return TAGS.find(key) if key in TAGS else COPIES.find(key)

static func reel(s: Dictionary,i: int) -> Dictionary:
	return s.get("section_file",s.get("imprints",{})).get("drums",{}).get(TAGS[i],{})

static func prompt(s: Dictionary,i: int) -> String:
	var row=reel(s,i)
	if row.has("finish"): return ["听空椅子","等退卡","接通 07-乙"][i]
	if row.has("armed"): return RESPONSE[i]
	var filed=s.get("imprints",{}).get("notices",{}).has(TAGS[i])
	return ("重演 · " if filed else "")+ACTIONS[i]

static func duration(s: Dictionary,i: int) -> float:
	return SECOND if reel(s,i).has("armed") else HOLD[i]

static func operable(game,p,key: String,reach: float) -> bool:
	if not p.local and Time.get_ticks_msec()/1000.-p.last_packet>.5: return false
	return game.authority and not (p.focus_blocked or p.dev_noclip or p.dev_flying or p.restrained()) \
		and Cues.awake(game.state,p) and game._near(p,key,reach) \
		and Hands.aimed(p,game.world.targets[key].area,reach+.25)

static func hold(game,p,key: String,delta: float) -> bool:
	var i=index(key)
	if i<0: return false
	var s=game.state
	var file=s.get("section_file",{})
	if not s.has("imprints") or p.station_latched or not operable(game,p,key,REACH) \
		or (key in COPIES and not file.has("entered")):
		p.hold_progress=.0
		return true
	# Pre-section saves can still operate the original exhibits. Never
	# introduce a section_file there: that would change the lift contract.
	var row=reel(s,i)
	if row.has("finish"):
		p.station_latched=true
		p.hold_progress=.0
		return true
	p.hold_progress+=delta
	if p.hold_progress<(SECOND if row.has("armed") else HOLD[i]): return true
	# Two observers pressing either copy cannot supply both strokes.
	for peer in game.players.values():
		if peer==p or (peer.task_hold and index(peer.task_target)==i):
			peer.station_latched=true
			peer.hold_progress=.0
	var book=s.get("section_file",s.imprints)
	if not book.has("drums"): book["drums"]={}
	if i<2 and not row.has("armed"):
		book.drums[TAGS[i]]={"armed":s.elapsed}
		if i==1: game.broadcast_sound("drawer_catch",game.world.targets[key].position)
	else:
		book.drums[TAGS[i]]={"finish":s.elapsed}
	return true

static func tick(game):
	if not game.authority: return
	var s=game.state
	var drums=s.get("section_file",s.imprints).get("drums",{})
	if drums.is_empty(): return
	for tag in drums.keys():
		var row=drums[tag]
		if not row.has("finish"): continue
		var i=TAGS.find(tag)
		if s.elapsed-row.finish<RUNOUT[i]: continue
		drums.erase(tag)
		if not s.imprints.has("notices"): s.imprints["notices"]={}
		if not s.imprints.notices.has(tag):
			s.imprints.notices[tag]=s.elapsed
			game.log_event(RECORDS[i][0],RECORDS[i][1])
		# Let nearby listeners hear the same answer on a replay, but do not
		# interrupt someone on a different floor or duplicate archive rows.
		for actor in game.players.values():
			if not Cues.awake(s,actor): continue
			for key in [TAGS[i],COPIES[i]]:
				if actor.position.distance_squared_to(game.world.targets[key].position)<17.:
					game.notify_player(actor.peer_id,RESULT[i],3.4)
					break

static func append(out: Dictionary,s: Dictionary,day: int):
	var marks=s.get("imprints",{}).get("notices",{})
	for i in TAGS.size():
		if not marks.has(TAGS[i]): continue
		var record=RECORDS[i]
		out["measure:"+TAGS[i]]={"source":record[0],"text":record[1],"day":day,"cutting":record[2]}
	if not s.get("section_file",{}).has("entered") or not marks.has_all(TAGS): return
	var report="值班长把第九声「到」记在临时岗 07 名下。\n他封了图外那层。转运一开，空岗又在找人。\n"
	report+="第十三份饭是给接班人的。\n送来的腕带上写着：%s。"%resident(s)
	out["measure:relief"]={"source":"留置室 · 临时岗 07","text":report,"day":day,"cutting":"oct_memo"}
