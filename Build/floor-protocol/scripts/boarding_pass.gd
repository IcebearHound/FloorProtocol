extends RefCounted
## The perforations belong to this train, not the next one. Only copy a
## physical observation onto the ticket after the host records the check.
const Pad=preload("res://scripts/pad_caps.gd")
const FIELDS=["metro_destination","metro_lights","metro_window"]
const PARTS=["终点","灯组","空窗"]
const VALID=["南出口","三盏白灯","无人影"]

static func observed(m: Dictionary,key: String) -> String:
	if not m.inspected.has(key): return ""
	match key:
		"metro_destination": return m.facts.destination
		"metro_lights": return "中灯发红" if m.facts.red_lights else "三盏白灯"
		"metro_window": return "有人影" if m.facts.window_shadow else "无人影"
	return ""

static func discrepancy(m: Dictionary) -> String:
	for i in FIELDS.size():
		var word=observed(m,FIELDS[i])
		if not word.is_empty() and word!=VALID[i]: return FIELDS[i]
	return ""

static func mismatch(m: Dictionary) -> bool:
	return not discrepancy(m).is_empty()

static func brief(m: Dictionary,key: String) -> Array:
	if m.stage=="arriving": return ["等候进站","列车还没停稳，车门尚未打开。"]
	if key in ["metro_skip","metro_depart"]:
		match discrepancy(m):
			"metro_destination": return ["车票不符","列车终点不是票上的南出口。"]
			"metro_lights": return ["车票不符","应有三盏白灯，中灯却是红的。"]
			"metro_window": return ["车票不符","本该空着的车窗里有人影。"]
		if key=="metro_skip": return ["等下一班","全员回到站台才能换车。"]
		return ["准备发车","车况已核对，所有人都要上车。"]
	if key=="metro_register": return ["登记本人脉搏","得先有自己的脉搏才能比对。"]
	if key.begins_with("person_n") or key=="choose_nurse":
		return ["辨认林护士","脸都一样。手里的副票只有一张。"]
	if key.begins_with("person_"): return ["核实同行者","同名的人未必有活体签章。"]
	return ["核对列车","终点、灯组、车窗都要和票面对上。"]

static func stamp_for(m,key: String,p) -> String:
	if key in FIELDS: return observed(m,key)
	var person="p"+str(p.peer_id) if key=="metro_register" else key.trim_prefix("person_") if key.begins_with("person_") else ""
	if not m.verified.has(person): return ""
	return "签章有效" if m.verified[person] else "签章无效"

# The full ticket suspends mouse look. Pause also closes it.
static func ticket_button(open: bool) -> String:
	return Pad.token("Esc" if open and Pad.cursor else "R")
