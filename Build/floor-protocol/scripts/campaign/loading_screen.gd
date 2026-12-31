extends CanvasLayer
signal static_scene_prepared(map: Node3D)
## Resource parsing runs in ResourceLoader's worker; scene-tree mutation stays
## on the main thread. Strong references keep warmed resources in the cache.
var game
var busy=false:
	set(value):
		busy=value
		if is_instance_valid(startup_indicator): startup_indicator.refresh()
var generation=0
var resources={}
var pending_requests={}
# The save can bring a physically late page forward. The progress bar
# follows this ticket's read positions, never the page's filename.
var page_positions={}
const ScriptBatch=preload("res://scripts/loading_scripts.gd")
const Cache=preload("res://scripts/campaign/startup_scene_cache.gd")
var room_archive=preload("res://scripts/campaign/room_view_cache.gd").new()
const GRASS_DITHER="res://assets/BinbunGrass/src/shader/util/dither.gdshaderinc"
const FLOOR="res://scenes/floor_07.tscn"
const PLATFORM="res://scenes/metro_platform.tscn"
var script_job
# During source assembly there is still only one GDScript reader. The
# independent media batch (in script_job) reads imported assets, not code.
var story_job: ScriptBatch
var common_reader: ScriptBatch
# Number of street scripts ahead of the ordinary shared read. The queue
# belongs to common_reader; cancellation never hands its count to a new job.
var common_street_prefix=0
var pattern_task=-1
# A cancelled ticket stops writing to the scene immediately. The original
# coroutine still owns the one join of its private mesh builders.
var fitting_groups={}
var fitting_patterns={}
var panel: ColorRect
var plate
var caption: Label
var progress: ProgressBar
var prepared_map: Node3D
# Only a foreground source entry can own this pass. It builds the real,
# disabled tree while the story compiler and the single media reader run.
class SourcePass:
	var base=0.
	var pieces=0.
	var complete=false
	var pieces_done=false
	var fitting=false

var source_pass: SourcePass
var prepared_path=""
var startup_complete=false
var facility_slice=""
var early_started_us=0
var prepared_initial={}
var activating_prepared=false
var activation_previous={}
var activation_model
var activation_ticket=-1
var preloading=false:
	set(value):
		preloading=value
		if is_instance_valid(startup_indicator): startup_indicator.refresh()
var foreground_claimed=false:
	set(value):
		foreground_claimed=value
		if is_instance_valid(startup_indicator): startup_indicator.refresh()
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
var startup_indicator
# Menu work leaves room for rendering/input. The opaque curtain can spend
# more of each frame on assembly without sleeping at the old 30 FPS cap.
var FRAME_BUDGET_US: int:
	get:
		if busy or foreground_claimed: return 10000
		return 450 if Time.get_ticks_usec()<input_until_us else desk_slice
var incremental_scene=load("res://scripts/campaign/incremental_scene.gd").new()
var preparation_save_attempts=0
var player_motion_warmed=false
var prepared_player_detail: Mesh
var prepared_player_idle: WeakRef
var integrated_pipelines=false
var shadow_mode_submitted=false
var equipment_profile=[]
var startup_package_path=""
var assembly_budget_start=0
var static_ready=false
var waiting_for_start=false
var runtime_ready=false
var facility_runtime_only=false
var startup_media=[]
# The shared entry may outlive its progress sheet. A replacement may start
# once both the script batch and the single scene read have been collected.
const Runtime=preload("res://scripts/campaign/startup_runtime.gd")
const RUNTIME=Runtime.DEPENDENCIES
const RECEPTION=["intake","safe_night","morning"]
const DISPATCH="res://scenes/campaign_facilities.tscn"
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
# The shell pulls in hundreds of textures or shared prepared resources.
# A single threaded request leaves no cancellation point until the dependency
# graph has been uploaded. Keep one reader and pin each dependency until
# the shell has reused it. ScriptBatch checks cancellation between files.
class StreetRead extends ScriptBatch:
	const CollisionStream=preload("res://scripts/campaign/street_collision_stream.gd")
	var source_shell=""
	var stream: CollisionStream
	var trace_collision="--profile-loading" in OS.get_cmdline_user_args()
	var physics_tick=Engine.get_physics_frames()
	var submitted_tick=-1

	# Only the main thread grants a new slot. Polling several times in
	# one physics tick or missing a few frames never banks extra work.
	func set_paused(value: bool):
		if not value:
			lock.lock()
			physics_tick=Engine.get_physics_frames()
			lock.unlock()
		super.set_paused(value)

	func load_uncached(path: String) -> Resource:
		if not source_shell.is_empty() and path!=source_shell:
			if not stream:
				stream=CollisionStream.new()
				stream.prepare(source_shell,trace_collision)
			lock.lock()
			var tick=submitted_tick if paused or cancelled else physics_tick
			lock.unlock()
			if submitted_tick!=tick:
				submitted_tick=tick
				stream.advance()
		return super.load_uncached(path)

	func read(paths: Array,profile: bool) -> Dictionary:
		var shell=paths[0]
		var files=[]
		for dependency in ResourceLoader.get_dependencies(shell):
			var path=dependency.split("::")[-1]
			if not path.begins_with("res://") or ResourceLoader.has_cached(path): continue
			var shared=path.begins_with("res://assets/prepared/startup_") and "/shared_" in path
			if shared or path.get_extension().to_lower() in ["png","jpg","jpeg"]:
				files.append(path)
		files.append(shell)
		var result=super.read(files,profile)
		if stream:
			stream.finish(result.has(shell))
			stream=null
		# The loaded shell owns its textures. Keep partial results for the
		# main thread to retire on cancellation, just like a cancelled read.
		if result.has(shell): return {shell:result[shell]}
		return result

const SCENES=["res://scenes/neighborhood/huaiyin_v6.scn","res://scenes/safe07_intake.tscn"]
# The host advertises a destination, never a client-supplied resource path.
# Until the actual round arrives this is only a static, disabled scene. It
# cannot advance the clock, write a save, assign a bed or grant readiness.
const LOBBY_SCENES={"loading_home":SCENES[0],"loading_intake":SCENES[1]}
var lobby_destination=""
var lobby_preparing=false
var arrival_film
var departing_street: Node3D
var departing_heat: SubViewport

func project_arrival():
	if is_instance_valid(arrival_film): return
	arrival_film=load("res://scripts/campaign/safe07_film.gd").new()
	add_child(arrival_film)
	arrival_film.mount(game)
	panel.hide()

func gate_approach(remaining: float,waiting: bool=false):
	if busy or preloading or foreground_claimed or game.phase!="playing" or game.quitting: return
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled: return
	if waiting:
		if is_instance_valid(arrival_film):
			arrival_film.hide()
			hide()
		return
	project_arrival()
	arrival_film.approach(remaining)
	show()

func leave_street(previous: Node3D):
	crossing("intake","槐荫里")
	if is_instance_valid(arrival_film) and arrival_film.phase==arrival_film.LATCHED:
		departing_street=previous
		var camera=game.campaign.handbook.phone.camera_app
		if is_instance_valid(camera): departing_heat=camera.take_street_heat(previous)
	else: previous.queue_free()
	release_street_pages(generation)

# An actual street -> intake handoff consumes the street. Do not evict
# pages from a cancelled entry or a map still waiting behind the desk.
# Retain the validated index and shared templates. A later new game reads
# missing pages through the usual ordered reader, never from a stale tree.
func release_street_pages(ticket: int):
	var index=resources.get(startup_package_path)
	if not index or index.pages.is_empty(): return
	var pages: PackedStringArray=index.pages
	var released=0; var peak=0; var total=0; var at=0
	while at<pages.size():
		await get_tree().process_frame
		if ticket!=generation or game.phase!="playing" or preloading or game.quitting: return
		var start=Time.get_ticks_usec()
		while at<pages.size():
			if resources.erase(pages[at]): released+=1
			at+=1
			if Time.get_ticks_usec()-start>=900: break
		var span=Time.get_ticks_usec()-start
		peak=maxi(peak,span); total+=span
	if "--profile-loading" in OS.get_cmdline_user_args():
		print("STREET_EVICT pages=",released," total_ms=",total/1000.," peak_slice_ms=",peak/1000.)

# The retired map leaves the physics world in one piece. Destroying the
# entire district in one delete-queue flush can stall the projector for
# seconds. Walk the detached tree from the leaves up, on the main thread.
func clear_street_slice(profile: bool):
	var until=Time.get_ticks_usec()+(3200 if arrival_film.phase==arrival_film.SHOWING else 11000)
	# The phone's old thermal viewport can hold as many proxies as the
	# live district has mesh instances. Both trees share the same budget.
	var root: Node=departing_heat if is_instance_valid(departing_heat) else departing_street
	var node: Node=root
	while is_instance_valid(node):
		while node.get_child_count()>0: node=node.get_child(-1)
		var parent=null if node==root else node.get_parent()
		var label=str(node.name,"/",node.get_class()) if profile else ""
		var start=Time.get_ticks_usec() if profile else 0
		node.free()
		if profile and Time.get_ticks_usec()-start>50000:
			print("ARRIVAL_DRAIN ",label," parent=",parent," ms=",(Time.get_ticks_usec()-start)/1000.)
		node=parent
		if Time.get_ticks_usec()>=until: break

func discard_street():
	for root in [departing_heat,departing_street]:
		if not is_instance_valid(root): continue
		if root.is_inside_tree(): root.queue_free()
		else: root.free()
	departing_heat=null
	departing_street=null

func _exit_tree():
	discard_street()

func retire_arrival():
	discard_street()
	if not is_instance_valid(arrival_film): return
	arrival_film.retire()
	arrival_film=null
	panel.show()

# Live map changes commit the roster, spawn and save synchronously. Only
# presentation may yield; never delay or repeat that authoritative commit.
func crossing(place: String,from: String,in_car: bool=false):
	if busy or preloading or foreground_claimed or game.phase!="playing" or game.quitting: return
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled: return
	generation+=1
	busy=true; game.ui_block=true; game.pointer.suspend()
	if in_car:
		# The closed, dimly lit car is the visual bridge. Still apply the
		# normal input and navigation fence; no generic travel card here.
		complete_crossing.call_deferred(generation,place)
		return
	plate.present(place,from,true)
	plate.cancel_label=""
	caption.text={"intake":"核对接待名单","facility":"确认通行路线","metro":"开启站台照明"}[place]
	# Only home -> intake via a completed train trip. Continue, joining
	# mid-round and the other live transfers use their normal sheets.
	var view=game.campaign.public
	if place=="intake" and view.get("stage")=="intake" and "E-02" in view.get("five_day",{}).get("history",[]):
		project_arrival()
		arrival_film.latch()
		pause_background()
	else: retire_arrival()
	show()
	# Modal teardown and navigation refresh can run in this same tick.
	complete_crossing.call_deferred(generation,place)

func complete_crossing(ticket: int,place: String):
	if ticket!=generation: return
	game.ui_block=true
	var timing=preload("res://scripts/campaign/loading_trace.gd").new("arrival") if is_instance_valid(departing_street) else null
	if is_instance_valid(departing_street):
		# A final deferred skeleton update can still fire after tree exit.
		defer_prepared_signals(departing_street)
		departing_street.get_parent().remove_child(departing_street)
		timing.mark("detach")
	await get_tree().process_frame
	if ticket!=generation: return
	if place=="facility" and game.authority:
		while ticket==generation and game.phase=="playing" and (not game.nav_ready or game.nav_subway_enabled!=game.subway.enabled):
			await get_tree().process_frame
	elif place=="intake":
		if timing: timing.mark("settle")
		if is_instance_valid(departing_heat):
			var at=Time.get_ticks_usec()
			departing_heat.get_parent().remove_child(departing_heat)
			if timing.enabled: print("ARRIVAL_THERMAL detach_ms=",(Time.get_ticks_usec()-at)/1000.)
		# The existing covered street -> intake transition is the last safe
		# boundary before the lift. No construction during a playable tick.
		if not game.facility_ready:
			if not await finish_intake_floor(ticket): return
			if timing: timing.mark("facility")
		await finish_sensors(ticket)
		if ticket!=generation: return
		if timing: timing.mark("sensors")
		if is_instance_valid(arrival_film): arrival_film.roll()
		while ticket==generation and is_instance_valid(arrival_film):
			if is_instance_valid(departing_street) or is_instance_valid(departing_heat):
				var heat=is_instance_valid(departing_heat)
				clear_street_slice(timing.enabled)
				if heat and not is_instance_valid(departing_heat) and timing.enabled:
					print("ARRIVAL_THERMAL retired_frame=",Engine.get_frames_drawn())
				if not is_instance_valid(departing_street): timing.mark("retired")
			elif arrival_film.phase==arrival_film.CLOSED: break
			await get_tree().process_frame
	if ticket!=generation: return
	await first_sight(ticket)
	if ticket!=generation: return
	hide(); panel.modulate.a=1.
	retire_arrival()
	busy=false
	var chapter=game.campaign
	game.ui_block=chapter.active and is_instance_valid(chapter.panel) and chapter.panel.visible
	game.pointer.resume_from_ui()

func remote_curtain(path: String):
	cancel()
	busy=true; game.ui_block=true; game.pointer.suspend()
	plate.present("intake" if path==SCENES[1] else "home","联机大厅")
	show(); pause_background()
	plate.cancel_label="离开房间"
	caption.text="核对接待名单" if path==SCENES[1] else "正在同步街区 · 读取地图"
	progress.value=0

func stage_lobby(status: String):
	if game.authority or game.phase!="lobby": return
	if status not in LOBBY_SCENES:
		if not lobby_destination.is_empty(): cancel()
		return
	if status==lobby_destination: return
	remote_curtain(LOBBY_SCENES[status])
	lobby_destination=status; lobby_preparing=true
	var ticket=generation
	if story_job or script_job!=null or not pending_requests.is_empty(): await drain_requests()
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
	remote_curtain(path)
	var ticket=generation
	if story_job or script_job!=null or not pending_requests.is_empty(): await drain_requests()
	if ticket!=generation: return false
	return await prepare_resources(path,ticket,assemble)

# A shared script lane owns all entry paths. The audio/media lane reads
# resources only; scripts and live nodes never touch that worker. The hints
# may be abandoned between files, but never before the required field audio.
# Some later saves need additional script-backed validators. Resolve them
# on the *same* compiler as the book model, never in a drawing callback.
# Publish only completed values. The normal tray still reopens each path
# and compares bytes before reusing a snapshot (including the backup).
class DeskServices extends ScriptBatch:
	var development=false
	var catalogue={}

	func read(paths: Array,profile: bool) -> Dictionary:
		var prefix=Runtime.CATALOG.size()
		var types=super.read(paths.slice(0,prefix),profile)
		if count()!=prefix: return types
		var at=Time.get_ticks_usec()
		var model=types[Runtime.MODEL]
		var reader=model.new()
		reader.save_path=model.initial_slot(development)
		reader.entry_reads={}
		var records=preload("res://scripts/shift_archive.gd").read_books(reader)
		if profile:
			print("ENTRY_BOOKS slots=",reader.entry_reads.size()," read_ms=",(Time.get_ticks_usec()-at)/1000.)
		lock.lock()
		catalogue={"slot":reader.save_path,"reads":reader.entry_reads,"records":records}
		lock.unlock()
		types.merge(super.read(paths.slice(prefix),profile))
		return types

	func take_books() -> Dictionary:
		lock.lock()
		var result=catalogue
		catalogue={}
		lock.unlock()
		return result

class DeskMedia extends ScriptBatch:
	var hints: Array
	var required=0
	var bleed: AudioStreamWAV
	func read(paths: Array,profile: bool) -> Dictionary:
		# Generate the original pneumatic take on this same worker, not on
		# the first interactive frame after its audio bank arrives.
		bleed=preload("res://scripts/campaign/safe07_fault_sound.gd").bleed()
		var bank=super.read(paths,profile)
		if not fault.is_empty() or hints.is_empty(): return bank
		read_ahead=true
		bank.merge(super.read(hints,false))
		return bank

var media_hints=PackedStringArray()
var desk_media: DeskMedia
var service_error=false
var desk_slice=1400
var last_desk_us=0
var input_until_us=0
var slow_until_frame=0

func desk_input(event: InputEvent):
	if not preloading or foreground_claimed or busy: return
	if event is InputEventMouseMotion:
		if event.relative.is_zero_approx(): return
	elif not event.is_pressed(): return
	input_until_us=Time.get_ticks_usec()+110000

func _process(_delta):
	if story_job: story_job.set_paused(hold_background_read())
	if script_job is ClinicRead or script_job is FittingRead: script_job.set_paused(hold_background_read())
	if not preloading or foreground_claimed or busy:
		last_desk_us=0
		return
	var now=Time.get_ticks_usec()
	if last_desk_us:
		var gap=now-last_desk_us
		var target=maxi(16667,1000000/Engine.max_fps) if Engine.max_fps>0 else 16667
		if gap>target+1750:
			desk_slice=maxi(450,desk_slice-350)
			if gap>target+6500: slow_until_frame=Engine.get_process_frames()+2
		elif gap<target+500: desk_slice=mini(1900,desk_slice+75)
	last_desk_us=now

# Yield between actual main-thread slices, including nested builders.
# Never gate joins or shutdown: a retired generation must still drain.
func next_work_frame(ticket: int):
	await get_tree().process_frame
	while ticket==generation and hold_background_read(): await get_tree().process_frame

func quality_slice(ticket: int) -> int:
	if ticket!=generation: return 5000
	if hold_background_read(): return 0
	# Shadow setup already shares these draws with the material walker.
	return 5000 if busy or foreground_claimed else maxi(200,FRAME_BUDGET_US/3)

func service_boundary(ticket: int) -> bool:
	if not foreground_claimed:
		await next_work_frame(ticket)
	return ticket==generation and not game.quitting

func prepare_desk(ticket: int) -> bool:
	# Keep the first presentation frame free of compiler and scene work.
	await RenderingServer.frame_post_draw
	if ticket!=generation or game.quitting: return false
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("desk_services")
	var profile="--profile-loading" in OS.get_cmdline_user_args()
	Cache.begin_check()
	var types=DeskServices.new()
	types.development=game.boot_args.has("--development")
	if types.start(Runtime.SERVICES,profile)!=OK: return false
	script_job=types
	var streams=game.sound.field_streams()
	var files=DeskMedia.new()
	files.hints=Array(media_hints)
	files.required=streams.size()
	if files.start(streams)!=OK:
		types.cancel()
		while not types.collect(resources): await get_tree().process_frame
		if script_job==types: script_job=null
		return false
	desk_media=files
	var refs={}
	var ready=false
	var media_ready=false
	var desk_shell=""
	while ticket==generation and not (ready and media_ready):
		var pause=hold_background_read()
		if not ready:
			types.set_paused(pause)
			ready=types.collect(resources)
			read_progress(4.*types.count()/Runtime.SERVICES.size())
		if desk_slot.is_empty() and not pause and types.count()>=Runtime.CATALOG.size():
			open_catalog(types)
		# Stream just the selected residential shell alongside the remaining
		# compiler work. Never race a second file reader or a shell script.
		var residential=not desk_slot.is_empty() and not Cache.recording and desk_stage=="home" and types.count()>=Runtime.CATALOG.size()+Runtime.SHELL_TYPES.size()
		if not media_ready:
			files.set_paused(pause)
			if (ready or residential) and files.count()>=files.required: files.cancel()
			media_ready=files.collect(refs)
			# collect() has joined the worker. Release its slot before the
			# street reader can claim it; refs still holds the audio bank.
			if media_ready and desk_media==files: desk_media=null
		if (residential and media_ready and desk_shell.is_empty() and not pause
				and (Cache.checked or Cache.task>=0 and WorkerThreadPool.is_task_completed(Cache.task))):
			var prepared=await Cache.check(self,ticket)
			if ticket!=generation: return false
			# The validated index owns the same shell for every home save.
			# Read it during service compilation, but order its pages only
			# after the accepted volume supplies the player's position.
			desk_shell=Cache.path() if prepared else PACKAGE
			if pending_requests.is_empty():
				var status=request_resources([desk_shell],0)
				if status==OK and profile:
					print("ENTRY_INDEX_READ" if prepared else "ENTRY_SOURCE_READ"," engine_ms=",Time.get_ticks_msec()," stage=desk")
		var street=pending_requests.get(desk_shell)
		if street is StreetRead: street.set_paused(pause)
		if not (ready and media_ready): await get_tree().process_frame
	if ticket!=generation: return false # retirement owns both joins
	if script_job==types: script_job=null
	if not types.fault.is_empty() or files.count()<files.required:
		push_error("Desk service load failed: "+types.fault+" "+files.fault)
		return false
	media_hints.clear()
	trace.mark("scripts")
	if desk_slot.is_empty(): open_catalog(types)
	if not await service_boundary(ticket): return false
	game.sound.install_field_audio(refs,files.bleed)
	trace.mark("audio")
	if not await service_boundary(ticket): return false
	game.install_world()
	trace.mark("world")
	if not await service_boundary(ticket): return false
	game.install_field()
	trace.mark("hud")
	if not await service_boundary(ticket): return false
	game.install_chapter()
	trace.mark("chapter")
	# Keep speculative media only through the common reader. Its normal
	# drain (including shutdown) retires these references.
	preload_common(refs)
	return true

# A click can arrive before even the save validator has compiled. Claim
# exactly this job, show a cancellable curtain on the press, and return to
# the existing slot chooser/entry code without spawning a second loader.
func claim_desk(books_only: bool=false) -> bool:
	if busy or foreground_claimed or game.quitting or game.phase!="menu": return false
	if desk_ready(books_only): return true
	if not preloading: startup()
	if not preloading: return false
	var ticket=generation
	claim_serial+=1
	var request=claim_serial
	foreground_claimed=true; game.ui_block=true; game.pointer.suspend()
	# A fast chooser can select a record before the field services exist.
	# Keep the same destination through the handoff to begin().
	var place="facility" if desk_stage=="facility" else "intake" if desk_stage in RECEPTION else "home"
	plate.present(place,"值班室")
	if books_only: caption.text="核对调查记录"
	elif place=="facility": caption.text="恢复设施记录"
	elif place=="intake": caption.text="核对接待名单"
	else: caption.text="槐荫里 · 准备入住"
	plate.cancel_label="返回值班室"
	show(); pause_background()
	while ticket==generation and foreground_claimed and request==claim_serial and preloading and not desk_ready(books_only):
		await get_tree().process_frame
	if ticket!=generation or not foreground_claimed or request!=claim_serial: return false
	finish(false,true)
	foreground_claimed=false
	return not service_error and desk_ready(books_only) and not game.quitting

var desk_slot=""
var desk_target=""
var desk_stage=""

func desk_ready(books_only: bool) -> bool:
	return is_instance_valid(game.campaign) or books_only and not desk_slot.is_empty()

func active_slot() -> String:
	return game.campaign.model.save_path if is_instance_valid(game.campaign) else desk_slot

func open_catalog(types: DeskServices):
	var catalog=types.take_books()
	if catalog.is_empty(): return
	desk_slot=catalog.slot
	archive_reads=catalog.reads
	preload("res://scripts/bloodlines_menu.gd").sync_resume(game.menu_stage,catalog.records)
	if "--profile-loading" in OS.get_cmdline_user_args(): print("ENTRY_CATALOG engine_ms=",Time.get_ticks_msec()," target=",desk_stage)

func preload_common(media_refs: Dictionary={}):
	# Join the service readers before scheduling the shared types. Keep
	# packed scenes on the asset lane:
	# a second scene reader could register the same geometry concurrently.
	Cache.begin_check()
	if background_pipelines() and not Cache.recording: room_archive.open_device()
	var job=ScriptBatch.new()
	job.media_refs=media_refs
	# Never hold the menu for speculative work. The normal drain on
	# entry/quit joins this job; any missing resource is retried on demand.
	var paths=Runtime.SHARED
	common_street_prefix=0
	# Only the confirmed source-home path already has the shell in flight.
	# Resolve its attachments before the phone and facility controllers,
	# so we can attach the street while those controllers compile.
	if pending_requests.get(PACKAGE) is StreetRead and desk_stage=="home" and background_pipelines() and not Cache.recording:
		paths=Runtime.NEIGHBORHOOD+Runtime.SHARED
		common_street_prefix=Runtime.NEIGHBORHOOD.size()
	if job.start(paths,"--profile-loading" in OS.get_cmdline_user_args())==OK:
		script_job=job; common_reader=job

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
	if asset.ends_with("courtyard_garden.scn") or asset.contains("/huaiyin-v6-courtyard-") or asset.ends_with("park_lodges.scn"): return "庭院"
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
func select_save_path(path: String,stage: String="home"):
	desk_target=path
	desk_stage=stage
	if not is_instance_valid(game.campaign):
		desk_slot=path
		return
	# A menu click may land while the staged street has borrowed chapter.model.
	# Bind the real chapter too, so finishing or cancelling the warm-up cannot
	# put the player back into the archive they just chose to preserve.
	if activation_model!=null and game.campaign.model==activation_model:
		activation_previous.model.save_path=path
	game.campaign.model.save_path=path

# Only a priority hint. The authoritative pose still goes through migration,
# a physics sync and the normal collision / refuge checks on activation.
var entry_focus: Variant=null
var entry_passenger=false

func remember_entry(saved):
	entry_focus=focus_for(saved)
	entry_passenger=false
	if not saved or saved.data.get("stage","")!="home": return
	var story=saved.data.get("five_day",{})
	match story.get("event",""):
		"D1-05": entry_passenger=not story.get("done",{}).has("rest") and not saved.has_fact("five_borrowed_floor")
		"D3-03": entry_passenger=not story.get("done",{}).has("gather") and not saved.has_fact("five_borrowed_stop")

func focus_for(saved) -> Variant:
	if saved==null or saved.data.get("stage","")!="home": return null
	var member=saved.data.get("members",{}).get(game.reconnect_token.sha256_text(),{})
	var point=member.get("position",[])
	if member.get("stage","")!="home" or not point is Array or point.size()!=3: return null
	for value in point:
		if not (value is float or value is int) or not is_finite(float(value)): return null
	return Vector3(point[0],point[1],point[2])-game.campaign.ORIGIN

# Scoped to the chooser/entry, never a persistent copy of a player's save.
var archive_reads={}
func resume_reader():
	var model=game.campaign.State if is_instance_valid(game.campaign) else ResourceLoader.get_cached_ref(Runtime.MODEL)
	var saved=model.new()
	saved.entry_reads=archive_reads
	saved.save_path=active_slot()
	return saved

# A threaded scene read cannot be cancelled once submitted. Give the desk
# its first interaction before starting the street, and keep the GPU free
# while editing graphics or confirming exit. Start claims the job instantly.
func hold_background_read() -> bool:
	if not preloading: return false
	if game.quitting: return true
	if foreground_claimed or busy or game.phase!="menu": return false
	if game.menu_stage.pending_action in ["new","continue","chair"]: return false
	if game.hud.modal=="settings" or game.menu_stage.page=="exit" or game.menu_stage.transition_busy: return true
	if game.menu_stage.pending_action!="": return true
	var frame=Engine.get_process_frames()
	if frame<slow_until_frame: return true
	return Time.get_ticks_usec()<input_until_us and frame%3!=0

# A click starts the camera move 300 ms before the sheet opens. Signal
# existing jobs now; the normal polling path resumes them when it closes.
func pause_desk_readers():
	if not hold_background_read(): return
	if story_job: story_job.set_paused(true)
	if script_job: script_job.set_paused(true)
	if desk_media: desk_media.set_paused(true)
	for reader in pending_requests.values():
		if reader is ScriptBatch: reader.set_paused(true)

func startup(force_residential: bool=false) -> bool:
	if busy or preloading or startup_complete or game.phase!="menu" or game.quitting: return false
	if is_instance_valid(game.campaign) and game.campaign.active: return false
	generation+=1
	var ticket=generation
	integrated_pipelines=not Cache.recording and background_pipelines() and RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	preloading=true; foreground_claimed=false; startup_complete=false; player_motion_warmed=false; static_ready=false; waiting_for_start=false
	caption.text="槐荫里 · 准备入住"; progress.value=0
	if not is_instance_valid(game.campaign):
		service_error=false
		if not await prepare_desk(ticket):
			if ticket==generation:
				preloading=false
				service_error=true
				game.hud.notify("调查资料读取失败，请重试。",8)
			return false
	if not force_residential:
		# The most recent book may not be slot 01. Use its pose to order the
		# read, never as authority to bind a player or change their active file.
		var saved=resume_reader()
		var loaded=saved.load_game(desk_target) if not desk_target.is_empty() else saved.load_game()
		remember_entry(saved if loaded else null)
		if loaded and (saved.data.stage in RECEPTION or saved.data.stage in ["facility","complete"]):
			preloading=false
			return false
	await get_tree().process_frame
	if ticket!=generation: return false
	# The desk may pass one validated index or one source shell, never
	# an in-flight page from a previous ticket.
	var common=common_reader
	common_reader=null
	var early_shell=common!=null and pending_requests.size()==1 and pending_requests.get(desk_street()) is StreetRead
	if story_job or script_job!=common or not (pending_requests.is_empty() or early_shell):
		common=null
		await _collect_reads()
	while ticket==generation and hold_background_read(): await get_tree().process_frame
	if ticket!=generation: return false
	var complete=await prepare_runtime(ticket,common,not Cache.recording and background_pipelines())
	if complete: complete=await prepare_startup(ticket)
	# Early platform/activation failures can precede the story barrier.
	# A cancelled generation already hands both readers to retirement.
	if ticket==generation and not complete and story_job: await join_story(ticket,false)
	if ticket!=generation: return false
	if not complete:
		if not fitting_scripts_ready(): runtime_ready=false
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

# Spend only unused media slots during the common script pass. The
# packed street and FBX files don't reference the meshes selected by
# _ready. The first (PocketPark) mesh is also the mandatory repair
# portrait; only that entry belongs in the persistent resource table.
class DetailRead extends ScriptBatch:
	var first=""
	var pins={}
	func collect(resources: Dictionary) -> bool:
		if not super.collect(pins): return false
		if pins.has(first): resources[first]=pins[first]
		return true

var street_details: DetailRead

func read_street_details(profile: bool) -> String:
	var avatar=ResourceLoader.get_cached_ref("res://scripts/staff_avatar.gd")
	if not avatar: return ""
	var paths=[]
	for skin in ["01","23_Female_Doctor","29_Female"]:
		paths.append(avatar.detail_path("cast/psx/Character_"+skin))
	if foreground_claimed and background_pipelines() and game.selected_skin.begins_with("cast/psx/Character_") and game.cast.allowed(game.selected_skin):
		var path=avatar.detail_path(game.selected_skin)
		if path not in paths: paths.append(path)
	var reader=DetailRead.new()
	reader.first=paths.front()
	if not ResourceLoader.exists(reader.first): return ""
	reader.read_ahead=true; reader.is_media_batch=true
	if reader.start(paths,profile)!=OK: return ""
	street_details=reader
	pending_requests[reader.first]=reader
	return reader.first

func release_street_details():
	if not street_details: return
	if "--profile-loading" in OS.get_cmdline_user_args():
		var retained=0
		var details=street_details.pins
		for path in details:
			var id=details[path].get_instance_id()
			details[path]=null
			var live=ResourceLoader.get_cached_ref(path)
			if live and live.get_instance_id()==id: retained+=1
		print("ENTRY_DETAILS loaded=",details.size()," retained=",retained)
	street_details=null

# The employee catalog and model manifest already belong to the desk.
# Only admit the same script-free FBX imports as startup_asset_paths.
# Never request a gameplay script to discover the rest of the registry.
func desk_staff() -> Array:
	var manifest=game.world.library.manifest
	var paths=[]
	for employee in game.cast.employees():
		var key=manifest.get("map_replacements",{}).get(employee.key,employee.key)
		var path=str(manifest.models.get(key,""))
		if path.get_extension().to_lower()=="fbx" and path not in paths and not resources.has(path):
			paths.append(path)
	return paths

# Cast imports share the existing serial resource lane. Waking the display
# thread for each small file can otherwise consume the whole story overlap.
const CAST_FORMATS=["glb","gltf","fbx","png"]
const CAST_BATCH=16

func request_imports(imports: Array,early_torch: String,desk: bool=false) -> Error:
	var first: String=imports.front()
	var files=[]
	if preloading and pending_requests.is_empty():
		for i in mini(CAST_BATCH,imports.size()):
			var path: String=imports[i]
			# The early list contains only catalog FBXs. After handoff
			# the full registry also admits the other imported media.
			if path==early_torch or path.get_extension().to_lower() not in CAST_FORMATS or (not desk and path not in startup_media): break
			files.append(path)
	if files.size()>1:
		var reader=ScriptBatch.new()
		reader.is_media_batch=true
		if reader.start(files,"--profile-loading" in OS.get_cmdline_user_args())==OK:
			pending_requests[first]=reader
			for i in files.size(): imports.pop_front()
			return OK
	# No thread available, or a regular scene request: keep the original
	# single-file route. The remaining files stay in their authored order.
	imports.pop_front()
	return request_resources([first],0)

func queue_cast(assets: Array) -> String:
	var early_torch=""
	startup_media=startup_asset_paths()
	# Only after the common reader has released the actual player types.
	# A direct boot without that reader keeps the later assembly probe.
	if integrated_pipelines and resources.has("res://scripts/player.gd"):
		prime_shadow_mode()
		if equipment_profile!=current_equipment_profile():
			early_torch=torch_path()
			if not resources.has(early_torch): assets.append(early_torch)
	# The imported cast is a large part of the prop batch. Its FBX
	# scenes have no attached scripts; read them like the GLTF models
	# while the story compiles. The shell and pages retain priority.
	for asset in startup_media:
		if asset.get_extension().to_lower() in CAST_FORMATS and asset!=early_torch and not resources.has(asset):
			assets.append(asset)
	if not resources.has(GRASS_DITHER): resources[GRASS_DITHER]=load(GRASS_DITHER)
	return early_torch

# Only a completed, successful cache check admits a prepared index.
# Keep this hint separate from startup_package_path until home is chosen.
func desk_street() -> String:
	return Cache.path() if Cache.checked and Cache.valid and not Cache.recording else PACKAGE

func prepare_runtime(ticket: int,common: ScriptBatch=null,overlap_story: bool=false) -> bool:
	if ticket!=generation: return false
	var facility_only=not preloading and plate.destination=="facility"
	var scripts=Runtime.ENTRY if overlap_story else RUNTIME
	if facility_only: scripts=Runtime.FACILITY
	elif not preloading and plate.destination=="intake": scripts=Runtime.INTAKE
	# Every completed runtime can enter a shift. A previous reception
	# restore, however, must not count as a fully fitted home.
	if runtime_ready and (facility_only or (not facility_runtime_only and resources.has_all(scripts))): return true
	runtime_ready=false
	# Drive two independent queues. The private thread only compiles types;
	# the engine worker reads at most one model, texture or validated page.
	Cache.begin_check()
	var imports=[]
	var staff=[]
	var desk_request=false
	var desk_started=false
	var early_torch=""
	var job=common
	var prefix=common_street_prefix if common!=null else 0
	var shell=desk_street()
	var pending=shell if common!=null and pending_requests.has(shell) else ""
	var checked_index=not pending.is_empty()
	if checked_index and pending!=PACKAGE: startup_package_path=pending
	var profile="--profile-loading" in OS.get_cmdline_user_args()
	var queued_geometry=pending==PACKAGE
	var queued_scenery=false
	var source_nav=""
	var queue_rooms=not game.facility_ready and (common!=null or not preloading)
	var success=true
	var scale_end=15.
	if not preloading and plate.destination=="intake": scale_end=48.
	if not preloading and plate.destination=="facility": scale_end=62.
	while ticket==generation:
		var loop_ms=Time.get_ticks_msec() if profile else 0
		var street=pending_requests.get(PACKAGE) if profile else null
		var before=street.progress() if street is StreetRead else -1.
		if job==null or job.collect(resources):
			if job!=null and (job!=common or not job.fault.is_empty()): break
			# After the common types are joined it is safe to inspect the
			# authored asset registry and start the single story compiler.
			# Keep the current page request and its queue across this handoff.
			if preloading:
				var models=[]
				early_torch=queue_cast(models)
				imports=models+imports
			if common!=null and profile:
				print("ENTRY_OVERLAP index=",resources.has(startup_package_path)," queued=",imports.size()," pending=",pending,
					" details=",street_details.pins.size() if street_details else 0)
			job=ScriptBatch.new()
			if job.start(scripts,profile)!=OK:
				finish(false); game.hud.notify("无法读取故事内容，请重新进入。",8); return false
			script_job=job
		# A late settings/exit click can arrive after both lanes started.
		# Finish the current file, then yield until the desk releases them.
		if preloading: job.set_paused(hold_background_read())
		read_progress(scale_end*job.count()/scripts.size())
		if not pending.is_empty() and not read_in_progress(pending):
			if not await read_resources([pending],ticket):
				success=false; break
			# If compilation won the race, queue_cast saw the in-flight
			# batch as missing. Remove those exact hits after the join.
			if desk_request and job!=common:
				imports=imports.filter(func(path): return not resources.has(path))
			desk_request=false
			pending=""
		if ticket!=generation: break
		if not early_torch.is_empty() and resources.has(early_torch) and not hold_background_read():
			# Use the script compilation window, never a second model reader.
			staging_parent()
			submit_equipment(ticket)
			early_torch=""
			if profile: print("ENTRY_EQUIPMENT stage=story")
		if preloading and not checked_index and job.count()>0 and (Cache.checked or Cache.task>=0 and WorkerThreadPool.is_task_completed(Cache.task)):
			checked_index=true
			if await Cache.check(self,ticket):
				startup_package_path=Cache.path()
				imports.push_front(startup_package_path)
			if ticket!=generation: break
		var compiled=job.count()
		var before_rooms=prefix if job==common else 0
		if queue_rooms and compiled>before_rooms+Runtime.FACILITY_TYPES.size():
			# Keep room reads on this same worker, after their scripts. A
			# resident must not lose the handset/floor overlap at handoff.
			queue_rooms=false
			imports.push_front(PLATFORM)
			if ResourceLoader.exists(FLOOR): imports.push_front(FLOOR)
			if not preloading and plate.destination=="facility": imports.append(DISPATCH)
		# Claim the completed shell before handing the reader another cast
		# batch. Its pieces can then run throughout the scenery reads.
		var street_ready=compiled>=Runtime.SHARED.size()+Runtime.NEIGHBORHOOD.size()
		if job==common: street_ready=prefix>0 and compiled>=prefix
		if queued_geometry and not queued_scenery and startup_package_path.is_empty() and resources.has(PACKAGE) and street_ready:
			# The final navigation mesh is needed when attaching the shell,
			# not at the end of the courtyard pass. Read it off the draw thread.
			var scenery=source_scenery()
			var final_nav=load("res://scripts/campaign/huaiyin_courtyard.gd").NAVIGATION
			if final_nav in scenery:
				source_nav=final_nav
				scenery.erase(final_nav)
			imports=layout_caches(true)+scenery+imports
			if not source_nav.is_empty(): imports.push_front(source_nav)
			queued_scenery=true
		# The source package owns every static piece and all attached scripts
		# are in SHARED + NEIGHBORHOOD. Mount between requests, before the
		# next cast import, never while a second scene is being registered.
		if (queued_scenery and pending.is_empty() and not Cache.recording
				and (source_nav.is_empty() or resources.has(source_nav))
				and (foreground_claimed or preloading and background_pipelines() and not hold_background_read())
				and not source_pass and not is_instance_valid(prepared_map)):
			source_pass=SourcePass.new()
			source_pass.base=progress.value
			start_source_pieces(ticket,source_pass)
			if profile: print("ENTRY_SHELL engine_ms=",Time.get_ticks_msec()," common=",job==common)
		# Source only. No head start on a late hit, a direct restore
		# without a common compiler, or a prepared/recording path.
		if (not desk_started and job==common and checked_index and startup_package_path.is_empty()
				and not Cache.recording and DisplayServer.get_name()!="headless"
				and pending.is_empty() and imports.is_empty() and pending_requests.is_empty() and not hold_background_read()):
			desk_started=true
			staff=desk_staff()
			pending=read_street_details(profile)
		# Rooms always go first. Stop borrowing new batches as soon as
		# the compiler hands off; the regular registry covers any tail.
		var desk=job==common and imports.is_empty() and not staff.is_empty()
		var queue=staff if desk else imports
		if pending.is_empty() and not queue.is_empty() and not hold_background_read():
			desk_request=desk
			pending=queue.front()
			if request_imports(queue,early_torch,desk)!=OK:
				finish(false); game.hud.notify("读取资源失败，请重新入住。",8)
				success=false; break
			if not preloading: caption.text="检查设备与通道"
			elif pending==startup_package_path or pending==PACKAGE: caption.text="槐荫里 · 读取街区地图"
			elif "/page_" in pending: caption.text="槐荫里 · 读取街道"
			else: caption.text="槐荫里 · 准备入住"
		if checked_index and not queued_geometry:
			if startup_package_path.is_empty():
				# On a cache miss, overlap the source shell with the remaining
				# story scripts. Use the same single request and cancellation
				# owner as the prepared pages, never a second map reader.
				if job.count()>=Runtime.SHARED.size()+Runtime.PACKAGE_TYPES.size():
					imports.push_front(PACKAGE)
					queued_geometry=true
			elif resources.has(startup_package_path):
				# Both jobs start with the page script. Only the manifest's
				# explicitly safe pages may overlap further compilation.
				imports=resources[startup_package_path].queue_geometry(imports,entry_focus)
				queued_geometry=true
		# Relate the existing ENTRY_FRAME clock to source dependency reads,
		# the packed shell and the polling loop without per-file logging.
		var yield_ms=Time.get_ticks_msec() if profile else 0
		await get_tree().process_frame
		if before>=0. and ticket==generation and Time.get_ticks_msec()-loop_ms>=100:
			var now=Time.get_ticks_msec()
			print("ENTRY_STREET engine_ms=",now," poll_ms=",yield_ms-loop_ms," between_ms=",now-yield_ms,
				" fraction=",before,"->",street.progress()," scripts=",job.count())
	if ticket!=generation or not success:
		job.cancel()
		while not job.collect(resources): await get_tree().process_frame
	if script_job==job: script_job=null
	if ticket!=generation or not success: return false
	if not job.fault.is_empty():
		push_error("Failed to load gameplay script: "+job.fault)
		finish(false); game.hud.notify("读取故事内容失败，请检查游戏文件。",8); return false
	if not pending.is_empty() and not await read_resources([pending],ticket): return false
	if ticket!=generation: return false
	game.install_round_services()
	# Finish the same index request even when the script lane won the race.
	# Facility/intake-only saves must not read a street index for these props.
	if preloading:
		if startup_package_path.is_empty() and await Cache.check(self,ticket):
			startup_package_path=Cache.path()
		if ticket!=generation: return false
		if not startup_package_path.is_empty() and not resources.has(startup_package_path):
			if not await read_resources([startup_package_path],ticket): return false
	var meals=load("res://scripts/campaign/counter_meals.gd")
	var index=resources.get(startup_package_path)
	if index and not index.entry_props.is_empty():
		var props=index.entry_props
		meals.dishes.merge(props.dishes)
		meals.bites.merge(props.bites)
		meals.Slice.Oven.portions.merge(props.pizza)
		install_motors(props)
		if props.has("kit"): install_kit(props.kit)
	# Legacy/source layouts use the same accessors. Hits are dictionary
	# lookups; misses still finish before the first mouth contact.
	var slice_start=Time.get_ticks_usec()
	for key in meals.EDIBLES:
		for tasted in [false,true]:
			if ticket!=generation:return false
			meals.portion(key,tasted)
			if Time.get_ticks_usec()-slice_start>=mini(FRAME_BUDGET_US,5000):
				await next_work_frame(ticket)
				slice_start=Time.get_ticks_usec()
	if ticket!=generation:return false
	# This is the compiler handoff, not a second compiler. The field and
	# every type attached to the shell are pinned by the completed job.
	if overlap_story and not resources.has_all(Runtime.STORY):
		var tail=ScriptBatch.new()
		if tail.start(Runtime.STORY,profile)!=OK:
			finish(false); game.hud.notify("无法读取故事内容，请重新进入。",8); return false
		story_job=tail
		if profile: print("ENTRY_STORY_START engine_ms=",Time.get_ticks_msec())
	facility_runtime_only=facility_only
	runtime_ready=true
	read_progress(scale_end)
	return ticket==generation

# Like the motion libraries, these patterns have no save or map owner. A
# cancelled entry and its successor may share one job, never a half-filled set.
func collect_patterns():
	while pattern_task>=0:
		if WorkerThreadPool.is_task_completed(pattern_task):
			WorkerThreadPool.wait_for_task_completion(pattern_task)
			pattern_task=-1
			break
		await get_tree().process_frame

func prepare_patterns():
	if story_job or pattern_task>=0 or not fitting_patterns.is_empty(): return
	if not startup_package_path.is_empty():
		var index=resources.get(startup_package_path)
		if not index: return # The shell reader still owns the index.
		if not index.fitting_patterns.is_empty():
			fitting_patterns=index.fitting_patterns
			if "--profile-loading" in OS.get_cmdline_user_args():
				print("FITTING_PATTERNS baked=true flats=",fitting_patterns.flats.size()," counters=",fitting_patterns.counters.size()," wait_ms=0")
			return
	# Source layouts, the bake itself and older indexes still have a CPU path.
	if preloading:
		var finishers=load("res://scripts/campaign/residential_finish.gd")
		# The paged street already owns its tiling. Only draw the seven
		# source floors alongside the existing CPU-only fittings job.
		var source_tiles=startup_package_path.is_empty() and not Cache.recording
		pattern_task=WorkerThreadPool.add_task(finishers.draw_patterns.bind(fitting_patterns,source_tiles),false,"Residential fittings")

func join_story(ticket: int,loaded: bool) -> bool:
	var tail=story_job
	if not tail: return loaded and ticket==generation
	var start=Time.get_ticks_usec()
	if not loaded: tail.cancel()
	while ticket==generation and not tail.collect(resources):
		await get_tree().process_frame
	if ticket!=generation: return false # the retiring ticket owns the join
	story_job=null
	if "--profile-loading" in OS.get_cmdline_user_args():
		print("ENTRY_STORY_JOIN wait_ms=",(Time.get_ticks_usec()-start)/1000.," scripts=",tail.count())
	if not loaded or not tail.fault.is_empty() or not resources.has_all(Runtime.STORY):
		runtime_ready=false
		if loaded:
			push_error("Incomplete gameplay scripts: "+tail.fault)
			finish(false); game.hud.notify("读取故事内容失败，请检查游戏文件。",8)
		return false
	return true

func prepare_startup(ticket: int) -> bool:
	# A retry can reuse runtime scripts without having selected the index.
	if startup_package_path.is_empty() and await Cache.check(self,ticket):
		startup_package_path=Cache.path()
	if ticket!=generation: return false
	prepare_patterns()
	if not is_instance_valid(game.campaign.ui): game.campaign.build_ui()
	game.campaign.ui.hide()
	# Stream and assemble each page once, continuing through actors, fixtures
	# and offscreen shader warmup while the menu remains interactive.
	var loaded=await prepare_resources(SCENES[0],ticket)
	if ticket!=generation or not loaded: return false
	# Live entries can fit residents and furniture while the last story
	# scripts compile. Offline capture still observes a fully joined tree.
	if not story_job or Cache.recording or static_scene_prepared.has_connections():
		if not await join_story(ticket,true): return false
		prepare_patterns()
	static_scene_prepared.emit(prepared_map)
	if ticket!=generation: return false
	static_ready=true
	# The shared round always opens the platform scene in subway.setup.
	# Parse it during resident setup, not on the player handoff frame.
	var warm_platform=not game.facility_ready and not resources.has(PLATFORM)
	if warm_platform and request_resources([PLATFORM],0)!=OK:
		game.hud.notify("读取站台失败，请重新入住。",8); return false
	if not await prepare_activation(ticket): return false
	refresh_player_motion()
	if warm_platform and not await read_resources([PLATFORM],ticket): return false
	caption.text="槐荫里 · 住户"
	await next_work_frame(ticket)
	if ticket!=generation: return false
	if not player_motion_warmed:
		prepare_player_avatar().queue_free()
	return await warm_startup_map(ticket)

func prepare_player_avatar() -> Node3D:
	var role=game.selected_role
	var skin=game.selected_skin
	if not game.cast.allowed(skin): skin=game.cast.pool("staff")[role].key
	var avatar=load("res://scripts/staff_avatar.gd").new()
	avatar.name="StartupPlayerAvatar"
	avatar.hide(); avatar.process_mode=Node.PROCESS_MODE_DISABLED
	prepared_map.add_child(avatar)
	avatar.build(false,role,skin)
	if startup_package_path.is_empty() and background_pipelines() and not Cache.recording:
		prepared_player_idle=weakref(avatar.animation.get_animation("motion/idle"))
	# The same passenger appears on the stair and on Night 07. A direct
	# resume can miss every earlier encounter that compiled its materials.
	# Borrow the hidden avatar's one frame, never the live street or roster.
	if entry_passenger and background_pipelines() and not Cache.recording:
		var passenger=load("res://scripts/campaign/airless.gd").new()
		avatar.add_child(passenger)
		passenger.build(1)
		if "--profile-loading" in OS.get_cmdline_user_args(): print("ENTRY_PASSENGER prepared")
	# The probe dies next frame. Pin only its immutable mesh, so loading
	# the same outfit for the real player hits ResourceLoader's cache.
	prepared_player_detail=avatar.detailed_face.mesh if is_instance_valid(avatar.detailed_face) else null
	# Keep the immutable animation cache, without transferring live skeleton/
	# renderer instances into a new player hierarchy after a lighting draw.
	player_motion_warmed=true
	return avatar

# The source street fills the motion LRU with residents. The last fittings
# can then evict the player's warmed library just before the roster uses it.
# Touch only the original immutable clip's entry; never recreate a missing
# key or bypass the live rig, pose and appearance signature in Motion.build.
func refresh_player_motion():
	if not prepared_player_idle: return
	var idle=prepared_player_idle.get_ref()
	prepared_player_idle=null
	if not idle: return
	var cache=load("res://scripts/actor_motion.gd").library_cache
	for key in cache.keys():
		var entry=cache[key]
		if entry.library.get_animation("idle")==idle:
			cache.erase(key)
			cache[key]=entry
			break

# One compiler, two independent windows: facility types during cast setup,
# then street fixtures during home lighting. Neither group is an attachment
# of the scenes being fitted. Only the main thread invokes the fitters.
class FittingRead extends ScriptBatch:
	var group: String

func fit_with_scripts(ticket: int,paths: Array,group: String,fit: Callable) -> bool:
	if resources.has_all(paths): return await fit.call()
	var job=FittingRead.new()
	job.group=group
	var profile="--profile-loading" in OS.get_cmdline_user_args()
	if script_job or story_job or job.start(paths,profile)!=OK:
		game.hud.notify("无法读取场景资料，请重新进入。",8)
		return false
	script_job=job
	var complete=await fit.call()
	if ticket!=generation: return false # retirement owns the join
	var at=Time.get_ticks_usec()
	if not complete: job.cancel()
	while ticket==generation and not job.collect(resources): await get_tree().process_frame
	if ticket!=generation: return false
	script_job=null
	if profile: print("ENTRY_",group," wait_ms=",(Time.get_ticks_usec()-at)/1000.," types=",job.count())
	if not complete: return false
	if not job.fault.is_empty() or not resources.has_all(paths):
		push_error("Incomplete "+group+" scripts: "+job.fault)
		game.hud.notify("场景资料读取失败，请检查游戏文件。",8)
		return false
	return true

func fitting_scripts_ready() -> bool:
	return resources.has_all(Runtime.DEPARTMENTS) and (facility_runtime_only or resources.has_all(Runtime.STREET_FINISH))

func prepare_activation(ticket: int) -> bool:
	var chapter=game.campaign
	var staged=prepared_map
	if not await load("res://scripts/campaign/huaiyin_render_budget.gd").prepare_city_async(staged,self,ticket): return false
	if not await load("res://scripts/campaign/city_detail_batches.gd").mount(staged,self,ticket): return false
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
	chapter.collect_entry_targets(staged); chapter.compound_gates.setup(chapter)
	queue_surfaces()
	await next_work_frame(ticket)
	if ticket!=generation: return false
	chapter.create_npc("home")
	await next_work_frame(ticket)
	if ticket!=generation: return false
	chapter.furniture.c=chapter
	if not await chapter.furniture.setup_async(self,ticket): return false
	queue_surfaces()
	await next_work_frame(ticket)
	if ticket!=generation: return false
	chapter.companions.setup(chapter)
	await next_work_frame(ticket)
	if ticket!=generation: return false
	# First access to either controller instantiates its script. Never
	# race that lookup or restore a cancelled ticket's temporary model.
	if story_job:
		if not await join_story(ticket,true):
			restore_activation_context(ticket)
			return false
		prepare_patterns()
	chapter.spiderbot.setup(chapter)
	var complete=await fit_with_scripts(ticket,Runtime.DEPARTMENTS,"DEPARTMENTS",chapter.five_day.prepare.bind(chapter,self,ticket))
	if complete and ticket==generation:
		queue_surfaces()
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
		game.apply_viewport_quality(staging_view)
	return game.campaign

# Submit dirty surface batches as the neighbourhood enters the tree.
# This is the same offscreen viewport used by warmup(), not a second
# instance of the street. An empty mask lets Forward+ enqueue materials
# without ever showing a partial map or forcing the first live draw.
func queue_surfaces(prime_visibility: bool=false):
	if not is_instance_valid(staging_view): return
	var renderer=RenderingServer.get_current_rendering_method()
	if renderer!="forward_plus" and not (prime_visibility and renderer=="gl_compatibility" and game.get_viewport().use_occlusion_culling): return
	if Cache.recording: return
	# Give the shared occluders one empty draw to start building while we
	# fit the lamps. Otherwise GLES compiles the hidden street in room one.
	if renderer=="gl_compatibility": staging_view.use_occlusion_culling=true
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

func background_pipelines() -> bool:
	return DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.has_method("get_pending_mesh_pipelines")

# Only outstanding mesh/surface requests count. The exact per-light shaders
# can specialize in the background while the first views already render.
func drain_materials(ticket: int,stage: String):
	var start=Time.get_ticks_msec()
	var next_update=start+300
	var previous=caption.text
	var count=0
	while ticket==generation and not game.quitting:
		var remaining=int(RenderingServer.call("get_pending_mesh_pipelines"))
		if remaining==0: break
		count=maxi(count,remaining)
		var now=Time.get_ticks_msec()
		if now>=next_update:
			caption.text="准备画面 · 剩余 %d 项"%remaining
			next_update=now+200
		await get_tree().process_frame
	if ticket==generation and not game.quitting: caption.text=previous
	if "--profile-loading" in OS.get_cmdline_user_args():
		print("MATERIAL_QUEUE count=",count," ms=",Time.get_ticks_msec()-start," stage=",stage)

func stage_player_view(ticket: int):
	# The hands have their own world. Submit them before showing them,
	# otherwise their first display waits inside the render thread.
	var camera: Camera3D
	var layers=0
	var player=game.local_player
	if background_pipelines() and is_instance_valid(player) and player.arm_motion:
		camera=player.arm_motion.view_camera
		if is_instance_valid(camera):
			layers=camera.cull_mask
			camera.cull_mask=0
	await get_tree().process_frame
	if ticket==generation and is_instance_valid(game.campaign.map):
		# Do the final live pass here instead of on the roster/spawn frame.
		# Include newly fitted items and the latest settings before sensors
		# or the first full-size camera can draw. Direct boots stay synchronous.
		var street=game.campaign.map
		if street.has_meta("entry_samplers_pending"):
			street.remove_meta("entry_samplers_pending")
			var trace=preload("res://scripts/campaign/loading_trace.gd").new("entry")
			game.RenderQuality.scene(street,game.graphics_quality,game.graphics_detail)
			trace.mark("live_samplers")
	if is_instance_valid(camera):
		await drain_materials(ticket,"player")
		if is_instance_valid(camera): camera.cull_mask=layers

# Warm the packed scenes while shadow batches are being assembled. The
# display still instantiates each car, with its own paint, on the main thread.
# A cancelled load drains through script_job without pinning show cars in the
# loader's persistent resource table.
class DisplayRead extends ScriptBatch:
	var pins={}

	func collect(_resources: Dictionary) -> bool:
		return super.collect(pins)

func read_displays(staged: Node3D) -> DisplayRead:
	if Cache.recording or not is_instance_valid(staging_view) or staged.get_meta("layout_revision","")!="huaiyin-v6": return null
	if script_job!=null or not pending_requests.is_empty() or staged.has_node("Buildings/ArcMotors"): return null
	var paths=load(Runtime.SHOWROOM).display_paths()
	if paths.is_empty(): return null
	var job=DisplayRead.new()
	job.is_media_batch=true; job.read_ahead=true
	job.set_paused(hold_background_read())
	if job.start(paths,"--profile-loading" in OS.get_cmdline_user_args())!=OK: return null
	script_job=job
	return job

func warm_startup_map(ticket: int) -> bool:
	var trace=load("res://scripts/campaign/loading_trace.gd").new("startup_lighting")
	if pattern_task>=0:
		var started=Time.get_ticks_usec()
		await collect_patterns()
		if ticket!=generation: return false
		if trace.enabled:
			print("FITTING_PATTERNS flats=",fitting_patterns.flats.size()," counters=",fitting_patterns.counters.size()," worker_ms=",fitting_patterns.elapsed_us/1000.0," wait_ms=",(Time.get_ticks_usec()-started)/1000.0)
	# Temporarily bind the staged map for presentation warmup, then restore the
	# inactive chapter. Gameplay activation remains exclusively in begin().
	var chapter=game.campaign
	var staged=prepared_map
	var previous_map=chapter.map; var previous_kind=chapter.map_kind; var previous_public=chapter.public
	chapter.map=prepared_map; chapter.map_kind="home"
	chapter.public={"stage":"home","day":1,"flags":{},"power":100.0}
	caption.text="槐荫里 · 室内材质"
	queue_surfaces(true)
	var fit=chapter.home_lighting.setup_async.bind(chapter,self,ticket,fitting_patterns)
	var setup_complete=await fit_with_scripts(ticket,Runtime.STREET_FINISH,"STREET_FINISH",fit)
	if ticket==generation and fitting_patterns.has("entry_tiles"):
		# The live mesh now owns each surface. A retry without patterns can
		# always use the same main-thread drawing path as direct co-op.
		if trace.enabled: print("FITTING_TILES floors=",fitting_patterns.entry_tiles.size()," worker_ms=",fitting_patterns.tiles_us/1000.)
		fitting_patterns.erase("entry_tiles")
		fitting_patterns.erase("tiles_us")
	trace.mark("receivers_and_fixtures")
	var static_quality
	var displays: DisplayRead
	if setup_complete and ticket==generation:
		displays=read_displays(staged)
		caption.text="槐荫里 · 街灯"; progress.value=maxf(progress.value,93)
		# In Forward+, changing thousands of material samplers together on
		# the first live frame forces a large pipeline flush. Spread the
		# static pass over shadow preparation. The normal bind still covers
		# new objects and any settings changes during the loading screen.
		if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless" and not Cache.recording:
			# Submit changed receivers before the first real room view.
			queue_surfaces()
			static_quality=game.render_quality_ticket
			if static_quality==null or static_quality.done:
				static_quality=game.DeferredQuality.scene_deferred(staged,game.graphics_quality,5000,game.graphics_detail)
				static_quality.slice_limit=quality_slice.bind(ticket)
				game.render_quality_ticket=static_quality
			static_quality.material_batch.connect(queue_surfaces)
		setup_complete=await load("res://scripts/campaign/static_shadow_batches.gd").apply_async(staged,self,ticket)
	trace.mark("shadow_batches")
	if static_quality:
		# A preset click can supersede the first ticket during shadow setup.
		# Follow the latest pass before handing this camera to the room views.
		while setup_complete and ticket==generation:
			if game.render_quality_ticket!=static_quality:
				static_quality.material_batch.disconnect(queue_surfaces)
				static_quality=game.render_quality_ticket
				if static_quality==null: break
				static_quality.material_batch.connect(queue_surfaces)
				# Include any changes made before we switched listeners.
				if static_quality.report.get("materials_changed",0)>0: queue_surfaces()
			if static_quality.done: break
			await get_tree().process_frame
		if static_quality: static_quality.material_batch.disconnect(queue_surfaces)
		if setup_complete and ticket==generation and is_instance_valid(staging_view) and staging_view.render_target_update_mode==SubViewport.UPDATE_ONCE:
			await get_tree().process_frame
		trace.mark("final_samplers")
	# The enclosure depends on the train and gate exclusions, not on which
	# day the player selects. Build while the original walls are visible,
	# after shadow fitting and before the room views warm occlusion.
	if setup_complete and ticket==generation and not Cache.recording and is_instance_valid(staging_view) and staged.is_visible_in_tree() and chapter.five_day.prepared_for(staged):
		chapter.five_day.prepare_underground_occlusion()
		trace.mark("station_occlusion")
		await get_tree().process_frame
	if setup_complete and ticket==generation and background_pipelines():
		await drain_materials(ticket,"home")
	var complete=false
	if setup_complete and ticket==generation:
		caption.text="槐荫里 · 室内灯光"; progress.value=maxf(progress.value,94)
		if is_instance_valid(staging_view):
			var probe=staging_view.get_node_or_null("SurfacePass")
			if is_instance_valid(probe): probe.free()
			# Prime the shared world's occluders on the existing room draws,
			# after assembly. Otherwise the first player frames submit the city
			# behind the walls while visibility settles.
			staging_view.use_occlusion_culling=game.get_viewport().use_occlusion_culling
		complete=await chapter.home_lighting.warmup(self,ticket,staging_view,lighting_progress)
	trace.mark("shader_views")
	if displays and ticket==generation:
		if not complete: displays.cancel()
		var at=Time.get_ticks_usec()
		while ticket==generation and not displays.collect(resources):
			displays.set_paused(hold_background_read())
			await get_tree().process_frame
		if script_job==displays and ticket==generation: script_job=null
		if ticket==generation and not displays.fault.is_empty():
			push_error("Showroom scene read failed: "+displays.fault)
			game.hud.notify("读取街区失败，请重新入住。",8)
			complete=false
		if trace.enabled and ticket==generation:
			print("ENTRY_DISPLAYS scenes=",displays.pins.size()," wait_ms=",(Time.get_ticks_usec()-at)/1000.)
	# Keep the room probes free of StreetAir. Fit signs, lamp housings and
	# rain receivers here rather than on the single live roster/spawn frame.
	if complete and ticket==generation and not Cache.recording and is_instance_valid(staging_view) and staged.get_meta("layout_revision","")=="huaiyin-v6":
		game.apply_neighborhood_graphics()
		staged.set_meta("startup_street",chapter.neighborhood_environment.fit_street(chapter))
		if displays: displays.pins.clear()
		trace.mark("street_fittings")
		await next_work_frame(ticket)
	if complete and ticket==generation:
		# A claimed load will submit the real camera immediately. Keep the
		# speculative thermal preview for idle-menu preparation only.
		if preloading and not foreground_claimed:
			var camera=Camera3D.new(); camera.far=120
			staging_parent().add_child(camera)
			camera.global_position=prepared_map.get_node("Spawn").global_position+Vector3(0,1.67,0)
			camera.cull_mask|=load("res://scripts/campaign/home_lighting.gd").LAYER
			complete=await finish_sensors(ticket,camera)
			if is_instance_valid(camera): camera.free()
		# A settings change can supersede the static sampler pass during
		# the room or sensor draws. Finish that ticket before handoff.
		while complete and ticket==generation and game.render_quality_ticket!=null and not game.render_quality_ticket.done:
			await get_tree().process_frame
	if chapter.map==staged or not chapter.active and chapter.map==null:
		chapter.map=previous_map; chapter.map_kind=previous_kind; chapter.public=previous_public
	if not chapter.active: chapter.ui.hide()
	if not complete and ticket==generation: finish(false)
	return complete and ticket==generation

# Shared by the early source reader and the mandatory barrier before assembly.
# The paged layout still needs its cut table, but not the source fittings.
func layout_caches(source: bool) -> Array:
	var paths=[]
	if source:
		var gates=load("res://scripts/campaign/compound_gate_collision.gd").PATH
		if ResourceLoader.exists(gates): paths.append(gates)
		var cabinets=load("res://scripts/campaign/apartment_cabinet_cache.gd").PATH
		if ResourceLoader.exists(cabinets): paths.append(cabinets)
	var cuts=load("res://scripts/campaign/vent_geometry_cut.gd").CACHE_PATH
	if ResourceLoader.exists(cuts): paths.append(cuts)
	return paths

func source_scenery() -> Array:
	var paths=[]
	paths.append(load("res://scripts/campaign/huaiyin_hospital.gd").ADDITION)
	var apartment=load("res://scripts/campaign/huaiyin_apartment.gd")
	var garden=load("res://scripts/campaign/huaiyin_courtyard.gd")
	# These scenes and meshes used to be read synchronously during layout.
	# Only source maps need them; the page index has them baked in.
	paths.append_array([apartment.FACADE,apartment.INTERIOR,garden.ADDITION])
	for path in [apartment.NAVIGATION,garden.NAVIGATION]:
		if ResourceLoader.exists(path): paths.append(path)
	paths.append(load("res://scripts/campaign/park_lodges.gd").HOUSES)
	var plot=load("res://scripts/campaign/courtyard_sedge.gd")
	paths.append_array([plot.PARTERRE,plot.WINDROWS,plot.CEDAR])
	paths.append_array(plot.GROVE.values())
	paths.append(load("res://scripts/campaign/huaiyin_sewer_layout.gd").HARDWARE)
	if RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]: paths.append(load("res://scripts/campaign/huaiyin_render_budget.gd").TREE_LOD)
	return paths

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
	var from_desk=not is_instance_valid(game.campaign)
	if from_desk and not await claim_desk(): return
	prime(game)
	var path=SCENES[0]
	var resume_prepared=false
	var saved=null
	var facility=false
	if resume:
		saved=resume_reader()
		if not saved.load_game():
			game.hud.notify(saved.error,8); return
		if game.phase=="menu" and saved.data.stage=="complete":
			# Viewing an ending is not a new shift. Never prepare a street, bind
			# a member or write the save. Lobby boots still use the shared round.
			if preloading or startup_complete: cancel()
			game.authority=true; game.practice=true
			archive_reads.clear()
			game.campaign.apply_completed_result(saved.data)
			game.phase="result"; game.hud.show_result()
			return
		if saved.data.stage in RECEPTION: path=SCENES[1]
		facility=saved.data.stage=="facility"
		resume_prepared=not facility and path==SCENES[0] and saved.FiveDay.active(saved.public_view())
	remember_entry(saved)
	if (facility or path!=SCENES[0]) and (preloading or startup_complete):
		# A different slot may have started a speculative street. Invalidate
		# its callbacks now; drain its reads below before binding this save.
		cancel()
	if not facility and path==SCENES[0] and game.phase=="menu" and not preloading and not startup_complete:
		startup(true)
	plate.present("facility" if facility else "intake" if path==SCENES[1] else "home","值班室" if game.phase=="menu" else "联机大厅")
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
	var warmed=not facility and prepared_path==path and is_instance_valid(prepared_map) and prepared_map.get_meta("startup_warmed",false)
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
		await stage_player_view(ticket)
		if ticket!=generation: return
		# The GL entry view needs the live receivers and the player's
		# shadow atlas. Other backends already finished offscreen.
		if game.campaign.map_kind=="home" and game.campaign.home_lighting.entry_pending:
			if not await game.campaign.home_lighting.warmup(self,ticket): return
		if not await finish_sensors(ticket): return
		if ticket==generation: await first_sight(ticket)
		if ticket==generation: finish(game.phase=="playing")
		return
	show(); pause_background()
	if facility: caption.text="恢复设施记录"
	else: caption.text="核对接待名单" if path==SCENES[1] else "槐荫里 · 准备入住"
	# The desk already showed the first few percent behind this curtain.
	if not from_desk and (game.phase!="menu" or progress.value>4.): progress.value=0
	await get_tree().process_frame
	if ticket!=generation: return
	# An indoor slot can claim the shared type reader, too. Let the floor
	# and platform load as soon as their scripts are ready. Never inherit
	# a cancelled ticket or an in-flight residential shell.
	var common: ScriptBatch=null
	if ((facility or path==SCENES[1]) and common_reader!=null and not common_reader.cancelled
			and script_job==common_reader and not story_job
			and common_street_prefix==0 and pending_requests.is_empty() and not runtime_ready):
		common=common_reader
		common_reader=null
	elif story_job or script_job!=null or not pending_requests.is_empty():
		await drain_requests()
		if ticket!=generation: return
	if not await prepare_runtime(ticket,common): return
	if not is_instance_valid(game.campaign.ui):
		game.campaign.build_ui()
		game.campaign.ui.hide()
		await get_tree().process_frame
		if ticket!=generation: return
	if facility:
		await Cache.check(self,ticket)
		if ticket!=generation: return
	elif not await prepare_resources(path,ticket): return
	if not resume and path==SCENES[0]:
		if not await prepare_activation(ticket):
			if ticket==generation: finish(false)
			return
		if not await warm_startup_map(ticket): return
	if not await prepare_entry_session(ticket,facility): return
	activating_prepared=not resume and not prepared_initial.is_empty()
	# Only a local Continue may use the already-normalized save. Network
	# hosts still bind the roster and read through the shared round path.
	game.start_campaign(resume,saved if facility and game.phase=="menu" else null)
	activating_prepared=false; prepared_initial={}
	if game.phase!="playing": finish(false); return
	game.ui_block=true; game.pointer.suspend()
	if facility and game.subway.active(): plate.present("metro","值班室")
	caption.text="准备随身设备"
	await stage_player_view(ticket)
	if ticket!=generation: return
	# Intake and convoy maps have no residential lighting owner to prewarm.
	if game.campaign.map_kind=="home":
		if not await game.campaign.home_lighting.warmup(self,ticket): return
	await game.campaign.handbook.phone.warmup(self,ticket,preloading)
	if not await finish_sensors(ticket): return
	if ticket!=generation: return
	if facility:
		caption.text="确认通行路线"
		while ticket==generation and (not game.nav_ready or game.nav_subway_enabled!=game.subway.enabled): await get_tree().process_frame
		if ticket!=generation: return
	await first_sight(ticket)
	if ticket==generation: finish(game.phase=="playing")
# Off-screen warmup compiles variants, but cannot fill the swapchain,
# draw the real player, or prepare full-size shadow atlases. Display
# those frames behind the desk, before accepting a single live input.
func first_sight(ticket: int):
	if game.phase!="playing" or ticket!=generation: return
	resume_background()
	if not plate.transferring:
		caption.text="已抵达" if plate.destination!="home" else "槐荫里 · 已入住"
		progress.value=100
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled or get_window().mode==Window.MODE_MINIMIZED: return
	# Keep the curtain opaque while the full-resolution views settle.
	# A post-draw signal alone can still belong to the previous frame.
	await get_tree().process_frame
	if ticket!=generation: return
	var camera=get_viewport().get_camera_3d()
	var papers=[]
	if game.campaign.public.get("stage")=="home" and game.campaign.five_day.enabled():
		var walk=game.campaign.five_day.rain
		if is_instance_valid(walk): walk.prepare(camera)
		var p=game.local_player
		if is_instance_valid(p) and is_instance_valid(p.held_arms) and is_instance_valid(p.equipment) and p.equipment.chains.has("right"):
			p.arm_motion.fit_hand(p.equipment)
			await RenderingServer.frame_pre_draw
			if ticket!=generation or not is_instance_valid(p): return
			papers=p.arm_motion.prepare_papers()
	await RenderingServer.frame_post_draw
	for page in papers:
		if is_instance_valid(page): page.hide()
	if ticket!=generation: return
	# The real shadow atlas, first held item and rain may have submitted
	# new work after the offscreen probe. Keep the curtain opaque until
	# the renderer has finished those mesh and surface requests too.
	if background_pipelines():
		await drain_materials(ticket,"first_sight")
		if ticket!=generation or game.quitting: return
		if not plate.transferring and game.campaign.active and game.campaign.map_kind=="home":
			game.campaign.home_lighting.confirm_entry(self)
	var openness=0.
	var reveal=.32 if plate.transferring else .18
	if is_instance_valid(arrival_film): reveal=.82
	while openness<1.:
		await get_tree().process_frame
		if ticket!=generation: return
		openness=minf(1.,openness+minf(.05,get_process_delta_time())/reveal)
		if is_instance_valid(arrival_film): arrival_film.reveal(smoothstep(0.,1.,openness))
		else: panel.modulate.a=1.-smoothstep(0.,1.,openness)

func prepare_entry_session(ticket: int,restoring_facility: bool=false) -> bool:
	# The shared session needs equipment and facility state even for residents.
	# Give its one-time construction a separate frame from character spawning,
	# binding the chapter and drawing the first room. Never claim input early.
	if restoring_facility:
		caption.text="读取设施与站台"
		var rooms=[DISPATCH] if game.facility_ready else [FLOOR,PLATFORM,DISPATCH]
		if not await read_resources(rooms,ticket): return false
		progress.value=maxf(progress.value,88.)
		# Facility Continue skips prepare_resources. Warm the same handset
		# before the roster transaction rather than on the first live frame.
		caption.text="准备随身设备"
		await game.campaign.handbook.phone.warmup(self,ticket,true)
		if ticket!=generation: return false
	elif not game.facility_ready and not await read_resources([PLATFORM],ticket): return false
	# Equipment is instantiated inside the synchronous roster transaction.
	# Hold its imported models before that frame, including on a direct resume.
	var manifest=game.world.library.manifest
	var prop_models=load("res://scripts/held_prop_factory.gd").MODELS
	for spec in load("res://scripts/actor_equipment.gd").STARTING_GEAR:
		# Explicit fittings specify a model; keyed props can instead be
		# built entirely by the factory, with no file to request.
		var model=prop_models.get(spec,"") if spec is String else spec[1]
		if model.is_empty(): continue
		var path=manifest.models[manifest.get("map_replacements",{}).get(model,model)]
		if not resources.has(path) and not await read_resources([path],ticket): return false
	caption.text="检查随身物品"
	progress.value=maxf(progress.value,98.)
	await get_tree().process_frame
	if ticket!=generation: return false
	# Shared room packets, headless hosts, direct boots and the offline
	# material collector still need a complete facility before the roster.
	var home_only=not restoring_facility and plate.destination=="home" and game.phase=="menu" and game.startup_preparation_allowed() and RenderingServer.render_loop_enabled and not Cache.recording
	if home_only and not await register_street_solids(ticket): return false
	if not await bind_floor(ticket,home_only): return false
	caption.text="交接钥匙" if plate.destination=="home" else "同步人员与任务"
	progress.value=99
	return true

# Normally enabling a disabled map puts all its collision objects in the
# space during the synchronous roster transaction. Only stage static bodies,
# under the claimed curtain and in the final world. No scripts or areas run.
var staged_solids: Array[StaticBody3D]=[]
var solid_count=0
func register_street_solids(ticket: int) -> bool:
	solid_count=0
	if not is_instance_valid(prepared_map) or not prepared_map.has_meta("startup_solids"): return ticket==generation
	var root=prepared_map
	var started=Time.get_ticks_usec()
	var slice_start=started
	var slices=0
	for path in root.get_meta("startup_solids"):
		var body=root.get_node_or_null(path) as StaticBody3D
		if not body or body.get_class()!=&"StaticBody3D" or body.get_script()!=null or body.collision_layer==0: continue
		if body.process_mode!=Node.PROCESS_MODE_INHERIT or body.disable_mode!=CollisionObject3D.DISABLE_MODE_REMOVE: continue
		if body.can_process() or body.is_queued_for_deletion(): continue
		body.disable_mode=CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		staged_solids.append(body)
		if Time.get_ticks_usec()-slice_start>=4000:
			slices+=1
			await get_tree().process_frame
			if ticket!=generation or not is_instance_valid(root) or root!=prepared_map: return false
			slice_start=Time.get_ticks_usec()
	solid_count=staged_solids.size()
	if solid_count:
		await get_tree().physics_frame
		if ticket!=generation or not is_instance_valid(root) or root!=prepared_map: return false
	if "--profile-loading" in OS.get_cmdline_user_args():
		print("STREET_SOLIDS registered=",solid_count," yielded=",slices," ms=",(Time.get_ticks_usec()-started)/1000.)
	return ticket==generation

func restore_solid_modes():
	# On success the root is already enabled, so setting the old policy
	# back leaves the same bodies in space. Back/Cancel instead removes them.
	for body in staged_solids:
		if is_instance_valid(body): body.disable_mode=CollisionObject3D.DISABLE_MODE_REMOVE
	staged_solids.clear()

func finish_intake_floor(ticket: int) -> bool:
	var own_view=not is_instance_valid(staging_view)
	if not await bind_floor(ticket,false): return false
	# These departments were not present during the residential sampler
	# pass. Finish the new branch only, without interrupting a settings job.
	while ticket==generation and game.render_quality_ticket!=null and not game.render_quality_ticket.done:
		await get_tree().process_frame
	if ticket!=generation: return false
	var quality=game.DeferredQuality.scene_deferred(game.world,game.graphics_quality,5000,game.graphics_detail)
	quality.material_batch.connect(queue_surfaces)
	while ticket==generation and not quality.done: await get_tree().process_frame
	quality.material_batch.disconnect(queue_surfaces)
	if ticket!=generation:
		quality.cancel()
		return false
	if background_pipelines():
		queue_surfaces()
		await get_tree().process_frame
		if ticket!=generation: return false
		await drain_materials(ticket,"intake")
	if ticket!=generation: return false
	if own_view and is_instance_valid(staging_view):
		staging_view.queue_free(); staging_view=null
	return true

func bind_floor(ticket: int,registry_only: bool) -> bool:
	# Resume at the last completed binding, including after cancellation.
	# A source-only floor has no intermediate registry and binds as before.
	var submit_facility=not game.facility_ready and background_pipelines() and not Cache.recording
	if submit_facility: staging_parent()
	while ticket==generation and not game.facility_ready:
		if registry_only and game.has_floor_registry(): break
		# Only a staged scene needs incremental binding. Keep the synchronous
		# build path for maps without a baked floor and for direct round boots.
		var staged=game.world.staged_floor
		facility_slice=staged.Binding.keys()[staged.binding] if is_instance_valid(staged) else "step_"+str(game.facility_step)
		var trace=preload("res://scripts/campaign/loading_trace.gd").new("entry_facility")
		if not is_instance_valid(staged) or staged.bind_step(game.world,FRAME_BUDGET_US):
			game.prepare_facility_step()
		if submit_facility: queue_surfaces()
		trace.mark(facility_slice)
		if not plate.transferring: progress.value=maxf(progress.value,98.+.9*game.facility_step/game.FACILITY_STEPS)
		await get_tree().process_frame
		if ticket!=generation: return false
	facility_slice=""
	return ticket==generation

# The desk already streamed the floor on a normal launch. Let its single
# resource reader move on to props while the main thread paints icons, but
# join both before touching a map. A retry gets a new, ticket-local pass.
class HandsetPass:
	var done=false
	func start(loading,ticket: int):
		var trace=preload("res://scripts/campaign/loading_trace.gd").new("entry_assets")
		await loading.game.campaign.handbook.phone.warmup(loading,ticket,true)
		done=true
		if loading.generation==ticket: trace.mark("handset")

# Keep the exact player-built holders, labels and per-instance charge
# indicators. Only their shared, deterministic surfaces come from the index.
func install_kit(kit: Dictionary):
	var gear=load("res://scripts/campaign/issued_gear.gd")
	if not gear.castings.has("badge"): gear.castings.badge=kit.badge
	if not gear.castings.has("terminal"):
		gear.castings.terminal=kit.terminal
		gear.standby=kit.standby
	var bank=load("res://scripts/powerbank_model.gd")
	if not bank.mesh: bank.mesh=kit.bank
	var optics=load("res://scripts/campaign/beam_optics.gd")
	if not optics.image: optics.image=kit.beam

func install_motors(props: Dictionary):
	var ground=load("res://scripts/campaign/duty_vehicle.gd")
	var air=load("res://scripts/campaign/airlift_rig.gd")
	ground.motors.merge(props.motors)
	if not air.motor_sound: air.motor_sound=props.rotor

func prepare_resources(path: String,ticket: int,assemble_neighborhood: bool=true) -> bool:
	# Remote campaign boot and direct loader callers also enter here.
	# A staged home has already started its story reader. Direct calls
	# instead need to check the destination against any retained subset.
	if not preloading or not runtime_ready or facility_runtime_only:
		if not await prepare_runtime(ticket): return false
	# Hosts and remote boots use the same assets and incremental assembly.
	# Cancellation must never finish or activate a newer loading generation.
	if ticket!=generation: return false
	if assemble_neighborhood and prepared_path==path and is_instance_valid(prepared_map): return true
	if busy: pause_background()
	var overlap_handset=false
	if assemble_neighborhood:
		# The shared roster and equipment need the floor at activation. Read
		# the packed data during phone warmup; world.build still owns binding.
		var warm_floor=not game.facility_ready and ResourceLoader.exists(FLOOR)
		if warm_floor and request_resources([FLOOR],0)!=OK:
			finish(false); game.hud.notify("读取设施失败，请重新入住。",8); return false
		# A source map or a legacy index still needs the original loops.
		# Overlap those misses with phone warmup, never a live input tick.
		var motors=-1
		if path==SCENES[0]:
			var ground=load("res://scripts/campaign/duty_vehicle.gd")
			var air=load("res://scripts/campaign/airlift_rig.gd")
			if not air.motor_sound or not ground.motors.has_all([false,true]):
				var prepare=func():
					ground.drive_loop(false); ground.drive_loop(true); air.engine()
				motors=WorkerThreadPool.add_task(prepare,false,"Vehicle audio")
		overlap_handset=preloading and path==SCENES[0] and resources.has(FLOOR)
		if not overlap_handset: await game.campaign.handbook.phone.warmup(self,ticket,preloading)
		if motors>=0:
			while not WorkerThreadPool.is_task_completed(motors): await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(motors)
		if ticket!=generation: return false
		if warm_floor and not await read_resources([FLOOR],ticket): return false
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
	# Install the lightweight thermal templates only once the live map owns
	# every mesh. Keep a single resource reader and a separate timing span.
	var defer_heat=thermal and assemble_neighborhood and path==SCENES[0] and not startup_package_path.is_empty()
	if thermal and not defer_heat: paths.append(thermal_cache.path())
	if path==SCENES[0] or thermal:
		# Older editor caches can still reference street foliage on intake.
		# Resolve its include on the main thread before any legacy read.
		if not resources.has(GRASS_DITHER): resources[GRASS_DITHER]=load(GRASS_DITHER)
	if path==SCENES[0]:
		# The first repair recording uses a separate skinned face, not part
		# of the employee scene. Stream it before the live dialogue tick.
		if assemble_neighborhood:
			var portrait=load("res://scripts/campaign/surveillance_impostor.gd").PORTRAIT_PATH
			if ResourceLoader.exists(portrait): paths.append(portrait)
			paths.append(load("res://scripts/campaign/duty_vehicle.gd").kit_path())
			var airframe=load("res://scripts/campaign/airlift_rig.gd").SKIN
			if ResourceLoader.exists(airframe): paths.append(airframe)
		var prepared=load("res://scripts/campaign/offline_preparation.gd").path()
		if startup_package_path.is_empty() and ResourceLoader.exists(prepared): paths.append(prepared)
		# The paged shell already contains the gate shapes, fitted cabinets,
		# hospital extension, sewer hardware, garden and renderer-specific trees.
		# Load their source builders only on the unprepared layout path.
		paths.append_array(layout_caches(startup_package_path.is_empty()))
		if startup_package_path.is_empty(): paths.append_array(source_scenery())
		for monster in ["res://assets/library/cast/wrapper/MonsterPSX.fbx","res://assets/library/cast/frankie/big frankie/big frankie.glb"]: paths.append(monster)
		for i in load("res://scripts/campaign/residential_cast.gd").SKINS.size(): paths.append(load("res://scripts/campaign/residential_cast.gd").scene(i))
		if preloading:
			if background_pipelines() and not Cache.recording: paths.append(torch_path())
			# Read all startup assets before assembly, keeping the same progress
			# range when Start claims this job midway through preparation.
			if startup_media.is_empty(): startup_media=startup_asset_paths()
			for asset in SCENES.slice(1)+startup_media:
				if asset not in paths: paths.append(asset)
	# A remote state packet for an already-bound map needs only its index.
	if not assemble_neighborhood and not startup_package_path.is_empty(): paths=[startup_package_path]
	var handset: HandsetPass
	if overlap_handset:
		handset=HandsetPass.new()
		handset.start(self,ticket)
	var loaded=await read_resources(paths,ticket)
	while handset and not handset.done: await get_tree().process_frame
	if ticket!=generation or not loaded: return false
	if assemble_neighborhood:
		if source_pass and path==SCENES[0] and startup_package_path.is_empty():
			var staged=source_pass
			caption.text="槐荫里 · 街道"
			var join_us=Time.get_ticks_usec()
			while ticket==generation and staged==source_pass and not staged.pieces_done: await get_tree().process_frame
			if ticket!=generation or staged!=source_pass: return false
			if "--profile-loading" in OS.get_cmdline_user_args(): print("ENTRY_SOURCE_JOIN wait_ms=",(Time.get_ticks_usec()-join_us)/1000.)
			if not staged.complete or not is_instance_valid(prepared_map):
				finish(false); game.hud.notify("街区场景不完整，请检查游戏文件。",8); return false
		else: discard_map()
		if path==SCENES[0]: await prepare_neighborhood(ticket)
		else:
			prepared_map=resources[path].instantiate(); prepared_map.position=game.campaign.ORIGIN
			prepared_map.process_mode=Node.PROCESS_MODE_DISABLED; staging_parent().add_child(prepared_map)
			load("res://scripts/campaign/neighborhood_preparation.gd").apply_layout(prepared_map)
		# A failed page read can retire the map without changing the ticket.
		# Never warm a sensor or publish a path for an abandoned scene.
		if ticket!=generation or not is_instance_valid(prepared_map): return false
		if defer_heat and not await read_resources([thermal_cache.path()],ticket): return false
		if not await prepare_sensors(path,ticket): return false
		prepared_path=path
	return ticket==generation

func read_in_progress(asset: String) -> bool:
	var reader=pending_requests.get(asset)
	if reader is ScriptBatch:
		reader.set_paused(hold_background_read())
		return reader.thread.is_alive()
	return ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_IN_PROGRESS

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
			if preloading and (asset==PACKAGE or asset==startup_package_path or startup_package_path.is_empty() and asset==desk_street()):
				var reader=StreetRead.new()
				if asset==PACKAGE and not Cache.recording: reader.source_shell=asset
				if reader.start([asset])==OK:
					pending_requests[asset]=reader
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
	if not preloading and plate.destination=="intake": value=48.+34.*(index+portion)/count
	if not preloading and plate.destination=="facility": value=62.+26.*(index+portion)/count
	read_progress(value)

# Keep the original 15 + 25 + 35 points for scripts, media and pieces.
# Whichever lane finishes first contributes only its own completed work.
func read_progress(value: float):
	if source_pass:
		source_pass.base=maxf(source_pass.base,value)
		value=source_pass.base+source_pass.pieces
	progress.value=maxf(progress.value,value)

func finish_startup_media(job: ScriptBatch,files: Array,ticket: int) -> bool:
	# The same owner that joins the story graph cancels and collects these
	# files. A new ticket may reuse completed items, never an unfinished read.
	script_job=job
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("startup_media")
	var last=-1
	while ticket==generation and not job.collect(resources):
		job.set_paused(hold_background_read())
		var done=mini(job.count(),files.size()-1)
		if done!=last:
			caption.text="槐荫里 · "+resource_label(files[done])
			asset_progress(done+1,files.size()+1,0.)
			last=done
		await get_tree().process_frame
	if ticket!=generation:
		job.cancel()
		while not job.collect(resources): await get_tree().process_frame
	if script_job==job: script_job=null
	if ticket!=generation: return false
	trace.mark("batch")
	if not job.fault.is_empty() or not resources.has_all(files):
		push_error("Startup media read failed: "+job.fault)
		finish(false); game.hud.notify("读取资源失败，请检查游戏文件。",8); return false
	asset_progress(files.size(),files.size()+1,1.)
	return true

func read_resources(paths: Array,ticket: int) -> bool:
	for i in range(paths.size()):
		while ticket==generation and hold_background_read() and not pending_requests.has(paths[i]) and not resources.has(paths[i]):
			await get_tree().process_frame
		if ticket!=generation: return false
		# The index or the source shell is pinned. Drain its ordered list
		# of small props in one reader instead of waiting a display frame per
		# file. Pages and thermal templates still have separate read barriers.
		if i==1 and preloading and runtime_ready and paths[0] in [PACKAGE,startup_package_path] and script_job==null and pending_requests.is_empty():
			var files=paths.slice(1).filter(func(path): return not resources.has(path))
			if files.is_empty():
				asset_progress(paths.size()-1,paths.size(),1.); return true
			var job=ScriptBatch.new()
			job.is_media_batch=true; job.set_paused(hold_background_read())
			if job.start(files,"--profile-loading" in OS.get_cmdline_user_args())==OK:
				return await finish_startup_media(job,files,ticket)
		if request_resources(paths,i)!=OK:
			push_error("Resource request failed near: "+str(paths[i])); finish(false); game.hud.notify("读取资源失败，请重新入住。",8); return false
		var asset=paths[i]
		var reader=pending_requests.get(asset)
		if reader is ScriptBatch:
			if runtime_ready: caption.text="槐荫里 · "+resource_label(asset)
			while not reader.collect(resources):
				reader.set_paused(hold_background_read())
				asset_progress(i,paths.size(),reader.progress())
				await get_tree().process_frame
				if ticket!=generation: return false
			pending_requests.erase(asset)
			if reader.is_media_batch and "--profile-loading" in OS.get_cmdline_user_args():
				print("ENTRY_IMPORTS files=",reader.count()," first=",asset)
			if not reader.fault.is_empty() or not resources.has(asset):
				push_error("Street read failed: "+reader.fault)
				finish(false); game.hud.notify("读取街区失败，请重新入住。",8); return false
		if not resources.has(asset):
			if runtime_ready:
				if "/thermal_" in asset: caption.text="校准现场镜头"
				elif asset==FLOOR or asset==PLATFORM: caption.text="读取站台" if asset==PLATFORM else "读取设施"
				elif paths[0]==SCENES[1]: caption.text="准备交接区"
				elif asset==DISPATCH: caption.text="检查交班设备"
				elif not preloading and (progress.value>=86. or plate.destination!="home"): caption.text="检查随身物品"
				else: caption.text="槐荫里 · "+resource_label(asset)
			var trace=load("res://scripts/campaign/loading_trace.gd").new("preload "+asset)
			var error=OK
			if ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				error=ResourceLoader.load_threaded_request(asset)
			trace.mark("request")
			if error!=OK:
				push_error("Resource request failed: "+asset+" code="+str(error)); finish(false); game.hud.notify("读取资源失败，请重新入住。",8); return false
			var page_index=page_positions.get(asset,-1)
			var page_count=page_positions.size()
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
	if not entry.is_empty():
		var trace=load("res://scripts/campaign/loading_trace.gd").new("thermal")
		var bound=await game.campaign.handbook.phone.prepare_camera(game.campaign).load_prepared(prepared_map,entry,self,ticket)
		trace.mark("bind")
		if bound: return true
	if ticket==generation:
		push_error("Missing or incompatible prepared thermal map: "+scene_path)
		finish(false); game.hud.notify("现场镜头资源不完整，请重新安装游戏包。",8)
	return false

func finish_sensors(ticket: int,preview_camera: Camera3D=null) -> bool:
	if ticket!=generation: return false
	if preview_camera==null: game.campaign.prepare_field_props()
	var sensor=game.campaign.handbook.phone.camera_app
	if not is_instance_valid(sensor): return ticket==generation
	if sensor.thermal_scene.prepared:
		if not plate.transferring:
			caption.text="校准现场镜头"; progress.value=maxf(progress.value,97)
		if not await sensor.finish_preparation(self,ticket,preview_camera): return false
	return ticket==generation
func torch_path() -> String:
	var torch=load("res://scripts/held_prop_factory.gd").MODELS.flashlight
	var manifest=game.world.library.manifest
	return manifest.models[manifest.get("map_replacements",{}).get(torch,torch)]

func current_equipment_profile() -> Array:
	return [game.graphics_quality,game.graphics_detail.duplicate()]

# Submit the real skinned hand, shader and machined reflector. The driver
# owns persistent cache validity. Only coalesce completed draws in-process.
func submit_equipment(ticket: int):
	var profile=current_equipment_profile()
	if profile==equipment_profile: return
	var probe=Node3D.new()
	probe.hide(); probe.process_mode=Node.PROCESS_MODE_DISABLED
	staging_view.add_child(probe)
	probe.add_child(load("res://scripts/field_hand.gd").fitted_model())
	probe.add_child(load("res://scripts/held_prop_factory.gd").create("flashlight",game.world.library))
	queue_surfaces()
	RenderingServer.frame_post_draw.connect(finish_equipment.bind(ticket,weakref(probe),profile),CONNECT_ONE_SHOT)

func finish_equipment(ticket: int,reference: WeakRef,profile: Array):
	var probe=reference.get_ref()
	if not probe or probe.is_queued_for_deletion(): return
	if ticket==generation and probe.get_parent()==staging_view: equipment_profile=profile
	probe.queue_free()

func prime_shadow_mode():
	# Request the facility's shadow variant before loading street meshes.
	if shadow_mode_submitted or game.facility_ready or Cache.recording or RenderingServer.get_current_rendering_method()!="forward_plus": return
	var fixture=RenderingServer.omni_light_create()
	RenderingServer.light_omni_set_shadow_mode(fixture,RenderingServer.LIGHT_OMNI_SHADOW_DUAL_PARABOLOID)
	RenderingServer.free_rid(fixture)
	shadow_mode_submitted=true

func start_source_pieces(ticket: int,staged: SourcePass):
	var package=resources[PACKAGE]
	var trace=load("res://scripts/campaign/loading_trace.gd").new("assembly")
	mount_shell(package,trace)
	await next_work_frame(ticket)
	if ticket!=generation or staged!=source_pass: return
	assembly_budget_start=Time.get_ticks_usec()
	staged.complete=await assemble_pieces(package,ticket,0.,1.,null,staged)
	staged.pieces_done=true
	if ticket!=generation or not staged.complete: return
	trace.mark("street_pieces")
	# The first two V6 layout jobs use the real disabled street, not a
	# disposable cast. Only borrow the remaining story/props window when
	# their models and cut tables have already joined the serial reader.
	if not foreground_claimed or prepared_map.get_meta("layout_revision","")!="huaiyin-v6" or prepared_map.get_meta("prepared_runtime_layout",false): return
	if not resources.has_all(layout_caches(true)): return
	var community=load("res://scripts/campaign/community_scene.gd")
	var manifest=game.world.library.manifest
	for key in community.OUTFITS.values():
		var model=manifest.get("map_replacements",{}).get(key,key)
		if not resources.has(manifest.models.get(model,"")): return
	staged.fitting=true
	await get_tree().process_frame
	if ticket!=generation or staged!=source_pass: return
	load("res://scripts/campaign/compound_gate_collision.gd").apply(prepared_map)
	trace.mark("early_gates")
	await get_tree().process_frame
	if ticket!=generation or staged!=source_pass: return
	staged.complete=await community.apply_async(prepared_map,self,ticket)
	staged.fitting=false
	if ticket==generation and staged.complete: trace.mark("early_community")

func mount_shell(package,trace):
	prepared_map=package.shell.instantiate(); prepared_map.position=game.campaign.ORIGIN
	# Select the layout's navigation before the shell enters the tree; its
	# region must never publish the obsolete dispenser obstacles while loading.
	if not prepared_map.get_meta("prepared_runtime_layout",false):
		prepare_legacy_navigation(prepared_map)
	trace.mark("shell/instantiate")
	prepared_map.hide(); prepared_map.process_mode=Node.PROCESS_MODE_DISABLED
	staging_parent().add_child(prepared_map)
	if is_instance_valid(staging_view): prime_shadow_mode()
	trace.mark("shell/attach")

# One outstanding page, including while a large prefix is being attached.
# Poll only at existing slice boundaries; never wait for a future page.
class PageWindow:
	var paths=[]
	var ahead=0
	var reader
	var slice_reads=0

	func advance(loading,ticket: int,in_slice: bool=false) -> bool:
		if ticket!=loading.generation: return false
		if loading.hold_background_read(): return true
		while ahead<paths.size():
			var path=paths[ahead]
			if loading.resources.has(path):
				ahead+=1
				continue
			if loading.pending_requests.has(path):
				if ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_LOADED: break
				if not await loading.read_resources([path],ticket): return false
				if in_slice: slice_reads+=1
				ahead+=1
				continue
			if not loading.pending_requests.is_empty(): break
			if loading.request_resources(paths,ahead)!=OK:
				loading.finish(false); loading.game.hud.notify("读取街区失败，请重新入住。",8); return false
			# A shared dependency can be an immediate cache hit. In that
			# case the reader is still free for the next missing page.
			if not loading.resources.has(path): break
		return true

func prepare_neighborhood(ticket: int):
	caption.text="槐荫里 · 街道"
	var package=resources[PACKAGE if startup_package_path.is_empty() else startup_package_path]
	prepare_patterns()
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
	var order=[]
	var window: PageWindow
	if not startup_package_path.is_empty() and not package.pages.is_empty():
		order=package.read_order(entry_focus)
		window=PageWindow.new()
		page_positions.clear()
		for number in order:
			var path=package.pages[number]
			page_positions[path]=window.paths.size()
			window.paths.append(path)
		# Both script and prop lanes have joined. Use the same reader and
		# ticket for the first gap while the main thread mounts the shell.
		if not await window.advance(self,ticket): return
	var staged=source_pass
	if not staged: mount_shell(package,trace)
	var clinic: ClinicRead
	# A resident may stay at the desk until *after* script compilation.
	# Even on that path the hospital still needs its models and enamel art.
	var source_fit=preloading and startup_package_path.is_empty() and not Cache.recording and background_pipelines()
	if ((staged or source_fit) and not prepared_map.get_meta("prepared_runtime_layout",false)
			and script_job==null and pending_requests.is_empty()):
		var reader=ClinicRead.new()
		if reader.begin(load("res://scripts/campaign/clinic_fit.gd"))==OK:
			clinic=reader
			script_job=reader
	if staged:
		# Keep the clinic reader running during any remaining outfit steps.
		# The ordinary layout pass checks the gate and community completion
		# markers, so it also covers cold misses without fitting twice.
		var at=Time.get_ticks_usec()
		while ticket==generation and staged==source_pass and staged.fitting: await get_tree().process_frame
		if ticket!=generation or staged!=source_pass: return
		if not staged.complete:
			if clinic: clinic.cancel()
			finish(false); game.hud.notify("街区场景不完整，请检查游戏文件。",8); return
		if trace.enabled: print("ENTRY_FITTING_JOIN wait_ms=",(Time.get_ticks_usec()-at)/1000.)
		source_pass=null
	var probe: Node3D
	if preloading and not Cache.recording and background_pipelines():
		probe=prepare_player_avatar()
		submit_equipment(ticket)
		queue_surfaces()
		trace.mark("player_surfaces")
	await next_work_frame(ticket)
	if is_instance_valid(probe): probe.queue_free()
	if ticket!=generation: return
	if not order.is_empty():
		assembly_budget_start=Time.get_ticks_usec()
		var page_paths=window.paths
		window.reader=package.page_reader(prepared_map)
		var largest=0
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
			# A whole run may have arrived during story compilation. Spend
			# its assembly time reading the first actual gap, never a second
			# concurrent request. Cancellation still owns the one pending page.
			if not await window.advance(self,ticket): return
			caption.text="槐荫里 · 街道"
			# The file groups shared geometry; restore the authored order
			# before replaying the parent slots checked during the bake.
			var page=window.reader.ordered(resources[page_paths[page_index]],order[page_index])
			if not page:
				push_error("Invalid startup page order: "+page_paths[page_index])
				finish(false); game.hud.notify("街区场景不完整，请重新入住。",8); return
			if trace.enabled: largest=maxi(largest,page.pieces.size())
			if not await assemble_pieces(page,ticket,start+half,half,window): return
			if page_index%3==0 or page_index==page_paths.size()-1:
				queue_surfaces()
		if trace.enabled: print("ENTRY_PAGES pages=",order.size()," largest_prefix=",largest," slice_reads=",window.slice_reads)
		page_positions.clear()
	elif not staged:
		assembly_budget_start=Time.get_ticks_usec()
		if not await assemble_pieces(package,ticket,0.0,1.0): return
	if not staged: trace.mark("street_pieces")
	release_street_details()
	load("res://scripts/campaign/campaign_space.gd").prepare(prepared_map)
	await finish_neighborhood(ticket,trace,clinic)

func assemble_pieces(package,ticket: int,portion: float,span: float,window: PageWindow=null,staged: SourcePass=null) -> bool:
	var reader=window.reader if window else null
	var native=reader!=null and not reader.mounted.is_empty()
	var profile=reader==null and "--profile-loading" in OS.get_cmdline_user_args()
	var before_native=incremental_scene.native_scenes; var before_nodes=incremental_scene.streamed_nodes
	var yielded=0; var yields=0
	for i in package.pieces.size():
		var piece: Node
		if native:
			piece=reader.attach(package.pieces[i])
			incremental_scene.native_scenes+=1
		else:
			var parent=prepared_map.get_node_or_null(package.parents[i])
			if parent: piece=await incremental_scene.instantiate(package.pieces[i],parent,self,ticket)
		if ticket!=generation or staged!=source_pass: return false
		if not is_instance_valid(piece):
			# The staging owner must first join the compiler and media reader.
			if staged: return false
			finish(false); game.hud.notify("街区场景不完整，请检查游戏文件。",8); return false
		# Notify the UI once per presented slice, not once per static prop.
		if Time.get_ticks_usec()-assembly_budget_start>=FRAME_BUDGET_US:
			var points=(portion+float(i+1)/package.pieces.size()*span)*35.
			if staged:
				staged.pieces=points
				read_progress(staged.base)
			else: progress.value=40.+points
			var at=Time.get_ticks_usec() if profile else 0
			await next_work_frame(ticket)
			if ticket!=generation or staged!=source_pass: return false
			assembly_budget_start=Time.get_ticks_usec()
			if window and not await window.advance(self,ticket,true): return false
			if profile:
				yielded+=assembly_budget_start-at; yields+=1
	if profile:
		print("STREET_SOURCE pieces=",package.pieces.size()," native=",incremental_scene.native_scenes-before_native,
			" streamed_nodes=",incremental_scene.streamed_nodes-before_nodes," outer_yields=",yields," outer_wait_ms=",yielded/1000.)
	if staged:
		staged.pieces=35.
		read_progress(staged.base)
	else: progress.value=40.+(portion+span)*35.
	return ticket==generation
func prepare_legacy_navigation(prepared_map: Node3D):
	# All eleven setters below replace the same mesh. On a complete
	# source layout only the final one can reach NavigationRegion3D._ready.
	var courtyard=load("res://scripts/campaign/huaiyin_courtyard.gd")
	if source_pass and prepared_map.get_meta("layout_revision","")=="huaiyin-v6" and ResourceLoader.exists(courtyard.NAVIGATION):
		courtyard.prepare_navigation(prepared_map)
		return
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

# Pre-read only the source fit's own models and plates. Parse immutable
# PackedScene state, never instantiate nodes or touch the tree on the worker.
# Keep these temporary wrappers out of resources even on cancel/drain.
class ClinicRead extends ScriptBatch:
	var folder: String
	var pins={}

	func begin(fit) -> Error:
		folder=fit.ROOT
		var models={}
		for floor_id in fit.FLOORS:
			models[folder+floor_id+".glb"]=true
			for key in fit.SURVEY.get_meta(floor_id+"_instances"):
				models[folder+key+".glb"]=true
		is_media_batch=true
		read_ahead=true
		return start(models.keys(),"--profile-loading" in OS.get_cmdline_user_args())

	func read(paths: Array,profile: bool) -> Dictionary:
		var models=super.read(paths,profile)
		if models.size()!=paths.size(): return models
		# The same LS_Art_* names consumed by ClinicFit.place, plus the
		# shared Amber / EnamelInk / Vdu plate. No unrelated story photos.
		var plates={folder+"enamel.png":true}
		for model in models.values():
			var state=model.get_state()
			for i in state.get_node_count():
				var part=str(state.get_node_name(i))
				if part.begins_with("LS_Art_"):
					plates[folder+part.trim_prefix("LS_Art_")+".png"]=true
		models.merge(super.read(plates.keys(),profile))
		return models

	func collect(_resources: Dictionary) -> bool:
		return super.collect(pins)

func finish_neighborhood(ticket: int,trace,clinic: ClinicRead=null):
	# All mutations remain on the main thread, with event-loop turns between
	# bounded steps. Visibility tests need the map shown; its viewport is 3D-off.
	# Directional lights reach the distant menu too. Exclude its render layer
	# before making any prepared world visible; local lights cannot reach it.
	for light in prepared_map.find_children("*","DirectionalLight3D",true,false):
		light.light_cull_mask&=~load("res://scripts/menu_stage.gd").RENDER_LAYER
	prepared_map.show()
	queue_surfaces()
	var preparation=load("res://scripts/campaign/neighborhood_preparation.gd")
	var baked=prepared_map.get_meta("prepared_runtime_layout",false)
	# mount_shell placed the final V6 mesh before the region went live.
	# The legacy navigation steps only replace it with older whole-city
	# bakes. Keep every layout, resident-route and door-link operation.
	var final_mesh: NavigationMesh
	if not baked and prepared_map.get_meta("layout_revision","")=="huaiyin-v6":
		final_mesh=resources.get(load("res://scripts/campaign/huaiyin_courtyard.gd").NAVIGATION)
	var region=prepared_map.get_node_or_null("Navigation") if final_mesh else null
	var steps=[] if baked else preparation.layout_steps(prepared_map,self,ticket,final_mesh)
	var skipped_navigation=0
	var budget_start=0
	for i in steps.size():
		if region and region.navigation_mesh==final_mesh and steps[i].get_method()==&"prepare_navigation":
			skipped_navigation+=1
			continue
		caption.text="槐荫里 · 房间"
		progress.value=75.0+float(i)/steps.size()*4.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await next_work_frame(ticket)
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		if i==5 and clinic:
			var wait_start=Time.get_ticks_usec()
			while ticket==generation and not clinic.collect(resources):
				clinic.set_paused(hold_background_read())
				await get_tree().process_frame
			if ticket!=generation: return
			if script_job==clinic: script_job=null
			if not clinic.fault.is_empty():
				push_error("Source fitting read failed: "+clinic.fault)
				finish(false); game.hud.notify("读取资源失败，请检查游戏文件。",8); return
			if trace.enabled: print("ENTRY_CLINIC files=",clinic.pins.size()," wait_ms=",(Time.get_ticks_usec()-wait_start)/1000.)
			# Pin the actual assets across all three floors, including any
			# pause for Settings. Release them on completion or retirement.
			await steps[i].call()
			clinic.pins.clear()
			if ticket!=generation: return
		elif i==1:
			if not await load("res://scripts/campaign/community_scene.gd").apply_async(prepared_map,self,ticket): return
		elif i==2 and not load("res://scripts/campaign/offline_preparation.gd").available():
			if not await load("res://scripts/campaign/shared_home.gd").prepare_async(prepared_map,self,ticket): return
		else:
			await steps[i].call()
			if ticket!=generation: return
		trace.mark("layout_step_"+str(i))
	if trace.enabled and region: print("ENTRY_NAVIGATION reused=",skipped_navigation," graded=",region.navigation_mesh.has_meta("street_grades_revision"))
	steps=load("res://scripts/campaign/native_cabinet_layout.gd").preparation_steps(prepared_map)
	budget_start=0
	for i in steps.size():
		caption.text="槐荫里 · 家具"
		progress.value=79.0+float(i)/steps.size()*3.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await next_work_frame(ticket)
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		steps[i].call()
		trace.mark("cabinet_step_"+str(i))
	prepared_map.set_meta("prepared_runtime_layout",true)
	# Keep the same slice budget as the street. A fast cached resident
	# need not cost a full refresh; activation still owns chapter state.
	static_ready=true
	if ticket!=generation: return
	var residents=[]
	var cast_data=load("res://scripts/campaign/residential_cast.gd")
	caption.text="槐荫里 · 邻居"
	budget_start=0
	for i in cast_data.SKINS.size():
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await next_work_frame(ticket)
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		var actor=resources[cast_data.scene(i)].instantiate()
		prepared_map.add_child(actor); residents.append(prepared_map.get_path_to(actor))
	trace.mark("residents")
	prepared_map.set_meta("prepared_residents",residents)
	steps=[] if prepared_map.get_meta("prepared_runtime_render",false) else preparation.render_steps(prepared_map)
	budget_start=0
	for i in steps.size():
		caption.text="槐荫里 · 楼道"
		progress.value=82.0+float(i)/steps.size()*4.0
		# Already-baked steps may take microseconds. Yield on a time budget,
		# not once for every cabinet, while preserving cancellation boundaries.
		if budget_start==0 or Time.get_ticks_usec()-budget_start>=FRAME_BUDGET_US:
			await next_work_frame(ticket)
			if ticket!=generation: return
			budget_start=Time.get_ticks_usec()
		if i==2 and not load("res://scripts/campaign/offline_preparation.gd").available():
			await load("res://scripts/campaign/interior_surface_stability.gd").apply_async(prepared_map,self,ticket)
			if ticket!=generation: return
		elif i==12 and not load("res://scripts/campaign/offline_preparation.gd").available():
			# Source-only: finish the same occluders before surface batches.
			await load("res://scripts/campaign/current_geometry_occlusion.gd").apply(prepared_map,self,ticket)
			if ticket!=generation: return
		else: steps[i].call()
		trace.mark("render_step_"+str(i))
	# Refresh paint on cached and freshly assembled maps before shader warmup.
	load("res://scripts/campaign/huaiyin_manhole_paint.gd").apply(prepared_map)
	prepared_map.set_meta("prepared_runtime_render",true)
	await get_tree().physics_frame
	if ticket!=generation: return
	await next_work_frame(ticket)
func _collect_reads():
	var tail=story_job
	if tail:
		tail.cancel()
		while not tail.collect(resources): await get_tree().process_frame
		if story_job==tail: story_job=null
		runtime_ready=false
	var media=desk_media
	if media:
		media.cancel()
		var pins={}
		while not media.collect(pins): await get_tree().process_frame
		if desk_media==media: desk_media=null
	var job=script_job
	if job:
		job.set_paused(false)
		while not job.collect(resources): await get_tree().process_frame
		if script_job==job: script_job=null
		if common_reader==job: common_reader=null
	for asset in pending_requests.keys():
		var reader=pending_requests.get(asset)
		if reader is ScriptBatch:
			reader.set_paused(false)
			while not reader.collect(resources):
				# A retired street still completes for re-entry. Pace its
				# remaining shapes even without the original polling loop.
				if reader is StreetRead: reader.set_paused(false)
				await get_tree().process_frame
			pending_requests.erase(asset)
			continue
		while ResourceLoader.load_threaded_get_status(asset)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		var status=ResourceLoader.load_threaded_get_status(asset)
		if status in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
			var loaded=ResourceLoader.load_threaded_get(asset)
			if loaded!=null: resources[asset]=loaded
		pending_requests.erase(asset)

func drain_requests():
	await _collect_reads()
	await collect_patterns()
	while not fitting_groups.is_empty(): await get_tree().process_frame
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
		elif busy and startup_complete and is_instance_valid(prepared_map):
			# The player left after page assembly but before spawning. Retire
			# only the entry callback; the staged street is still reusable.
			generation+=1
			finish(false,true)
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

func retire_requests():
	# Stop old continuations (including a pending room draw) and wake any
	# paused reader before the renderer is stopped. No tree mutation here:
	# the window close callback can run in the middle of a frame.
	generation+=1
	if story_job:
		story_job.cancel()
		runtime_ready=false
	if script_job: script_job.cancel()
	if not fitting_scripts_ready(): runtime_ready=false
	if desk_media: desk_media.cancel()
	for reader in pending_requests.values():
		if reader is ScriptBatch:
			# Keep an in-flight shell for re-entry. A batch instead stops
			# between files and hands back only its completed assets.
			if reader.is_media_batch or game.quitting: reader.cancel()
			else: reader.set_paused(false)

func finish_cancel():
	# Synchronous cancellation must suspend partial callbacks before model/public
	# revert. Deferred tree/skin work may still arrive before queue_free flushes.
	if activation_model!=null and is_instance_valid(prepared_map): defer_prepared_signals(prepared_map)
	restore_activation_context()
	preloading=false; foreground_claimed=false; startup_complete=false; static_ready=false; waiting_for_start=false
	finish(false)

func cancel():
	retire_requests()
	finish_cancel()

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
	restore_solid_modes()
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
	street_details=null
	prepared_player_detail=null
	prepared_player_idle=null
	page_positions.clear()
	prepared_initial={}; activating_prepared=false
	if is_instance_valid(prepared_map):
		# An early street can be cancelled before handbook.gd has compiled.
		if not source_pass and is_instance_valid(game.campaign.handbook.phone.camera_app): game.campaign.handbook.phone.camera_app.discard_prepared(prepared_map)
		prepared_map.queue_free(); prepared_map=null
	source_pass=null
	prepared_path=""
	if is_instance_valid(staging_view): staging_view.queue_free(); staging_view=null
func finish(playing: bool,keep_prepared: bool=false):
	restore_solid_modes()
	facility_slice=""
	retire_arrival()
	if is_instance_valid(panel): panel.modulate.a=1.
	if is_instance_valid(plate): plate.cancel_label=""
	if not lobby_destination.is_empty():
		lobby_destination=""; lobby_preparing=false
		if not playing and game.authority and game.phase=="lobby": game._sync_lobby()
	var background_only=preloading and not foreground_claimed and not busy
	if keep_prepared and not preloading and not playing and is_instance_valid(prepared_map): prepared_map.hide()
	# A committed close has no next menu frame. Do not re-enable the
	# street, the desk's inset worlds or its pointer during disposal.
	if game.phase!="closing": resume_background()
	if not keep_prepared: discard_map()
	if background_only: hide(); return
	busy=false; game.ui_block=false
	if playing:
		archive_reads.clear()
		progress.value=100
		if game.campaign.active:
			game.campaign.refresh_loaded_hud()
			# Only now is the chapter's own roster and slot order bound. Menu
			# staging can prepare icons but must never assume a player's stock.
			if DisplayServer.get_name()!="headless": game.campaign.handbook.phone.prepare_first_stack()
	hide()
	if not playing and game.phase=="menu" and is_instance_valid(game.hud.menu_controls): game.hud.menu_controls.show()
	if playing: game.pointer.begin_play()
	elif game.phase!="closing": game.pointer.refresh()
