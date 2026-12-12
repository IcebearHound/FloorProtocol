extends Node
## Own outstanding requests after a textbox closes; always consume each result.
var waiting={}
var cached={}
var cache_order=[]
const CACHE_LIMIT=32

func request(path: String,owner: Node,ticket: int) -> bool:
	if cached.has(path): owner.loaded(cached[path],ticket); return true
	if not waiting.has(path):
		if ResourceLoader.has_cached(path):
			var stream=ResourceLoader.load(path); remember(path,stream); owner.loaded(stream,ticket); return true
		if ResourceLoader.load_threaded_request(path,"AudioStreamWAV")!=OK: return false
		waiting[path]=[]
	waiting[path].append({"owner":weakref(owner),"ticket":ticket})
	return true

func remember(path: String,stream):
	if not stream is AudioStream: return
	if not cached.has(path): cache_order.append(path)
	cached[path]=stream
	while cache_order.size()>CACHE_LIMIT: cached.erase(cache_order.pop_front())

func _process(_delta):
	for path in waiting.keys():
		var status=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var stream=ResourceLoader.load_threaded_get(path) if status==ResourceLoader.THREAD_LOAD_LOADED else null
		remember(path,stream)
		var subscribers=waiting[path]; waiting.erase(path)
		for subscriber in subscribers:
			var owner=subscriber.owner.get_ref()
			if is_instance_valid(owner): owner.loaded(stream,subscriber.ticket)
