extends RefCounted
## Three physical books per campaign namespace. The original path stays
## book 01; the game, achievement photos and hosts still use one live model.
enum Mode { CHOOSE, NEW_ONLY, READ_ONLY }

const LATE={"intake":"抵达接待处","safe_night":"接待处 · 夜里","morning":"第二天清晨","facility":"进入设施","complete":"末班车 · 交班"}

const COPY=".review"

static func original(path: String) -> String:
	return path.trim_suffix(COPY)

static func paths(current: String) -> Array:
	var stem=original(current).get_basename()
	for suffix in ["-case02","-case03"]:
		if stem.ends_with(suffix): stem=stem.trim_suffix(suffix); break
	return [stem+".json",stem+"-case02.json",stem+"-case03.json"]

static func scan(game) -> Array:
	return read_books(game.campaign_loading.resume_reader())

# A fresh, unbound campaign reader owns all three volumes. Do not touch a
# Node here: the first scan runs on the script reader, before chapter setup.
static func read_books(reader) -> Array:
	var list=[]
	for path in paths(reader.save_path):
		var main=FileAccess.file_exists(path)
		var backup=FileAccess.file_exists(path+".bak")
		var entry={"path":path,"slot":list.size()+1,"used":main or backup,"ready":false,"complete":false,"backup":false,"when":0,"chapter":"","beat":"","day":0}
		list.append(entry)
		if not entry.used: continue
		if not reader.load_game(path): continue
		entry.ready=true
		entry.backup=reader.loaded_backup
		entry.when=FileAccess.get_modified_time(path+".bak" if entry.backup else path)
		var data=reader.data
		entry.stage=data.stage
		entry.complete=data.stage=="complete"
		# The radio contact print spans midnight, but the book's
		# calendar must still agree with the live watch on day six.
		entry.day=clampi(int(data.day),1,5)
		if data.stage=="home":
			entry.chapter="第 %d 天"%int(data.day)
			entry.beat=reader.FiveDay.field_title(data) if reader.FiveDay.active(data) else "槐荫里"
		else:
			entry.chapter="设施" if data.stage=="facility" else "已交班" if data.stage=="complete" else "SAFE-07"
			entry.beat=LATE.get(data.stage,"接待处")
			entry.day=6
	return list

static func latest(list: Array,current: String) -> Dictionary:
	var chosen={}
	for entry in list:
		if not entry.ready: continue
		if chosen.is_empty() or entry.when>chosen.when or (entry.when==chosen.when and entry.path==original(current)):
			chosen=entry
	return chosen

static func imprint(path: String) -> Array:
	# Kept only while the tray is open. A second instance might save after
	# the user selected a blank book or leave a different backup in its slot.
	var proof=[]
	for file in [path,path+".bak"]:
		if not FileAccess.file_exists(file):
			proof.append(null)
			continue
		var bytes=FileAccess.get_file_as_bytes(file)
		if bytes.is_empty() and FileAccess.get_open_error()!=OK: return []
		proof.append(bytes)
	return proof
