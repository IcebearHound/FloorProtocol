extends RefCounted
## The house has its own sounds. The pencil mark only acknowledges a new
## observation from the authoritative log, never a target, timer or guess.
const FACTS={
	"five_dead_line":"断线后多响了一声",
	"five_box_guest":"包裹下面的第二张单子",
	"five_night_post":"取件联上的品名",
	"five_extension":"电话里的 101",
	"five_exposure":"门前的第二道影像",
	"five_drum_echo":"员工间传来原话",
	"five_laundry_escape":"两件绿毛衣",
	"five_highway":"三号位的车牌",
	"five_line_101":"油岛那头的声音",
	"five_hitcher":"衣领里的呼吸声",
	"five_hungry_table":"小票上多出一位",
	"five_pane_guest":"玻璃夹层的雾气",
	"five_hatch":"负极上的铜丝",
	"five_carbon":"观察缝里的第四个人",
	"five_watch_rain":"两路镜头里的雨",
	"five_watch_shadow":"伞停下的那一刻",
	"five_watch_alarm":"警报声里的手印",
	"five_upstairs":"熄灯后的床单",
	"five_filament":"图纸上没有的线",
	"five_scale_room":"手里的小房间",
	"five_load":"井下的称重记录",
	"five_coat":"集合绳上的雨衣",
	"five_earshot":"跟着人转的喇叭",
	"five_tram":"桥上的临时车站",
	"five_returned":"车门边的 101 包裹"
}
const OBSERVED={
	"D1-02/threshold":"101 的茶桌",
	"D1-05/bag":"窗外的透明袋",
	"D2-01/label":"箱子上的旧面单",
	"D2-03/manager":"店长记得的时间",
	"D2-04/seventh":"手腕上的红绸",
	"D3-02/wheelchair":"隔离门两边的声音",
	"D3-06/seventh":"第七席的名字",
	"D4-01/camera":"门前录像里的异常身形",
	"D4-04/sweep_0":"西卧的玻璃",
	"D4-04/sweep_1":"南卧的床底",
	"D4-04/sweep_2":"北卧的枕头",
	"D4-04/seventh":"幕上的影子",
	"D5-05/archive":"两份通知的核验要求",
	"D5-05/radio":"同一时刻的两个频道",
	"D5-05/inspect":"二号站台的批次屏",
	"E-01/steps":"铁闸后的脚步"
}
const DURATION=3.6
var known=[]
var caption=""
var remaining=0.
var pending=false
var fresh=false

func reset():
	known=[]; caption=""; remaining=0.; pending=false; fresh=false

static func both_voices(done: Dictionary) -> bool:
	return done.has("private_call") and (done.has("question") or done.has("pressure"))

func observe(view: Dictionary,before: Dictionary,now: Dictionary,delta: float,clear: bool):
	var facts=view.get("evidence",{})
	var continuous=not before.is_empty() and now.seed==before.seed and now.elapsed>=before.elapsed and now.event==before.event and now.history==before.history and now.done.has_all(before.done.keys())
	fresh=false
	if not continuous or view.five_day.get("failed",false):
		reset()
		known=facts.keys()
		return
	var note=""
	if now.done.size()>before.done.size():
		for id in now.done:
			if before.done.has(id): continue
			var observed=OBSERVED.get(now.event+"/"+str(id),"")
			if not observed.is_empty(): note=observed
		if now.event=="D1-02" and both_voices(now.done) and not both_voices(before.done):
			note="原号码里的声音"
		if now.event=="D1-05" and now.done.has_all(["bag","receipt"]) and not before.done.has_all(["bag","receipt"]):
			note="小票和透明袋"
	if facts.size()!=known.size():
		if facts.size()>known.size() and facts.has_all(known):
			for id in facts:
				if id not in known and FACTS.has(id): note=FACTS[id]
		known=facts.keys()
	# Never replay a backlog over the next objective. A more recent
	# discovery replaces the pending one. Only spend time on screen.
	if not note.is_empty():
		caption=note; remaining=DURATION; pending=true
	if not clear or remaining<=0.: return
	if pending:
		fresh=true; pending=false
	else:
		remaining=maxf(0.,remaining-minf(.25,delta))
		if remaining<=0.: caption=""
