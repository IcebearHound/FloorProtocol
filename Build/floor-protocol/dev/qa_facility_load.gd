extends SceneTree
## A standalone worker load exposes dependencies masked by the menu's warm
## font cache. Run with --verbose and check stderr through ObjectDB cleanup.
const FLOOR="res://scenes/floor_07.tscn"

func _initialize():
	run.call_deferred()

func run():
	for i in 2:
		if ResourceLoader.has_cached(FLOOR) or ResourceLoader.load_threaded_request(FLOOR,"PackedScene")!=OK:
			push_error("Expected a fresh threaded facility load"); quit(1); return
		while ResourceLoader.load_threaded_get_status(FLOOR)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		var scene=ResourceLoader.load_threaded_get(FLOOR) as PackedScene
		if not scene or not scene.can_instantiate():
			push_error("Facility scene did not load"); quit(1); return
		scene=null
		await process_frame
		await process_frame
		if ResourceLoader.has_cached(FLOOR):
			push_error("Facility scene retained after release"); quit(1); return
		print("FACILITY_RELEASED ",i+1)
	quit()
