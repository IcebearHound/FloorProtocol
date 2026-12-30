extends SceneTree
## Only the packaged player has real, independent entry cursors. Read text,
## binary and compressed resources across implicit releases and explicit closes.
const FILES=["res://scripts/startup.gd.remap","res://project.binary","res://assets/prepared/interactions.res","res://assets/prepared/portraits.res"]
const LANES=6
const ROUNDS=48

func _initialize(): run.call_deferred()

static func read_lane(lane: int,expected: Array) -> bool:
	for i in ROUNDS:
		var a=(lane+i)%FILES.size()
		var b=(a+1)%FILES.size()
		var left=FileAccess.open(FILES[a],FileAccess.READ)
		var right=FileAccess.open(FILES[b],FileAccess.READ)
		if not left or not right or left.big_endian or right.big_endian: return false
		if left.get_position()!=0 or left.get_length()!=expected[a].size(): return false
		var pos=(i*31+lane*13)%(expected[a].size()-8)
		left.seek(pos)
		right.big_endian=true
		right.seek_end(-7)
		if right.get_buffer(8)!=expected[b].slice(-7) or not right.eof_reached(): return false
		if left.get_position()!=pos or left.get_buffer(8)!=expected[a].slice(pos,pos+8): return false
		if i%2==0:
			right.close()
			if right.is_open(): return false
		left.seek(left.get_length()+1)
		if not left.eof_reached(): return false
		left.seek(0)
		if left.eof_reached() or left.get_buffer(5)!=expected[a].slice(0,5): return false
	return true

func exercise() -> bool:
	if not OS.has_feature("template_release") or not ProjectSettings.get_setting("application/run/reuse_main_pack_readers",false): return false
	var expected=[]
	for path in FILES:
		var bytes=FileAccess.get_file_as_bytes(path)
		if bytes.size()<16: return false
		expected.append(bytes)
	var jobs=[]
	var ok=true
	for lane in LANES:
		var worker=Thread.new()
		if worker.start(read_lane.bind(lane,expected))!=OK:
			ok=false; break
		jobs.append(worker)
	for worker in jobs:
		if worker.wait_to_finish()!=true: ok=false
	if not ok: return false
	# Exceed the idle limit, then mount a second pack while one cursor
	# is still live. It must finish the original entry, not the replacement.
	var active=[]
	for i in 17:
		var file=FileAccess.open(FILES[0],FileAccess.READ)
		if not file or file.get_buffer(3)!=expected[0].slice(0,3): return false
		active.append(file)
	var original=active.pop_back()
	for file in active: file.close()
	var extra="user://readers.pck"
	var pack=PCKPacker.new()
	if pack.pck_start(extra)!=OK or pack.add_file_from_buffer(FILES[0],expected[1])!=OK or pack.flush()!=OK: return false
	if not ProjectSettings.load_resource_pack(extra,true): return false
	if original.get_buffer(original.get_length()-3)!=expected[0].slice(3): return false
	original.close()
	return FileAccess.get_file_as_bytes(FILES[0])==expected[1] and FileAccess.get_file_as_bytes(FILES[2])==expected[2]

func run():
	if not exercise():
		push_error("Nested, concurrent or remounted PCK reader mismatch"); quit(1); return
	print("PACK_READERS pairs=",LANES*ROUNDS," remounted=true")
	quit()
