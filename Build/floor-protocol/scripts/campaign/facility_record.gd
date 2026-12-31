extends RefCounted
## A rolling floor is one save: world, private platform state and the
## corresponding backpacks. An absent first checkpoint is a valid entrance;
## a broken one must never look like a fresh entrance.
const MAX_BYTES=262144
const MAX_TEXT=349528
const NUMBERS=["rescue_left","health","hurt_until","battery","exposure","yaw","pitch","stamina",
	"hide_yaw","hide_pressure","hide_check_after","safe_until","coffee_until","death_until","death_started","death_serial"]
const FLAGS=["downed","exposure_spent","captured","hidden","hide_witnessed","flashlight","crouching"]
const NAMES=["hide_key","death_actor","death_style"]
# Exposure must be assigned before exposure_spent: its setter resets the flag.
const PLAYER_FIELDS=NUMBERS+FLAGS+NAMES
const VECTORS=["position","hide_return","last_safe","death_source"]

static func valid(data: Dictionary) -> bool:
	if not data.has("facility_snapshot"): return not data.has("facility_runtime")
	return not read(data).is_empty()

static func unpack(text: Variant) -> Dictionary:
	if not text is String or text.is_empty() or text.length()>MAX_TEXT: return {}
	var bytes=Marshalls.base64_to_raw(text)
	if bytes.size()<8 or bytes.size()>MAX_BYTES: return {}
	var value=bytes_to_var(bytes)
	return value if value is Dictionary else {}

static func read(data: Dictionary) -> Dictionary:
	if data.get("stage")!="facility": return {}
	var world=unpack(data.get("facility_snapshot"))
	if world.get("campaign_mode")!=true or not world.get("monsters") is Array or not world.get("containers") is Dictionary: return {}
	if not preload("res://scripts/campaign/physical_items.gd").valid_ground(world): return {}
	if not actors_ready(world): return {}
	for drawer in world.containers.values():
		if not drawer is Dictionary or not stock(drawer.get("items")): return {}
	if not party(data): return {}
	var runtime={}
	# Early floor saves did not yet store RNG state or a peer table.
	if data.has("facility_runtime"):
		runtime=unpack(data.facility_runtime)
		if runtime.is_empty() or not runtime.get("metro_truth",{}) is Dictionary: return {}
		if runtime.has("rng_state") and not runtime.rng_state is int: return {}
		for key in ["director_automatic","monsters_automatic"]:
			if runtime.has(key) and not runtime[key] is bool: return {}
	if not platform(world.get("metro",{}),runtime.get("metro_truth",{})): return {}
	return {"world":world,"runtime":runtime}

static func number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)

static func point(value: Variant) -> bool:
	return value is Vector3 and value.is_finite()

# The first restore remaps these owners before the patrol, locker and monitor
# systems can tick. A malformed row must fail here, while a backup is viable.
static func actors_ready(world: Dictionary) -> bool:
	if not number(world.get("elapsed")) or not number(world.get("remaining")): return false
	if not world.get("rules") is Array or not world.get("seed") is int: return false
	if world.get("case_ground",false) and not point(world.get("case_pos")): return false
	if world.has("noise_counted") and not world.noise_counted is bool: return false
	for field in ["case_carrier","case_last_owner","mimic_target","mimic_execution_target","noise_owner"]:
		if world.has(field) and not world[field] is int: return false
	for field in ["searched","hide_spots","locker_checks","monitor_probes","monitor_marks","monitor_ping_next"]:
		if world.has(field) and not world[field] is Dictionary: return false
	for field in ["searched","hide_spots"]:
		for peer in world.get(field,{}).values():
			if not peer is int: return false
	for actor in world.monsters:
		if not actor is Dictionary or not actor.get("serial") is int or not point(actor.get("pos")): return false
		if not actor.get("kind") is String or not actor.get("mode") is String or not actor.get("key") is String: return false
		if not number(actor.get("yaw")) or not number(actor.get("until")) or not actor.get("target") is int: return false
		if not actor.get("home") is int or not number(actor.get("seen")): return false
		if actor.has("patrol") and (not actor.patrol is int or not number(actor.get("patrol_until"))): return false
		if actor.mode=="charge" and not point(actor.get("heading")): return false
		if actor.mode in ["attack","charge"] and not actor.get("hit") is bool: return false
		for field in ["copied_peer","disguise_target","pursuing"]:
			if actor.has(field) and not actor[field] is int: return false
		if actor.has("pursuing") and not number(actor.get("pursuit_end")): return false
	for check in world.get("locker_checks",{}).values():
		if not check is Dictionary or not check.get("peer") is int or not check.get("key") is String: return false
		if check.get("stage") not in ["approach","look","opening"] or not number(check.get("until")): return false
		if not point(check.get("door")) or not point(check.get("front")): return false
	for channel in world.get("monitor_probes",{}):
		if not channel is int or channel<0 or channel>=8: return false
		var probe=world.monitor_probes[channel]
		if not probe is Dictionary or not probe.get("by",0) is int or not number(probe.get("until")): return false
		if probe.get("result") not in ["pending","live","replay"] or not probe.get("good") is bool: return false
	for id in world.get("monitor_marks",{}):
		var mark=world.monitor_marks[id]
		if not id is int or not mark is Dictionary or not number(mark.get("until")) or not point(mark.get("pos")): return false
		if not mark.get("ch") is int or mark.ch<0 or mark.ch>=8 or not mark.get("target") is String: return false
	for id in world.get("monitor_ping_next",{}):
		if not id is int or not number(world.monitor_ping_next[id]): return false
	return true

# Old tickets can keep their original four beats. These values are used
# as both draw coordinates and numeric thresholds in the heartbeat loop.
static func trace(peaks: Variant,blank: bool=false) -> bool:
	if not peaks is Array: return false
	if peaks.is_empty(): return blank
	if peaks.size() not in [4,6]: return false
	for peak in peaks:
		if not number(peak) or peak<0. or peak>100.: return false
	return true

static func platform(metro: Variant,truth: Dictionary) -> bool:
	if not metro is Dictionary or not metro.get("verified",{}) is Dictionary or not metro.get("actors",[]) is Array: return false
	var actors=metro.get("actors",[])
	# remap_peers touches claims even on old saves before upgrading them.
	for actor in actors:
		if not actor is Dictionary or not actor.get("claim",0) is int: return false
	if metro.get("stage","floor")=="floor": return not metro.has("escort")
	if metro.stage not in ["arriving","docked","ambush","departing"]: return false
	if not metro.get("cycle") is int or metro.cycle<1 or not number(metro.get("at")) or not metro.get("rejected") is int: return false
	if not metro.has("verified") or not metro.get("inspected") is Dictionary: return false
	for stamp in metro.verified.values():
		if not stamp is bool: return false
	for key in metro.inspected:
		if key not in ["metro_destination","metro_lights","metro_window"] or metro.inspected[key]!=true: return false
	var facts=metro.get("facts")
	if not facts is Dictionary or not facts.get("destination") is String or not facts.get("red_lights") is bool or not facts.get("window_shadow") is bool: return false
	# Transfers before the escort mechanic create their samples on arrival.
	if not metro.has("escort"): return true
	if actors.is_empty() or actors.size()>4 or not metro.escort is int or metro.escort < -1 or metro.escort>=actors.size(): return false
	if not metro.get("issued") is int or not trace(metro.get("reference")): return false
	var real=0
	for i in actors.size():
		# The slot indexes both the visible passenger and the private ticket.
		# A missing entry otherwise makes a genuine escort fail at departure.
		var actor=actors[i]
		if not actor.get("id") is int or actor.id!=i or not truth.get(i) is bool: return false
		if not actor.get("name") is String or not actor.get("skin") is String or not trace(actor.get("sample"),true): return false
		if not point(actor.get("pos")) or not number(actor.get("yaw")): return false
		if actor.get("mode") not in ["waiting","boarding","boarded","returning"]: return false
		if not actor.get("step") is int or actor.step<0 or actor.step>4: return false
		if not truth[i]: real+=1
	return real==1

static func stock(counts: Variant) -> bool:
	if not counts is Dictionary: return false
	for count in counts.values():
		if not number(count) or count<0 or count!=floor(count): return false
	return true

static func valid_riser(w: Variant,lane: int) -> bool:
	if not w is Dictionary: return false
	# JSON reopens integral fields as floats. Validate before indexing the
	# bank or converting to the live, integer-valued record.
	for key in ["serial","leg","upper","stage","high","empty","count"]:
		if not number(w.get(key)) or w[key]!=floor(w[key]): return false
	if not number(w.get("at")) or w.serial<1 or w.count<0: return false
	for key in ["touch","tap","stilled","restored","recoil","crossed","landing","folded","returned"]:
		if w.has(key) and not number(w[key]): return false
	if int(w.leg) not in [0,1] or int(w.upper) not in [1,2] or int(w.stage) not in [0,1,2]: return false
	if lane in [0,1] and lane!=w.leg: return false
	if int(w.high) not in [0,1,2] or int(w.empty) not in [0,1,2] or w.high==w.empty: return false
	return w.has("restored")==(w.stage==2)

static func party(data: Dictionary) -> bool:
	var peers=data.get("facility_peers",{})
	var people=data.get("facility_players",{})
	if not peers is Dictionary or not people is Dictionary: return false
	for id in peers:
		if not str(id).is_valid_int() or not peers[id] is String: return false
	for row in people.values():
		if not row is Dictionary: return false
		if row.is_empty(): continue
		if not stock(row.get("counts")) or not row.get("tape_ids",[]) is Array: return false
		for key in FLAGS+["platform_signed"]:
			if row.has(key) and not row[key] is bool: return false
		for key in NAMES+["equipped"]:
			if row.has(key) and not row[key] is String: return false
		for key in NUMBERS+["pursuit_end","section_revision","walk"]:
			if row.has(key) and not number(row[key]): return false
		if row.has("riser") and not valid_riser(row.riser,int(row.get("walk",-1))): return false
		if not row.get("steps",{}) is Dictionary or not row.get("shelter",{}) is Dictionary: return false
		if row.has("steps") and (not number(row.steps.get("steps")) or not number(row.steps.get("landings")) or not row.steps.has("arm")): return false
		if row.has("shelter"):
			if not number(row.shelter.get("yaw",0.)) or not number(row.shelter.get("pitch",0.)) or not row.shelter.get("leaving",false) is bool: return false
		for key in VECTORS:
			if not row.has(key): continue
			if not row[key] is Array or row[key].size()!=3: return false
			for coord in row[key]:
				if not number(coord): return false
	return true
