extends SceneTree
class TestGame extends "res://scripts/game.gd":
	func _load_settings(path: String="user://qa-build-cuts.cfg"): super._load_settings(path)
	func save_settings(path: String="user://qa-build-cuts.cfg"): super.save_settings(path)
func _initialize(): call_deferred("run")
func run():
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED
	var Cut=load("res://scripts/campaign/vent_geometry_cut.gd")
	Cut.record_cache=true; Cut.cache_checked=true
	if ResourceLoader.exists(Cut.CACHE_PATH): Cut.cache=load(Cut.CACHE_PATH).duplicate()
	var game=TestGame.new(); root.add_child(game); await process_frame; await process_frame
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	game.campaign.model.save_path="user://qa-build-cuts.json"
	await game.campaign_loading.begin(false)
	var count=Cut.cache.entries.size()
	var result=ResourceSaver.save(Cut.cache,Cut.CACHE_PATH,ResourceSaver.FLAG_COMPRESS)
	print("CUT_CACHE_BUILT entries=",count," result=",result)
	game.return_menu(); await process_frame
	await game.campaign_loading.drain_requests()
	game.queue_free(); await create_timer(.5).timeout
	quit(0 if result==OK and count>0 else 1)
