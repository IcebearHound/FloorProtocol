extends RefCounted
## Fixed utterance pieces around the actual four-digit per-campaign identifier.
## A complete match is required; unrelated numbers/text never borrow a clip.
# The last clause is a cut from the same take, not a second reading.
const GATE_VOICE="幸存居民"
const GATE_OUTSIDE="门外的女人"
const GATE_REPLY="围栏就是这样开的……"
const GATE_WARNING="救助队里有几个声音和熟人一模一样，"+GATE_REPLY
const GATE_IN=3.57
const DIGITS="零一二三四五六七八九"
const INCIDENT="受理号  HY-D1-"
# Both parts are played by Dylan. The station take has a clearly spoken 八.
const NUMBER_VOICE="快递站 · 原号码"
# Repair numbers were recorded two at a time. Unmarked syllables lead
# into the next digit; the comma holds the pair, the full stop resolves it.
# The punctuation selects a take only; the visible order stays four digits.
const PAIRS=["","，","","。"]
const RULES={
	"repair_slip":{"speaker":"周师傅","prefix":"我把手机举高点儿。单号后四位是 ","suffix":"。你给物业打个电话，我在这儿等你。","cadence":PAIRS},
	"repair_callback":{"speaker":"物业值班员 · 原号码","prefix":"您好，物业值班室。您的维修单尾号是 ","suffix":"。今天是周师傅来修宽带。","cadence":PAIRS},
	"order_callback":{"speaker":"快递站 · 原号码","prefix":"到你门口了？不对吧，送件的刚走。你那件是个灰纸箱，尾号 ","suffix":"。你再看看。"},
	"safe07_registration":{"speaker":"接待员","prefix":"登记号 S-","suffix":"，东西存 B-07，按清单可以取回。陈医生在右边，检查后到餐厅领饭。","digits":3}
}
const COURIER=[
	{"speaker":"快递员？","text":"快递。开下门。摄像头，两个。都这儿了。"},
	{"speaker":"快递员？","text":"快递。开下门。摄像头，两个。还有块玻璃，都这儿了。"},
	{"speaker":"真实快递员","text":"放这儿了啊，单子朝上，你自己看。以后件到了就放站里吧，我也不敢这么挨家跑了。你要搬不动，给站里打个电话，我再送。"}
]
static func sentence(key: String,number: String) -> String:
	var rule=RULES[key]
	return str(rule.prefix)+number+str(rule.suffix)
static func export_lines() -> Array:
	var lines=COURIER.duplicate(true)
	for rule in RULES.values():
		lines.append({"speaker":rule.speaker,"text":str(rule.prefix).strip_edges()})
		lines.append({"speaker":rule.speaker,"text":str(rule.suffix).strip_edges()})
		var marks=[]
		for mark in rule.get("cadence",[""]):
			if mark in marks: continue
			marks.append(mark)
			for digit in DIGITS: lines.append({"speaker":rule.speaker,"text":digit+mark})
	return lines
static func incident_digits(speaker: String,text: String) -> String:
	if speaker!="社区值班员" or not text.begins_with(INCIDENT): return ""
	var number=text.trim_prefix(INCIDENT)
	if number.length()!=4: return ""
	for ch in number:
		if ch not in "0123456789": return ""
	return number

static func assemble(catalog: Dictionary,speaker: String,text: String,voice: String,parts: Array) -> Dictionary:
	var files=[]; var seconds=0.0
	for part in parts:
		var clip=catalog.get("lines",{}).get((voice+"\n"+str(part)).sha256_text(),{})
		var file=str(clip.get("file",""))
		if file.is_empty() or file.get_file()!=file: return {}
		files.append(file); seconds+=float(clip.get("seconds",0))
	return {"files":files,"seconds":seconds,"text":text,"name":speaker}

static func compose(catalog: Dictionary,speaker: String,text: String) -> Dictionary:
	var incident=incident_digits(speaker,text)
	if not incident.is_empty():
		var digits=[]
		for ch in incident: digits.append(DIGITS[int(ch)])
		return assemble(catalog,speaker,text,NUMBER_VOICE,digits)
	for rule in RULES.values():
		if speaker!=rule.speaker or not text.begins_with(rule.prefix) or not text.ends_with(rule.suffix): continue
		var number=text.substr(str(rule.prefix).length(),text.length()-str(rule.prefix).length()-str(rule.suffix).length())
		if number.length()!=int(rule.get("digits",4)): return {}
		var parts=[str(rule.prefix).strip_edges()]
		for i in number.length():
			if number[i] not in "0123456789": return {}
			var mark=rule.cadence[i] if rule.has("cadence") else ""
			parts.append(DIGITS[int(number[i])]+mark)
		parts.append(str(rule.suffix).strip_edges())
		return assemble(catalog,speaker,text,speaker,parts)
	return {}
