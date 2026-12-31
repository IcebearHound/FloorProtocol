extends RefCounted
## The recorder is local. Only the host can burn a track into the shared archive.
const COST=3.0
const RESERVE=5.0
const EXTRA_SECONDS=5.0
const ROLLS={
	"parcel":["01","门牌",["five_aunt_sms"],
		"她说别送去一〇一。我就把箱子挪回了自己家。",
		"她说她在城西。把箱子搁一〇一门口就成。",
		"我是夏禾，夜班接线员。箱子进屋以后，一〇一还在打电话催我下楼。那屋的电话，昨天是我亲手拆的。",
		"一〇一开了门。里面那人说了声谢谢。停了半秒，听筒里也说了声谢谢。两声都是你的。"],
	"waybill":["02","签收人",["five_courier_station"],
		"灰纸箱，尾号 {order}。签收栏有人写过了。",
		"白色泡沫箱，尾号 {order}。这回单子是空的。",
		"我把单子揭下来，对着光照。上一联压下来的字是你的名字。签收日期在明天。",
		"纸在响。有人正一笔一画地念你的名字。每念一笔，笔尖就离话筒近一点。"],
	"canvas":["03","隔帘",["five_hospital_callback"],
		"护士站要干净的帆布。别把旧床单混进去。",
		"护士站改收旧床单了，干净的帆布留下自用。",
		"她们在病床间挂了道布帘。帘子上有我的影子。护士问我疼不疼，我说不疼。那道影子点了头。",
		"帘子那头念出你的床号。你听见自己喊了一声到。下一张床也喊了到。"],
	"visit":["04","多出来的一双鞋",["five_group_camera","five_group_callback"],
		preload("res://scripts/dialogue/after_hours.gd").BROKEN_CALL,
		"喂？我是社区……你说的这三个人啊，是我们派过去的。喂？",
		"我在总机房。门底下能数到四双鞋。你要是听到我求你开门，先听听有没有鞋跟声。我的鞋留在医院了。",
		"三个人上楼，脚步声停了。最后一双鞋没停。它走到了录音的这一边。"],
	"carrier":["05","空频",["five_tv_baseline","five_radio_standby"],
		"这里是 {freq}。继续待命，检查区还没开。",
		"这里是 {freq}。撤离已提前，先上车再补检查。",
		"我够得着下层的制动杆。听三下，听见就往盖板上压。登记的时候，替我把名字划掉。",
		"广播员把你的名字念了两遍。第一遍催你快走。第二遍，欢迎你回来值夜班。"]
}

static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if not ROLLS.has(key) or not value[key] in ["A","B"]: return false
	return true

static func available(data: Dictionary) -> Array:
	var found=[]
	for key in ROLLS:
		if data.get("evidence",{}).has_all(ROLLS[key][2]): found.append(key)
	return found

static func live(f: Dictionary) -> bool:
	var event=str(f.get("event",""))
	return event.begins_with("D") and event<="D5-05" and not f.get("failed",false)

static func channel(f: Dictionary,key: String) -> String:
	var digit=str(f.codes.parcel).substr(int(ROLLS[key][0])-1,1)
	return "AB"[(int(digit)+int(ROLLS[key][0]))%2]

static func clip(f: Dictionary,key: String,track: String) -> String:
	return ROLLS[key][3 if track==channel(f,key) else 4].format({"order":f.codes.order,"freq":f.codes.frequency})

# The sealed reels are archival. A bridge changes the live circuit only;
# it cannot recover the discarded recording or forge its phone evidence.
static func bridges(f: Dictionary) -> Dictionary:
	return f.get("world",{}).get("refuge_radio",{}).get("links",{})

static func routing(f: Dictionary) -> Dictionary:
	var log=f.get("night_line",{}).duplicate()
	log.merge(bridges(f),true)
	return log

static func leads(data: Dictionary) -> Array:
	var earned=available(data)
	if not earned.has("carrier") and data.get("evidence",{}).has_all(["five_tv_baseline","five_correction"]):
		earned.append("carrier")
	return earned

static func at_receiver(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	if f.get("failed",false) or not f.get("world",{}).has("refuge_radio"): return false
	match f.get("event",""):
		"D5-05":
			if not f.done.has("wire") or f.world.get("false_platform",{}).get("opened",false): return false
		"D5-07":
			if not f.done.has("record") or f.world.get("medical_care",{}).get("rotation",{}).get("active",false): return false
		_: return false
	var keys=leads(data)
	return "carrier" in keys and keys.size()>=3

static func link(model,key: String,track: String) -> String:
	var f=model.data.five_day
	if not at_receiver(model.data) or rescued(f): return "电话已经停了。"
	if not key in leads(model.data) or track not in ["A","B"]: return "找不到那一路的原件。"
	var correct=channel(f,key)
	if routing(f).get(key,"")==correct: return "那一盏已经亮了。"
	if track!=correct: return "只有回音。换另一头试试。"
	var radio=f.world.refuge_radio
	if not radio.has("links"): radio.links={}
	radio.links[key]=track
	if rescued(f) and not model.has_fact("line_brake"):
		if f.event=="D5-07":
			model.fact("line_brake","07 回线 · 天亮以前","盖板锁上了，底下还有人。夏禾从制动杆旁爬进了检修道。她要我把工 04 从住户簿上划掉。")
		else:
			hold_brake(model)
	return ""

static func hold_brake(model):
	model.fact("line_brake","07 回线 · 下层接通","夏禾按住了制动杆。盖板第一次受冲击前，多了 5 秒准备时间。")

static func rescued(f: Dictionary) -> bool:
	var log=routing(f)
	if log.get("carrier","")!=channel(f,"carrier"): return false
	var matched=0
	for key in log:
		if log[key]==channel(f,key): matched+=1
	return matched>=3

static func restore(model,profile: Dictionary,key: String,track: String) -> String:
	var f=model.data.five_day
	if not live(f) or key not in available(model.data) or track not in ["A","B"]: return "这段信号已中断。"
	if f.get("night_line",{}).has(key): return "这段回线已经封存。"
	if float(profile.get("level",0))<COST+RESERVE: return "至少需要 8% 电量，给手机留 5% 应急。"
	var roll=ROLLS[key]
	var message=roll[5 if track==channel(f,key) else 6]
	if not f.has("night_line"): f.night_line={}
	f.night_line[key]=track
	profile.level-=COST
	if rescued(f) and not model.has_fact("line_brake"):
		hold_brake(model)
	model.fact("line_"+key,"07 回线 · "+roll[1]+" / "+track,message)
	return ""

static func keepsake(data: Dictionary) -> String:
	var f=data.get("five_day",{})
	if not data.get("evidence",{}).has("line_receipt"): return ""
	if data.evidence.has("line_brake"):
		return "seam" if f.get("branches",{}).get("donation")=="donate" else "window"
	if data.evidence.has("line_parcel") and f.get("night_line",{}).get("parcel","")==channel(f,"parcel"):
		return "office"
	return "voicemail"

static func postscript(data: Dictionary) -> String:
	match keepsake(data):
		"seam": return "下车前，夏禾从职工车厢递回一截帆布。线脚里夹着张小纸条：红线是我补的。夏禾。"
		"window": return "车窗起雾了。夏禾伸出手，在玻璃上写下自己的名字。这一次，倒影没跟着写。"
		"office": return "到站后，一〇一又打来电话。我没接。隔着车窗，我看见自己在值班室里拿起了听筒。"
		"voicemail": return "末班车开出去很久，手机才响。是我自己的号码。留言只有一句：怎么还没来换我？"
	return ""

static func register(model):
	var f=model.data.get("five_day",{})
	if routing(f).is_empty() or model.has_fact("line_receipt"): return
	var ending="接待员翻到昨夜的交班页。你的名字旁边又添了一行小字：本人已到，请勿重复接待。"
	if rescued(f):
		ending="接待台后门开了。夏禾刷了工 04，领走一张职工车票。"
		if f.branches.get("donation")=="donate":
			ending+=" 她脚上裹着那块帆布，蓝边上新缝了一排红线。"
		else:
			ending+=" 地上多了串光脚印。"
		ending+=" 十三号那一格空了，底纸还在走。"
	elif f.get("night_line",{}).get("parcel","")==channel(f,"parcel"):
		ending="簿上有两个签名，一个是我，一个是夏禾。接待员说昨晚来签字的是同一个人。她没穿鞋。"
	model.fact("line_receipt","SAFE-07 · 夜班交接",ending)
