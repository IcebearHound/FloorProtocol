extends SceneTree
class TestGame extends "res://scripts/game.gd":
	func _load_settings(path: String="user://qa-loading-cancel.cfg"): super._load_settings(path)
	func save_settings(path: String="user://qa-loading-cancel.cfg"): super.save_settings(path)
const PLATFORM="res://scenes/metro_platform.tscn"
const Loading=preload("res://scripts/campaign/loading_screen.gd")
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String) -> bool:
	checks.append({"pass":ok,"detail":label})
	if not ok: failures.append(label); push_error(label)
	return ok

# Use the production field sheets for both inventories. The original food
# tiles stay in the catalog for the world, not for inventory thumbnails.
class WarmupTicket extends Node:
	const FRAME_BUDGET_US=2500
	var game
	var generation=1
	func next_work_frame(_ticket: int): await get_tree().process_frame

func check_handset(game):
	var catalog=load("res://scripts/campaign/item_catalog.gd")
	var art=catalog.Icons
	var phone=game.campaign.handbook.phone
	var inventory=game.campaign.campaign_inventory
	var missing=[]
	for key in art.FIELD_IDS:
		var cached=art.textures.get("field:"+key)
		if not cached or inventory.item_icon(key)!=cached or art.texture(key)!=cached: missing.append(key)
	check(missing.is_empty(),"both inventories use the already prepared field art; missing: "+str(missing))
	var food=catalog.icon_cache.get("dish:food")
	check(food is AtlasTexture and food.atlas==load("res://assets/food/Hearty_Stew_Bowl.png") and food.region==Rect2(0,0,96,96),"world food keeps its own atlas frame")
	var original=catalog.icon_cache.get("phone")
	check(original!=null,"generic handheld texture retained")
	if original==null: return
	var gate=WarmupTicket.new(); gate.game=game; root.add_child(gate)
	var frames=Engine.get_process_frames()
	await preload("res://scripts/story_document_model.gd").prepare(gate,1)
	check(Engine.get_process_frames()==frames,"cached printed sheets add no empty frames on re-entry")
	var view=phone.inventory_view
	var stock=inventory.contents().duplicate(true)
	# Even a single missing icon must offer a cancellation point before
	# the final UI work. The live game keeps its original loading ticket.
	var interrupt=func():
		if catalog.icon_cache.has("phone"): gate.generation=2
	process_frame.connect(interrupt)
	catalog.icon_cache.erase("phone")
	await phone.warmup(gate,1,true)
	process_frame.disconnect(interrupt)
	check(gate.generation==2 and catalog.icon_cache.get("phone")==original,"a single cold icon yields before opening the phone")
	check(not phone.device.visible and phone.inventory_view==view and inventory.contents()==stock,"cancelled warmup preserves the live handset and supplies")
	catalog.icon_cache["phone"]=original
	gate.free()

func check_interior_plan():
	var gate=WarmupTicket.new(); root.add_child(gate)
	var map=Node3D.new()
	var group=Node3D.new(); group.name="Cabinets"; map.add_child(group)
	var mesh=ArrayMesh.new()
	var face=StandardMaterial3D.new()
	var glass=StandardMaterial3D.new(); glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.BACK])
	var authored=PackedInt32Array([0,0,0, 0,1,2, 2,1,0, 1,2,3])
	arrays[Mesh.ARRAY_INDEX]=authored
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([1,0,2])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for i in 2: mesh.surface_set_material(i,face)
	for i in 3:
		var piece=MeshInstance3D.new(); piece.mesh=mesh; group.add_child(piece)
		if i==1: piece.set_surface_override_material(1,glass)
	var stability=preload("res://scripts/campaign/interior_surface_stability.gd")
	var report=await stability.apply_async(map,gate,gate.generation)
	var solid=group.get_child(0).mesh; var pane=group.get_child(1)
	check(report.get("duplicate_triangles_removed")==5 and solid==group.get_child(2).mesh,"mesh plans share only the same opaque mask")
	check(solid.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==PackedInt32Array([0,0,0,1,2,3]),"later opaque surface wins; degenerate and trailing triangles retained")
	check(pane.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==PackedInt32Array([0,0,0,0,1,2,1,2,3]) and pane.get_surface_override_material(1)==glass,"transparent surface never erases its backing")
	check(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==authored,"parallel planning leaves the source indices intact")
	map.free(); gate.free()

func check_optical_probe():
	var sensor=preload("res://scripts/campaign/phone_thermal_scene.gd").new()
	var world=Node3D.new(); root.add_child(world)
	var preview=Node3D.new(); preview.set_meta("optical_only",true)
	world.add_child(preview)
	var arm=Node3D.new(); preview.add_child(arm)
	sensor.reset([world],true)
	node_added.connect(sensor.added)
	var prop=MeshInstance3D.new(); prop.mesh=BoxMesh.new()
	arm.add_child(prop)
	check(sensor.pending.is_empty(),"a temporary optical rig cannot dirty a prepared thermal view")
	var real=MeshInstance3D.new(); real.mesh=prop.mesh
	world.add_child(real)
	check(sensor.pending.size()==1 and sensor.pending[0].get_ref()==real,"a real attachment beside the probe still registers")
	var stage=Node3D.new(); root.add_child(stage); sensor.bind(stage)
	node_removed.connect(sensor.removed)
	# Both objects survive the signal, but neither belongs in a later slice.
	var detached=MeshInstance3D.new(); detached.mesh=prop.mesh
	world.add_child(detached); world.remove_child(detached)
	var moved=MeshInstance3D.new(); moved.mesh=prop.mesh
	world.add_child(moved); moved.reparent(arm)
	var actor=CharacterBody3D.new(); world.add_child(actor)
	var bones=Skeleton3D.new(); actor.add_child(bones); bones.add_bone("Pivot")
	var coat=MeshInstance3D.new(); coat.mesh=prop.mesh
	coat.skin=bones.create_skin_from_rest_transforms(); coat.skeleton=NodePath(".."); bones.add_child(coat)
	var id=coat.get_instance_id()
	while not sensor.pending.is_empty(): sensor.pump_registry()
	sensor.update(0.,Vector3.ZERO,40.)
	check(sensor.entries.size()==2 and sensor.entries.has(real.get_instance_id()) and sensor.entries.has(id),"detached sources and late optical attachments stay out of live geometry")
	check(sensor.registry_order.is_empty() and sensor.moving.has(id) and sensor.is_ready(),"prepared actors don't enter the source-only trim list")
	var builds=sensor.counters.cell_builds
	real.hide(); actor.position.x=80.
	sensor.update(.3,Vector3(3,0,0),40.)
	check(sensor.counters.cell_builds==builds and not sensor.wanted.has(id) and not sensor.wanted.has(real.get_instance_id()),"same cells still test moving bounds and visibility")
	real.show(); actor.position.x=0.
	sensor.update(.3,Vector3.ZERO,40.)
	check(sensor.counters.cell_builds==builds and sensor.wanted.has(id) and sensor.wanted.has(real.get_instance_id()),"returning actor and visible geometry without rebuilding cells")
	var extra=MeshInstance3D.new(); extra.mesh=prop.mesh; extra.position.x=42.
	var extra_id=extra.get_instance_id()
	world.add_child(extra)
	while not sensor.pending.is_empty(): sensor.pump_registry()
	sensor.update(.3,Vector3.ZERO,40.)
	check(sensor.counters.cell_builds==builds+1 and not sensor.wanted.has(extra_id),"a static addition invalidates the window but stays beyond exact range")
	sensor.update(.3,Vector3(3,0,0),40.)
	check(sensor.counters.cell_builds==builds+1 and sensor.wanted.has(extra_id),"same cell rectangle still follows the exact lens centre")
	extra.free()
	sensor.update(.3,Vector3.ZERO,40.)
	check(sensor.counters.cell_builds==builds+2 and extra_id not in sensor.cell_members,"a retired object leaves the cached selection")
	sensor.update(.3,Vector3.ZERO,90.)
	check(sensor.counters.cell_builds==builds+3,"quality range changes rebuild the static window")
	sensor.update(.3,Vector3.ZERO,40.)
	var proxy=sensor.entries.get(id,{}).get("proxy")
	var destination=Node3D.new(); root.add_child(destination)
	if is_instance_valid(proxy):
		actor.position.x=1.
		sensor.update(.005,Vector3.ZERO,40.,false)
		check(proxy.global_position.x==0.,"a skipped preview does not sweep nearby poses")
		sensor.update(.005,Vector3.ZERO,40.,true)
		check(proxy.global_transform==coat.global_transform,"the exposure sees the latest pose")
		var initial_path=proxy.skeleton
		sensor.begin_map_transfer(world); world.reparent(destination); sensor.finish_map_transfer(world)
		check(sensor.pending.is_empty() and sensor.entries.get(id,{}).get("proxy")==proxy and proxy.skin==coat.skin and proxy.skeleton!=initial_path and proxy.get_node_or_null(proxy.skeleton)==bones,"a map transfer keeps the same proxy on the live skeleton")
		world.remove_child(actor)
		check(not proxy.visible and proxy.is_queued_for_deletion() and not sensor.moving.has(id) and not sensor.entries.has(id) and sensor.proxy_count==1 and sensor.is_ready(),"a departed actor retires without recalibrating the street")
	else:
		check(false,"prepared actor has a live proxy")
	node_added.disconnect(sensor.added); node_removed.disconnect(sensor.removed)
	sensor.clear(true); stage.free(); detached.free(); actor.free()
	sensor.reset([world])
	while not sensor.pending.is_empty(): sensor.pump_registry()
	check(sensor.entries.size()==1 and sensor.entries.has(real.get_instance_id()),"cold traversal and live additions exclude the same optical branch")
	var cold_stage=Node3D.new(); root.add_child(cold_stage); sensor.bind(cold_stage)
	sensor.select_nearby()
	var cold_builds=sensor.counters.cell_builds
	var frame=Node3D.new(); world.add_child(frame)
	var trim=MeshInstance3D.new(); trim.mesh=prop.mesh; frame.add_child(trim)
	var hinge=MeshInstance3D.new(); hinge.mesh=prop.mesh; hinge.set_meta("hinge",true); frame.add_child(hinge)
	var resident=CharacterBody3D.new(); frame.add_child(resident)
	var sleeve=MeshInstance3D.new(); sleeve.mesh=prop.mesh; resident.add_child(sleeve)
	sensor.pending.append(weakref(frame))
	while not sensor.pending.is_empty(): sensor.pump_registry()
	check(sensor.cell_members.count(trim.get_instance_id())==1 and not sensor.moving.has(trim.get_instance_id()),"cold grid adds a source spanning four cells once")
	check(sensor.moving.has(hinge.get_instance_id()) and sensor.entries[sleeve.get_instance_id()].temperature==34.,"sibling cache preserves local hinges and inherited warmth")
	sensor.selection_clock=.25
	for attempt in 12:
		sensor.update(0.,Vector3.ZERO,40.)
		if sensor.is_ready(): break
	check(sensor.is_ready() and not sensor.calibrating and sensor.counters.cell_builds==cold_builds and sensor.active.size()==4,"last source slice selects all nearby objects without another periodic rebuild")
	sensor.clear(true); cold_stage.free()
	world.free(); destination.free()

func check_baked_fittings(loading,street: Node3D,phase: String):
	var index=loading.resources.get(loading.startup_package_path)
	var patterns=index.fitting_patterns if index else {}
	var linen=patterns.get("linen",{}).get("mesh")
	if not check(linen is ArrayMesh and linen.get_surface_count()>0 and loading.pattern_task<0,
			"street index owns baked fittings without a CPU job: "+phase): return
	var adopted=is_same(loading.fitting_patterns,patterns)
	if phase=="pieces":
		# Keep the cancellation inside page replay. prepare_patterns() waits
		# for join_story(), which can run as late as resident activation.
		check(adopted or (loading.story_job!=null and loading.fitting_patterns.is_empty()),
			"only an outstanding story join may defer the indexed fittings")
		return
	check(loading.story_job==null and adopted,"loader adopted the exact indexed fittings: "+phase)
	var room=street.get_node_or_null("Buildings/HouseA/ReadingRoom") if is_instance_valid(street) else null
	check(room is MeshInstance3D and room.mesh==linen,"street mounted the baked reading room mesh: "+phase)

func reached(game,phase: String) -> bool:
	var loading=game.campaign_loading
	if phase=="imports":
		return not loading.runtime_ready and not loading.pending_requests.is_empty()
	if phase=="source":
		return not loading.runtime_ready and loading.pending_requests.has(loading.PACKAGE)
	if phase=="media":
		return loading.runtime_ready and loading.script_job!=null and loading.script_job.is_media_batch
	if not is_instance_valid(loading.prepared_map): return false
	var progress=loading.progress.value
	match phase:
		"community":
			return loading.source_pass!=null and loading.source_pass.fitting and loading.prepared_map.has_meta("community_scene_revision")
		"pieces": return not loading.static_ready and progress>40 and progress<75
		"cabinets": return progress>=79 and progress<82 and not loading.static_ready
		"render": return progress>=82 and progress<86 and not loading.prepared_map.get_meta("prepared_runtime_render",false)
		"occlusion":
			var map=loading.prepared_map
			return map.has_node("Buildings/NPCResidence/RenderBatches") and not map.has_node("CurrentBuildingOcclusion")
		"fuel": return loading.generation in loading.fitting_groups.values()
		"station":
			var world=game.campaign._five_day
			if not world or loading.activation_model==null or not is_instance_valid(world.root): return false
			var platform=world.false_platform
			return platform.crowd.size()>0 and platform.crowd.size()<platform.CROWD and world.root.get_parent()==loading.prepared_map
		"departments","street_finish":
			return loading.script_job is Loading.FittingRead and loading.script_job.group==phase.to_upper()
		"displays": return loading.script_job is Loading.DisplayRead
		"platform": return loading.static_ready and loading.pending_requests.has(PLATFORM)
		"room_probe":
			var lighting=game.campaign.home_lighting
			return is_instance_valid(loading.staging_view) and lighting.warming and lighting.warmup_draws==0 and progress>94.
		"quality":
			var work=game.render_quality_ticket
			return work!=null and not work.done and work.report.get("work_started",false) and loading.prepared_map.has_meta("quality_job")
		"thermal":
			var camera=game.campaign.handbook.phone.camera_app
			return is_instance_valid(camera) and camera.thermal_scene.prepared and not camera.thermal_scene.entries.is_empty() and loading.prepared_path.is_empty()
	return false

func check_solid_staging(loading):
	var street=Node3D.new()
	street.process_mode=Node.PROCESS_MODE_DISABLED
	var body=StaticBody3D.new(); body.name="Wall"; street.add_child(body)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); body.add_child(shape)
	var door=AnimatableBody3D.new(); door.name="Door"; street.add_child(door)
	var area=Area3D.new(); area.name="Sensor"; street.add_child(area)
	street.set_meta("startup_solids",[^"Wall",^"Door",^"Sensor",^"Missing"])
	root.add_child(street)
	loading.prepared_map=street
	var space=street.get_world_3d().space
	check(await loading.register_street_solids(loading.generation) and loading.solid_count==1,"only the static wall registers on the disabled map")
	check(PhysicsServer3D.body_get_space(body.get_rid())==space and not body.can_process() and not PhysicsServer3D.area_get_space(area.get_rid()).is_valid(),"wall in final space, sensors still asleep")
	loading.restore_solid_modes()
	check(not PhysicsServer3D.body_get_space(body.get_rid()).is_valid() and loading.staged_solids.is_empty(),"return to desk removes staged solids")
	await loading.register_street_solids(loading.generation)
	street.process_mode=Node.PROCESS_MODE_INHERIT
	loading.restore_solid_modes()
	check(body.disable_mode==CollisionObject3D.DISABLE_MODE_REMOVE and PhysicsServer3D.body_get_space(body.get_rid())==space,"entry restores normal policy without detaching the wall")
	loading.prepared_map=null
	street.free()

func run():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	root.unfocusable=true; root.position=Vector2i(-12000,-12000)
	check_optical_probe()
	if DisplayServer.get_name()!="headless": await check_interior_plan()
	var game=TestGame.new(); root.add_child(game)
	await process_frame; await process_frame
	game.campaign.model.save_path="user://qa-loading-cancel.json"
	var loading=game.campaign_loading; Engine.max_fps=60
	await check_solid_staging(loading)
	var prepared="--prepared" in OS.get_cmdline_user_args()
	# Forward+ source only. Target the changed jobs without replaying
	# unrelated interruptions.
	var occlusion_only="--cancel-occlusion" in OS.get_cmdline_user_args()
	var displays_only="--cancel-displays" in OS.get_cmdline_user_args()
	var finish_only="--cancel-street-finish" in OS.get_cmdline_user_args()
	var community_only="--cancel-community" in OS.get_cmdline_user_args()
	# Prepared maps already contain the cabinets and render batches. Interrupt
	# their real replacement: scene pages and a partially bound thermal world.
	var phases=["imports","pieces"]
	var source_shell
	if occlusion_only: phases=["occlusion"]
	elif displays_only: phases=["displays"]
	elif finish_only: phases=["street_finish"]
	elif community_only: phases=["community"]
	elif "--cancel-fuel" in OS.get_cmdline_user_args(): phases=["fuel"]
	elif "--cancel-departments" in OS.get_cmdline_user_args(): phases=["departments"]
	elif "--cancel-station" in OS.get_cmdline_user_args(): phases=["station"]
	elif "--stale-pages" in OS.get_cmdline_user_args(): phases.insert(1,"source")
	elif prepared: phases.insert(1,"media")
	while not phases.is_empty():
		var phase=phases.pop_front()
		loading.begin(false)
		var ticket=loading.generation
		var deadline=Time.get_ticks_msec()+180000
		while (loading.busy or loading.preloading or loading.foreground_claimed) and Time.get_ticks_msec()<deadline and not reached(game,phase):
			await process_frame
		if phase=="occlusion":
			# The first frame can still be the loader's pre-step budget
			# break. Interrupt inside the scan, not before it begins.
			await process_frame
		check(loading.foreground_claimed and loading.generation==ticket and reached(game,phase),"reached incremental "+phase)
		var partial=loading.prepared_map
		if phase=="community" and is_instance_valid(partial):
			check(not partial.is_visible_in_tree() and not partial.can_process() and not game.campaign.active,"early outfits only touch the disabled source street")
		if phase=="pieces" and is_instance_valid(partial):
			if prepared:
				check(not loading.startup_package_path.is_empty(),"prepared route used the paged street")
				check_baked_fittings(loading,partial,phase)
				if loading.background_pipelines():
					check(loading.player_motion_warmed and not is_instance_valid(game.local_player),"player surfaces submitted before street assembly without spawning")
				check(loading.script_job==null and not loading.startup_media.is_empty() and loading.resources.has_all(loading.startup_media),"restart keeps or reloads every prop before attaching the street")
			elif loading.startup_package_path.is_empty():
				phases.append_array(["cabinets","render","fuel"])
			else:
				prepared=DisplayServer.get_name()!="headless" and not preload("res://scripts/campaign/startup_scene_cache.gd").skip_thermal and ResourceLoader.exists(preload("res://scripts/campaign/thermal_preparation.gd").path())
			if prepared:
				phases.append("thermal")
				if not game.facility_ready and not loading.resources.has(PLATFORM) and not ResourceLoader.has_cached(PLATFORM):
					phases.append("platform")
				if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless":
					phases.append("quality")
				elif RenderingServer.get_current_rendering_method()=="gl_compatibility" and DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
					phases.append("room_probe")
		# Both cancellation points follow setup_async on the map about to
		# be discarded. Check the replacement separately after handoff.
		if prepared and phase in ["quality","room_probe"]:
			check_baked_fittings(loading,partial,phase)
		var work=game.render_quality_ticket if phase=="quality" else null
		var fitting=loading.script_job if phase in ["departments","street_finish"] else null
		if fitting:
			fitting.set_paused(true)
			var paths=Loading.Runtime.STREET_FINISH if finish_only else Loading.Runtime.DEPARTMENTS
			check(loading.story_job==null and not loading.resources.has_all(paths),"only the post-story worker holds the unfinished "+phase)
			if finish_only:
				check(loading.resources.has_all(Loading.Runtime.DEPARTMENTS) and not partial.has_node("Buildings/ArcMotors"),"street scripts overlap lighting, after departments and before display cars")
		var media=loading.script_job if phase=="media" else null
		var display=loading.script_job if phase=="displays" else null
		var reader_ref=weakref(display) if display else null
		if display:
			display.set_paused(true)
			check(not partial.has_node("Buildings/ArcMotors"),"interrupt before mounting showroom inventory")
		if media:
			check(loading.pending_requests.is_empty() and loading.resources.has(loading.startup_package_path),"one media reader after the prepared index")
			media.set_paused(true)
		game.return_menu()
		await loading.drain_requests()
		check(loading.script_job==null and loading.story_job==null,"script and story readers joined: "+phase)
		if fitting:
			check(fitting.cancelled and not fitting.thread.is_started() and not loading.runtime_ready and loading.activation_model==null,"retire the paused worker before re-entry: "+phase)
		check(loading.pattern_task<0,"residential patterns joined: "+phase)
		check(loading.fitting_groups.is_empty(),"all fitting workers reaped: "+phase)
		if media:
			check(media.cancelled and not media.thread.is_started() and media.fault.is_empty(),"cancel wakes and joins the paused media batch")
		if display:
			check(display.cancelled and not display.thread.is_started() and display.fault.is_empty(),"cancel joins the paused showroom reader")
			display=null
		check(preload("res://scripts/campaign/startup_scene_cache.gd").task<0,"validation worker retired: "+phase)
		for i in 4: await process_frame
		if reader_ref: check(reader_ref.get_ref()==null,"retired reader releases its private vehicle references")
		if phase=="source":
			source_shell=loading.resources.get(loading.PACKAGE)
			check(source_shell!=null and source_shell==ResourceLoader.get_cached_ref(loading.PACKAGE),"retired source read collected for restart")
		if phase=="platform":
			check(loading.resources.get(PLATFORM) is PackedScene,"retired platform request collected for restart")
		if phase=="room_probe":
			var light=game.campaign.home_lighting
			check(not light.warming and not light.entry_pending and light.warmup_draws==0,"cancelled room probe leaves no full view or pending handoff")
		if phase=="quality":
			check(work!=null and work.done and work.report.status=="owner_exit" and work.report.retained_nodes==0 and work.report.retained_materials==0,"quality work releases staged nodes and materials on map exit")
		check(loading.generation!=ticket and not loading.preloading and not loading.foreground_claimed and not loading.busy and loading.pending_requests.is_empty(),"old ticket and reads retired: "+phase)
		check(loading.prepared_player_detail==null,"cancel releases the probe outfit: "+phase)
		check(not is_instance_valid(partial) and not is_instance_valid(loading.prepared_map) and not is_instance_valid(loading.staging_view) and not game.campaign.active,"cancel discards partial map: "+phase)
		check(Engine.max_fps==60 and not root.disable_3d and not game.ui_block and not loading.visible and game.phase=="menu","cancel restores presentation: "+phase)
		var camera=game.campaign.handbook.phone.camera_app
		check(not is_instance_valid(camera) or (camera.sensors.is_empty() and camera.thermal_scene.entries.is_empty()),"no retired thermal proxies: "+phase)
		if is_instance_valid(camera):
			check(not node_added.is_connected(camera.thermal_scene.added) and not node_removed.is_connected(camera.thermal_scene.removed),"retired sensors no longer listen for street changes: "+phase)
		if not failures.is_empty(): break
	if failures.is_empty():
		var warm_map
		var paused_floor
		var first_sheet
		var circulation
		if prepared and not game.facility_ready:
			# The last cancellable frames build the shared equipment, after
			# the street is ready but before the game has created the roster.
			loading.begin(false)
			var deadline=Time.get_ticks_msec()+180000
			while (loading.busy or loading.foreground_claimed) and game.facility_step==0 and Time.get_ticks_msec()<deadline:
				await process_frame
			warm_map=loading.prepared_map
			check(loading.startup_complete and is_instance_valid(warm_map) and loading.busy and not game.facility_ready,"reached the final entry handoff")
			paused_floor=game.world.staged_floor
			if check(is_instance_valid(paused_floor),"floor attached before binding"):
				while loading.busy and paused_floor.binding<paused_floor.Binding.LOCKERS and Time.get_ticks_msec()<deadline:
					await process_frame
				first_sheet=paused_floor.get_node("Areas/B1")
				check(paused_floor.binding==paused_floor.Binding.LOCKERS and game.world.layout.floors.has(first_sheet) and game.world.dressing.lockers.is_empty(),"interrupt after registry, before cabinet assembly")
			loading.back_out()
			await process_frame
			check(not loading.busy and not loading.visible and not game.ui_block and game.players.is_empty() and not FileAccess.file_exists(game.campaign.model.save_path),"leaving the handoff creates no player or save")
			if is_instance_valid(paused_floor):
				check(paused_floor.binding==paused_floor.Binding.LOCKERS and not paused_floor.is_visible_in_tree() and not paused_floor.can_process(),"retired entry leaves the staged floor inert")
				# Resume into the graph pass. Its point and edge cursors survive a cancelled ticket.
				loading.begin(false)
				while loading.busy and paused_floor.binding<paused_floor.Binding.PLANT and Time.get_ticks_msec()<deadline:
					await process_frame
				circulation=game.nav.graph
				check(paused_floor.binding==paused_floor.Binding.PLANT and game.nav.phase<3 and not paused_floor.has_node("WardService") and first_sheet.finished,"all four floors coated before navigation")
				loading.back_out()
				await process_frame
				check(not loading.busy and game.players.is_empty() and not paused_floor.can_process() and not FileAccess.file_exists(game.campaign.model.save_path),"no live round on a partial floor")
		await loading.begin(false)
		if "--cancel-station" in OS.get_cmdline_user_args():
			var world=game.campaign.five_day
			var platform=world.false_platform
			check(platform.crowd.size()==platform.CROWD and world.root.find_children("FalseQueue_*","",false,false).size()==platform.CROWD,"restart fits just one waiting line")
			check(world.evacuation.staff.size()==2 and world.evacuation.counter.get_parent()==world.evacuation.props,"both attendants work at the live counter")
			check(world.evacuation.platform_link.is_inside_tree() and world.root.has_node("FalsePlatformInnerGate"),"the original passage and transfer links are bound")
		if finish_only or "--cancel-departments" in OS.get_cmdline_user_args():
			check(loading.resources.has_all(Loading.Runtime.DEPARTMENTS) and loading.resources.has_all(Loading.Runtime.STREET_FINISH)
				and loading.runtime_ready and loading.script_job==null,"restart completes both script groups before entry")
		if is_instance_valid(paused_floor):
			check(game.facility_ready and game.world.staged_floor==null and paused_floor.binding==paused_floor.Binding.DONE,"restart finishes the interrupted binding")
			check(game.nav.graph==circulation and game.nav.phase==3 and circulation.get_point_count()>0 and first_sheet==paused_floor.get_node("Areas/B1"),"same survey, completed structural links")
			check(paused_floor.has_node("WardService") and game.world.dressing.lockers.size()==5 and paused_floor.find_children("QuietBay","",true,false).size()==5,"resume attaches cabinet hinges and ward fittings once")
		elif warm_map!=null: check(false,"restart lost the staged floor")
		if source_shell!=null:
			check(loading.resources.get(loading.PACKAGE)==source_shell,"restart reuses the drained source shell")
		if warm_map!=null: check(game.campaign.map==warm_map,"restart uses the same warmed map")
		check(game.campaign.active and not loading.busy and not game.ui_block,"restart completes after mid-assembly cancellations")
		if is_instance_valid(game.campaign.map):
			check(game.campaign.map.get_meta("prepared_runtime_render",false),"completed map has prepared rendering")
			if community_only:
				var booth=game.campaign.map.get_node("Buildings/SecurityBooth")
				var actors=booth.get_node("门卫老许").get_children().filter(func(n): return n.has_method("change_appearance"))
				check(booth.has_node("ServiceDoor/SideLeaf") and booth.has_node("OfficeFloor"),"restart restores the guard room and entry")
				check(actors.size()==1 and actors[0].appearance=="cast/psx/Character_17_Police" and is_instance_valid(actors[0].animation),"one fully fitted guard after cancelling an outfit change")
			if occlusion_only:
				var cells=game.campaign.map.get_node_or_null("CurrentBuildingOcclusion")
				check(cells!=null and cells.get_child_count()>0 and cells.get_meta("triangles",0)>0,"restart publishes complete occluders")
				if cells: print("CANCEL_OCCLUSION cells=",cells.get_child_count()," triangles=",cells.get_meta("triangles",0))
			if displays_only or finish_only:
				var hall=game.campaign.map.get_node_or_null("Buildings/ArcMotors")
				if check(is_instance_valid(hall),"restart mounts a fresh showroom"):
					var cars=hall.find_children("Show_*","StaticBody3D",true,false)
					check(cars.size()==hall.inventory.size(),"one display per installed offer")
					for sku in hall.inventory:
						check(cars.any(func(body): return body.name=="Show_"+sku) and game.campaign.targets.has("arc_car_"+sku),"replacement car and interaction: "+sku)
					print("CANCEL_DISPLAYS cars=",cars.size()," offers=",hall.inventory.size())
			var residents=game.campaign.map.get_children().filter(func(n):return n.has_meta("resident_index"))
			check(residents.size()==6 and not game.campaign.map.has_meta("prepared_residents"),"residents activate exactly once")
		if prepared:
			check_baked_fittings(loading,game.campaign.map,"restart")
			var sensor=game.campaign.handbook.phone.camera_app
			check(is_instance_valid(sensor) and sensor.thermal_scene.prepared and sensor.source_roots[0]==game.campaign.map,"complete thermal map bound to the replacement map")
			if is_instance_valid(sensor):
				# At handoff the lift, uniform and held props must already be in
				# the sensor view. No simulation step should be needed to add them.
				var heat=sensor.thermal_scene
				check(node_added.is_connected(heat.added) and node_removed.is_connected(heat.removed),"replacement sensors observe both new and removed geometry")
				check(game.local_player.has_node("CarriedBackpack") and game.local_player.has_node("HeldPhone") and is_instance_valid(game.campaign.elevator.carrier),"wearables and lift are ready before the first tick")
				for key in ["blueprint","medical_record"]:
					var sheet=game.local_player.equipment.items.get(key)
					check(is_instance_valid(sheet) and sheet.find_children("*","MeshInstance3D",true,false).any(func(part): return heat.entries.has(part.get_instance_id())),"carried paper already registered: "+key)
				check(heat.is_ready(),"sensor registry is complete at handoff")
				print("CANCEL_HANDOFF pending=",heat.pending.size()," selected=",heat.selected_registry_count," registered=",heat.counters.registered," baked=",heat.counters.baked)
				for frame in 3:
					await process_frame
					await RenderingServer.frame_post_draw
					if not heat.pending.is_empty():
						var node=heat.pending.back().get_ref()
						if is_instance_valid(node): print("CANCEL_ATTACHMENT ",node.get_path())
					check(heat.is_ready() and heat.counters.baked>0 and heat.counters.map_walks==0 and heat.counters.baked_rebuilds==0,"live frame %d has ready sensors without rescanning the replacement map"%(frame+1))
		check(Engine.max_fps==60 and not root.disable_3d,"completion restores presentation")
		if failures.is_empty(): await check_handset(game)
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
