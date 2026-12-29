extends SceneTree
const Thermal=preload("res://scripts/campaign/thermal_preparation.gd")
const Offline=preload("res://scripts/campaign/offline_preparation.gd")
const Startup=preload("res://scripts/campaign/startup_scene_cache.gd")
const Product=preload("res://scripts/campaign/thermal_preparation_data.gd")
const Contract=preload("res://dev/thermal_preparation_contract.gd")
const OfflineLoader=preload("res://dev/thermal_preparation_loader.gd")
const Output=preload("res://dev/prepared_output_transaction.gd")
class TestGame extends "res://scripts/game.gd":
	func _load_settings(path: String="user://qa-thermal-build.cfg"): super._load_settings(path)
	func save_settings(path: String="user://qa-thermal-build.cfg"): super.save_settings(path)
func _initialize(): call_deferred("run")
func run():
	if DisplayServer.get_name()=="headless" or not OS.has_feature("editor"): push_error("Thermal preparation requires the source project and a real renderer"); quit(1); return
	var destinations=Contract.maps()
	if destinations.is_empty(): push_error("Loader and thermal baker do not name the same existing maps"); quit(1); return
	var trial_id=str(int(Time.get_unix_time_from_system()))+"-"+str(OS.get_process_id())
	var plan=Output.plan(Thermal.path(),OS.get_cmdline_user_args(),trial_id)
	if not plan.error.is_empty(): push_error(plan.error); quit(1); return
	var path_error=Output.reserve(plan)
	if not path_error.is_empty(): push_error(path_error); quit(1); return
	root.unfocusable=true; root.position=Vector2i(-32000,-32000); root.mode=Window.MODE_WINDOWED
	# Minimized windows do not always draw a frame automatically. Handset
	# warmup awaits frame_post_draw, so pump rendering during offline baking.
	process_frame.connect(func(): RenderingServer.force_draw(false))
	var game=TestGame.new()
	game.campaign_loading.free()
	game.campaign_loading=OfflineLoader.new()
	# Suppress prefetch of the previous product in the unchanged base loader.
	Thermal.recording=true
	root.add_child(game)
	var ready_deadline=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<ready_deadline: await process_frame
	var ok=false
	if game.boot_ready:
		game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
		game.campaign.model.save_path="user://qa-thermal-build.json"
		ok=await build_output(game,destinations,plan)
	else: push_error("Waited for original game boot without becoming ready")
	var loading=game.campaign_loading; loading.sensor_preparation=Callable()
	game.return_menu()
	await loading.drain_requests()
	for frame in 2: await process_frame
	game.queue_free(); game=null; loading=null
	Thermal.recording=false; Thermal.data=null; Offline.data=null
	load("res://scripts/prepared_interactions.gd").data=null
	# Leave run() before shutdown so its resource references are also released.
	call_deferred("finish",0 if ok else 1)

func reject(message: String) -> bool:
	push_error(message)
	return false

func prepare_maps(loading,destinations: Array,sensors: Callable) -> bool:
	loading.sensor_preparation=sensors
	for scene_path in destinations:
		loading.generation+=1; loading.busy=true; loading.show(); loading.pause_background()
		var prepared=await loading.prepare_resources(scene_path,loading.generation)
		loading.finish(false)
		await process_frame
		if not prepared: return reject("Thermal map preparation failed: "+scene_path)
	return true

func record_map(map: Node3D,scene_path: String,_ticket: int,loading,output: Resource) -> bool:
	if scene_path==Thermal.MAPS[0] and loading.startup_package_path!=Startup.path():
		return reject("The renderer's current residential startup pages must be prepared first")
	OfflineLoader.with_bake_target(output,Thermal.bake.bind(map,scene_path))
	var error=Contract.inspect_entry(output.maps.get(scene_path,{}))
	if not error.is_empty(): return reject(scene_path+": "+error)
	return true

func verify_map(map: Node3D,scene_path: String,ticket: int,loading,output: Resource) -> bool:
	var entry=output.maps[scene_path]
	var error=Contract.occluder_error(map,entry)
	if not error.is_empty(): return reject(scene_path+": "+error)
	var c=loading.game.campaign; var camera=c.handbook.phone.prepare_camera(c)
	var bound=await camera.load_prepared(map,entry,loading,ticket)
	if not bound: return reject("Reloaded heat proxies do not bind to "+scene_path)
	error=Contract.binding_error(camera.thermal_scene,entry)
	if not error.is_empty(): return reject(scene_path+": "+error)
	print("THERMAL_MAP_REBOUND ",scene_path," objects=",entry.count)
	camera.discard_prepared(map)
	return true

func build_output(game,destinations: Array,plan: Dictionary) -> bool:
	var pending: String=plan.pending
	var output=Product.new(); var loading=game.campaign_loading
	var renderer=RenderingServer.get_current_rendering_method()
	var inputs=Offline.inventory("res://",{})
	output.renderer=renderer; output.version=Thermal.VERSION; output.inputs=inputs
	if not await prepare_maps(loading,destinations,record_map.bind(loading,output)): return false
	var error=Contract.inspect(output,renderer,inputs)
	if not error.is_empty(): return reject(error)
	if ResourceSaver.save(output,pending,ResourceSaver.FLAG_COMPRESS)!=OK: return reject("Cannot write candidate: "+pending)
	var restored=ResourceLoader.load(pending,"",ResourceLoader.CACHE_MODE_IGNORE)
	error=Contract.inspect(restored,renderer,inputs)
	if not error.is_empty(): return reject("Candidate reload: "+error)
	if not Contract.same_serialized_rows(output,restored): return reject("Candidate changed serialized thermal row values")
	if not await prepare_maps(loading,destinations,verify_map.bind(loading,restored)): return false
	if Offline.inventory("res://",{})!=inputs: return reject("Thermal inputs changed during staging; keeping the previous asset")
	error=Output.promote(plan)
	if not error.is_empty(): return reject(error)
	print("THERMAL_PREPARATION_BUILT renderer=",renderer," maps=",destinations.size()," result=0 strict_binding=true")
	return true
func finish(code: int):
	for frame in 10: await process_frame
	quit(code)
