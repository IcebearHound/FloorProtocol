extends RefCounted
## A rolling floor is one save: world, private platform state and the
## corresponding backpacks. An absent first checkpoint is a valid entrance;
## a broken one must never look like a fresh entrance.
const MAX_BYTES=262144
const MAX_TEXT=349528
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
	if not load("res://scripts/ground_items.gd").valid(world): return {}
	for actor in world.monsters:
		if not actor is Dictionary: return {}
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

static func platform(metro: Variant,truth: Dictionary) -> bool:
	if not metro is Dictionary or not metro.get("verified",{}) is Dictionary or not metro.get("actors",[]) is Array: return false
	if metro.get("stage","floor")=="floor": return true
	# Transfers before the escort mechanic create their samples on arrival.
	if not metro.has("verified"): return false
	if not metro.has("escort"): return true
	var actors=metro.get("actors",[])
	if actors.is_empty() or not metro.escort is int or metro.escort < -1 or metro.escort>=actors.size(): return false
	var real=0
	for i in actors.size():
		# The slot indexes both the visible passenger and the private ticket.
		# A missing entry otherwise makes a genuine escort fail at departure.
		if not actors[i] is Dictionary or actors[i].get("id")!=i or not truth.get(i) is bool: return false
		if not truth[i]: real+=1
	return real==1

static func stock(counts: Variant) -> bool:
	if not counts is Dictionary: return false
	for count in counts.values():
		if not (count is int or count is float) or not is_finite(count) or count<0 or count!=floor(count): return false
	return true

static func party(data: Dictionary) -> bool:
	var peers=data.get("facility_peers",{})
	var people=data.get("facility_players",{})
	if not peers is Dictionary or not people is Dictionary: return false
	for token in peers.values():
		if not token is String: return false
	for row in people.values():
		if not row is Dictionary: return false
		if row.is_empty(): continue
		if not stock(row.get("counts")) or not row.get("tape_ids",[]) is Array: return false
		for key in VECTORS:
			if not row.has(key): continue
			if not row[key] is Array or row[key].size()!=3: return false
			for coord in row[key]:
				if not (coord is int or coord is float) or not is_finite(coord): return false
	return true
