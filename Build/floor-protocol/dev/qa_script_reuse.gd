extends SceneTree
## Warm script types on the loader thread, then compile a second consumer
## on the main thread. Both owners must bind the same base, derived and
## static script resources, including after a forced disk refresh.
const ICON="res://assets/icon.svg"
const FILM="res://shaders/film.gdshader"
const Batch=preload("res://scripts/loading_scripts.gd")
const BASE="res://scripts/campaign/neighborhood_package.gd"
const PAGE="res://scripts/campaign/startup_scene_data.gd"
const CACHE="res://scripts/campaign/startup_scene_cache.gd"

class InvalidBatch extends Batch:
	func load_uncached(_path: String) -> Resource:
		# A failed parse yields a resource, but it isn't executable.
		return GDScript.new()

class MissingBatch extends Batch:
	func load_uncached(_path: String) -> Resource:
		return null

func _initialize():
	run.call_deferred()

func run():
	var batch=Batch.new()
	var scripts={}
	batch.media_refs[ICON]=load(ICON)
	var warmed=weakref(batch.media_refs[ICON])
	var began=Time.get_ticks_msec()
	if batch.start([PAGE,CACHE,BASE,ICON,FILM])!=OK:
		push_error("Could not start script worker"); quit(1); return
	while not batch.collect(scripts): await process_frame
	if not batch.fault.is_empty() or not scripts.has_all([BASE,PAGE,CACHE]):
		push_error("Could not load shared types: "+batch.fault); quit(1); return
	for path in scripts:
		if path==ICON or path==FILM: continue
		var script=scripts[path]
		if not script.can_instantiate() or script!=ResourceLoader.get_cached_ref(path):
			push_error("Wrong cached type: "+path); quit(1); return
	if not batch.media_refs.is_empty() or warmed.get_ref()!=scripts.get(ICON):
		push_error("Common script lost the warm texture or retained the hint list"); quit(1); return
	if not scripts.get(ICON) is Texture2D or not scripts.get(FILM) is Shader:
		push_error("Missing imported texture or shader"); quit(1); return
	var page=scripts[PAGE]
	if page.get_base_script()!=scripts[BASE]:
		push_error("Lost page inheritance during thread handoff"); quit(1); return
	var consumer=GDScript.new()
	consumer.source_code="""extends RefCounted
const Page=preload("res://scripts/campaign/startup_scene_data.gd")
const Package=preload("res://scripts/campaign/neighborhood_package.gd")
const Cache=preload("res://scripts/campaign/startup_scene_cache.gd")
const Icon=preload("res://assets/icon.svg")
const Film=preload("res://shaders/film.gdshader")
func make_page() -> Package:
	var result=Page.new()
	result.source_nodes=7
	result.pages.append("piece")
	return result
"""
	for pass_index in 2:
		if pass_index==1:
			page=ResourceLoader.load(PAGE,"GDScript",ResourceLoader.CACHE_MODE_IGNORE)
			if not page or not page.can_instantiate() or page.get_base_script()!=scripts[BASE]:
				push_error("Forced script refresh lost the inherited type"); quit(1); return
		if consumer.reload()!=OK or consumer.get_script_constant_map()["Cache"]!=scripts[CACHE]:
			push_error("Second script owner lost its shared dependency"); quit(1); return
		var constants=consumer.get_script_constant_map()
		if constants["Icon"]!=scripts[ICON] or constants["Film"]!=scripts[FILM]:
			push_error("Preload did not reuse imported assets"); quit(1); return
		var data=consumer.new().make_page()
		if data.get_script()!=page or data.source_nodes!=7 or data.pages!=PackedStringArray(["piece"]):
			push_error("Wrong typed page after preload"); quit(1); return
	var broken=InvalidBatch.new()
	var unusable="user://uncompiled-%s.gd"%OS.get_process_id()
	if broken.start([ICON,unusable,FILM])!=OK:
		push_error("Could not start type failure fixture"); quit(1); return
	var rejected={}
	while not broken.collect(rejected): await process_frame
	if not broken.script_failed or broken.fault!=unusable or broken.count()!=1 or not rejected.is_empty():
		push_error("Uncompiled type advanced the loader or released a partial batch"); quit(1); return
	# A missing registry cannot expose a partial common batch to queue_cast.
	# A missing speculative texture still leaves the warm prefix reusable.
	for extension in ["gd","gdc","png"]:
		var absent=MissingBatch.new()
		var path="user://absent-%s.%s"%[OS.get_process_id(),extension]
		if absent.start([ICON,path,FILM])!=OK:
			push_error("Could not start missing resource fixture"); quit(1); return
		var prefix={}
		while not absent.collect(prefix): await process_frame
		var missing_type=extension!="png"
		if absent.fault!=path or absent.count()!=1 or absent.script_failed!=missing_type or prefix.is_empty()!=missing_type:
			push_error("Wrong handoff after missing resource: "+path); quit(1); return
	var interrupted=Batch.new()
	interrupted.media_refs[ICON]=scripts[ICON]
	interrupted.set_paused(true)
	if interrupted.start([ICON])!=OK:
		push_error("Could not start paused reader"); quit(1); return
	interrupted.cancel()
	var partial={}
	while not interrupted.collect(partial): await process_frame
	if not interrupted.media_refs.is_empty() or not partial.is_empty():
		push_error("Cancelled reader kept the handoff or loaded another hint"); quit(1); return
	print("SCRIPT_REUSE passes=2 failures=0 elapsed_ms=",Time.get_ticks_msec()-began)
	quit(0)
