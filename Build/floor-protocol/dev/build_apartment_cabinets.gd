extends "res://dev/build_cabinet_cut_cache.gd"
func run():
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED
	var Cache=load("res://scripts/campaign/apartment_cabinet_cache.gd")
	Cache.recording=true; Cache.checked=true
	var game=TestGame.new(); root.add_child(game); await process_frame; await process_frame
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	game.campaign.model.save_path="user://qa-build-apartment-cabinets.json"
	await game.campaign_loading.begin(false)
	var count=Cache.cache.entries.size()
	var result=ResourceSaver.save(Cache.cache,Cache.PATH,ResourceSaver.FLAG_COMPRESS)
	print("APARTMENT_CABINETS_BUILT entries=",count," result=",result)
	var expected=preload("res://scripts/campaign/huaiyin_apartment.gd").OCCUPIED_UNITS.size()*3
	game.return_menu(); await process_frame
	await game.campaign_loading.drain_requests()
	game.free(); game=null
	Cache.cache=null; Cache.recording=false; Cache.checked=false
	call_deferred("finish",0 if result==OK and count==expected else 1)
func finish(code: int):
	# Leave the builder's stack and let deferred UI/sensor cleanup complete.
	for i in 10: await process_frame
	quit(code)
