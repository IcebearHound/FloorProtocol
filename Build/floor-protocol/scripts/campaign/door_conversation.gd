extends RefCounted
## The host resolves a choice ID to the same words the resident saw. The
## original /ask is still a complete opening question, not a "continue".
const FOLLOW_UP="five_door_reply"
const OTHER={
	"D1-01/ask":"D1-01/ask/repair",
	"D1-03/ask":"D1-03/ask/parcel",
	"D2-01/ask":"D2-01/ask/count",
	"D3-01/ask":"D3-01/ask/slip",
	"D4-01/ask":"D4-01/ask/neighbor",
}
const WORDS={
	"D1-01/ask":"哪位？找谁？",
	"D1-01/ask/repair":"是来修网的吗？",
	"D1-02/question":"您不是说今天不回来吗？",
	"D1-02/excuse":"我有急事，回头再送。",
	"D1-02/accuse":"别过来，你到底是谁？",
	"D1-03/ask":"谁啊？找我有事？",
	"D1-03/ask/parcel":"你来拿什么？",
	"D1-03/refuse":"不行。门不开。",
	"D2-01/ask":"箱子里装的什么？",
	"D2-01/ask/count":"我买了几台？",
	"D2-01/carton":"箱子上怎么写着披萨？",
	"D2-01/station":"送件的已经到我门口了。是你们派的吗？",
	"D2-01/reject":"这箱我不收。拿走吧。",
	"D3-01/ask":"您来找谁？",
	"D3-01/ask/slip":"谁派你来的？有单子吗？",
	"D3-01/hospital":"有人来收帆布，单号 H03-17。是你们的人吗？",
	"D3-01/donate":"我放门外。你退两步。",
	"D3-01/decline":"对不住，布得留着。",
	"D4-01/ask":"你们是来干什么的？",
	"D4-01/ask/neighbor":"旁边那位，你认识他？",
	"D4-01/phone":"等会儿，我打个电话。",
	"D4-01/callback":"门口来了三个人。今天有安排入户吗？",
	"D4-01/reject":"我没法确认你们的身份。请回吧。",
}

# Only unanswered questions survive leaving the lens, reloading or changing
# operators. Old saves already played the entire exchange and have no topics.
const TOPICS={
	"D2-01":["D2-01/carton"],
	"D4-01":["D4-01/ask","D4-01/ask/neighbor","D4-01/phone"],
}

static func unlock(f: Dictionary,key: String,who: Dictionary):
	if key=="D4-01/ask":
		f.world.door_topics=TOPICS["D4-01"].duplicate()
		f.world.door_topics.erase(who.get("door_line",key))
	elif key=="D2-01/label":
		f.world.door_topics=TOPICS["D2-01"].duplicate()

# A paid box can stay on the porch overnight. The person who knocked this
# morning owns the conversation, its lens and the independent phone prompt.
static func parcel_at_eye(f: Dictionary) -> bool:
	if OTHER.has(str(f.get("event",""))+"/ask"): return false
	var ledger=f.get("delivery",{})
	var visit=ledger.get("visit",{})
	if visit.is_empty(): return false
	for row in ledger.get("orders",[]):
		if int(row.id)==int(visit.order): return row.status in ["reserved","door"]
	return false

static func available(f: Dictionary) -> Array:
	if f.get("failed",false) or not f.done.has("ask") or not TOPICS.has(f.event): return []
	if parcel_at_eye(f): return []
	if f.event=="D2-01" and (not f.done.has("label") or f.branches.has("courier")): return []
	if f.event=="D4-01" and f.branches.has("visitors"): return []
	var rows=[]
	for topic in TOPICS[f.event]:
		if topic=="D4-01/phone" and f.done.has("callback"): continue
		if topic in f.get("world",{}).get("door_topics",[]): rows.append(topic)
	return rows

static func valid(topics: Variant) -> bool:
	if not topics is Array or topics.size()>2: return false
	for topic in topics:
		if not topic is String or topic not in TOPICS.get(topic.get_slice("/",0),[]) or topics.count(topic)!=1: return false
	return true
