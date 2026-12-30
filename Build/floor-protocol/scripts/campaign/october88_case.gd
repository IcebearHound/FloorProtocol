extends RefCounted
## Three public exhibits and their back copies share the same sighting.
## All names come from the facility's admission card, including on clients.
const TAGS=["oct_roll","oct_cancel","oct_line"]
const DOORS=["喜门   应答","白门   注销","戏门   替班"]
const RECORDS=[
	["点名器 · 1988 年 10 月 12 日","人防三层联调。合影八人，签到八笔。点名器叫完了，第九声「到」从空椅子上传来。","oct_roll"],
	["考勤钟 · 赵建新","S-07，23:17 签收，23:29 本人到场。23:31，赵建新要求注销冒名那张。两张卡一起没了。钟又吐出一张。","oct_cancel"],
	["回线架 · 07-乙","23:17，图外的 07-乙 替赵建新应了。六盏灯挨个亮，每亮一盏就早两分钟。末端 −18.90 米，比竣工图低一层。","patchlog"]
]
const SIGHTINGS=[
	"八个人签到。听，点名器还在响。",
	"赵建新。两张 S-07 叠着送进了同一个卡槽。",
	"23:17，07-乙来电。比图上最深的地方还低一层。"
]

static func resident(s: Dictionary) -> String:
	var card=s.get("replacement",{})
	var serial=str(card.get("serial",s.get("double_entry",{}).get("stamp","")))
	var title=str(card.get("name","")).strip_edges()
	if title.is_empty(): title="住户"
	return title if serial.is_empty() else title+" · "+serial

static func seen(game,p,tag: String):
	var i=TAGS.find(tag)
	game.log_event(RECORDS[i][0],RECORDS[i][1])
	game.notify_player(p.peer_id,SIGHTINGS[i],3.6)

static func append(out: Dictionary,s: Dictionary,day: int):
	var marks=s.get("imprints",{}).get("notices",{})
	for i in TAGS.size():
		if not marks.has(TAGS[i]): continue
		var record=RECORDS[i]
		out["measure:"+TAGS[i]]={"source":record[0],"text":record[1],"day":day,"cutting":record[2]}
	if not s.get("section_file",{}).has("entered") or not marks.has_all(TAGS): return
	var report="值班长把第九声挂到临时岗 07，封了图外一层。重开转运，空岗又在找人。\n"
	report+="第十三份饭是给接班人的。送来的腕带：%s。"%resident(s)
	out["measure:relief"]={"source":"留置室 · 临时岗 07","text":report,"day":day,"cutting":"oct_memo"}
