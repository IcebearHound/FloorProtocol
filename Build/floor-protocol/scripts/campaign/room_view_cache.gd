extends RefCounted
## An index of completed offscreen sweeps, never a replacement for the driver's
## own pipeline cache. Only reusable combinations go here, not a save or a pose.
const FILE="user://vulkan/floor-room-views.cache"
const VERSION=1
const LIMIT=8
const MAX_BYTES=65536
const VIEWS=8

var device=[]
var entries=[]
var started_with_pso=false

# FP12 uses the upstream Vulkan PipelineCacheHeader. Check only the short
# envelope here; the driver already checked the payload and hardware on open.
static func has_pso(path: String) -> bool:
	var file=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()<=48: return false
	if file.get_32()!=869: return false # 868 + VK_PIPELINE_CACHE_HEADER_VERSION_ONE
	var payload=file.get_32()
	return payload>0 and file.get_length()-payload in [45,48]

func open_device():
	if not device.is_empty() or Engine.is_editor_hint() or RenderingServer.get_current_rendering_driver_name()!="vulkan": return
	if not ProjectSettings.get_setting("rendering/rendering_device/pipeline_cache/enable",true): return
	var rd=RenderingServer.get_rendering_device()
	if not rd: return
	var uuid=rd.get_device_pipeline_cache_uuid()
	if uuid.is_empty(): return
	var gpu=rd.get_device_name()
	var method=RenderingServer.get_current_rendering_method()
	var engine=Engine.get_version_info()
	device=[engine["string"],engine["hash"],method,"vulkan",rd.get_device_vendor_name(),gpu,uuid]
	# Sample before the first street starts creating new pipelines. Never
	# treat a new file written during this load as evidence from last run.
	var name=gpu.validate_filename().replace(" ","_").to_lower()
	started_with_pso=has_pso("user://vulkan/pipelines.%s.%s.cache"%[method,name])
	entries=read_entries(FILE)

static func read_entries(path: String) -> Array:
	var file=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>MAX_BYTES: return []
	var json=JSON.new()
	if json.parse(file.get_as_text())!=OK or not json.data is Dictionary: return []
	var rows=json.data.get("profiles")
	if json.data.get("version")!=VERSION or not rows is Array or rows.size()>LIMIT: return []
	for row in rows:
		if not row is Dictionary or row.size()!=2 or not row.get("key") is String: return []
		if row.key.is_empty() or row.key.length()>4096: return []
		var count=row.get("through")
		if not (count is int or count is float) or count<2 or count>8 or count!=int(count) or int(count)%2!=0: return []
		row.through=int(count)
	return rows

func signature(revision: String,settings: Array) -> String:
	if device.is_empty() or revision.is_empty() or settings.is_empty(): return ""
	return JSON.stringify([device,revision,settings,VIEWS],"",true)

func required_views(key: String) -> int:
	if started_with_pso and not key.is_empty():
		for row in entries:
			if row.key==key: return int(row.through)
	return 0

# Check the counters after *each* full view, not just at the end of a
# sweep. Optional and exact specializations share one engine counter.
# Keep the last busy pair, and require two quiet draws after any new work.
class Sweep:
	var required=0
	var through=2
	var last_busy=0
	var previous=[]
	func begin(minimum: int,counters: Array,pending: int):
		required=minimum if pending==0 else 0
		previous=counters
	func observe(drawn: int,counters: Array,pending: int) -> bool:
		if pending!=0 or counters!=previous:
			last_busy=drawn
			through=drawn+drawn%2
		# A new mesh, material, or draw pipeline invalidates the shortcut.
		if pending!=0 or counters.slice(0,3)!=previous.slice(0,3): required=0
		previous=counters
		return required>0 and drawn>=required and drawn%2==0 and drawn>=last_busy+2

func commit(key: String,through: int,path: String=FILE) -> bool:
	if key.is_empty() or key.length()>4096 or through not in [2,4,6,8]: return false
	var next=[]
	for row in entries:
		if row.key!=key: next.append(row)
		elif row.through==through: return true
	if next.size()>=LIMIT: next.pop_front()
	next.append({"key":key,"through":through})
	var data=JSON.stringify({"version":VERSION,"profiles":next})
	if data.to_utf8_buffer().size()>MAX_BYTES: return false
	var temporary=path+".%d.tmp"%OS.get_process_id()
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if not file: return false
	var written=file.store_string(data)
	file.close()
	if not written or DirAccess.rename_absolute(temporary,path)!=OK:
		DirAccess.remove_absolute(temporary)
		return false
	entries=next
	return true
