extends RefCounted
const DOCK=Vector3(6.5,.07,-5.6)
const RELAYS=["duct_relay","landing_relay"]
const RANGE=60.0
const REPORT_YUAN=160

# The dock checks reach. Complete the receipt before observers of the
# task signal can publish the new balance to the resident's phone.
static func settle_report(model,id: int,at_dock: bool) -> String:
	var s=model.data.spiderbot
	if s.paid: return "检修报告已结算，不会重复领奖。"
	if not at_dock or s.packed or not RELAYS.all(func(key): return key in s.checked):
		return "先检修两处继电器，再把机器狗驶回充电座。"
	var accounts=preload("res://scripts/campaign/phone_accounts.gd")
	if not model.wallet_actor.is_empty() and not accounts.can_credit(model.data,model.wallet_actor,REPORT_YUAN*100):
		return "钱包暂时无法收款，报告已保留，可稍后再交。"
	s.paid=true
	model.data.funds+=REPORT_YUAN
	model.Jobs.grant_item(model.data,"parts",model.wallet_actor if model.data.has("physical_items") else "")
	model.remember_payee("spiderbot")
	accounts.record_yuan(model.data,REPORT_YUAN,"窗外检修报告")
	model.fact("spiderbot_report","物业检修回执","本栋窗边与室外继电器正常。已支付 ¥%d 和维修材料。"%REPORT_YUAN)
	model.task_completed.emit("窗外检修报告已交付",id)
	return ""

static func initial() -> Dictionary:
	return {"owned":false,"paired":false,"packed":true,"destroyed":false,"position":[DOCK.x,DOCK.y,DOCK.z],"yaw":-PI/2,"battery":100.0,"operator":0,"token":"","lamp":true,"checked":[],"paid":false,"speed":0.0}
static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	if s.has("owned") and not s.owned is bool: return false
	if s.has("destroyed") and not s.destroyed is bool: return false
	if s.get("destroyed",false):
		for key in ["destroyed_at","signal_lost_at"]:
			if not number(s.get(key)) or float(s[key])<0: return false
		if s.signal_lost_at<s.destroyed_at or s.signal_lost_at-s.destroyed_at>10: return false
		var record=s.get("last_record")
		if not record is Dictionary or not vector(record.get("position")) or not number(record.get("yaw")) or not number(record.get("battery")) or not number(record.get("at")): return false
		if record.has("impact_yaw") and not number(record.impact_yaw): return false
		if record.battery<0 or record.battery>100 or record.at!=s.destroyed_at or record.get("device","")!="community-unit": return false
		if not record.get("route") is Array or record.route.size()>128: return false
		for point in record.route:
			if not vector(point): return false
		if not record.get("actions") is Array or record.actions.size()>8: return false
		for action in record.actions:
			if not action is Dictionary or not number(action.get("operator")) or action.operator<1 or action.operator!=floor(action.operator) or not action.get("action") is String or action.action.length()>100: return false
	for key in ["paired","packed","lamp","paid"]:
		if not s.get(key) is bool: return false
	for key in ["yaw","battery","operator","speed"]:
		if not (s.get(key) is float or s.get(key) is int) or not is_finite(float(s[key])): return false
	if s.battery<0 or s.battery>100 or s.operator<0 or s.operator!=floor(s.operator) or s.operator>2147483647 or s.speed<0 or s.speed>3: return false
	if not s.get("token") is String or s.token.length()>64: return false
	if not s.get("position") is Array or s.position.size()!=3: return false
	for number in s.position:
		if not (number is float or number is int) or not is_finite(float(number)): return false
	if s.has("layout_revision") and s.layout_revision not in ["songan-v090","huaiyin-v6","single-villa-compact-v8-bathroom-1f"]: return false
	if s.has("house") and s.house not in ["HouseA","HouseB"]: return false
	if s.get("layout_revision","") in ["huaiyin-v6","single-villa-compact-v8-bathroom-1f"]:
		if not AABB(Vector3(-160,-18,-145),Vector3(340,65,285)).has_point(Vector3(s.position[0],s.position[1],s.position[2])): return false
	elif s.get("layout_revision","")=="songan-v090":
		if not AABB(Vector3(-98,-1,-84),Vector3(231,20,198)).has_point(Vector3(s.position[0],s.position[1],s.position[2])): return false
	elif absf(float(s.position[0]))>100 or absf(float(s.position[2]))>100 or float(s.position[1])< -11 or float(s.position[1])>7: return false
	if not s.get("checked") is Array or s.checked.size()>2: return false
	var seen=[]
	for key in s.checked:
		if key not in RELAYS or key in seen: return false
		seen.append(key)
	return not s.paid or s.checked.size()==2

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func vector(value: Variant) -> bool:
	return value is Array and value.size()==3 and value.all(func(v): return number(v))
