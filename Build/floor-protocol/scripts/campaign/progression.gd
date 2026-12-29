extends RefCounted
## Shared campaign purchases. The expected tier makes repeated/stale clicks idempotent.
const PRICES=[180,420,880]
const NAMES={"speed":"步伐训练","health":"身体韧性","stamina":"耐力训练","attack":"反击力量","sense":"危险感知"}
static func level(data: Dictionary,key: String) -> int:
	return clampi(int(data.get("upgrades",{}).get(key,0)),0,3)
static func speed(data: Dictionary) -> float: return 1.0+.05*level(data,"speed")
static func health(data: Dictionary) -> int: return 100+20*level(data,"health")
static func stamina(data: Dictionary) -> float: return 140.0+25*level(data,"stamina")
static func damage(data: Dictionary) -> int: return 18+6*level(data,"attack")
static func sense(data: Dictionary) -> float: return [0.0,6.0,10.0,14.0][level(data,"sense")]
static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size()>5: return false
	for key in value:
		var n=value[key]
		if key not in NAMES or not (n is int or n is float) or not is_finite(float(n)) or n!=floor(n) or n<0 or n>3: return false
	return true
static func describe(data: Dictionary,key: String) -> String:
	match key:
		"speed": return "步行 %.2f / 奔跑 %.2f 米每秒"%[2.85*speed(data),5*speed(data)]
		"health": return "生命上限 %s"%health(data)
		"stamina": return "体力上限 %s"%int(stamina(data))
		"attack": return "近身冲击 %s · 累计 60 使异常失衡"%damage(data)
		"sense": return "可见异常感知 %s 米"%int(sense(data)) if sense(data)>0 else "尚未开启方位预警"
	return ""
static func buy(model,offer: String) -> String:
	var parts=offer.split(":")
	if parts.size()!=2 or parts[0] not in NAMES or not parts[1].is_valid_int(): return "升级项目无效。"
	var key=parts[0]; var tier=level(model.data,key)
	if tier>=3: return "此项能力已满级。"
	if parts[1]!=str(tier): return "等级已更新，请查看最新价格。"
	var price=PRICES[tier]
	if model.data.funds<price: return "余额不足，试试巡线或从巨信钱包借款。"
	if not model.data.has("upgrades"): model.data.upgrades={}
	model.data.funds-=price; model.data.upgrades[key]=tier+1
	if not model.data.has("wallet_log"): model.data.wallet_log=[]
	model.data.wallet_log.append({"day":model.data.day,"delta":-price,"balance":model.data.funds,"title":"团队训练 · "+NAMES[key]+" Lv."+str(tier+1)})
	if model.data.wallet_log.size()>100: model.data.wallet_log.pop_front()
	return NAMES[key]+"已提升至 %s 级，全队生效。"%(tier+1)
