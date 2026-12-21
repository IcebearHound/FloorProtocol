extends CanvasLayer
signal static_scene_prepared(map: Node3D)
## Resource parsing runs in ResourceLoader's worker; scene-tree mutation stays
## on the main thread. Strong references keep warmed resources in the cache.
var game
var busy=false
var generation=0
var resources={}
var pending_requests={}
var panel: ColorRect
var plate
var caption: Label
var progress: ProgressBar
var prepared_map: Node3D
var prepared_path=""
var startup_complete=false
var early_started_us=0
var prepared_initial={}
var activating_prepared=false
var activation_previous={}
var activation_model
var activation_ticket=-1
var preloading=false
var foreground_claimed=false
var claim_serial=0
var staging_view: SubViewport
var background_paused=false
var previous_disable_3d=false
var previous_max_fps=0
var previous_menu_process_mode=Node.PROCESS_MODE_INHERIT
var paused_menu_views=[]
# Godot 4.5 can register a shared dependency twice when independent threaded
# scene requests overlap (invalid RIDs / native heap corruption). Keep one
# resource worker; parsing still runs off the main thread alongside rendering.
const RESOURCE_CONCURRENCY=1
var startup_indicator: Control
# Menu work leaves room for rendering/input. The opaque curtain can spend
# more of each frame on assembly without sleeping at the old 30 FPS cap.
var FRAME_BUDGET_US: int:
	get: return 10000 if busy or foreground_claimed else 2500
var incremental_scene=load("res://scripts/campaign/incremental_scene.gd").new()
var preparation_save_attempts=0
var player_motion_warmed=false
var startup_package_path=""
var assembly_budget_start=0
var static_ready=false
var waiting_for_start=false
var runtime_ready=false
var startup_media=[]
# A previously started scene may still own deferred map or sensor callbacks.
# Retire it through the original path, not the fresh-menu shortcut.
var scene_preparation_started=false
const RUNTIME=preload("res://scripts/campaign/startup_runtime.gd").DEPENDENCIES
func pause_background():
	if background_paused: return
	background_paused=true
	previous_disable_3d=game.get_viewport().disable_3d
	previous_max_fps=Engine.max_fps
	game.get_viewport().disable_3d=true
	previous_menu_process_mode=game.menu_stage.process_mode
	game.menu_stage.process_mode=Node.PROCESS_MODE_DISABLED
	# Menu inset worlds keep drawing even when their parent stops processing.
	# Reserve those GPU passes for loading; sensor/warmup views live elsewhere.
	paused_menu_views.clear()
	for view in game.menu_stage.find_children("*","SubViewport",true,false):
		paused_menu_views.append([view,view.render_target_update_mode])
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	Engine.max_fps=120
func resume_background():
	if not background_paused: return
	game.get_viewport().disable_3d=previous_disable_3d
	Engine.max_fps=previous_max_fps
	if is_instance_valid(game.menu_stage): game.menu_stage.process_mode=previous_menu_process_mode
	for row in paused_menu_views:
		if is_instance_valid(row[0]): row[0].render_target_update_mode=row[1]
	paused_menu_views.clear()
	background_paused=false
const PACKAGE="res://scenes/neighborhood/huaiyin_v6_package.res"
const SCENES=["res://scenes/neighborhood/huaiyin_v6.scn","res://scenes/safe07_intake.tscn"]
# The host advertises a destination, never a client-supplied resource path.
# Until the actual round arrives this is only a static, disabled scene. It
# cannot advance the clock, write a save, assign a bed or grant readiness.
const LOBBY_SCENES={"loading_home":SCENES[0],"loading_intake":SCENES[1]}
var lobby_destination=""
var lobby_preparing=false

func remote_curtain():
	cancel()
	busy=true; game.ui_block=true; game.pointer.suspend()
	show(); pause_background()
	plate.cancel_label="离开房间"
	caption.text="正在同步街区 · 读取地图"; progress.value=0

func stage_lobby(status: String):
	if game.authority or game.phase!="lobby": return
	if status not in LOBBY_SCENES:
		if not lobby_destination.is_empty(): cancel()
		return
	if status==lobby_destination: return
	remote_curtain()
	lobby_destination=status; lobby_preparing=true
	var ticket=generation
	if not pending_requests.is_empty(): await drain_requests()
	if ticket!=generation: return
	var path=LOBBY_SCENES[status]
	var loaded=await prepare_resources(path,ticket)
	if ticket!=generation: return
	lobby_preparing=false
	if not loaded:
		if busy: finish(false)
		return
	caption.text="等房主交接钥匙" if path==SCENES[0] else "等房主核对接待名单"

func receive_round(path: String,assemble: bool) -> bool:
	# The round may reach a slower guest during preparation or a faster
	# one after the map is staged. Consume the same generation exactly once.
	if busy and assemble and LOBBY_SCENES.get(lobby_destination)==path:
		var ticket=generation
		game.ui_block=true; game.pointer.suspend()
		while lobby_preparing and ticket==generation: await get_tree().process_frame
		if ticket!=generation: return false
		lobby_destination=""
		return prepared_path==path and is_instance_valid(prepared_map)
	# Guests joining a running game have not been in its lobby.
	remote_curtain()
	var ticket=generation
	if not pending_requests.is_empty(): await drain_requests()
	if ticket!=generation: return false
	return await prepare_resources(path,ticket,assemble)

func prime(owner):
	game=owner
	if early_started_us>0: return
	early_started_us=Time.get_ticks_usec()
func prepared_start() -> bool:
	return activating_prepared and not prepared_initial.is_empty() and startup_prepared_for(prepared_map)
func startup_prepared_for(scene: Node3D) -> bool:
	if not is_instance_valid(scene) or not scene.has_meta("startup_activation"): return false
	return scene.get_meta("startup_activation").get("five_day",false) and game.campaign.five_day.prepared_for(scene)
func resource_label(asset: String) -> String:
	if not runtime_ready: return "准备入住"
	if asset==PACKAGE or asset==startup_package_path: return "街区地图"
	if "/page_" in asset: return "街道"
	if asset.ends_with("courtyard_garden.scn") or asset.ends_with("courtyard-cedar.res"): return "庭院"
	if asset.ends_with("hospital_upper.scn"): return "医院"
	if "resident_" in asset: return "邻居"
	return "生活设施"
func setup(owner):
	game=owner; layer=40
	panel=ColorRect.new(); panel.color=Color("100e10"); panel.theme=game.hud.theme; panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(panel)
	plate=preload("res://scripts/registry_loading_plate.gd").new(); panel.add_child(plate)
	caption=plate.caption; progress=plate.progress
	plate.cancel_button.pressed.connect(back_out)
	startup_indicator=load("res://scripts/menu_resource_indicator.gd").new()
	startup_indicator.loading=self
	game.hud.canvas.add_child(startup_indicator)
	hide()
func select_save_path(path: String):
	# A menu click may land while the staged street has borrowed chapter.model.
	# Bind the real chapter too, so finishing or cancelling the warm-up cannot
	# put the player back into the archive they just chose to preserve.
	if activation_model!=null and game.campaign.model==activation_model:
		activation_previous.model.save_path=path
	game.campaign.model.save_path=path

func resume_reader():
	var saved=game.campaign.State.new()
	saved.save_path=game.campaign.model.save_path
	return saved
func can_continue_facility_directly(saved) -> bool:
	if game.phase!="menu" or game.campaign.active or saved.data.get("stage","")!="facility": return false
	if scene_preparation_started or preloading or startup_complete or not pending_requests.is_empty(): return false
	return activation_model==null and not is_instance_valid(prepared_map) and not is_instance_valid(staging_view) and not is_instance_valid(game.campaign.map)
func startup(force_residential: bool=false) -> bool:
	if busy or preloading or startup_complete or game.campaign.active or game.phase!="menu": return false
	if not force_residential:
		# The menu only predicts where Continue will land. The button still validates the actual save.
		var saved=resume_reader()
		if saved.load_game() and (saved.data.stage=="complete" or can_continue_facility_directly(saved)): return false
	scene_preparation_started=true
	generation+=1
	var ticket=generation
	preloading=true; foreground_claimed=false; startup_complete=false; player_motion_warmed=false; static_ready=false; waiting_for_start=false
	caption.text="槐荫里 · 准备入住"; progress.value=0
	await get_tree().process_frame
	if ticket!=generation: return false
	# A cancelled ResourceLoader job cannot be interrupted. Collect it before
	# a replacement generation requests anything, preserving the single worker.
	if not pending_requests.is_empty(): await drain_requests()
	if ticket!=generation: return false
	var complete=await prepare_runtime(ticket)
	if complete: complete=await prepare_startup(ticket)
	if ticket!=generation: return false
	if not complete:
		preloading=false; startup_complete=false
		discard_map(); hide()
		if foreground_claimed: finish(false)
		return false
	# A foreground click already owns an opaque curtain and stops the main
	# viewport. Avoid propagating hide/show through the whole suburb just to
	# hand the same map to begin() a frame later. Menus still conceal it.
	if not foreground_claimed: prepared_map.hide()
	prepared_map.process_mode=Node.PROCESS_MODE_DISABLED
	# Finish the physics/world transfer before advertising readiness.
	relocate_prepared_map(prepared_map)
	await get_tree().physics_frame
	if ticket!=generation: return false
	prepared_map.set_meta("startup_warmed",true)
	preloading=false; startup_complete=true
	progress.value=98
	# A click owns the loading curtain until begin() activates the ready map.
	# Otherwise keep the existing menu, including its open settings/page.
	if not foreground_claimed:
		# The last foreground claimant can leave during the physics handoff.
		prepared_map.hide()
		hide()
	return true

func prepare_runtime(ticket: int) -> bool:
	if ticket!=generation: return false
	if runtime_ready: return true
	# Validate the static inventory while gameplay scripts compile. This
	# worker only reads files; prepare_resources still awaits its verdict.
	load("res://scripts/campaign/startup_scene_cache.gd").begin_check()
	# Overlap imported models/textures with script compilation, never a
	# second worker or a scripted scene. Leave any unstarted media to the
	# ordinary asset list. Cancellation drains the same single pending read.
	var imports=[]
	if preloading:
		startup_media=startup_asset_paths()
		for asset in startup_media:
			if asset.get_extension() in ["glb","gltf","png"] and not resources.has(asset):
				imports.append(asset)
	var pending=""
	# Keep GDScript graphs on the main thread (see startup.gd). Yield between
	# batches, not after each cached dependency, so the menu keeps responding.
	var slice_start=Time.get_ticks_usec()
	for i in RUNTIME.size():
		var path=RUNTIME[i]
		if ticket!=generation: return false
		if not pending.is_empty() and ResourceLoader.load_threaded_get_status(pending)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not await read_resources([pending],ticket): return false
			pending=""
		if pending.is_empty() and not imports.is_empty():
			pending=imports.pop_front()
			if request_resources([pending],0)!=OK:
				finish(false); game.hud.notify("读取资源失败，请重新入住。",8); return false
		resources[path]=load(path)
		if resources[path]==null:
			push_error("Failed to load gameplay script: "+path)
			finish(false); game.hud.notify("读取故事内容失败，请检查游戏文件。",8); return false
		progress.value=maxf(progress.value,15.*(i+1)/RUNTIME.size())
		if Time.get_ticks_usec()-slice_start>=5000:
			await get_tree().process_frame
			slice_start=Time.get_ticks_usec()
	if ticket!=generation: return false
	if not pending.is_empty() and not await read_resources([pending],ticket): return false
	# Build before the first mouth contact, not in a live 60 Hz hand pose.
	# Share immutable meshes with the pack, the baker and every local player.
	var meals=load("res://scripts/campaign/counter_meals.gd")
	for key in meals.EDIBLES:
		for tasted in [false,true]:
			if ticket!=generation:return false
			meals.portion(key,tasted)
			if Time.get_ticks_usec()-slice_start>=5000:
				await get_tree().process_frame
				slice_start=Time.get_ticks_usec()
	if ticket!=generation:return false
	runtime_ready=true
	return ticket==generation

func prepare_startup(ticket: int) -> bool:
	if not is_instance_valid(game.campaign.ui): game.campaign.build_ui()
	game.campaign.ui.hide()
	# Stream and assemble each page once, continuing through actors, fixtures
	# and offscreen shader warmup while the menu remains interactive.
	if not await prepare_resources(SCENES[0],ticket): return false
	static_scene_prepared.emit(prepared_map)
	if ticket!=generation: return false
	static_ready=true
	# The shared round always opens the platform scene in subway.setup.
	# Parse it during resident setup, not on the player handoff frame.
	var platform="res://scenes/metro_platform.tscn"
	var warm_platform=not game.facility_ready and not resources.has(platform)
	if warm_platform and request_resources([platform],0)!=OK:
		game.hud.notify("读取站台失败，请重新入住。",8); return false
	if not await prepare_activation(ticket): return false
	if warm_platform and not await read_resources([platform],ticket): return false
	caption.text="槐荫里 · 住户"
	await get_tree().process_frame
	if ticket!=generation: return false
	prepare_player_avatar()
	return await warm_startup_map(ticket)

func prepare_player_avatar():
	var role=game.selected_role
	var skin=game.selected_skin
	if not game.cast.allowed(skin): skin=game.cast.pool("staff")[role].key
	var avatar=load("res://scripts/staff_avatar.gd").new()
	avatar.name="StartupPlayerAvatar"
	avatar.hide(); avatar.process_mode=Node.PROCESS_MODE_DISABLED
	prepared_map.add_child(avatar)
	avatar.build(false,role,skin)
	# Keep the immutable animation cache, without transferring live skeleton/
	# renderer instances into a new player hierarchy after a lighting draw.
	avatar.queue_free()
	player_motion_warmed=true

func prepare_activation(ticket: int) -> bool:
	var chapter=game.campaign
	var staged=prepared_map
	if not await load("res://scripts/campaign/huaiyin_render_budget.gd").prepare_city_async(staged,self,ticket): return false
	var initial=load("res://scripts/campaign/preparation_state.gd").new()
	var seed_value=int(Time.get_unix_time_from_system())%2147483647
	initial.begin_five_day(seed_value)
	initial.save_path=chapter.model.save_path
	var previous={}
	for key in ["map","map_kind","model","public","targets","door_nodes","cameras","npc"]: previous[key]=chapter.get(key)
	activation_previous=previous; activation_model=initial; activation_ticket=ticket
	chapter.map=staged; chapter.map_kind="home"; chapter.model=initial; chapter.public=initial.public_view()
	chapter.targets={}; chapter.door_nodes={}; chapter.cameras={}; chapter.npc=null
	chapter.wardrobe.c=chapter; chapter.wardrobe.reset()
	chapter.collect_targets(staged); chapter.compound_gates.setup(chapter)
	queue_surfaces()
	await get_tree().process_frame
	if ticket!=generation: return false
	chapter.create_npc("home")
	await get_tree().process_frame
	if ticket!=generation: return false
	chapter.furniture.c=chapter
	if not await chapter.furniture.setup_async(self,ticket): return false
	await get_tree().process_frame
	if ticket!=generation: return false
	chapter.companions.setup(chapter)
	await get_tree().process_frame
	if ticket!=generation: return false
	chapter.spiderbot.setup(chapter)
	var complete=await chapter.five_day.prepare(chapter,self,ticket)
	if complete and ticket==generation:
		preparation_save_attempts=initial.save_attempts
		prepared_initial=initial.data.duplicate(true)
		staged.set_meta("startup_activation",{"five_day":true,"targets":chapter.targets,"door_nodes":chapter.door_nodes,"cameras":chapter.cameras,"npc":chapter.npc,"resident_nodes":staged.get_children().filter(func(node): return node.has_meta("resident_index")),"furniture_group":staged.get_node_or_null("FurnitureInteractions")})
	# Partial preparation also owns live callbacks. Pause before restoring the
	# inactive state, including failure/cancellation windows after clinic setup.
	if is_instance_valid(staged): defer_prepared_signals(staged)
	restore_activation_context(ticket)
	return complete and ticket==generation

func defer_prepared_signals(scene: Node3D):
	# Reparenting can emit skeleton_updated even when processing is disabled.
	# Story callbacks must wait until the actual campaign state is committed.
	# Repeated suspension retains the first list; pre-existing blocked rigs
	# are never claimed or unblocked by this loader.
	var deferred: Array=scene.get_meta("startup_deferred_skeletons",[])
	for skeleton in scene.find_children("*","Skeleton3D",true,false):
		if not skeleton.is_blocking_signals():
			skeleton.set_block_signals(true); deferred.append(skeleton)
	scene.set_meta("startup_deferred_skeletons",deferred)

func restore_prepared_signals(scene: Node3D):
	for skeleton in scene.get_meta("startup_deferred_skeletons",[]):
		if is_instance_valid(skeleton): skeleton.set_block_signals(false)
	scene.remove_meta("startup_deferred_skeletons")

func restore_activation_context(ticket: int=-1):
	if ticket>=0 and ticket!=activation_ticket: return
	if activation_model!=null and game.campaign.model==activation_model:
		for key in activation_previous: game.campaign.set(key,activation_previous[key])
	activation_previous={}; activation_model=null; activation_ticket=-1

func staging_parent() -> Node:
	# Assemble directly in the final world: moving 45,000 nodes between worlds
	# at readiness stalls rendering and repeats physics/renderer registration.
	# A separate camera/viewport warms it without replacing the menu camera.
	if DisplayServer.get_name()=="headless": return game.campaign
	if not is_instance_valid(staging_view):
		staging_view=SubViewport.new(); staging_view.name="StartupPreparation"
		# Shader variants depend on materials/lights, not a full-size image.
		staging_view.world_3d=game.get_viewport().find_world_3d(); staging_view.size=Vector2i(320,200)
		staging_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		game.campaign.add_child(staging_view)
		game.RenderQuality.viewport(staging_view,game.graphics_quality)
	return game.campaign

# Submit dirty surface batches as the neighbourhood enters the tree.
# This is the same offscreen viewport used by warmup(), not a second
# instance of the street. An empty mask lets Forward+ enqueue materials
# without ever showing a partial map or forcing the first live draw.
func queue_surfaces():
	if not is_instance_valid(staging_view) or RenderingServer.get_current_rendering_method()!="forward_plus": return
	if load("res://scripts/campaign/startup_scene_cache.gd").recording: return
	var camera=staging_view.get_node_or_null("SurfacePass")
	if not camera:
		camera=Camera3D.new()
		camera.name="SurfacePass"
		camera.cull_mask=0
		camera.near=.04; camera.far=.075
		camera.position=Vector3.UP*100.
		staging_view.add_child(camera)
		camera.current=true
	staging_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func lighting_progress(done: int,total: int):
	progress.value=maxf(progress.value,94.+3.*done/total)

func warm_startup_map(ticket: int) -> bool:
	var trace=load("res://scripts/campaign/loading_trace.gd").new("startup_lighting")
	# Temporarily bind the staged map for presentation warmup, then restore the
	# inactive chapter. Gameplay activation remains exclusively in begin().
	var chapter=game.campaign
	var staged=prepared_map
	var previous_map=chapter.map; var previous_kind=chapter.map_kind; var previous_public=chapter.public
	chapter.map=prepared_map; chapter.map_kind="home"
	chapter.public={"stage":"home","day":1,"flags":{},"power":100.0}
	caption.text="槐荫里 · 住户灯光"
	queue_surfaces()
	var setup_complete=await chapter.home_lighting.setup_async(chapter,self,ticket)
	trace.mark("receivers_and_fixtures")
	if setup_complete and ticket==generation:
		caption.text="槐荫里 · 街灯"; progress.value=maxf(progress.value,93)
		# In Forward+, changing thousands of material samplers together on
		# the first live frame forces a large pipeline flush. Spread the
		# static pass over shadow preparation. The normal bind still covers
		# new objects and any settings changes during the loading screen.
		if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless" and not load("res://scripts/campaign/startup_scene_cache.gd").recording:
			if game.render_quality_ticket==null or game.render_quality_ticket.done:
				game.render_quality_ticket=game.DeferredQuality.scene_deferred(staged,game.graphics_quality,5000)
		setup_complete=await load("res://scripts/campaign/static_shadow_batches.gd").apply_async(staged,self,ticket)
	trace.mark("shadow_batches")
	var complete=false
	if setup_complete and ticket==generation:
		caption.text="槐荫里 · 室内灯光"; progress.value=maxf(progress.value,94)
		if is_instance_valid(staging_view):
			var probe=staging_view.get_node_or_null("SurfacePass")
			if is_instance_valid(probe): probe.free()
		complete=await chapter.home_lighting.warmup(self,ticket,staging_view,lighting_progress)
	trace.mark("shader_views")
	if complete and ticket==generation:
		var camera=Camera3D.new(); camera.far=120
		staging_parent().add_child(camera)
		camera.global_position=prepared_map.get_node("Spawn").global_position+Vector3(0,1.67,0)
		camera.cull_mask|=load("res://scripts/campaign/home_lighting.gd").LAYER
		complete=await finish_sensors(ticket,camera)
		if is_instance_valid(camera): camera.free()
		# On a fast lighting pass the incremental sampler walk may
		# still own thousands of street meshes. Yield, with the same
		# cancellation token, before handing back a live camera.
		while complete and ticket==generation and game.render_quality_ticket!=null and not game.render_quality_ticket.done:
			await get_tree().process_frame
	if chapter.map==staged or not chapter.active and chapter.map==null:
		chapter.map=previous_map; chapter.map_kind=previous_kind; chapter.public=previous_public
	if not chapter.active: chapter.ui.hide()
	if not complete and ticket==generation: finish(false)
	return complete and ticket==generation

func startup_asset_paths() -> Array:
	# The current authored asset registry follows story additions automatically.
	# Keep resource objects alive; activation may instantiate them without disk IO.
	var paths=[]
	var library=load("res://scripts/asset_library.gd").new()
	var models=library.manifest.models
	var keys=["cast/psx/Character_30_Female","neighborhood/dog","animals/dog","animals/german_shepherd","animals/cat","animals/butterfly"]
	keys.append_array(load("res://scripts/campaign/startup_assets.gd").MODELS)
	for actor in game.cast.employees(): keys.append(actor.key)
	for definition in load("res://scripts/campaign/five_day_assets.gd").DEFINITIONS.values():
		if definition.has("library"): keys.append(definition.library)
		for field in ["scene","audio","video"]:
			var path=str(definition.get(field,""))
			if not path.is_empty() and ResourceLoader.exists(path) and path not in paths: paths.append(path)
	for key in keys:
		var source_key=library.manifest.get("map_replacements",{}).get(key,key)
		var path=str(models.get(source_key,""))
		if not path.is_empty() and ResourceLoader.exists(path) and path not in paths: paths.append(path)
	for suffix in ["_Base_Color.png","_Normal_OpenGL.png","_Roughness.png","_Mixed_AO.png"]:
		paths.append("res://assets/library/district/fittings/CopyPaperBox/CopyPaperBox"+suffix)
	return paths

func begin(resume: bool=false):
	if busy or foreground_claimed: return
	prime(game)
	var path=SCENES[0]
	var resume_prepared=false
	var saved=null
	var facility_direct=false
	if resume:
		saved=resume_reader()
		if not saved.load_game():
			game.hud.notify(saved.error,8); return
		if game.phase=="menu" and saved.data.stage=="complete":
			# Viewing an ending is not a new shift. Never prepare a street, bind
			# a member or write the save. Lobby boots still use the shared round.
			if preloading or startup_complete: cancel()
			game.authority=true; game.practice=true
			game.campaign.apply_completed_result(saved.data)
			game.phase="result"; game.hud.show_result()
			return
		if saved.data.stage in ["intake","safe_night","morning"]: path=SCENES[1]
		facility_direct=can_continue_facility_directly(saved)
		resume_prepared=not facility_direct and path==SCENES[0] and saved.FiveDay.active(saved.public_view())
	if path!=SCENES[0] and (preloading or startup_complete):
		# Continue owns the saved destination. Do not finish assembling a
		# whole suburb only to discard it outside the reception counter.
		cancel()
	if not facility_direct and path==SCENES[0] and game.phase=="menu" and not preloading and not startup_complete:
		startup(true)
	if game.phase=="menu": plate.cancel_label="返回值班室"
	if preloading:
		claim_serial+=1
		var request=claim_serial
		var pending_ticket=generation
		foreground_claimed=true; game.ui_block=true; game.pointer.suspend()
		show(); pause_background()
		await get_tree().process_frame
		while preloading and pending_ticket==generation and foreground_claimed and request==claim_serial:
			await get_tree().process_frame
		if pending_ticket!=generation or not foreground_claimed or request!=claim_serial: return
		foreground_claimed=false
		if not startup_complete: finish(false); return
	generation+=1
	var ticket=generation
	busy=true; game.ui_block=true; game.pointer.suspend()
	if game.authority and game.phase=="lobby" and (not resume or saved.data.stage not in ["facility","complete"]):
		lobby_destination="loading_home" if path==SCENES[0] else "loading_intake"
		plate.cancel_label="返回值班室"
		game._sync_lobby()
	var warmed=prepared_path==path and is_instance_valid(prepared_map) and prepared_map.get_meta("startup_warmed",false)
	if warmed:
		# Hand the exact staged scene to the chapter without another loading page.
		# Sensor activation still yields frames. Keep the curtain up until the
		# live HUD is populated; native ticks are suspended while busy is true.
		show(); pause_background()
		if not await prepare_entry_session(ticket): return
		# Structure preparation does not advance story time or initialize an
		# event. Continue can bind its saved state to the same static entities.
		activating_prepared=not resume or resume_prepared
		if resume and not resume_prepared: discard_initial_entities_for_resume()
		game.start_campaign(resume)
		activating_prepared=false; prepared_initial={}
		if game.phase!="playing": finish(false,true); return
		# The synchronous round resets ui_block. Keep ownership until the
		# live sensor pass draws, separately from player and world binding.
		game.ui_block=true
		await get_tree().process_frame
		if ticket!=generation: return
		if not await finish_sensors(ticket): return
		if game.practice and ticket==generation: await first_sight(ticket)
		if ticket==generation: finish(game.phase=="playing")
		return
	show(); pause_background()
	if facility_direct: caption.text="正在恢复设施 · 准备设备"
	else: caption.text="前往 SAFE-07 · 接待区" if path==SCENES[1] else "槐荫里 · 准备入住"
	progress.value=0
	await get_tree().process_frame
	if ticket!=generation: return
	if not pending_requests.is_empty():
		await drain_requests()
		if ticket!=generation: return
	if not await prepare_runtime(ticket): return
	if facility_direct:
		# Keep the regular cache verdict/thermal check, without requesting a residential scene.
		await load("res://scripts/campaign/startup_scene_cache.gd").check(self,ticket)
		if ticket!=generation: return
	elif not await prepare_resources(path,ticket): return
	if not resume and path==SCENES[0]:
		if not is_instance_valid(game.campaign.ui): game.campaign.build_ui()
		if not await prepare_activation(ticket):
			if ticket==generation: finish(false)
			return
		if not await warm_startup_map(ticket): return
	if not await prepare_entry_session(ticket,facility_direct): return
	activating_prepared=not resume and not prepared_initial.is_empty()
	if facility_direct:
		game.start_campaign(true,saved)
		# The synchronous round boot resets ui_block; this curtain still owns input.
		game.ui_block=true; game.pointer.suspend()
	else: game.start_campaign(resume)
	activating_prepared=false; prepared_initial={}
	if facility_direct and game.phase!="playing": finish(false); return
	caption.text="正在恢复设施 · 准备手持设备" if facility_direct else "准备随身设备"
	# Intake and convoy maps have no residential lighting owner to prewarm.
	if game.campaign.map_kind=="home":
		if not await game.campaign.home_lighting.warmup(self,ticket): return
	await game.campaign.handbook.phone.warmup(self,ticket,preloading)
	if not await finish_sensors(ticket): return
	if facility_direct:
		# start_round owns the real navigation build; keep input blocked until that and the draw settle.
		while ticket==generation and (not game.nav_ready or game.nav_subway_enabled!=game.subway.enabled): await get_tree().process_frame
		if ticket!=generation: return
	resume_background()
	progress.value=100
	await get_tree().process_frame
	if ticket!=generation: return
	if facility_direct and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if ticket!=generation: return
	finish(game.phase=="playing")
# Off-screen warmup compiles variants, but cannot fill the swapchain,
# draw the real player, or prepare full-size shadow atlases. Display
# those frames behind the desk, before accepting a single live input.
func first_sight(ticket: int):
	if DisplayServer.get_name()=="headless" or game.phase!="playing": return
	resume_background()
	progress.value=100
	# Keep the curtain opaque while the full-resolution views settle.
	# A post-draw signal alone can still belong to the previous frame.
	await get_tree().process_frame
	if ticket!=generation: return
	await RenderingServer.frame_post_draw
	if ticket!=generation: return
	var openness=0.
	while openness<1.:
		await get_tree().process_frame
		if ticket!=generation: return
		openness=minf(1.,openness+minf(.05,get_process_delta_time())/.18)
		panel.modulate.a=1.-smoothstep(0.,1.,openness)

func prepare_entry_session(ticket: int,restoring_facility: bool=false) -> bool:
	# The shared session needs equipment and facility state even for residents.
	# Give its one-time construction a separate frame from character spawning,
	# binding the chapter and drawing the first room. Never claim input early.
	caption.text="正在恢复设施 · 检查设备" if restoring_facility else "入住 · 随身物品"
	progress.value=98
	await get_tree().process_frame
	if ticket!=generation: return false
	if not game.facility_ready:
		game.ensure_facility()
		await get_tree().process_frame
		if ticket!=generation: return false
	caption.text="正在恢复设施 · 同步人员与任务" if restoring_facility else "入住 · 交接钥匙"
	progress.value=99
	return true
func prepare_resources(path: String,ticket: int,assemble_neighborhood: bool=true) -> bool:
	# Remote campaign boot and direct loader callers also enter here.
	if not runtime_ready and not await prepare_runtime(ticket): return false
	# Hosts and remote boots use the same assets and incremental assembly.
	# Cancellation must never finish or activate a newer loading generation.
	if ticket!=generation: return false
	scene_preparation_started=true
	if assemble_neighborhood and prepared_path==path and is_instance_valid(prepared_map): return true
	if busy: pause_background()
	if assemble_neighborhood:
		# The shared roster and equipment need the floor at activation. Read
		# the packed data during phone warmup; world.build still owns binding.
		var floor_path="res://scenes/floor_07.tscn"
		var warm_floor=preloading and not game.facility_ready and ResourceLoader.exists(floor_path)
		if warm_floor and request_resources([floor_path],0)!=OK:
			finish(false); game.hud.notify("读取设施失败，请重新入住。",8); return false
		await game.campaign.handbook.phone.warmup(self,ticket,preloading)
		if ticket!=generation: return false
		if warm_floor and not await read_resources([floor_path],ticket): return false
	if ticket!=generation: return false
	if startup_package_path.is_empty():
		# Both destinations need the thermal validity verdict. Reading its
		# sidecar does not request any residential map resources for SAFE-07.
		if await load("res://scripts/campaign/startup_scene_cache.gd").check(self,ticket) and path==SCENES[0]:
			startup_package_path=load("res://scripts/campaign/startup_scene_cache.gd").path()
	if ticket!=generation: return false
	var paths=[PACKAGE if path==SCENES[0] else path,"res://assets/library/home_v087/cctv/cctv_rectangular_assembled.glb",load("res://scripts/carried_backpack.gd").ASSET,"res://assets/nutrition/bread.glb"]
	if path==SCENES[0] and not startup_package_path.is_empty(): paths[0]=startup_package_path
	var thermal_cache=load("res://scripts/campaign/thermal_preparation.gd")
	var thermal=DisplayServer.get_name()!="headless" and not load("res://scripts/campaign/startup_scene_cache.gd").skip_thermal and ResourceLoader.exists(thermal_cache.path()) and not thermal_cache.recording and not load("res://scripts/campaign/offline_preparation.gd").recording
	# Thermal proxies reference thousands of meshes in the startup pages.
	# Read those pages first so the sensor can reuse the resident objects.
	var defer_heat=thermal and assemble_neighborhood and path==SCENES[0] and not startup_package_path.is_empty()
	if thermal and not defer_heat: paths.append(thermal_cache.path())
	if path==SCENES[0] or thermal:
		# The two-map thermal bundle references street foliage even when
		# resuming in intake. 4.9.dev f2547cfee leaks one RefCounted when
		# a worker first resolves the include. Stream the meshes as usual.
		const GRASS_DITHER="res://assets/BinbunGrass/src/shader/util/dither.gdshaderinc"
		if not resources.has(GRASS_DITHER): resources[GRASS_DITHER]=load(GRASS_DITHER)
	if path==SCENES[0]:
		var prepared=load("res://scripts/campaign/offline_preparation.gd").path()
		if startup_package_path.is_empty() and ResourceLoader.exists(prepared): paths.append(prepared)
		# The paged shell already contains the gate shapes, fitted cabinets,
		# hospital extension, sewer hardware, garden and renderer-specific trees.
		# Load their source builders only on the unprepared layout path.
		if startup_package_path.is_empty():
			var gates=load("res://scripts/campaign/compound_gate_collision.gd").PATH
			if ResourceLoader.exists(gates): paths.append(gates)
			var cabinets=load("res://scripts/campaign/apartment_cabinet_cache.gd").PATH
			if ResourceLoader.exists(cabinets): paths.append(cabinets)
			paths.append(load("res://scripts/campaign/huaiyin_hospital.gd").ADDITION)
			paths.append(load("res://scripts/campaign/huaiyin_courtyard.gd").ADDITION)
			paths.append(load("res://scripts/campaign/courtyard_sedge.gd").CEDAR)
			paths.append(load("res://scripts/campaign/huaiyin_sewer_layout.gd").HARDWARE)
			if RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]: paths.append(load("res://scripts/campaign/huaiyin_render_budget.gd").TREE_LOD)
		var cuts=load("res://scripts/campaign/vent_geometry_cut.gd").CACHE_PATH
		if ResourceLoader.exists(cuts): paths.append(cuts)
		for monster in ["res://assets/library/cast/wrapper/MonsterPSX.fbx","res://assets/library/cast/frankie/big frankie/big frankie.glb"]: paths.append(monster)
		for i in load("res://scripts/campaign/residential_cast.gd").SKINS.size(): paths.append(load("res://scripts/campaign/residential_cast.gd").scene(i))
		if preloading:
			# Read all startup assets before assembly, keeping the same progress
			# range when Start claims this job midway through preparation.
			if startup_media.is_empty(): startup_media=startup_asset_paths()
			for asset in SCENES.slice(1)+startup_media:
				if asset not in paths: paths.append(asset)
	# Optional actor / facility assets can trigger large indivisible driver
	# uploads. Background reads only the paged static cache; fetch those assets
	# after Start, behind the loading curtain, through the same single worker.
	if not assemble_neighborhood and not startup_package_path.is_empty(): paths=[startup_package_path]
	if not await read_resources(paths,ticket): return false
	if assemble_neighborhood:
		discard_map()
		if path==SCENES[0]: await prepare_neighborhood(ticket)
		else:
			prepared_map=resources[path].instantiate(); prepared_map.position=game.campaign.ORIGIN
			prepared_map.process_mode=Node.PROCESS_MODE_DISABLED; staging_parent().add_child(prepared_map)
			load("res://scripts/campaign/neighborhood_preparation.gd").apply_layout(prepared_map)
		if ticket!=generation: return false
		if defer_heat and not await read_resources([thermal_cache.path()],ticket): return false
		if not await prepare_sensors(path,ticket): return false
		prepared_path=path
	return ticket==generation

func request_resources(paths: Array,start: int) -> Error:
	# Bounded look-ahead overlaps I/O without saturating all CPU/disk workers.
	for index in range(start,mini(paths.size(),start+RESOURCE_CONCURRENCY)):
		var asset=paths[index]
		if resources.has(asset) or pending_requests.has(asset): continue
		# A dependency of a previous page may already be resident. Hold the
		# same completed resource instead of scheduling a redundant worker.
		if ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var cached=ResourceLoader.get_cached_ref(asset)
			if cached:
				resources[asset]=cached
				continue
			var error=ResourceLoader.load_threaded_request(asset)
			if error!=OK: return error
		pending_requests[asset]=true
	return OK

# Count the base map separately from its many small props. Individual
# startup pages report through assemble_pieces, not as a fresh asset list.
func asset_progress(index: int,count: int,portion: float):
	if not runtime_ready or count==1: return
	var value=15.+portion*5. if index==0 else 20.+20.*(index-1+portion)/(count-1)
	progress.value=maxf(progress.value,value)

func read_resources(paths: Array,ticket: int) -> bool:
	for i in range(paths.size()):
		if ticket!=generation: return false
		if request_resources(paths,i)!=OK:
			push_error("Resource request failed near: "+str(paths[i])); finish(false); game.hud.notify("读取资源失败，请重新入住。",8); return false
		var asset=paths[i]
		if not resources.has(asset):
			if paths[0]==SCENES[1]: caption.text="SAFE-07 · 接待区"
			elif "/thermal_" in asset: caption.text="校准现场镜头"
			elif not asset.ends_with("/floor_07.tscn"): caption.text="槐荫里 · "+resource_label(asset)
			var trace=load("res://scripts/campaign/loading_trace.gd").new("preload "+asset)
			var error=OK
			if ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				error=ResourceLoader.load_threaded_request(asset)
			trace.mark("request")
			if error!=OK:
				push_error("Resource request failed: "+asset+" code="+str(error)); finish(false); game.hud.notify("读取资源失败，请重新入住。",8); return false
			var page_index=-1
			var page_count=0
			if "/page_" in asset and resources.has(startup_package_path):
				var pages=resources[startup_package_path].pages
				page_index=pages.find(asset); page_count=pages.size()
			var progress_log=Time.get_ticks_msec()
			pending_requests[asset]=true
			while true:
				var amount=[]; var state=ResourceLoader.load_threaded_get_status(asset,amount)
				if trace.enabled and Time.get_ticks_msec()-progress_log>10000:
					print("LOAD_PROGRESS ",asset," status=",state," progress=",amount," ticket=",ticket," generation=",generation); progress_log=Time.get_ticks_msec()
				if state==ResourceLoader.THREAD_LOAD_LOADED: break
				if state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
					push_error("Resource reading failed: "+asset+" state="+str(state)); finish(false); game.hud.notify("读取资源失败，请检查游戏文件。",8); return false
				var fraction=clampf(float(amount[0]),0.,1.) if not amount.is_empty() else 0.
				if page_index>=0:
					progress.value=maxf(progress.value,40.+35.*(page_index+.5*fraction)/page_count)
				else: asset_progress(i,paths.size(),fraction)
				await get_tree().process_frame
				if ticket!=generation: return false
			trace.mark("reading")
			resources[asset]=ResourceLoader.load_threaded_get(asset)
			pending_requests.erase(asset)
			trace.mark("get")
		asset_progress(i,paths.size(),1.)
	return ticket==generation

func prepare_sensors(scene_path: String,ticket: int) -> bool:
	# A dedicated headless host has no viewport or thermal image to prepare.
	# World geometry and all campaign state still use the ordinary loader.
	if DisplayServer.get_name()=="headless": return true
	# A validated sidecar can identify an unchanged, stale source-only thermal
	# bake before loading its 80 MB of GPU resources just to reject them.
	if load("res://scripts/campaign/startup_scene_cache.gd").skip_thermal: return ticket==generation
	var cache=load("res://scripts/campaign/thermal_preparation.gd")
	if load("res://scripts/campaign/offline_preparation.gd").recording: return true
	if cache.recording:
		cache.bake(prepared_map,scene_path); return true
	var entry=cache.entry(scene_path)
	if entry.is_empty() and OS.has_feature("editor"): return true # Source-edit fallback only.
	if not entry.is_empty() and await game.campaign.handbook.phone.prepare_camera(game.campaign).load_prepared(prepared_map,entry,self,ticket): return true
	if ticket==generation:
		push_error("Missing or incompatible prepared thermal map: "+scene_path)
		finish(false); game.hud.notify("现场镜头资源不完整，请重新安装游戏包。",8)
	return false

func finish_sensors(ticket: int,preview_camera: Camera3D=null) -> bool:
	var sensor=game.campaign.handbook.phone.camera_app
	if not is_instance_valid(sensor): return ticket==generation
	if sensor.thermal_scene.prepared:
		caption.text="校准现场镜头"; progress.value=maxf(progress.value,97)
		if not await sensor.finish_preparation(self,ticket,preview_camera): return false
	return ticket==generation
func prepare_neighborhood(ticket: int):
	caption.text="槐荫里 · 街道"
	var package=resources[PACKAGE if startup_package_path.is_empty() else startup_package_path]
	if not startup_package_path.is_empty():
		load("res://scripts/actor_motion.gd").library_cache.merge(package.motion_libraries,true)
		load("res://scripts/cast.gd").profile_cache.merge(package.cast_profiles,true)
		var cut=load("res://scripts/campaign/vent_geometry_cut.gd")
		if not cut.cache_checked:
			cut.cache=resources.get(cut.CACHE_PATH); cut.cache_checked=true
		if cut.cache==null: cut.cache=load("res://scripts/campaign/geometry_cut_cache.gd").new()
		cut.cache.entries.merge(package.geometry_cuts,true)
		for entry in package.geometry_inputs: cut.remember_geometry(entry.mesh,entry)
	var trace=load("res://scripts/campaign/loading_trace.gd").new("assembly")
	prepared_map=package.shell.instantiate(); prepared_map.position=game.campaign.ORIGIN
	# Select the layout's navigation before the shell enters the tree; its
	# region must never publish the obsolete dispenser obstacles while loading.
	if not prepared_map.get_meta("prepared_runtime_layout",false):
		prepare_legacy_navigation(prepared_map)
	trace.mark("shell/instantiate")
	prepared_map.hide(); prepared_map.process_mode=Node.PROCESS_MODE_DISABLED
	staging_parent().add_child(prepared_map)
	trace.mark("shell/attach")
	await get_tree().process_frame
	if ticket!=generation: return
	if not startup_package_path.is_empty() and not package.pages.is_empty():
		assembly_budget_start=Time.get_ticks_usec()
		var page_paths=Array(package.pages)
		for page_index in page_paths.size():
			if ticket!=generation: return
			# One page worker at a time avoids Godot 4.5 racing while two pages
			# register the same shared resource. Menu rendering remains parallel.
			var resource_frame=Engine.get_process_frames()
			# The first half of each interval follows the worker; the second
			# follows instantiated pieces. Prefetched reads may already be done.
			var start=float(page_index)/page_paths.size()
			var half=.5/page_paths.size()
			if not await read_resources([page_paths[page_index]],ticket): return
			# Waiting for IO already yielded this frame; do not charge that wait
			# to assembly and immediately burn another frame for the first piece.
			if Engine.get_process_frames()!=resource_frame: assembly_budget_start=Time.get_ticks_usec()
			# The current page and its dependencies now have strong references.
			# Read just the next page while the main thread assembles this one.
			if page_index+1<page_paths.size() and request_resources([page_paths[page_index+1]],0)!=OK:
				finish(false); return
			caption.text="槐荫里 · 街道"
			if not await assemble_pieces(resources[page_paths[page_index]],ticket,start+half,half): return
			if page_index==floori(page_paths.size()*.5) or page_index==page_paths.size()-1:
				queue_surfaces()
	else:
		assembly_budget_start=Time.get_ticks_usec()
		if not await assemble_pieces(package,ticket,0.0,1.0): return
	load("res://scripts/campaign/campaign_space.gd").prepare(prepared_map)
	await finish_neighborhood(ticket,trace)
func assemble_pieces(package,ticket: int,portion: float,span: float) -> bool:
	for i in package.pieces.size():
		var piece=await incremental_scene.instantiate(package.pieces[i],prepared_map.get_node(package.parents[i]),self,ticket)
		if ticket!=generation or not is_instance_valid(piece): return false
		progress.value=40.+(portion+float(i+1)/package.pieces.size()*span)*35.
		if Time.get_ticks_usec()-assembly_budget_start>=FRAME_BUDGET_US:
			await get_tree().process_frame; assembly_budget_start=Time.get_ticks_usec()
			if ticket!=generation: return false
	return ticket==generation
func prepare_legacy_navigation(prepared_map: Node3D):
	load("res://scripts/campaign/huaiyin_water_facilities.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_hospital.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_parcel_layout.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_sewer_layout.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_pond.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_landscape.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_bus_stop.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_pizza_layout.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_metro_layout.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_apartment.gd").prepare_navigation(prepared_map)
	load("res://scripts/campaign/huaiyin_courtyard.gd").prepare_navigation(prepared_map)
func finish_neighborhood(ticket: int,trace):
	# All mutations remain on the main thread, with event-loop turns between
	# bounded steps. Visibility tests need the map shown; its viewport is 3D-off.
	# Directional lights reach the distant menu too. Exclude its render layer
	# before making any prepared world visible; local lights cannot reach it.
	for light in prepared_map.find_children("*","DirectionalLight3D",true,false):
		light.light_cull_mask&=~load("res://scripts/menu_stage.gd").RENDER_LAYER
	prepared_map.show()
	queue_surfaces()
	var preparation=load("res://scripts/campaign/neighborhood_preparation.gd")
	var steps=[] if prepared_map.get_meta("prepared_runtime_layout",false) else preparation.layout_steps(prepared_map)
	var budget_start=0
	for i in steps.size():
		caption.text="槐荫里 · 房间"
		progress.value=75.0+float(i)/steps.size()*4.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await get_tree().process_frame
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		if i==1:
			if not await load("res://scripts/campaign/community_scene.gd").apply_async(prepared_map,self,ticket): return
		elif i==2 and not load("res://scripts/campaign/offline_preparation.gd").available():
			if not await load("res://scripts/campaign/shared_home.gd").prepare_async(prepared_map,self,ticket): return
		else: steps[i].call()
		trace.mark("layout_step_"+str(i))
	steps=load("res://scripts/campaign/native_cabinet_layout.gd").preparation_steps(prepared_map)
	budget_start=0
	for i in steps.size():
		caption.text="槐荫里 · 家具"
		progress.value=79.0+float(i)/steps.size()*3.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await get_tree().process_frame
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		steps[i].call()
		trace.mark("cabinet_step_"+str(i))
	prepared_map.set_meta("prepared_runtime_layout",true)
	# Instantiate one resident per event-loop turn; activation still assigns
	# homes, interaction areas and chapter state in create_npc().
	static_ready=true
	if ticket!=generation: return
	var residents=[]
	for i in load("res://scripts/campaign/residential_cast.gd").SKINS.size():
		caption.text="槐荫里 · 邻居"
		await get_tree().process_frame
		if ticket!=generation: return
		var actor=resources[load("res://scripts/campaign/residential_cast.gd").scene(i)].instantiate()
		prepared_map.add_child(actor); residents.append(prepared_map.get_path_to(actor))
	prepared_map.set_meta("prepared_residents",residents)
	steps=[] if prepared_map.get_meta("prepared_runtime_render",false) else preparation.render_steps(prepared_map)
	budget_start=0
	for i in steps.size():
		caption.text="槐荫里 · 楼道"
		progress.value=82.0+float(i)/steps.size()*4.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await get_tree().process_frame
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		if i==2 and not load("res://scripts/campaign/offline_preparation.gd").available():
			await load("res://scripts/campaign/interior_surface_stability.gd").apply_async(prepared_map,self,ticket)
			if ticket!=generation: return
		else: steps[i].call()
		trace.mark("render_step_"+str(i))
	# Refresh paint on cached and freshly assembled maps before shader warmup.
	load("res://scripts/campaign/huaiyin_manhole_paint.gd").apply(prepared_map)
	prepared_map.set_meta("prepared_runtime_render",true)
	await get_tree().physics_frame
	if ticket!=generation: return
	await get_tree().process_frame
func drain_requests():
	for asset in pending_requests.keys():
		while ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		var status=ResourceLoader.load_threaded_get_status(asset)
		if status in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
			var loaded=ResourceLoader.load_threaded_get(asset)
			if loaded!=null: resources[asset]=loaded
		pending_requests.erase(asset)
	# Early cancellation can happen before prepare_resources awaits the
	# inventory worker. A restart or shutdown must also collect that job.
	var cache=load("res://scripts/campaign/startup_scene_cache.gd")
	if cache.task>=0: await cache.check(self,generation)

func back_out():
	if plate.cancel_label.is_empty(): return
	if game.phase=="menu":
		game.menu_stage.props.rearm_entry()
		# Relinquish the foreground without discarding work. A click in this
		# same frame can claim the job again; only its own request may enter.
		if foreground_claimed:
			finish(false,true)
			foreground_claimed=false
		elif busy: cancel()
		return
	if not busy: return
	if game.authority:
		# The host may cancel staging, not roll back an active campaign.
		if game.phase=="lobby" and not lobby_destination.is_empty(): cancel()
	elif game.phase in ["lobby","playing"]:
		# The host can have handed over the round but not the spawn yet.
		# stop() retires both generations before the next poll.
		game.return_menu()
		game.menu_stage.present_network(game.hud,"join")

func cancel():
	# Synchronous cancellation must suspend partial callbacks before model/public
	# revert. Deferred tree/skin work may still arrive before queue_free flushes.
	if activation_model!=null and is_instance_valid(prepared_map): defer_prepared_signals(prepared_map)
	restore_activation_context()
	generation+=1
	preloading=false; foreground_claimed=false; startup_complete=false; static_ready=false; waiting_for_start=false
	finish(false)
func discard_initial_entities_for_resume():
	if not is_instance_valid(prepared_map) or not prepared_map.has_meta("startup_activation"): return
	var activation: Dictionary=prepared_map.get_meta("startup_activation")
	# Only exact references recorded by this completed preparation are eligible.
	# Continue keeps map geometry/navigation/light/sensors, then the original boot
	# creates its saved-state residents and furniture once.
	for node in activation.get("resident_nodes",[]):
		if not is_instance_valid(node) or node.get_parent()!=prepared_map or not node.has_meta("resident_index"): continue
		var index=int(node.get_meta("resident_index"))
		if index<0 or index>=6: continue
		prepared_map.remove_child(node); node.queue_free()
	var group=activation.get("furniture_group")
	if is_instance_valid(group) and group.get_parent()==prepared_map and prepared_map.get_node_or_null("FurnitureInteractions")==group:
		prepared_map.remove_child(group); group.queue_free()
	prepared_map.remove_meta("startup_activation")
	# If the second real save read fails, a later New uses normal fresh activation,
	# rather than claiming the now-discarded initial entity cache.
	prepared_initial={}
func take_map(path: String) -> Node3D:
	if path!=prepared_path or not is_instance_valid(prepared_map): return null
	var result=prepared_map; prepared_map=null; prepared_path=""
	relocate_prepared_map(result)
	result.show(); result.process_mode=Node.PROCESS_MODE_INHERIT
	if result.has_meta("startup_deferred_skeletons"): restore_prepared_signals(result)
	return result

func relocate_prepared_map(result: Node3D):
	var sensor=game.campaign.handbook.phone.camera_app
	if result.get_parent()!=game.campaign:
		if is_instance_valid(sensor): sensor.begin_prepared_transfer(result)
		# Reparenting exits the tree. Preserve the suburb's dedicated navigation
		# RID so its exit hook cannot release a map still referenced by links.
		var navigation=result.get_node_or_null("Navigation")
		var neighborhood_map=RID()
		if is_instance_valid(navigation) and navigation.get_script()==load("res://scripts/world/neighborhood_navigation.gd"):
			neighborhood_map=navigation.neighborhood_map; navigation.neighborhood_map=RID()
		result.reparent(game.campaign,true)
		if neighborhood_map.is_valid():
			navigation.neighborhood_map=neighborhood_map; navigation.set_navigation_map(neighborhood_map)
	if is_instance_valid(sensor): sensor.rebind_prepared_world(result)
	if is_instance_valid(staging_view): staging_view.queue_free(); staging_view=null
func discard_map():
	prepared_initial={}; activating_prepared=false
	if is_instance_valid(prepared_map):
		if is_instance_valid(game.campaign.handbook.phone.camera_app): game.campaign.handbook.phone.camera_app.discard_prepared(prepared_map)
		prepared_map.queue_free(); prepared_map=null
	prepared_path=""
	if is_instance_valid(staging_view): staging_view.queue_free(); staging_view=null
func finish(playing: bool,keep_prepared: bool=false):
	if is_instance_valid(panel): panel.modulate.a=1.
	if is_instance_valid(plate): plate.cancel_label=""
	if not lobby_destination.is_empty():
		lobby_destination=""; lobby_preparing=false
		if not playing and game.authority and game.phase=="lobby": game._sync_lobby()
	var background_only=preloading and not foreground_claimed and not busy
	if keep_prepared and not preloading and not playing and is_instance_valid(prepared_map): prepared_map.hide()
	resume_background()
	if not keep_prepared: discard_map()
	if background_only: hide(); return
	busy=false; game.ui_block=false
	if playing:
		progress.value=100
		if game.campaign.active: game.campaign.refresh_loaded_hud()
	hide()
	if not playing and game.phase=="menu" and is_instance_valid(game.hud.menu_controls): game.hud.menu_controls.show()
	if playing: game.pointer.begin_play()
	else: game.pointer.refresh()
