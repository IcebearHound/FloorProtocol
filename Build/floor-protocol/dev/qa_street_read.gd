extends SceneTree
## Exercise the real source shell even when a prepared street is available.
const Loader=preload("res://scripts/campaign/loading_screen.gd")

func _initialize(): call_deferred("run")

func cast_batch(loader) -> bool:
	var pair=["res://assets/ui/registry/landing13.png","res://assets/food/Hearty_Stew_Bowl.png"]
	loader.startup_media=pair.duplicate()
	for attempt in 2:
		var imports=pair+[loader.PLATFORM]+pair
		if loader.request_imports(imports,"")!=OK: return false
		var batch=loader.pending_requests.get(pair[0])
		var follows=batch is Loader.ScriptBatch and batch.is_media_batch and imports==[loader.PLATFORM]+pair
		if not follows:
			await loader.drain_requests()
			return false
		if attempt==0:
			batch.set_paused(true)
			loader.retire_requests()
		await loader.drain_requests()
		if batch.thread.is_started() or not loader.pending_requests.is_empty() or batch.cancelled!=(attempt==0): return false
	return loader.resources.has_all(pair) and not loader.resources.has(loader.PLATFORM)

func run():
	var loader=Loader.new()
	root.add_child(loader)
	loader.preloading=true
	var path=loader.PACKAGE
	if "--prepared" in OS.get_cmdline_user_args():
		path=loader.Cache.path()
		loader.startup_package_path=path
	var paths=[path]
	if loader.request_resources(paths,0)!=OK or not loader.pending_requests.get(path) is Loader.StreetRead:
		quit(1); return
	var first=loader.pending_requests[path]
	while first.count()<8 and first.thread.is_alive(): await process_frame
	first.set_paused(true)
	var reached=first.count()
	for frame in 5: await process_frame
	var paused=first.thread.is_alive() and first.count()<=reached+1
	first.cancel()
	await loader.drain_requests()
	if not paused or first.thread.is_started() or not loader.pending_requests.is_empty() or loader.resources.has(path):
		push_error("Cancelled street reader was not retired"); quit(1); return
	print("STREET_CANCELLED files=",first.count())
	if loader.request_resources(paths,0)!=OK: quit(1); return
	var next=loader.pending_requests[path]
	next.set_paused(true)
	await process_frame
	next.set_paused(false)
	await loader.drain_requests()
	var shell=loader.resources.get(path)
	var ok=shell!=null and shell==ResourceLoader.get_cached_ref(path) and loader.pending_requests.is_empty()
	print("STREET_RESTART ",ok)
	var media=await cast_batch(loader)
	print("STREET_IMPORTS ",media)
	ok=ok and media
	loader.queue_free()
	await process_frame
	quit(0 if ok else 1)
