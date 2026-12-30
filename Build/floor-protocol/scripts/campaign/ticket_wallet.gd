extends RefCounted
## A local ticket belongs to the player who saw the ending, not to the
## host's live model. No membership tokens, snapshots or gameplay effects.
const Files=preload("res://scripts/shift_archive.gd")
const Leaf=preload("res://scripts/campaign/save_leaf.gd")
const Close=preload("res://scripts/campaign/facility_closeout.gd")
const ORDER=["early","companion","south","erased","standin","off_duty"]

static func location(path: String) -> String:
	return Files.paths(path)[0]+".tickets"

static func trim(page: Dictionary) -> Dictionary:
	var id=page.get("finale","")
	if id not in ORDER: return {}
	var slip={"finale":id,"finale_title":Close.TITLES[id]}
	for key in ["subject","appearance","serial","keepsake"]:
		if page.get(key) is String: slip[key]=page[key].left(48)
	return slip

static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size()>16384: return {}
	var json=JSON.new()
	if json.parse(bytes.get_string_from_utf8())!=OK or not json.data is Dictionary: return {}
	var found={}
	for id in ORDER:
		var page=json.data.get(id)
		if page is Dictionary and page.get("finale")==id: found[id]=trim(page)
	return found

static func read(path: String) -> Dictionary:
	for name in [location(path),location(path)+".bak"]:
		if not FileAccess.file_exists(name): continue
		var found=decode(FileAccess.get_file_as_bytes(name))
		if not found.is_empty(): return found
	return {}

static func won(found: Dictionary) -> bool:
	for id in ["south","erased","standin","off_duty"]:
		if found.has(id): return true
	return false

static func store(path: String,page: Dictionary) -> bool:
	var slip=trim(page)
	if slip.is_empty(): return true
	if slip.finale not in ["early","companion"] and not page.get("awarded",false): return true
	var where=location(path)
	var before=Files.imprint(where)
	if before.is_empty(): return false
	var saved=read(path)
	if saved.has(slip.finale): return true
	saved[slip.finale]=slip
	var leaf=Leaf.new(where,{},PackedByteArray())
	var bytes=JSON.stringify(saved).to_utf8_buffer()
	if not leaf.stage(where+".tmp",bytes) or before!=Files.imprint(where): return false
	if before[0]!=null: leaf.previous=before[0]
	leaf.replace(not decode(leaf.previous).is_empty())
	return leaf.committed

# Pre-folio wins can still be filed from the closed-door receipt. Never
# infer a good departure from a rolling checkpoint or a partial train.
static func collect(game,records: Array) -> Dictionary:
	var path=game.campaign.model.save_path
	var wallet=read(path)
	for entry in records:
		if not entry.get("complete",false): continue
		var reader=game.campaign_loading.resume_reader()
		if not reader.load_game(entry.path) or reader.data.stage!="complete": continue
		var page=Close.present(reader.data)
		if page.awarded and not wallet.has(page.finale): wallet[page.finale]=trim(page)
	return wallet
