extends RefCounted
## A single seal authorizes the front lift. The pump is the alternative,
## not a second full set of compulsory jobs. Preserve shifts already in play.
const Depth=preload("res://scripts/campaign/safe07_underprint.gd")
const LOCK=5
const STATION="order_console_5"
const DESK=1 # 072 / 档案移交
const DRAW_TIME=1.15
const WIND=.26

# One turn = one quarter of a film loop. Keep the physical state of
# unfinished consoles intact across saves and reconnects.
static func shifts(job: Dictionary) -> Vector3:
	var position=Vector3.ZERO
	for i in 3: position[i]=posmod(int(job.code[i])-int(job.values[i]),4)*.25
	return position

static func active(s: Dictionary) -> bool:
	return s.has("double_entry")

static func begin(s: Dictionary,number: int):
	if active(s) or not s.get("campaign_mode",false) or s.elapsed!=0 or s.visitor_index or s.visitor_checked or s.visitor_crosschecked or s.archive_done or s.orders.any(func(j):return j.seen or j.done): return
	var mark=number-number%2+int(s.parity)
	# Use the original roll, not another call into the shared encounter RNG.
	s["double_entry"]={"stamp":"S-"+str(number),"face":s.visitor_skin,"mark":mark,"second":s.visitor_number%2==0,"wrong_office":s.visitor_expected%2==1,"first":""}
	s.visitor_required=2
	s.orders_required=1
	for i in s.orders.size(): s.orders[i].active=i==LOCK
	var job=s.orders[LOCK]
	if job.code==[0,0,0]: job.code=[1,2,1]
	issue(s)

static func issue(s: Dictionary):
	var pair=s.double_entry
	var copy=(s.visitor_index==0)==pair.second
	s.visitor_skin=pair.face
	s.visitor_number=pair.mark+(1 if copy and not pair.wrong_office else 0)
	s.visitor_claim=DESK
	s.visitor_expected=2 if copy and pair.wrong_office else DESK
	s.visitor_checked=false
	s.visitor_crosschecked=false

static func advance(s: Dictionary,accepted: bool,correct: bool):
	if correct and s.visitor_index==1:
		s.double_entry.first="已放行" if accepted else "已拒绝"
		s.double_entry["echo_at"]=s.elapsed
	s.visitor_serial+=1
	if s.reception_done:
		s.orders[LOCK].seen=true
		return
	issue(s)

static func sealed(s: Dictionary) -> bool:
	return s.power_done and s.reception_done and s.orders[LOCK].done and Depth.signed(s)

static func next_line(s: Dictionary) -> String:
	if not Depth.active(s): return "去档案室。把 06 号底片洗出来。"
	if not Depth.witness(s,Depth.SECOND): return "有人在用他的名字。查 B1 内线、交档厅 04 窗的存根，或到 B2 查医务冷柜。"
	if not Depth.witness(s,Depth.THIRD): return "查西干管的标高。B1 密集库、B3 泵房都有记录，双梯前室南侧也有电话交换室。"
	return "履历齐了。回 B1 冲印 06 号底片。"

static func label(s: Dictionary) -> String:
	if s.visitor_index==0: return "接待台 · 核对交档人"
	return "接待台 · 又是那个人"
