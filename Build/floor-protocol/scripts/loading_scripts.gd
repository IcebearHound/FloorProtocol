extends RefCounted
## One script graph at a time. In the pinned engine, loading GDScript on a
## reusable pool thread can retain script handles until engine teardown. A
## short-lived Thread releases its thread-local state before we claim the
## results. Never instantiate a scene or access a live Node on this thread.
var thread=Thread.new()
var lock=Mutex.new()
var cancelled=false
var completed=0
var fault=""

func start(paths: Array,profile: bool=false) -> Error:
	return thread.start(read.bind(paths,profile))

func cancel():
	lock.lock()
	cancelled=true
	lock.unlock()

func count() -> int:
	lock.lock()
	var done=completed
	lock.unlock()
	return done

func read(paths: Array,profile: bool) -> Dictionary:
	var loaded={}
	for path in paths:
		lock.lock()
		var stop=cancelled
		lock.unlock()
		if stop: break
		var at=Time.get_ticks_usec()
		var resource=ResourceLoader.get_cached_ref(path)
		if not resource: resource=ResourceLoader.load(path)
		if not resource:
			fault=path
			break
		loaded[path]=resource
		if profile: print("SCRIPT_RESOURCE ",path," ",(Time.get_ticks_usec()-at)/1000.0," ms")
		lock.lock()
		completed+=1
		lock.unlock()
	return loaded

# Called only from the main thread. Never block a draw on an unfinished IO.
func collect(resources: Dictionary) -> bool:
	if thread.is_alive(): return false
	if thread.is_started(): resources.merge(thread.wait_to_finish())
	return true
