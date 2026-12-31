extends RefCounted
## 06 · 老钱和桂兰。One exchange per household, never a client verdict.
## The player's intervals travel over the wire, not a preset rhythm. Both
## lamps and the answer use the same millisecond times, including after load.
const NOTE="five_visit_carbon"
const MESSAGE="老钱，记得厂车那扇窗吗？\n你敲几下，我就跟着敲几下。\n末了我总要多敲一下。\n那一下，是说我也在。　桂兰"
const KEY="five_visit_relay"
const NOTE_STATION="hospital_archive"
const STATION="hospital_relay"
const MAX_KNOCKS=4
const MIN_GAP=154
const WAIT=960
const PAUSE=616
const NEXT=804
const TAIL=378
const HOME="guilan"
const ECHO="repeat"

static func original(f: Dictionary) -> int:
	# Independent of the 06/07 extension numbers. Same wiring on both peers.
	return int(f.get("codes",{}).get("repair","1000"))%2

static func taps_valid(beats: Variant) -> bool:
	if not beats is Array or beats.size()<1 or beats.size()>MAX_KNOCKS: return false
	var previous=0
	for i in beats.size():
		var v=beats[i]
		if not (v is int or v is float) or not is_finite(v) or v!=int(v): return false
		if i==0 and v!=0: return false
		if i>0 and (v-previous<MIN_GAP or v-previous>WAIT): return false
		previous=int(v)
	return true

static func parse(wire: String) -> Array:
	if wire.length()>22: return []
	var beats=[]
	for field in wire.split(","):
		if not field.is_valid_int() or str(int(field))!=field: return []
		beats.append(int(field))
	return beats if taps_valid(beats) else []

static func valid(f: Dictionary) -> bool:
	var decision=f.branches.get("visit_line","")
	var active=f.event=="D3-02"
	if not f.has("visit_line"): return decision=="" and not f.done.has("visit_line")
	if decision not in ["",HOME,ECHO]: return false
	if active:
		if not f.done.has("visit_note") or f.done.has("visit_line")!=(decision!=""): return false
	elif decision=="" or "D3-02" not in f.history: return false
	var line=f.visit_line
	if not line is Dictionary or not taps_valid(line.get("beats")): return false
	for k in ["serial","start"]:
		var v=line.get(k)
		if not (v is int or v is float) or not is_finite(v) or v!=int(v) or v<0: return false
	if line.serial<1 or line.serial>2147483647: return false
	var age=roundi(float(f.elapsed)*1000.)-int(line.start)
	return age>=-375 and (decision=="" or age>=duration(line))

static func elapsed(data: Dictionary) -> int:
	return roundi(float(data.five_day.elapsed)*1000.)-int(data.five_day.visit_line.start)

static func duration(line: Dictionary) -> int:
	# One extra beat, always on just one of the two lines.
	return 2*int(line.beats.back())+PAUSE+NEXT+TAIL

static func timetable(f: Dictionary) -> Array:
	return pair(f.visit_line.beats,original(f))

static func recording(f: Dictionary) -> Array:
	# The tape has the player's own test and only the line they chose.
	# Do not use the wiring here: the unused reply isn't on this recording.
	return pair(f.visit_line.beats,1 if result(f)==HOME else -1)

static func downstairs(f: Dictionary) -> Array:
	# First she answers the test; then he adds a knock to *her* reply.
	# With the other connection neither end ever breaks the symmetry.
	var home=result(f)==HOME
	var rows=pair(f.visit_line.beats,0 if home else -1)
	if home:
		for i in 2: rows[1].append(rows[1].back()+PAUSE)
	return rows

static func pair(beats: Array,extra: int) -> Array:
	var rows=[[],[]]
	var t=0
	for side in 2:
		for beat in beats: rows[side].append(t+int(beat))
		if side==extra: rows[side].append(rows[side].back()+PAUSE)
		t=rows[side].back()+NEXT
	return rows

static func listening(data: Dictionary) -> bool:
	var line=data.five_day.get("visit_line",{})
	return not line.is_empty() and elapsed(data)<duration(line)

static func ring(data: Dictionary,beats: Array) -> bool:
	var f=data.five_day
	if f.event!="D3-02" or not f.done.has("visit_note") or f.done.has("visit_line") or f.failed: return false
	if not taps_valid(beats) or listening(data): return false
	var serial=int(f.get("visit_line",{}).get("serial",0))+1
	f["visit_line"]={"serial":serial,"beats":beats.duplicate(),"start":roundi(float(data.five_day.elapsed)*1000.)+375}
	return true

static func patchable(data: Dictionary,who: Dictionary) -> bool:
	var trial=data.five_day.get("visit_line",{})
	return not trial.is_empty() and who.get("circuit",-1) in [0,1] and who.get("trial",0)==trial.serial and not listening(data)

static func result(f: Dictionary) -> String:
	return str(f.get("branches",{}).get("visit_line",""))

static func reply(f: Dictionary) -> String:
	if result(f)==HOME: return "老钱听完，又多敲了一下。"
	if result(f)==ECHO: return "听筒里，是老钱自己的声音。"
	return ""

static func receipt(f: Dictionary) -> String:
	var n=f.visit_line.beats.size()
	var label="甲" if original(f)==0 else "乙"
	if result(f)==HOME:
		return "%s线。敲了%d下，回了%d下。\n楼下的老钱又添了一下。\n两个人一直敲到数不清。"%[label,n,n+1]
	return "%s线最后多了一声。我接了另一条。\n听筒里那个人学着老钱，问他老婆在哪儿。\n老钱摘了耳机，伸手去摸床头的照片。"%label

static func follow_up(f: Dictionary) -> String:
	if result(f)==HOME:
		return "昨晚他俩敲得值夜班的都学会了。\n老钱非要把照片搁窗台上，说桂兰打那边过，一眼就能看见他。\n你听，这是你接通的那段。"
	return "后来我替老钱又接了一次。\n那头多敲了一下，他才肯松手。\n发给你的是头一回的录音。\n昨天那张照片里，靠窗的人穿的是不是红衣服？"
