extends SceneTree
const Close=preload("res://dev/offline_world_close.gd")
const Boundary=preload("res://dev/offline_world_boundary.gd")
const OfflineLoader=preload("res://dev/offline_preparation_loader.gd")
var observations={}
class TestGame extends "res://scripts/game.gd":
	func _load_settings(path: String="user://qa-offline-build.cfg"): super._load_settings(path)
	func save_settings(path: String="user://qa-offline-build.cfg"): super.save_settings(path)
func _initialize(): call_deferred("run")
func run():
	if DisplayServer.get_name()=="headless": push_error("Static MultiMesh baking requires a real renderer"); quit(1); return
	# Minimized windows do not always draw handset warmup. Do not take control
	# of the desktop; physical input is not used by either offline path.
	var pump=func(): RenderingServer.force_draw(false)
	if DisplayServer.get_name()!="headless":
		root.unfocusable=true; root.position=Vector2i(-32000,-32000); root.mode=Window.MODE_WINDOWED
		process_frame.connect(pump)
	# A world recorder must start from the base scene, not the existing startup index.
	preload("res://scripts/campaign/startup_scene_cache.gd").recording=true
	var cache=load("res://scripts/campaign/offline_preparation.gd")
	cache.recording=true; cache.data=load("res://scripts/campaign/offline_preparation_data.gd").new()
	cache.data.version=cache.VERSION
	cache.data.renderer=RenderingServer.get_current_rendering_method()
	var game=TestGame.new()
	game.campaign_loading.free()
	game.campaign_loading=OfflineLoader.new()
	root.add_child(game)
	var deadline=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	var ready=false
	if game.boot_ready:
		game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
		game.campaign.model.save_path="user://qa-offline-build.json"
		Boundary.witness("boot",observations)
		ready=await Boundary.prepare_static(game)
		if ready: Boundary.witness("static_ready",observations)
		Boundary.witness("recorded",observations)
	var steps=cache.data.steps; var required=cache.required_steps()
	var error=ERR_INVALID_DATA
	var layout_count=0; var patches=0; var removals=0; var additions=0; var packed_nodes=0
	for row in steps.values():
		patches+=row.patches.size(); removals+=row.removed.size(); additions+=row.added.size()
		for added in row.added:
			packed_nodes+=added.scene.get_state().get_node_count()
		if row.origin.origin==game.campaign.ORIGIN: layout_count+=1
	var complete=ready and steps.keys()==required and layout_count==required.size()
	print("OFFLINE_WORLD_BOUNDARY entry=static complete=",complete," campaign_active=",game.campaign.active," facility_ready=",game.facility_ready," player=",is_instance_valid(game.local_player)," steps=",steps.size()," patches=",patches," removals=",removals," additions=",additions," packed_nodes=",packed_nodes)
	if not complete: push_error("Incomplete offline world preparation")
	else:
		cache.data.inputs=cache.inventory("res://",{})
		DirAccess.make_dir_recursive_absolute(cache.DIRECTORY)
		error=ResourceSaver.save(cache.data,cache.path(),ResourceSaver.FLAG_COMPRESS)
		print("OFFLINE_PREPARATION_BUILT renderer=",cache.data.renderer," steps=",steps.size()," result=",error)
	Close.schedule(self,game,pump,closed.bind(error))

func closed(clean: bool,save_result: int):
	Boundary.witness("closed",observations)
	if not clean: push_error("Offline world shutdown did not drain and dispose all owners")
	print("OFFLINE_WORLD_SHUTDOWN complete=",clean)
	quit(0 if clean and save_result==OK else 1)
