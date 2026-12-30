class_name FloorThermalReopenProbe
extends SceneTree
## Fresh-process receipt: the normal loader must consume the promoted stage
## artifact without the offline worker or the editor's stale-cache fallback.
const Thermal=preload("res://scripts/campaign/thermal_preparation.gd")
const Startup=preload("res://scripts/campaign/startup_scene_cache.gd")
const Offline=preload("res://scripts/campaign/offline_preparation.gd")
const Contract=preload("res://dev/thermal_preparation_contract.gd")
class TestGame extends "res://scripts/game.gd":
	func _load_settings(_path: String=""): super._load_settings("user://qa-thermal-reopen.cfg")
	func save_settings(_path: String=""): super.save_settings("user://qa-thermal-reopen.cfg")

func _initialize(): call_deferred("run")

func run():
	var release_probe="--release-template" in OS.get_cmdline_user_args()
	var proper_engine=OS.has_feature("template_release") if release_probe else OS.has_feature("editor")
	if DisplayServer.get_name()=="headless" or not proper_engine:
		push_error("Strict reopen needs the requested native engine build"); quit(1); return
	print("THERMAL_REOPEN_ENTRY template_release=",OS.has_feature("template_release"))
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(640,400)
	Engine.max_fps=60
	var game=TestGame.new(); root.add_child(game)
	var deadline=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	var ok=false
	if game.boot_ready:
		game.pointer=preload("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
		game.campaign.model.save_path="user://qa-thermal-reopen.json"
		ok=await verify_maps(game.campaign_loading)
		if ok and "--prepare-materials" in OS.get_cmdline_user_args():
			# A static thermal check never equips the player, constructs the
			# fixtures or selects their samplers. Exercise the actual entry path
			# in this same isolated profile, after both maps passed inspection.
			var entry=game.campaign_loading
			await entry.begin()
			if game.phase!="playing" or not game.campaign.active or game.campaign.map_kind!="home" or entry.busy or not is_instance_valid(game.local_player):
				ok=reject("Could not prepare residential materials")
			else:
				await RenderingServer.frame_post_draw
				if RenderingServer.get_current_rendering_method()=="forward_plus":
					ok=await prepare_other_sampler(game)
				if ok: print("STARTUP_MATERIALS_READY renderer=",RenderingServer.get_current_rendering_method())
	else: push_error("Fresh process never reached game boot")
	var loading=game.campaign_loading
	game.return_menu()
	await loading.drain_requests()
	for frame in 2: await process_frame
	game.queue_free(); game=null; loading=null
	Thermal.data=null; Offline.data=null
	preload("res://scripts/prepared_interactions.gd").data=null
	call_deferred("finish",0 if ok else 1)

# A bake on a discrete GPU otherwise only sees its default preset.
# Exercise both source filtering and anisotropy on the same live materials,
# in the disposable template profile, without booting the world twice.
func prepare_other_sampler(game) -> bool:
	var original=int(game.RenderQuality.value(game.graphics_quality,game.graphics_detail,"filter"))
	var alternate=2 if original==0 else 0
	game.set_graphics_detail("filter",alternate)
	var sampling=game.render_quality_ticket
	if sampling==null: return reject("Missing sampler traversal")
	while not sampling.done: await process_frame
	if sampling.report.get("status")!="completed": return reject("Incomplete sampler traversal")
	await RenderingServer.frame_post_draw
	print("STARTUP_MATERIAL_FILTERS first=",original," second=",alternate," changed=",sampling.report.get("materials_changed",0))
	return true

func reject(error: String) -> bool:
	push_error(error); return false

func verify_maps(loading) -> bool:
	var scenes=Contract.maps()
	if scenes.is_empty(): return reject("No enabled, consistent thermal destination set")
	var renderer=RenderingServer.get_current_rendering_method()
	for scene in scenes:
		loading.generation+=1; var ticket=loading.generation
		loading.busy=true; loading.show(); loading.pause_background()
		if not await loading.prepare_resources(scene,ticket): return reject("Normal consumer rejected "+scene)
		if Startup.skip_thermal or not Startup.valid or not Thermal.checked or Thermal.data==null:
			return reject("Normal consumer fell back instead of loading the matched cache for "+scene)
		if scene==scenes[0] and loading.startup_package_path!=Startup.path():
			return reject("Residential startup did not use the matched pages")
		var error=Contract.inspect(Thermal.data,renderer,Offline.current_inputs())
		if not error.is_empty(): return reject(error)
		var camera=loading.game.campaign.handbook.phone.camera_app
		var entry=Thermal.data.maps[scene]; var map=loading.prepared_map
		if not is_instance_valid(camera) or not camera.thermal_scene.prepared or camera.source_roots.is_empty() or camera.source_roots[0]!=map or camera.thermal_scene.entries.size()!=entry.count:
			return reject("Normal camera did not strictly bind all rows in "+scene)
		error=Contract.binding_error(camera.thermal_scene,entry)
		if not error.is_empty(): return reject(scene+": "+error)
		error=Contract.occluder_error(map,entry)
		if not error.is_empty(): return reject(scene+": "+error)
		print("THERMAL_REOPEN_MAP ",scene," objects=",entry.count," strict_binding=true geometry=true")
		loading.finish(false)
		await process_frame
	print("THERMAL_REOPEN_COMPLETE renderer=",renderer," maps=",scenes.size()," result=0")
	return true

func finish(code: int):
	for frame in 10: await process_frame
	quit(code)
