extends RefCounted
## One script graph at a time. In the pinned engine, loading GDScript on a
## reusable pool thread can retain script handles until engine teardown. A
## short-lived Thread releases its thread-local state before we claim the
## results. Never instantiate a scene or access a live Node on this thread.
const Caches=preload("res://scripts/resource_cache_lifecycle.gd")
var thread=Thread.new()
var lock=Mutex.new()
var resume_read=Semaphore.new()
var paused=false
var cancelled=false
var completed=0
var total=0
var fault=""
var has_scripts=false
var script_failed=false
var is_media_batch=false
var read_ahead=false
# Main-thread ownership only. The launcher card can retire before the
# common scripts preload the last items read ahead for them.
var media_refs: Dictionary

func start(paths: Array,profile: bool=false) -> Error:
	return thread.start(read.bind(paths,profile))

func cancel():
	lock.lock()
	cancelled=true
	if paused:
		paused=false
		resume_read.post()
	lock.unlock()

func set_paused(value: bool):
	lock.lock()
	if not cancelled and paused!=value:
		paused=value
		if not paused: resume_read.post()
	lock.unlock()

func count() -> int:
	lock.lock()
	var done=completed
	lock.unlock()
	return done

func progress() -> float:
	lock.lock()
	var fraction=float(completed)/maxi(1,total)
	lock.unlock()
	return fraction

func load_uncached(path: String) -> Resource:
	return ResourceLoader.load(path)

func read(paths: Array,profile: bool) -> Dictionary:
	var loaded={}
	lock.lock()
	# A reader can discover a second set of files from the first batch.
	total=completed+paths.size()
	lock.unlock()
	for path in paths:
		lock.lock()
		# Never block the main thread or hold a resource lock while paused.
		while paused and not cancelled:
			lock.unlock()
			resume_read.wait()
			lock.lock()
		var stop=cancelled
		lock.unlock()
		if stop: break
		var at=Time.get_ticks_usec()
		var resource=ResourceLoader.get_cached_ref(path)
		# A local source edit can retire a hint between preparation and
		# launch. Only the script that uses the asset requires it to exist.
		if read_ahead and not resource and not ResourceLoader.exists(path): continue
		if not resource: resource=load_uncached(path)
		if not resource:
			fault=path
			# A missing common type is just as fatal as an uncompiled one.
			# queue_cast loads the asset registry before the next script pass.
			script_failed=str(path).get_extension().to_lower() in ["gd","gdc"]
			break
		# A parse failure can still return a non-null, cached GDScript.
		if resource is GDScript:
			has_scripts=true
			if not resource.can_instantiate() and not resource.is_abstract():
				fault=path; script_failed=true
				break
		loaded[path]=resource
		if profile:
			var elapsed=(Time.get_ticks_usec()-at)/1000.0
			if is_media_batch: print("LOAD_SPAN preload ",path,"/reading ",elapsed," ms")
			else: print("SCRIPT_RESOURCE ",path," ",elapsed," ms")
		lock.lock()
		completed+=1
		lock.unlock()
	return loaded

# Called only from the main thread. Never block a draw on an unfinished IO.
func collect(resources: Dictionary) -> bool:
	if thread.is_alive(): return false
	if thread.is_started():
		var result=thread.wait_to_finish()
		# A compiled parent can survive a failed preload without running its
		# static initializers. Check those only after the script worker joins.
		if has_scripts and not cancelled and fault.is_empty():
			fault=Caches.unready_path()
			script_failed=not fault.is_empty()
		if not script_failed: resources.merge(result)
		if not media_refs.is_empty(): media_refs={}
	return true
