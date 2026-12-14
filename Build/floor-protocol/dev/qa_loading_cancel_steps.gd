extends SceneTree
class TestGame extends "res://scripts/game.gd":
	func _load_settings(path: String="user://qa-loading-cancel.cfg"): super._load_settings(path)
	func save_settings(path: String="user://qa-loading-cancel.cfg"): super.save_settings(path)
const PLATFORM="res://scenes/metro_platform.tscn"
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label})
	if not ok: failures.append(label); push_error(label)
func reached(game,phase: String) -> bool:
	var loading=game.campaign_loading
	if phase=="imports":
		return not loading.runtime_ready and not loading.pending_requests.is_empty()
	if not is_instance_valid(loading.prepared_map): return false
	var progress=loading.progress.value
	match phase:
		"pieces": return not loading.static_ready and progress>40 and progress<75
		"cabinets": return progress>=79 and progress<82 and not loading.static_ready
		"render": return progress>=82 and progress<86 and not loading.prepared_map.get_meta("prepared_runtime_render",false)
		"platform": return loading.static_ready and loading.pending_requests.has(PLATFORM)
		"quality":
			var work=game.render_quality_ticket
			return work!=null and not work.done and work.report.get("work_started",false) and loading.prepared_map.has_meta("quality_job")
		"thermal":
			var camera=game.campaign.handbook.phone.camera_app
			return is_instance_valid(camera) and camera.thermal_scene.prepared and not camera.thermal_scene.entries.is_empty() and loading.prepared_path.is_empty()
	return false

func run():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	root.unfocusable=true; root.position=Vector2i(-12000,-12000)
	var game=TestGame.new(); root.add_child(game)
	await process_frame; await process_frame
	game.campaign.model.save_path="user://qa-loading-cancel.json"
	var loading=game.campaign_loading; Engine.max_fps=60
	var prepared="--prepared" in OS.get_cmdline_user_args()
	# Prepared maps already contain the cabinets and render batches. Interrupt
	# their real replacement: scene pages and a partially bound thermal world.
	var phases=["imports","pieces"]
	while not phases.is_empty():
		var phase=phases.pop_front()
		loading.begin(false)
		var ticket=loading.generation
		var deadline=Time.get_ticks_msec()+180000
		while (loading.busy or loading.preloading or loading.foreground_claimed) and Time.get_ticks_msec()<deadline and not reached(game,phase):
			await process_frame
		check(loading.foreground_claimed and loading.generation==ticket and reached(game,phase),"reached incremental "+phase)
		var partial=loading.prepared_map
		if phase=="pieces" and is_instance_valid(partial):
			if prepared:
				check(not loading.startup_package_path.is_empty(),"prepared route used the paged street")
			elif loading.startup_package_path.is_empty():
				phases.append_array(["cabinets","render"])
			else:
				prepared=DisplayServer.get_name()!="headless" and not preload("res://scripts/campaign/startup_scene_cache.gd").skip_thermal and ResourceLoader.exists(preload("res://scripts/campaign/thermal_preparation.gd").path())
			if prepared:
				phases.append("thermal")
				if not game.facility_ready and not loading.resources.has(PLATFORM) and not ResourceLoader.has_cached(PLATFORM):
					phases.append("platform")
				if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless":
					phases.append("quality")
		var work=game.render_quality_ticket if phase=="quality" else null
		game.return_menu()
		await loading.drain_requests()
		check(preload("res://scripts/campaign/startup_scene_cache.gd").task<0,"validation worker retired: "+phase)
		for i in 4: await process_frame
		if phase=="platform":
			check(loading.resources.get(PLATFORM) is PackedScene,"retired platform request collected for restart")
		if phase=="quality":
			check(work!=null and work.done and work.report.status=="owner_exit" and work.report.retained_nodes==0 and work.report.retained_materials==0,"quality work releases staged nodes and materials on map exit")
		check(loading.generation!=ticket and not loading.preloading and not loading.foreground_claimed and not loading.busy and loading.pending_requests.is_empty(),"old ticket and reads retired: "+phase)
		check(not is_instance_valid(partial) and not is_instance_valid(loading.prepared_map) and not is_instance_valid(loading.staging_view) and not game.campaign.active,"cancel discards partial map: "+phase)
		check(Engine.max_fps==60 and not root.disable_3d and not game.ui_block and not loading.visible and game.phase=="menu","cancel restores presentation: "+phase)
		var camera=game.campaign.handbook.phone.camera_app
		check(not is_instance_valid(camera) or (camera.sensors.is_empty() and camera.thermal_scene.entries.is_empty()),"no retired thermal proxies: "+phase)
		if not failures.is_empty(): break
	if failures.is_empty():
		await loading.begin(false)
		check(game.campaign.active and not loading.busy and not game.ui_block,"restart completes after mid-assembly cancellations")
		if is_instance_valid(game.campaign.map):
			check(game.campaign.map.get_meta("prepared_runtime_render",false),"completed map has prepared rendering")
			var residents=game.campaign.map.get_children().filter(func(n):return n.has_meta("resident_index"))
			check(residents.size()==6 and not game.campaign.map.has_meta("prepared_residents"),"residents activate exactly once")
		if prepared:
			var sensor=game.campaign.handbook.phone.camera_app
			check(is_instance_valid(sensor) and sensor.thermal_scene.prepared and sensor.source_roots[0]==game.campaign.map,"complete thermal map bound to the replacement map")
			if is_instance_valid(sensor):
				# The HUD equips an item at hand-off. Observe the live sensor
				# across that boundary, including any newly attached actor meshes.
				var heat=sensor.thermal_scene
				print("CANCEL_HANDOFF pending=",heat.pending.size()," selected=",heat.selected_registry_count," registered=",heat.counters.registered," baked=",heat.counters.baked)
				if not heat.pending.is_empty():
					var node=heat.pending.back().get_ref()
					if is_instance_valid(node): print("CANCEL_ATTACHMENT ",node.get_path())
				await process_frame
				await RenderingServer.frame_post_draw
				print("CANCEL_FIRST_FRAME ready=",heat.is_ready()," pending=",heat.pending.size()," counters=",heat.counters)
				check(heat.is_ready() and heat.counters.baked>0 and heat.counters.map_walks==0 and heat.counters.baked_rebuilds==0,"first rendered frame has ready sensors without rescanning the replacement map")
		check(Engine.max_fps==60 and not root.disable_3d,"completion restores presentation")
	FileAccess.open(out.path_join("cancel.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("CANCEL_STEPS checks=",checks.size()," failures=",failures.size())
	game.return_menu()
	if failures.is_empty():
		game.request_quit()
	else:
		await loading.drain_requests()
		game.queue_free()
		await process_frame
		quit(1)
