extends RefCounted
const KINDS=["dog","hound","shepherd"]
const NAMES={"dog":"小黑","hound":"斑斑","shepherd":"阿牧"}
const PRICES={"dog":480,"hound":380,"shepherd":480}
const KENNEL_NOTES={
	"dog":"最喜欢那只黄白相间的小球。",
	"hound":"总把红圈藏在自己的小床里。",
	"shepherd":"爱追红球的德国牧羊犬。"
}
const CARE_KEYS="E 抚摸　左键 更多操作"
const TAKE_HOME="靠近它，按 左键 选择「跟随我」。"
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
# The first dog of each breed keeps its original station and save key.
# Further dogs have public, stable IDs unrelated to their owners' tokens.
static func species(key: String) -> String:
	return key.get_slice("_",0)
static func valid_key(key: String) -> bool:
	if key in KINDS: return true
	var kind=species(key)
	var number=key.get_slice("_",1).to_int()
	return kind in KINDS and number>=2 and key==kind+"_"+str(number)
static func nickname(key: String) -> String:
	return NAMES[species(key)]+("" if key in KINDS else "·"+key.get_slice("_",1)+"号")
static func label(key: String,pet: Dictionary,peer: int) -> String:
	if not pet.has("owner_peer"): return nickname(key)
	return ("我的" if pet.owner_peer==peer else "队友的")+nickname(key)
static func personal(data: Dictionary,token: String) -> String:
	if token.is_empty(): return ""
	for key in data.get("companions",{}):
		if data.companions[key].get("owner","")==token: return key
	return ""
static func mine(view: Dictionary,peer: int) -> String:
	for key in view.get("companions",{}):
		if peer>0 and view.companions[key].get("owner_peer",0)==peer: return key
	return ""
static func arrival(data: Dictionary,key: String) -> Vector3:
	if key in KINDS: return home(data,key)
	# Extend the three authored places out into the adjoining yard, one
	# row at a time. Never place two waiting animals at the same target.
	for slot in range(data.companions.size()+1):
		var at=home(data,KINDS[slot%KINDS.size()])+Vector3.RIGHT*(1+slot/KINDS.size())*1.35
		var free=true
		for other in data.companions:
			if other==key: continue
			var p=data.companions[other].position
			if at.distance_squared_to(Vector3(p[0],p[1],p[2]))<1.21:
				free=false; break
		if free: return at
	return home(data,species(key))
static func grant(data: Dictionary,kind: String,token: String="") -> String:
	if not data.has("companions"): data.companions={}
	if token.is_empty() and data.companions.has(kind): return ""
	if not personal(data,token).is_empty(): return ""
	var key=kind
	var number=1
	while data.companions.has(key):
		number+=1
		key=kind+"_"+str(number)
	var at=arrival(data,key)
	var pet={"mode":"stay","leader":"","position":[at.x,at.y,at.z],"yaw":0.0,"fed_day":0,"gesture_until":0.0,"motion":"idle","layout_revision":data.get("layout_revision","")}
	if not token.is_empty(): pet.owner=token
	data.companions[key]=pet
	return key
static func permitted(value: String,station: String) -> bool:
	if value=="intro": return station=="pet_keeper"
	var pair=value.split(":")
	if pair.size()!=2: return false
	if pair[0]=="buy": return station=="pet_keeper" and pair[1] in KINDS
	return pair[0] in ["pet","follow","stay","feed"] and valid_key(pair[1]) and station=="pet_"+pair[1]
static func act(s,value: String,who: Dictionary) -> String:
	if s.data.stage!="home": return "寄养服务暂时关闭，已经接回的宠物会保留在寄养记录中。"
	var token=str(who.get("token",""))
	if value=="intro":
		var current=personal(s.data,token)
		var offer="每人可以接一只，喜欢同一种也没关系。"
		if not current.is_empty(): offer="你已经接回了"+nickname(current)+"，队友还可以自己选。"
		elif not s.FiveDay.active(s.data): offer+="办完「小黑的晚饭」还能免费领养小黑。"
		return "我叫阿岚。柜台上这三张画像，从左到右是小黑、斑斑和阿牧。"+offer+"撤离时它们由我们安置，你放心。\n[靠近已领养的宠物] "+CARE_KEYS
	var pair=value.split(":")
	if pair.size()!=2 or not valid_key(pair[1]): return "没有这只宠物。"
	var action=pair[0]; var key=pair[1]
	if action=="buy":
		if key not in KINDS: return "请在柜台选择犬种。"
		if not on_duty(s.data): return "这两天不办新的接回手续了，先安顿好已经领回去的吧。"
		if token.length()!=64: return "无法确认照护人。"
		var current=personal(s.data,token)
		if not current.is_empty(): return "你已经接回了"+nickname(current)+"，每人只能接一只。"
		if s.data.funds<PRICES[key]: return "照护费是 ¥%s，你带的钱还不够。先不急，再考虑一下。"%PRICES[key]
		if not s.wallet_actor.is_empty() and (s.wallet_actor!=token or not s.Accounts.can_credit(s.data,token,-100*PRICES[key])):
			return "钱包暂时无法扣款，接回手续尚未办理。"
		var adopted=grant(s.data,key,token)
		s.data.funds-=PRICES[key]
		return "¥%s 收到了，%s 在院子里等你。慢慢带它熟悉新家，有事回来找我。\n%s"%[PRICES[key],nickname(adopted),TAKE_HOME]
	var pet=s.data.get("companions",{}).get(key,{})
	if pet.is_empty(): return "先与阿岚完成领养或接回手续。"
	if action in ["follow","stay"] and pet.has("owner") and pet.owner!=token: return "让它的主人来下指令吧。"
	match action:
		"pet": pet.gesture_until=float(s.data.total_time)+3; return nickname(key)+"靠过来，轻轻摇着尾巴。"
		"follow":
			if token.is_empty(): return "无法确认照护人。"
			if pet.mode=="follow" and pet.leader!=token: return "它正在跟随另一位队友。先在它身边让它等待，再接手照顾。"
			pet.mode="follow"; pet.leader=token; return nickname(key)+"开始跟随你；关门时会在门边等候。"
		"stay": pet.mode="stay"; pet.leader=""; return nickname(key)+"在这里等候。"
		"feed":
			if fed_today(pet,s.data.day): return "今天已经喂过了，不需要再消耗食物。"
			if not s.spend("food"): return "背包里没有食物。"
			# Anyone can help feed it. Preserve the owner's first meal
			# separately from the daily care timer, including past a rejoin.
			if not token.is_empty() and pet.get("owner","")==token: pet.owner_meal=true
			pet.fed_day=int(s.data.day); pet.gesture_until=float(s.data.total_time)+4; return nickname(key)+"吃完了准备好的食物。"
	return "请使用宠物身旁的操作提示。"
static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	var owners={}
	for key in value:
		if not key is String or not valid_key(key) or not value[key] is Dictionary: return false
		var p=value[key]
		if key not in KINDS:
			var previous=key.get_slice("_",1).to_int()-1
			if not p.has("owner") or not value.has(species(key)+("_"+str(previous) if previous>1 else "")): return false
		if p.has("owner"):
			if not p.owner is String or p.owner.length()!=64 or owners.has(p.owner): return false
			owners[p.owner]=true
		if p.get("mode") not in ["stay","follow"] or not p.get("leader") is String or p.leader.length()>64: return false
		if p.has("owner") and p.mode=="follow" and p.leader!=p.owner: return false
		if not p.get("position") is Array or p.position.size()!=3: return false
		for number in p.position:
			if not (number is int or number is float) or not is_finite(float(number)): return false
		if p.get("layout_revision","")=="huaiyin-v6":
			if not AABB(Vector3(-160,-18,-145),Vector3(340,65,285)).has_point(Vector3(p.position[0],p.position[1],p.position[2])): return false
		elif absf(float(p.position[0]))>200 or absf(float(p.position[2]))>200 or float(p.position[1])< -11 or float(p.position[1])>7: return false
		for field in ["yaw","fed_day","gesture_until"]:
			if not (p.get(field) is int or p.get(field) is float) or not is_finite(float(p[field])): return false
		if p.fed_day<0 or p.fed_day>8 or p.fed_day!=floor(p.fed_day) or p.gesture_until<0: return false
		if not p.get("owner_meal",false) is bool: return false
		if p.get("owner_meal",false) and (not p.has("owner") or p.fed_day==0): return false
		if p.get("motion") not in ["idle","walk","run","sit","happy"]: return false
	return true
