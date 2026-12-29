extends SceneTree
## Exercise the real source shell even when a prepared street is available.
const Loader=preload("res://scripts/campaign/loading_screen.gd")

func _initialize(): call_deferred("run")

func run():
	var loader=Loader.new()
	root.add_child(loader)
	loader.preloading=true
	var path=loader.PACKAGE
	if "--prepared" in OS.get_cmdline_user_args():
		path="res://assets/prepared/startup_forward_plus.res"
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
	loader.queue_free()
	await process_frame
	quit(0 if ok else 1)
