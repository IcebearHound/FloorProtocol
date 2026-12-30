extends RefCounted
## Shelf marks are actual, bounded save leaves. They never enter a packet.
## A read-only investigation and a writable re-examination share no primary.
const Files=preload("res://scripts/shift_archive.gd")
const Leaf=preload("res://scripts/campaign/save_leaf.gd")
const TITLES={"night":"第五夜 · 有线广播","desk":"图外负四层 · 落印前","platform":"末班车 · 检票前","route":"西干管 · 两区取证后","entry":"设施入口 · 下楼前"}
const ORDER=["night","desk","platform"]
const STALE="卷宗变了。请合上，重新取卷。"
const FAILED="复查纸没有存下。原卷仍在。"
var origin=""
var original_bytes=[]
var copy_bytes=[]
var primary=[]
var alternatives=[]
var continuation={}
var blocked=false

static func same_case(a: Dictionary,b: Dictionary) -> bool:
	var id=a.get("evidence_album")
	if a.is_empty() or b.is_empty() or a.get("seed")!=b.get("seed") or id!=b.get("evidence_album"): return false
	if id is String and not id.is_empty(): return true
	# Before album IDs a lower-floor review could only start from the
	# complete, unchanged entrance checkpoint. A matching seed is not enough.
	var entry=a.get("checkpoint",{})
	return entry is Dictionary and entry.get("stage")=="facility" and entry==b.get("checkpoint")

static func night(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	return data.get("stage")=="home" and f.get("event")=="D5-05" and not f.get("failed",false) and f.get("done",{}).is_empty() and not f.get("branches",{}).has("broadcast_choice") and f.get("world",{}).has("refuge_radio")

static func section(s: Dictionary) -> String:
	var metro=s.get("metro",{})
	if not metro is Dictionary: return ""
	if metro.get("stage","floor")!="floor":
		if metro.get("stage") not in ["arriving","docked"] or metro.get("cycle")!=1 or metro.get("escort")!=-1: return ""
		if not metro.get("verified") is Dictionary or not metro.verified.is_empty() or not metro.get("inspected") is Dictionary or not metro.inspected.is_empty(): return ""
		if not metro.get("actors") is Array or metro.actors.is_empty() or not metro.get("facts") is Dictionary or metro.facts.is_empty(): return ""
		for actor in metro.actors:
			if not actor is Dictionary or not actor.get("sample") is Array or not actor.sample.is_empty(): return ""
		return "platform"
	var file=s.get("section_file",{})
	if not file is Dictionary or file.has("choice") or s.get("elevator_called",false): return ""
	if file.has("at_desk") and file.has("entered"): return "desk"
	if file.has("matched") and not file.has("opened"): return "route"
	return ""

static func location(path: String,mark: String) -> String:
	return path+".leaf-"+mark

# Called only after the genuine primary was committed. Main and review
# leaves are deliberately separate: a later rescue can make a different
# pair of scissors available without changing the original B4 page.
static func keep(model,mark: String,bytes: PackedByteArray,improved=false) -> bool:
	if mark not in ["night","desk","route","platform"] or bytes.is_empty(): return false
	var dest=location(model.save_path,mark)
	if not improved and not model.save_path.ends_with(Files.COPY) and FileAccess.file_exists(dest):
		var existing=model._decode(FileAccess.get_file_as_bytes(dest))
		if same_case(existing,model.data) and matches(existing,mark): return true
	var leaf=Leaf.new(dest,{},PackedByteArray())
	if not leaf.stage(dest+".tmp",bytes): return false
	leaf.replace(false)
	return leaf.committed

static func physical(data: Dictionary) -> Dictionary:
	if data.get("stage")!="facility" or not data.get("facility_snapshot") is String or data.facility_snapshot.length()>349528: return {}
	var raw=Marshalls.base64_to_raw(data.facility_snapshot)
	if raw.is_empty() or raw.size()>262144: return {}
	var s=bytes_to_var(raw)
	if not s is Dictionary or not s.get("campaign_mode",false) or not s.has_all(["monsters","containers"]) or not load("res://scripts/ground_items.gd").valid(s): return {}
	if not data.get("facility_runtime") is String or data.facility_runtime.is_empty() or data.facility_runtime.length()>349528: return {}
	var runtime=bytes_to_var(Marshalls.base64_to_raw(data.facility_runtime))
	if not runtime is Dictionary or not runtime.has("rng_state"): return {}
	if section(s)=="platform":
		if not runtime.get("metro_truth") is Dictionary or runtime.metro_truth.is_empty(): return {}
		for actor in s.metro.actors:
			if not runtime.metro_truth.has(actor.get("id")): return {}
	return s

static func matches(data: Dictionary,mark: String) -> bool:
	if data.is_empty() or data.get("five_day",{}).get("failed",false): return false
	if mark=="night": return night(data)
	if mark=="entry": return data.get("stage")=="facility" and not data.has("facility_snapshot")
	return mark in ["route","desk","platform"] and section(physical(data))==mark

static func label(data: Dictionary,mark: String) -> String:
	match mark:
		"night": return "有线喇叭刚响"
		"desk":
			if data.get("evidence",{}).has_all(["line_brake","line_receipt"]): return "夏禾已领职工票"
			return "交班簿上少一张职工票"
		"route": return "尚未揭开封板"
		"entry": return "卷里只留着入口的记录"
		"platform":
			var s=physical(data)
			match s.get("section_file",{}).get("choice",""):
				"withdraw": return "底联已抽回"
				"sign": return "有人替你签了字"
				"retire": return "第七岗已撤"
			return "没有人签收底联"
	return ""

func source(reader,base: Dictionary,path: String,mark: String) -> Dictionary:
	var src=location(path,mark)
	if not FileAccess.file_exists(src): return {}
	var bytes=FileAccess.get_file_as_bytes(src)
	var saved=reader._decode(bytes)
	if not same_case(saved,base) or not matches(saved,mark): return {}
	return {"mark":mark,"path":src,"bytes":bytes,"note":label(saved,mark)}

# Some earlier releases retained the actual entrance as the death
# checkpoint. Label it as an entrance, never as a missing B4 scene.
func inherited(reader,base: Dictionary) -> Dictionary:
	var item=base.get("checkpoint",{})
	if not item is Dictionary or item.get("stage")!="facility" or item.get("seed")!=base.get("seed") or item.has("facility_snapshot"): return {}
	if item.get("evidence_album","")!=base.get("evidence_album",""): return {}
	var saved=item.duplicate(false)
	saved["checkpoint"]=item
	if not matches(saved,"entry") or not reader.valid(saved): return {}
	return {"mark":"entry","path":"","bytes":JSON.stringify(saved,"",true,true).to_utf8_buffer(),"note":label(saved,"entry")}

func open(reader,base_path: String) -> bool:
	origin=Files.original(base_path)
	original_bytes=Files.imprint(origin)
	copy_bytes=Files.imprint(origin+Files.COPY)
	primary=[]; alternatives=[]; continuation={}; blocked=false
	if original_bytes.is_empty() or copy_bytes.is_empty() or not reader.load_game(origin) or reader.data.stage!="complete": return false
	var base=reader.data
	for mark in ORDER:
		var first=source(reader,base,origin,mark)
		if mark=="desk" and first.is_empty():
			first=source(reader,base,origin,"route")
			if first.is_empty(): first=inherited(reader,base)
		primary.append(first)
		var side=source(reader,base,origin+Files.COPY,mark) if mark!="night" else {}
		if mark=="desk" and side.is_empty(): side=source(reader,base,origin+Files.COPY,"route")
		alternatives.append(side)
	if copy_bytes[0]!=null or copy_bytes[1]!=null:
		if reader.load_game(origin+Files.COPY):
			var saved=reader.data
			if same_case(saved,base) and saved.stage!="complete":
				continuation={"mark":"resume","path":origin+Files.COPY,"backup":reader.loaded_backup}
			blocked=saved.stage!="complete"
		else: blocked=true
	return original_bytes==Files.imprint(origin) and copy_bytes==Files.imprint(origin+Files.COPY)

func valid_pick(pick: Dictionary) -> bool:
	if pick.is_empty() or origin.is_empty(): return false
	return pick==continuation or pick in primary or pick in alternatives

func still_here(pick: Dictionary) -> bool:
	if not valid_pick(pick) or original_bytes!=Files.imprint(origin) or copy_bytes!=Files.imprint(origin+Files.COPY): return false
	if pick.mark=="resume" or pick.path.is_empty(): return true
	return FileAccess.file_exists(pick.path) and FileAccess.get_file_as_bytes(pick.path)==pick.bytes

func reopen(reader,pick: Dictionary,confirmed: bool) -> String:
	if not still_here(pick): return STALE
	var dest=origin+Files.COPY
	if not reader.load_game(origin) or reader.data.stage!="complete": return STALE
	var base=reader.data
	if pick.mark=="resume":
		if reader.load_game(dest) and same_case(reader.data,base) and reader.data.stage!="complete": return ""
		return STALE
	if blocked and not confirmed: return "这张复查纸还没用完。"
	var state=reader._decode(pick.bytes)
	if not matches(state,pick.mark): return STALE
	if pick.mark=="entry":
		var fallback=inherited(reader,base)
		if fallback.is_empty() or fallback.bytes!=pick.bytes: return STALE
	elif not same_case(state,base): return STALE
	var leaf=Leaf.new(dest,{},PackedByteArray())
	if not leaf.stage(dest+".tmp",pick.bytes): return FAILED
	if not still_here(pick): return STALE
	if copy_bytes[0]!=null: leaf.previous=copy_bytes[0]
	# Preserve a good backup when the outgoing primary is damaged.
	leaf.replace(not reader._decode(leaf.previous).is_empty())
	if not leaf.committed: return FAILED
	return "" if reader.load_game(dest) and not reader.loaded_backup else FAILED
