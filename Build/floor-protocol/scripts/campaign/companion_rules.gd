extends RefCounted
const KINDS=["dog","hound","shepherd"]
const NAMES={"dog":"小黑","hound":"斑斑","shepherd":"阿牧"}
const PRICES={"dog":480,"hound":380,"shepherd":480}
const KENNEL_NOTES={
	"dog":"最喜欢那只黄白相间的小球。",
	"hound":"总把红圈藏在自己的小床里。",
	"shepherd":"爱追红球的德国牧羊犬。"
}
const CARE_KEYS="E 抚摸　Q 更多操作"
const TAKE_HOME="靠近它，按 Q 选择「跟随我」。"
const HOMES={"dog":Vector3(-2,-6.4,-31.5),"hound":Vector3(1,-6.4,-31.5),"shepherd":Vector3(-.5,-6.4,-30)}
static func fed_today(pet: Dictionary,day: int) -> bool:
	return int(pet.fed_day)==day
static func care_status(pet: Dictionary,day: int) -> String:
	var activity="跟随中" if pet.mode=="follow" else "原地等待"
	return activity+" · "+("今日已喂食" if fed_today(pet,day) else "今日待喂食")
static func on_duty(view: Dictionary) -> bool:
	return view.stage=="home" and int(view.day)<=2
static func home(data: Dictionary,kind: String) -> Vector3:
	var at=data.get("companion_spawns",{}).get(kind,[])
	return Vector3(at[0],at[1],at[2]) if at.size()==3 else HOMES[kind]
static func grant(data: Dictionary,kind: String):
	if not data.has("companions"): data.companions={}
	if data.companions.has(kind): return
	var at=home(data,kind)
	data.companions[kind]={"mode":"stay","leader":"","position":[at.x,at.y,at.z],"yaw":0.0,"fed_day":0,"gesture_until":0.0,"motion":"idle","layout_revision":data.get("layout_revision","")}
static func permitted(value: String,station: String) -> bool:
	if value=="intro": return station=="pet_keeper"
	var pair=value.split(":")
	if pair.size()!=2 or pair[1] not in KINDS: return false
	if pair[0]=="buy": return station=="pet_keeper"
	return pair[0] in ["pet","follow","stay","feed"] and station=="pet_"+pair[1]
static func act(s,value: String,who: Dictionary) -> String:
	if s.data.stage!="home": return "寄养服务暂时关闭，已经接回的宠物会保留在寄养记录中。"
	if value=="intro":
		var offer="哪只跟你投缘，交了照护费就能带它回家。" if s.data.get("companions",{}).size()<KINDS.size() else "它们仨都有家了。"
		if not s.FiveDay.active(s.data) and not s.data.get("companions",{}).has("dog"):
			offer="办完「小黑的晚饭」能免费领养小黑，也可以付照护费直接接回。"
		return "我叫阿岚。柜台上这三张画像，从左到右是小黑、斑斑和阿牧。"+offer+"撤离时它们由我们安置，你放心。\n[靠近已领养的宠物] "+CARE_KEYS
	var pair=value.split(":")
	if pair.size()!=2 or pair[1] not in KINDS: return "没有这只宠物。"
	var action=pair[0]; var kind=pair[1]; var owned=s.data.get("companions",{})
	if action=="buy":
		if not on_duty(s.data): return "这两天不办新的接回手续了，先安顿好已经领回去的吧。"
		if owned.has(kind): return NAMES[kind]+"已经登记在你们名下了，不用再付钱。"
		if s.data.funds<PRICES[kind]: return "照护费是 ¥%s，你们带的钱还不够。先不急，再考虑一下。"%PRICES[kind]
		s.data.funds-=PRICES[kind]; grant(s.data,kind)
		return "¥%s 收到了，%s 的手续也办好了。慢慢带它熟悉新家，有事回来找我。\n%s"%[PRICES[kind],NAMES[kind],TAKE_HOME]
	if not owned.has(kind): return "先与阿岚完成领养或接回手续。"
	var pet=owned[kind]
	match action:
		"pet": pet.gesture_until=float(s.data.total_time)+3; return NAMES[kind]+"靠过来，轻轻摇着尾巴。"
		"follow":
			var token=str(who.get("token",""))
			if token.is_empty(): return "无法确认照护人。"
			if pet.mode=="follow" and pet.leader!=token: return "它正在跟随另一位队友。先在它身边让它等待，再接手照顾。"
			pet.mode="follow"; pet.leader=token; return NAMES[kind]+"开始跟随你；关门时会在门边等候。"
		"stay": pet.mode="stay"; pet.leader=""; return NAMES[kind]+"在这里等候。"
		"feed":
			if fed_today(pet,s.data.day): return "今天已经喂过了，不需要再消耗食物。"
			if not s.spend("food"): return "背包里没有食物。"
			pet.fed_day=int(s.data.day); pet.gesture_until=float(s.data.total_time)+4; return NAMES[kind]+"吃完了准备好的食物。"
	return "请使用宠物身旁的操作提示。"
static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size()>KINDS.size(): return false
	for key in value:
		if key not in KINDS or not value[key] is Dictionary: return false
		var p=value[key]
		if p.get("mode") not in ["stay","follow"] or not p.get("leader") is String or p.leader.length()>64: return false
		if not p.get("position") is Array or p.position.size()!=3: return false
		for number in p.position:
			if not (number is int or number is float) or not is_finite(float(number)): return false
		if p.get("layout_revision","")=="huaiyin-v6":
			if not AABB(Vector3(-160,-18,-145),Vector3(340,65,285)).has_point(Vector3(p.position[0],p.position[1],p.position[2])): return false
		elif absf(float(p.position[0]))>200 or absf(float(p.position[2]))>200 or float(p.position[1])< -11 or float(p.position[1])>7: return false
		for field in ["yaw","fed_day","gesture_until"]:
			if not (p.get(field) is int or p.get(field) is float) or not is_finite(float(p[field])): return false
		if p.fed_day<0 or p.fed_day>8 or p.fed_day!=floor(p.fed_day) or p.gesture_until<0: return false
		if p.get("motion") not in ["idle","walk","run","sit","happy"]: return false
	return true
