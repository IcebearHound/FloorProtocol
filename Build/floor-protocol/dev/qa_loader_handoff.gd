extends SceneTree
## The loader warms phone artwork while reading the floor. Exercise the cache
## hit and the registration path together, without entering a player's save.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const STAGES=["res://scenes/floor_07.tscn","res://scenes/metro_platform.tscn"]
var changes:=0
var reads:=0

func _initialize():
	run.call_deferred()

func changed():
	changes+=1

func read_stage(path: String) -> bool:
	var error=ResourceLoader.load_threaded_request(path,"PackedScene",false)
	if error!=OK: return false
	var start=Time.get_ticks_msec()
	var first=reads
	while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		# Even a cache hit used to wait forever behind the worker's set_path.
		for key in Catalog.STORY_ICONS:
			var icon=load("res://assets/phone/icons/five_"+key+".res")
			if not icon is Texture2D or icon!=Catalog.icon(key): return false
			reads+=1
		if Time.get_ticks_msec()-start>30000: return false
		if (reads-first)%(Catalog.STORY_ICONS.size()*12)==0: await process_frame
	if ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_LOADED: return false
	var scene=ResourceLoader.load_threaded_get(path)
	if not scene is PackedScene or scene.get_state().get_node_count()==0: return false
	if scene!=ResourceLoader.get_cached_ref(path) or scene!=load(path): return false
	var before=changes
	scene.changed.connect(changed,CONNECT_ONE_SHOT)
	scene.emit_changed()
	print("LOADER_PAIR ",path," icon_reads=",reads-first," nodes=",scene.get_state().get_node_count())
	return changes==before+1

func media_scripts_ready() -> bool:
	var runtime=preload("res://scripts/campaign/startup_runtime.gd")
	var attached={}
	for record in preload("res://scripts/campaign/five_day_assets.gd").DEFINITIONS.values():
		var path=str(record.get("scene",""))
		if not path.ends_with(".tscn"): continue
		for dep in ResourceLoader.get_dependencies(path):
			var script=dep.split("::")[-1]
			if script.ends_with(".gd"): attached[script]=true
	for script in attached:
		if script not in runtime.ENTRY: return false
	for script in runtime.MEDIA_TYPES:
		if not attached.has(script) or not load(script) is GDScript: return false
	return true

func run():
	# Mirror the same main-thread parse boundary as prepare_runtime.
	# Neither PackedScene can be pinned by this setup: we need real reads.
	var units=[]
	for path in preload("res://scripts/campaign/startup_runtime.gd").FACILITY_TYPES:
		var unit=load(path)
		if not (unit is Script or unit is Shader):
			push_error("Missing room type: "+path); quit(1); return
		units.append(unit)
	for stage in STAGES:
		if ResourceLoader.has_cached(stage):
			push_error("Expected a cold scene before the first handoff: "+stage); quit(1); return
	for pass_index in 4:
		for path in STAGES:
			if not await read_stage(path):
				push_error("Resource handoff failed: "+path)
				quit(1); return
			await process_frame
	if reads<Catalog.STORY_ICONS.size() or changes!=8:
		push_error("No concurrent icon reads, or a changed signal was lost")
		quit(1); return
	if OS.has_feature("editor") and not media_scripts_ready():
		push_error("Keep the scripts attached to the authored media batch in the entry compiler")
		quit(1); return
	print("LOADER_HANDOFF stages=",changes," reads=",reads," failures=0")
	quit(0)
