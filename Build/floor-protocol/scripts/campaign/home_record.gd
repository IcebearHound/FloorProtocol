extends RefCounted
## The desk reads these records in ordinary D1–D3 saves. Keep their
## invariants beside the data, independent of the actors, the whole street,
## and the camera/hand rigs that will eventually present them.
const Door=preload("res://scripts/campaign/door_conversation.gd")
const DELIVERY_WAIT_SECONDS=18.0
const GATES={"metro":-31.6,"municipal":-24.0}
const FREE_SECONDS=1.1
const REPAIR_SECONDS=41.0
const FINISHED_CUE=9

const LEGACY_MAX_SEEN=4

static func procession(record: Variant) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	var count=record.get("seen")
	return (count is int or count is float) and is_finite(count) and count>=1 and count<=LEGACY_MAX_SEEN and int(count)==count and record.get("claimed") is bool

static func procession_spent(f: Dictionary) -> bool:
	return f.get("world",{}).get("procession",{}).get("seen",0)>0

static func visitors(world: Variant) -> bool:
	if not world is Dictionary or not world.get("actors",{}) is Dictionary: return false
	if not Door.valid(world.get("door_topics",[])): return false
	if not preload("res://scripts/campaign/door_hunt.gd").valid(world): return false
	var fake=world.get("actors",{}).get("fake_courier",{})
	if not fake is Dictionary or not fake.get("printing",false) is bool: return false
	var customer=world.get("actors",{}).get("shop_customer",{})
	if not customer is Dictionary or not preload("res://scripts/campaign/five_day_shop_sequence.gd").valid(customer): return false
	var state=world.get("actors",{}).get("real_courier",{})
	if not state is Dictionary: return false
	# Both fields are additive: untouched legacy actor dictionaries remain valid.
	if state.has("delivery_spoken") and not state.delivery_spoken is bool: return false
	if state.has("waiting_elapsed"):
		var elapsed=state.waiting_elapsed
		if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>DELIVERY_WAIT_SECONDS: return false
	return true

static func underground(value: Variant) -> bool:
	if not value is Dictionary or not value.get("metro_power") is bool or not value.get("metro_latched") is bool: return false
	if value.has("notice_sent") and not value.notice_sent is bool: return false
	if not value.get("gates") is Dictionary or value.gates.size()!=2: return false
	for key in GATES:
		var opening=value.gates.get(key)
		if not (opening is float or opening is int) or not is_finite(float(opening)) or opening<0 or opening>1: return false
	if not value.get("locks") is Array or value.locks.size()>3: return false
	var seen=[]
	for index in value.locks:
		if not (index is float or index is int) or index!=floor(index) or index<0 or index>2 or index in seen: return false
		seen.append(index)
	var marked=value.get("traced",[])
	if not marked is Array or marked.size()>128: return false
	for token in marked:
		if not token is String or token.is_empty() or token.length()>64 or marked.count(token)!=1: return false
	if not value.get("route_read") is Dictionary or value.route_read.size()>128: return false
	for token in value.route_read:
		var duration=value.route_read[token]
		if not token is String or token.is_empty() or token.length()>64 or not (duration is float or duration is int) or not is_finite(float(duration)) or duration<0 or duration>5: return false
	return true

static func invitation(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in ["observer","grabbed","effort"]:
		var n=value.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<0: return false
	if value.observer!=floor(value.observer) or value.grabbed!=floor(value.grabbed) or value.effort>FREE_SECONDS: return false
	for key in ["token","grab_token"]:
		if not value.get(key) is String or value[key].length() not in [0,64]: return false
	if not value.get("walking") is bool or not value.get("position") is Array or value.position.size()!=3: return false
	for n in value.position:
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if value.has("contact_phase"):
		if not value.contact_phase is String or value.contact_phase not in ["idle","approach","holding","released"]: return false
		var pending=value.get("pending",0); var seconds=value.get("contact_seconds",0.0); var token=value.get("pending_token","")
		if not (pending is int or pending is float) or not is_finite(float(pending)) or pending<0 or pending!=floor(pending): return false
		if not (seconds is int or seconds is float) or not is_finite(float(seconds)) or seconds<0 or seconds>.35: return false
		if not token is String or token.length() not in [0,64]: return false
		if value.contact_phase=="approach" and (pending<=0 or token.is_empty() or int(value.grabbed)!=0): return false
		if value.contact_phase=="holding" and int(value.grabbed)<=0: return false
	return true

static func repair_tool(s) -> bool:
	if not s is Dictionary or s.get("mode","") not in ["packed","cabinet","held","repairing","finished"]: return false
	if not s.get("holder") is float and not s.get("holder") is int: return false
	if int(s.holder)<0 or (s.mode=="held")!=(int(s.holder)>0): return false
	if not s.get("elapsed") is float and not s.get("elapsed") is int: return false
	if not is_finite(float(s.elapsed)) or float(s.elapsed)<0 or float(s.elapsed)>REPAIR_SECONDS: return false
	for key in ["token","operator_token"]:
		if not s.get(key) is String or str(s[key]).length() not in [0,64]: return false
	if s.has("work_line"):
		var line=s.work_line
		if not (line is int or line is float) or not is_finite(float(line)) or line!=floor(float(line)) or line<0 or line>FINISHED_CUE: return false
	return (s.get("operator") is int or s.get("operator") is float) and int(s.operator)>=0 and s.get("requested",false) is bool

static func emergency_boards(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode","") not in ["cabinet","held","ground","installed"] or not s.get("token") is String or not s.get("settle",false) is bool: return false
	var holder=s.get("holder"); var yaw=s.get("yaw")
	if not (holder is int or holder is float) or not is_finite(float(holder)) or holder<0 or holder!=floor(holder): return false
	if not (yaw is int or yaw is float) or not is_finite(float(yaw)): return false
	var position=s.get("position")
	if not position is Array or position.size()!=3: return false
	for number in position:
		if not (number is int or number is float) or not is_finite(float(number)) or absf(float(number))>10000: return false
	return holder>0 and s.token.length()==64 if s.mode=="held" else holder==0 and s.token.is_empty()

static func community_call(s: Variant) -> bool:
	if not s is Dictionary or s.get("phase","") not in ["idle","incoming","await_callback","callback","complete"]: return false
	for key in ["owner","line","remaining"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<0: return false
	if s.owner!=floor(float(s.owner)) or s.line!=floor(float(s.line)) or s.remaining>120.0: return false
	for key in ["token","first_token"]:
		if not s.get(key) is String or s[key].length() not in [0,64]: return false
	if not s.get("incident") is String or not s.incident.begins_with("HY-D1-") or s.incident.length()!=10: return false
	if not s.get("hung_up") is bool: return false
	if s.phase in ["callback","complete"] and not s.hung_up: return false
	if not s.get("hits") is Dictionary or s.hits.size()>32: return false
	for token in s.hits:
		if not token is String or token.length()!=64 or s.hits[token]!=true: return false
	if not s.get("lines") is Array or s.lines.size()>20 or s.line>s.lines.size(): return false
	for line in s.lines:
		if not line is Array or line.size()!=3 or not line[0] is String or not line[1] is String or line[2] not in ["phone","player"]: return false
	return s.phase not in ["incoming","callback"] or (s.owner>0 and s.token.length()==64 and not s.lines.is_empty())
