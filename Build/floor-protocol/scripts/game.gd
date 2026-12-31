extends Node3D

const PORT = 24572
const DIAL_MS=20000
const ADMISSION_MS=120000
enum JoinStep { DIAL, REGISTER, ROUND }
var listen_port=PORT
const VERSION = "0.24.0"
# Passenger branches use epoch-bound input and acknowledge the reception film.
# Separate, timestamped motion samples for occupied rides and flying drones.
# Several dogs of one breed now have distinct interaction and snapshot IDs.
# The two interlocked leaves add a door ID to the replicated floor.
# Two-way seams keep view and gait and carry dashboard state for each visitor.
# Unlisted return wickets and lower inspections change walkable geometry.
# Five corners around a square: quarter-turn seam and two switchboard keys.
# Each touched resident now owns a distinct live detour and input serial.
# Continuous sections replicate the occupied lane, not a landing revision.
# Washer intakes replicate per resident; no single shared return slot.
# Night-road guests and the host must agree on bends and shelter positions.
# The last order transfers all views to a host-timed scene. Older peers
# would still wait for a manual inspection at the restaurant window.
# Peers share the canned drink IDs, sip animation and personal recovery clock.
# All peers need the snack keys, bite models and shared boost rules.
# HY-07 uses a sorted physical door register, stacked flights and a three-stop F1.
# The 07 relief contact, personal wristbands and B4 shears need matching peers.
# Protocol 139: the residential pose includes whether the field of view is covered.
# Protocol 140: each visitor owns a stair interlock and return floor.
# Protocol 141: shared trolley, bell and press state; new escape lanes and exposures.
const NETWORK_PROTOCOL = 141
const Sliding=preload("res://scripts/sliding_door.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
var Freight: Script
const Airlock=preload("res://scripts/campaign/safe07_airlock.gd")
const Walk=preload("res://scripts/remote_walk.gd")
const JoinEndpoint = preload("res://scripts/join_endpoint.gd")
const RenderQuality = preload("res://scripts/render_quality.gd")
const DeferredQuality = preload("res://scripts/render_quality_deferred.gd")
const ROLES = ["接待员", "安保", "维修工", "临时员工"]
const RULES = {
	"bell": ["第二声铃响后，停止移动。", "首铃预告 4 秒；第二声后在走廊静止 4 秒。房间内可继续工作。"],
	"quiet": ["静默时段，避免噪音。", "每 72 秒的最后 20 秒，蹲着走，别跑跳、喊话或反复开关门。咖啡机、广播、诱饵和警报响着也会增加暴露。"],
	"light": ["黄灯期间，请关闭手电。", "走廊灯变黄后有 2 秒准备；在线摄像机会记录亮着的手电。按 F 关闭。"],
	"crouch": ["经过红框门时，保持低姿。", "北侧红色门框处由感应器核验姿态。用 Ctrl 蹲下再通过。"]
}
var world: Node3D
var ground
const FACILITY_STEPS=6
var facility_step=0
var facility_ready=false
var hud: CanvasLayer
var sound: Node
var campaign: Node
var field_pad
var field_mouse=preload("res://scripts/field_mouse.gd").new()
var tap_to_study=false
var reverse_belt=false
var pointer=preload("res://scripts/pointer_policy.gd").new()
var display_settings=preload("res://scripts/display_settings.gd").new()
var campaign_loading=preload("res://scripts/campaign/loading_screen.gd").new()
var facilities: Node
var guidance: Node
var spectator: Node
var storage
var expedition: Node
var director: Node
var orders: Node
var field_devices: Node
var reception: Node
var monsters: Node
var subway: Node
var speech: Node
var monitoring: Node
var lockers: Node
var local_player
var players = {}
var roster = {}
var state = {}
var phase = "menu"
var ui_block = false
const VIEW_MIN=60.
const VIEW_MAX=92.
const VIEW_DEFAULT=79.
var walking_fov=VIEW_DEFAULT
var ride_first_person=false
var invert_y=false
var pad_speed=1.0
var pad_rumble=.65
var noise_cues=false
var auto_watch=true
var debug_on_home=false
var team_slaps=true
signal captions_changed
var subtitle_size=0:
	set(value):
		var index=clampi(value,0,2)
		if subtitle_size==index: return
		subtitle_size=index
		captions_changed.emit()
var dark_subtitles=false:
	set(value):
		if dark_subtitles==value: return
		dark_subtitles=value
		captions_changed.emit()
var sensitivity = .00185
var game_brightness=1.0
var display_adjustment
var head_bob = true
var tap_to_run=false
var tap_to_crouch=false
var horror_fx = true
var graphics_quality = 1
var graphics_detail := {}
var fsr2 := RenderQuality.Fsr2.new()
var render_quality_ticket
var neighborhood_shadows = 0
var selected_role = 3
var selected_skin=""
var custom_skin=false
var selected_difficulty=1
var cast=load("res://scripts/cast.gd")
var display_name = "夜班员工"
var reconnect_token=""
var connection_tokens={}
var authority = true
var practice = true
var preview_camera: Camera3D
var menu_stage: Node3D
var film: ShaderMaterial
var net_clock=0.0
var walk_clock=0.0
var input_clock=0.0
var history_clock=0.0
var history: Array = []
var _sight_ray=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,9)
var rng=RandomNumberGenerator.new()
var nav=preload("res://scripts/campaign/section_paths.gd").new()
var nav_ready=false
var nav_subway_enabled=false
var nav_clock=0.0
var patrol_index=0
var patrol_points=[Vector3(0,0,-15),Vector3(.7,0,-7),Vector3(-.5,0,2),Vector3(.5,0,10),Vector3(-.7,0,3),Vector3(0,0,-9)]
var chase_peer=0
var last_seen=0.0
var practice_rescue_at=0.0
var practice_rescue_used=false
var events: Array = []
var boot_args: PackedStringArray
var qa_mode=false
var target_role=3
var join_address=""
var connecting_endpoint=""
var network_error=""
var network_entry_mode=""
var network_session: Node
var connection_deadline=0
var join_step=JoinStep.DIAL
var net_test_stage=0
var net_test_log: Array=[]
var snapshot_max_bytes=0
var snapshot_sequence=0
var last_snapshot_sequence=0
var shift_restart_revision=0
const SHIFT_ACTION_BOOT="_shift_action_boot"
var shift_action_peers={} # sockets that sent a reliable boot marker
var shift_action_pending={} # returning sockets still on the previous action stream
var net_cast_acks={}
var net_monitor_acks={}
var quitting=false
var boot_ready=false

func request_quit():
	if has_meta("boot_loader"):
		get_meta("boot_loader").close()
		return
	if quitting: return
	if field_pad: field_pad.stop()
	field_mouse.clear()
	var previous_phase=phase
	var previous_process_mode=process_mode
	quitting=true; process_mode=Node.PROCESS_MODE_DISABLED
	pointer.suspend()
	# The coordinator outlives this scene so deferred deletion and renderer
	# updates can finish before shared caches and engine servers are released.
	var shutdown=preload("res://scripts/game_shutdown.gd").new()
	shutdown.name="GameShutdown"
	get_tree().root.add_child(shutdown)
	shutdown.finish(self,previous_phase,previous_process_mode)

func _exit_tree():
	if render_quality_ticket!=null:
		render_quality_ticket.cancel()
		render_quality_ticket=null
	if not quitting: load("res://scripts/resource_cache_lifecycle.gd").release()

func startup_preparation_allowed() -> bool:
	return get_tree().current_scene==self and supports_background_loading()

func supports_background_loading() -> bool:
	return DisplayServer.get_name()!="headless" and not Array(boot_args).any(func(arg): return "-qa" in arg or "-test" in arg or "-net-" in arg or arg in ["--performance","--solo","--facilities"])

func _ready():
	var boot_trace=preload("res://scripts/campaign/loading_trace.gd").new("boot_ready")
	# GL's 16-bit spot-shadow depth causes bands on distant hospital walls.
	# Keep the real flashlight shadows and default bias; only increase depth
	# precision on the affected renderer (4096 atlas: about 32 MiB extra).
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		get_tree().root.positional_shadow_atlas_16_bits=false
		get_viewport().positional_shadow_atlas_16_bits=false
	boot_args=OS.get_cmdline_user_args()
	if boot_args.has("--street-map-v8"):
		set_physics_process(false)
		get_tree().change_scene_to_file.call_deferred("res://scenes/neighborhood/huaiyin_v8_preview.tscn")
		return
	# Menu preparation shares one cancellable job with the Start curtain.
	get_tree().set_auto_accept_quit(false)
	get_window().close_requested.connect(request_quit)
	qa_mode=boot_args.has("--qa") or boot_args.has("--net-test")
	pointer.setup(self)
	get_window().focus_exited.connect(field_mouse.clear)
	_register_inputs()
	preload("res://scripts/sound.gd").ensure_buses()
	_load_settings()
	apply_viewport_quality(get_viewport())
	boot_trace.mark("settings")
	if has_meta("boot_loader"): await get_meta("boot_loader").step("打开值班室",87)
	var desk_only=has_meta("boot_loader") and supports_background_loading()
	if not desk_only: install_world()
	boot_trace.mark("world")
	if has_meta("boot_loader"): await get_meta("boot_loader").step("接通值班广播",88)
	sound=load("res://scripts/sound.gd").new()
	sound.game=self
	add_child(sound)
	boot_trace.mark("services")
	if has_meta("boot_loader"): await get_meta("boot_loader").step("布置值班室",89)
	preview_camera=Camera3D.new()
	preview_camera.position=preload("res://scripts/floor_plan.gd").SPAWN+Vector3(.6,1.67,0)
	preview_camera.fov=75
	add_child(preview_camera)
	preview_camera.look_at(Vector3(-.2,1.6,-6))
	preview_camera.current=true
	boot_trace.mark("camera")
	menu_stage=load("res://scripts/menu_stage.gd").new(); add_child(menu_stage)
	if has_meta("boot_loader"): await menu_stage.build_async(self,get_meta("boot_loader"))
	else: menu_stage.build(self)
	boot_trace.mark("menu_build")
	if has_meta("boot_loader"): await get_meta("boot_loader").step("整理桌面物件",92)
	menu_stage.update_view(0,Vector2.ZERO) # The first draw already uses the menu camera pose.
	var fx=CanvasLayer.new()
	fx.layer=1
	add_child(fx)
	var rect=ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	film=ShaderMaterial.new()
	film.shader=load("res://shaders/film.gdshader")
	rect.material=film
	fx.add_child(rect)
	display_adjustment=preload("res://scripts/display_adjustment.gd").new()
	display_adjustment.film_layer=fx
	add_child(display_adjustment); apply_color()
	boot_trace.mark("effects")
	hud=load("res://scripts/hud.gd").new()
	hud.game=self
	add_child(hud)
	boot_trace.mark("hud")
	if has_meta("boot_loader"): await get_meta("boot_loader").step("核对登记簿",95)
	add_child(campaign_loading); campaign_loading.setup(self)
	if not desk_only:
		install_field()
		install_round_services()
		install_chapter()
	boot_trace.mark("desk")
	multiplayer.peer_connected.connect(_peer_connected)
	network_session=preload("res://scripts/network_session.gd").new(); network_session.setup(self); add_child(network_session)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	boot_trace.mark("network")
	# Explicit QA entries may inspect the facility before starting a round.
	if Array(boot_args).any(func(arg): return "-qa" in arg or "-test" in arg or "-net-" in arg): ensure_facility()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if facility_ready: _build_navigation()
	# Sample facility collisions before suspending the unused subtree. The
	# same static navigation grid is reused when the second act resumes it.
	if is_instance_valid(world): world.hide()
	if boot_args.has("--neighborhood-qa"):
		var qa=load("res://scripts/campaign/neighborhood_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--access-qa"):
		var qa=load("res://scripts/campaign/access_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--street-qa"):
		var qa=load("res://scripts/campaign/street_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--phone-qa"):
		var qa=load("res://scripts/campaign/phone_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--wardrobe-qa"):
		var qa=load("res://scripts/campaign/wardrobe_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--elevator-qa"):
		var qa=load("res://scripts/campaign/elevator_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--spiderbot-control-qa"):
		var test=load("res://scripts/campaign/spiderbot_control_qa.gd").new(); test.game=self; add_child(test)
	elif boot_args.has("--field-devices-qa") or boot_args.has("--field-devices-net-host") or boot_args.has("--field-devices-net-client"):
		var test=load("res://scripts/field_devices_qa.gd").new(); test.name="FieldDevicesQA"; test.game=self; add_child(test)
	elif boot_args.has("--speech-qa"):
		var test=load("res://scripts/speech_qa.gd").new(); test.name="SpeechQA"; test.game=self; add_child(test)
	elif boot_args.has("--reception-qa") or boot_args.has("--reception-net-host") or boot_args.has("--reception-net-client"):
		var test=load("res://scripts/reception_qa.gd").new(); test.name="ReceptionQA"; test.game=self; add_child(test)
	elif boot_args.has("--spiderbot-qa"):
		var test=load("res://scripts/campaign/spiderbot_qa.gd").new(); test.game=self; add_child(test)
	elif boot_args.has("--companions-qa"):
		var test=load("res://scripts/campaign/companions_qa.gd").new(); test.game=self; add_child(test)
	elif boot_args.has("--laundry-qa"):
		var test=load("res://scripts/campaign/laundry_qa.gd").new(); test.game=self; add_child(test)
	elif boot_args.has("--services-qa"):
		var qa=load("res://scripts/campaign/services_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--progression-qa"):
		var qa=load("res://scripts/campaign/progression_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--neighbor-jobs-qa"):
		var qa=load("res://scripts/campaign/neighbor_jobs_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--neighbor-routes-qa"):
		var qa=load("res://scripts/campaign/neighbor_routes_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--lobby-qa"):
		var qa=load("res://scripts/campaign/lobby_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--home-qa"):
		var qa=load("res://scripts/campaign/home_upgrade_qa.gd").new(); qa.game=self; add_child(qa)
	elif boot_args.has("--campaign") or boot_args.has("--five-day-v8"):
		await campaign_loading.begin(false)
	elif boot_args.has("--shift-qa") or boot_args.has("--shift-net-host") or boot_args.has("--shift-net-client"):
		var test=load("res://scripts/shift_qa.gd").new(); test.name="ShiftQA"; test.game=self; add_child(test)
	elif boot_args.has("--endpoint-qa"):
		var test=load("res://scripts/endpoint_qa.gd").new(); test.name="EndpointQA"; test.game=self; add_child(test)
	elif boot_args.has("--qa"):
		var test=load("res://scripts/qa.gd").new()
		test.game=self
		add_child(test)
	elif boot_args.has("--facilities"):
		var test=load("res://scripts/facility_qa.gd").new()
		test.game=self
		add_child(test)
	elif boot_args.has("--monitor-qa"):
		var test=load("res://scripts/monitor_qa.gd").new()
		test.game=self
		add_child(test)
	elif boot_args.has("--door-qa") or boot_args.has("--door-net-host") or boot_args.has("--door-net-client"):
		var test=load("res://scripts/door_qa.gd").new()
		test.game=self; add_child(test)
	elif boot_args.has("--floor-qa") or boot_args.has("--floor-net-host") or boot_args.has("--floor-net-client"):
		var test=load("res://scripts/floor_qa.gd").new()
		test.name="FloorQA"; test.game=self; add_child(test)
	elif boot_args.has("--execution-qa") or boot_args.has("--execution-net-host") or boot_args.has("--execution-net-client"):
		var test=load("res://scripts/execution_qa.gd").new()
		test.game=self; add_child(test)
	elif boot_args.has("--upgrade-qa") or boot_args.has("--upgrade-net-host") or boot_args.has("--upgrade-net-client"):
		var test=load("res://scripts/upgrade_qa.gd").new()
		test.game=self; add_child(test)
	elif boot_args.has("--inventory-qa") or boot_args.has("--inventory-net-host") or boot_args.has("--inventory-net-client"):
		var test=load("res://scripts/inventory_qa.gd").new()
		test.game=self; add_child(test)
	elif boot_args.has("--hands-qa"):
		var test=load("res://scripts/hands_qa.gd").new()
		test.game=self
		add_child(test)
	elif boot_args.has("--host-test"):
		host_game()
	elif boot_args.has("--join-test"):
		display_name="QA-%s" % OS.get_process_id()
		join_game("127.0.0.1")
	elif boot_args.has("--solo"):
		start_solo()
	elif boot_args.has("--performance"):
		var benchmark=load("res://scripts/performance.gd").new()
		benchmark.game=self
		add_child(benchmark)
	boot_trace.mark("await_ready")
	print("FLOOR_PROTOCOL_READY ",Engine.get_version_info().string)
	apply_render_quality()
	boot_ready=true
	if phase=="menu" and startup_preparation_allowed():
		campaign_loading.prime(self)
		campaign_loading.startup.call_deferred()

# The interactive office has no floor, roster, inventory or simulation.
# Direct scene entries still install all of them before their first callback.
func install_world():
	world=load("res://scripts/world.gd").new()
	world.game=self
	add_child(world)
	world.hide()
	ground=load("res://scripts/ground_items.gd").new()
	ground.game=self
	storage=load("res://scripts/storage.gd").new()
	storage.game=self
	Freight=load("res://scripts/campaign/safe07_freight.gd")
	RosterClock=load("res://scripts/campaign/ninth_shift.gd")

func install_field():
	hud.install_field()
	speech=load("res://scripts/speech.gd").new(); speech.name="Speech"; speech.game=self; add_child(speech)
	guidance=load("res://scripts/task_guidance.gd").new(); guidance.game=self; add_child(guidance)

func install_chapter():
	campaign=load("res://scripts/campaign/chapter_director.gd").new(); campaign.name="Campaign"; campaign.game=self; add_child(campaign)
	campaign.model.task_completed.connect(task_complete)
	var horror=load("res://scripts/campaign/horror_presentation.gd").new(); horror.name="HorrorPresentation"; horror.game=self; add_child(horror)
	if campaign_loading.desk_slot.is_empty():
		campaign.model.save_path=campaign.State.initial_slot(boot_args.has("--development"))
		preload("res://scripts/bloodlines_menu.gd").sync_resume(menu_stage)
	else:
		# The player may already have chosen another book or a review copy.
		campaign.model.save_path=campaign_loading.desk_slot

func _register_inputs():
	var keys={"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"jump":KEY_SPACE,"sprint":KEY_SHIFT,"crouch":KEY_CTRL,"flashlight":KEY_F,"terminal":KEY_TAB,"rules":KEY_R,"badge":KEY_Q,"interact":KEY_E,"verify":KEY_V,"camera_1":KEY_1,"camera_2":KEY_2,"camera_3":KEY_3,"camera_4":KEY_4,"camera_5":KEY_5,"camera_6":KEY_6,"camera_7":KEY_7,"camera_8":KEY_8,"pause":KEY_ESCAPE,"fullscreen":KEY_F11,"scan":KEY_Z,"aid_item":KEY_H,"lure_item":KEY_X,"inventory":KEY_B}
	# Z is a separate action in the residential chapter. The facility and
	# phone viewfinder retain their own scan and zoom handlers.
	keys["team_slap"]=KEY_Z
	for key in keys:
		if not InputMap.has_action(key): InputMap.add_action(key)
		var event=InputEventKey.new()
		event.physical_keycode=keys[key]
		InputMap.action_add_event(key,event)
	var glance=preload("res://scripts/campaign/shoulder_check.gd").ACTION
	if not InputMap.has_action(glance):
		InputMap.add_action(glance)
		var alt=InputEventKey.new(); alt.physical_keycode=KEY_ALT
		InputMap.action_add_event(glance,alt)

func _load_settings(path: String="user://preferences.cfg"):
	if path=="user://preferences.cfg" and OS.has_feature("five-day-original-v6-preview"): path="user://preferences-five-day-v6-preview.cfg"
	var config=ConfigFile.new()
	config.load(path)
	display_settings.read(config,get_window())
	reconnect_token=config.get_value("identity","reconnect_token","")
	if reconnect_token.length()<32:
		reconnect_token=Crypto.new().generate_random_bytes(24).hex_encode()
		config.set_value("identity","reconnect_token",reconnect_token); config.save(path)
	if config.load(path)==OK:
		sensitivity=clampf(config.get_value("control","sensitivity",.00185),.0006,.004)
		walking_fov=clampf(roundf(float(config.get_value("control","walking_fov",VIEW_DEFAULT))),VIEW_MIN,VIEW_MAX)
		ride_first_person=bool(config.get_value("control","ride_first_person",false))
		invert_y=bool(config.get_value("control","invert_y",false))
		pad_speed=clampf(float(config.get_value("control","pad_speed",1.0)),.4,1.8)
		pad_rumble=clampf(float(config.get_value("control","pad_rumble",.65)),0.,1.)
		noise_cues=bool(config.get_value("control","noise_cues",false))
		auto_watch=bool(config.get_value("accessibility","auto_watch",true))
		debug_on_home=bool(config.get_value("phone","debug_on_home",false))
		team_slaps=bool(config.get_value("network","team_slaps",config.get_value("network","paper_pranks",true)))
		subtitle_size=int(config.get_value("accessibility","subtitle_size",0))
		dark_subtitles=bool(config.get_value("accessibility","dark_subtitles",false))
		head_bob=config.get_value("control","head_bob",true)
		field_mouse.load_settings(config)
		tap_to_study=bool(config.get_value("control","tap_to_study",false))
		reverse_belt=bool(config.get_value("control","reverse_belt",false))
		tap_to_run=bool(config.get_value("control","tap_to_run",false))
		tap_to_crouch=bool(config.get_value("control","tap_to_crouch",false))
		horror_fx=config.get_value("graphics","horror_fx",true)
		game_brightness=clampf(float(config.get_value("graphics","brightness",1.0)),.65,1.5)
		graphics_quality=clampi(int(config.get_value("graphics","quality",RenderQuality.first_tier())),0,2)
		graphics_detail=RenderQuality.read(config,graphics_quality)
		fsr2.read(config)
		neighborhood_shadows=clampi(int(config.get_value("graphics","neighborhood_shadows",[2,1,0][graphics_quality])),0,2)
		selected_role=clampi(int(config.get_value("identity","role",3)),0,ROLES.size()-1)
		selected_skin=config.get_value("identity","skin","")
		# Builds before the room wardrobe always saved the same initial photo.
		custom_skin=bool(config.get_value("identity","custom_skin",selected_skin!=cast.uniform(3))) and cast.allowed(selected_skin)
		join_address=str(config.get_value("network","last_address",""))
		display_name=str(config.get_value("identity","name",display_name)).strip_edges().left(16)
		if display_name.is_empty(): display_name="夜班员工"
		AudioServer.set_bus_volume_db(0,linear_to_db(config.get_value("audio","volume",.8)))
	else: AudioServer.set_bus_volume_db(0,linear_to_db(.8))
	for bus in ["Music","SFX","UI","Voice"]:
		var bus_volume=clampf(float(config.get_value("audio",bus.to_lower(),1.0)),0.0,1.0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus),linear_to_db(bus_volume))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"),not bool(config.get_value("audio","music_enabled",true)))
	select_post(selected_role)
	if is_instance_valid(world): apply_render_quality()
	if is_instance_valid(display_adjustment): apply_color()

func select_post(role: int):
	selected_role=clampi(role,0,ROLES.size()-1)
	if not custom_skin: selected_skin=cast.uniform(selected_role)

func save_settings(path: String="user://preferences.cfg"):
	if path=="user://preferences.cfg" and OS.has_feature("five-day-original-v6-preview"): path="user://preferences-five-day-v6-preview.cfg"
	var config=ConfigFile.new()
	display_settings.write(config)
	fsr2.write(config)
	for key in graphics_detail: config.set_value("detail",key,graphics_detail[key])
	config.set_value("control","sensitivity",sensitivity)
	config.set_value("control","walking_fov",walking_fov)
	config.set_value("control","ride_first_person",ride_first_person)
	config.set_value("control","invert_y",invert_y)
	config.set_value("control","pad_speed",pad_speed)
	config.set_value("control","pad_rumble",pad_rumble)
	config.set_value("control","noise_cues",noise_cues)
	config.set_value("accessibility","auto_watch",auto_watch)
	config.set_value("phone","debug_on_home",debug_on_home)
	config.set_value("network","team_slaps",team_slaps)
	config.set_value("accessibility","subtitle_size",subtitle_size)
	config.set_value("accessibility","dark_subtitles",dark_subtitles)
	config.set_value("control","head_bob",head_bob)
	field_mouse.write_settings(config)
	config.set_value("control","tap_to_study",tap_to_study)
	config.set_value("control","reverse_belt",reverse_belt)
	config.set_value("control","tap_to_run",tap_to_run)
	config.set_value("control","tap_to_crouch",tap_to_crouch)
	config.set_value("graphics","horror_fx",horror_fx)
	config.set_value("graphics","brightness",game_brightness)
	config.set_value("graphics","quality",graphics_quality)
	config.set_value("graphics","neighborhood_shadows",neighborhood_shadows)
	config.set_value("identity","role",selected_role)
	config.set_value("identity","custom_skin",custom_skin)
	config.set_value("identity","skin",selected_skin)
	config.set_value("identity","name",display_name)
	config.set_value("identity","reconnect_token",reconnect_token)
	config.set_value("network","last_address",join_address)
	config.set_value("audio","volume",db_to_linear(AudioServer.get_bus_volume_db(0)))
	for bus in ["Music","SFX","UI","Voice"]:
		config.set_value("audio",bus.to_lower(),db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))))
	config.set_value("audio","music_enabled",not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	return config.save(path)

func apply_color():
	display_adjustment.set_grade(game_brightness,display_settings.contrast,display_settings.saturation)

func set_game_brightness(value: float):
	game_brightness=clampf(value,.65,1.5)
	if is_instance_valid(display_adjustment): apply_color()

func set_graphics_quality(value: int):
	graphics_quality=clampi(value,0,2)
	graphics_detail.clear()
	neighborhood_shadows=[2,1,0][graphics_quality]
	apply_render_quality(true)

func custom_quality() -> bool:
	return not graphics_detail.is_empty() or neighborhood_shadows!=2-graphics_quality

func apply_viewport_quality(view: Viewport):
	RenderQuality.viewport(view,graphics_quality,graphics_detail,fsr2)

func set_fsr2_mode(mode: int):
	fsr2.mode=mode
	# Explicit native output means 1:1 even on the 80% and 112.5% tiers.
	if mode==0: RenderQuality.edit(graphics_quality,graphics_detail,"scale",100.)
	RenderQuality.resolution(get_viewport(),graphics_quality,graphics_detail,fsr2)

func set_graphics_detail(key: String,value):
	RenderQuality.edit(graphics_quality,graphics_detail,key,value)
	if key in ["ao","indirect","glow","fog","filter"]:
		apply_render_quality(true)
	else:
		apply_viewport_quality(get_viewport())

func apply_render_quality(defer_scene: bool=false):
	if render_quality_ticket!=null:
		render_quality_ticket.cancel()
		render_quality_ticket=null
	apply_viewport_quality(get_viewport())
	if defer_scene:
		# Show the current camera immediately while other environments and
		# imported material samplers catch up in the budgeted traversal.
		var camera=get_viewport().get_camera_3d()
		if camera: RenderQuality.environment(camera.environment,graphics_quality,graphics_detail)
		RenderQuality.environment(get_viewport().find_world_3d().environment,graphics_quality,graphics_detail)
		render_quality_ticket=DeferredQuality.scene_deferred(self,graphics_quality,2500,graphics_detail)
	else:
		RenderQuality.scene(self,graphics_quality,graphics_detail)
	apply_neighborhood_graphics()

func set_neighborhood_shadows(value: int):
	neighborhood_shadows=clampi(value,0,2)
	apply_neighborhood_graphics()

func apply_neighborhood_graphics():
	if not is_instance_valid(campaign) or not is_instance_valid(campaign.map): return
	if campaign.map.get_meta("layout_revision","")!="huaiyin-v6": return
	load("res://scripts/campaign/huaiyin_render_budget.gd").set_quality(campaign.map,graphics_quality)
	var sun=campaign.map.get_node_or_null("Sun")
	if not sun: return
	sun.shadow_enabled=neighborhood_shadows!=2
	sun.directional_shadow_max_distance=30.0 if neighborhood_shadows==1 else 55.0

func start_solo():
	if not is_instance_valid(campaign) and not await campaign_loading.claim_desk(): return
	if is_instance_valid(campaign): campaign.stop()
	_reset_network()
	authority=true
	practice=true
	roster={1:{"name":display_name,"role":selected_role,"skin":selected_skin}}
	start_round()

func host_game():
	if not is_instance_valid(campaign) and not await campaign_loading.claim_desk(): return
	if phase in ["connecting","lobby"]: return
	if campaign_loading.preloading: campaign.stop()
	network_entry_mode="host"
	_reset_network()
	network_error=""
	var peer=ENetMultiplayerPeer.new()
	if boot_args.has("--host-test") or OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")=="1" and (boot_args.has("--inventory-net-host") or boot_args.has("--shift-net-host") or boot_args.has("--field-devices-net-host")):
		peer.set_bind_ip("127.0.0.1")
	var error=peer.create_server(listen_port,7)
	if error!=OK:
		_network_failed("无法接通 UDP %s，请关闭占用此端口的房间再试。" % listen_port)
		return
	multiplayer.multiplayer_peer=peer
	authority=true
	practice=false
	roster={1:{"name":display_name,"role":selected_role,"skin":selected_skin}}
	phase="lobby"
	hud.show_menu()
	print("HOST_LISTENING ",listen_port)

func join_game(address: String):
	if not is_instance_valid(campaign) and not await campaign_loading.claim_desk(): return
	if phase in ["connecting","lobby"]: return
	network_entry_mode="join"
	join_address=address.strip_edges()
	var endpoint=JoinEndpoint.parse(join_address,PORT)
	if not endpoint.error.is_empty():
		_network_failed(endpoint.error)
		return
	if campaign_loading.preloading: campaign.stop()
	_reset_network()
	network_error=""
	save_settings()
	connecting_endpoint=endpoint.display
	var peer=ENetMultiplayerPeer.new()
	var error=peer.create_client(endpoint.host,endpoint.port)
	if error!=OK:
		_network_failed("无法连接，请检查域名和 UDP 映射。")
		return
	multiplayer.multiplayer_peer=peer
	authority=false
	practice=false
	phase="connecting"
	wait_for_join(JoinStep.DIAL)
	hud.show_menu()

func connection_window() -> int:
	return DIAL_MS if join_step==JoinStep.DIAL else ADMISSION_MS

# A transport handshake isn't a seat. The host can still be building the
# room, then sending a late arrival the first reliable round snapshot.
func wait_for_join(step: JoinStep):
	join_step=step
	connection_deadline=Time.get_ticks_msec()+connection_window()

func _reset_network():
	if is_instance_valid(network_session): network_session.reset()
	join_step=JoinStep.DIAL
	connection_deadline=0
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	# All gameplay traffic goes through the host, including the replicated roster.
	# Disable automatic peer-to-peer relays and their redundant disconnect packets.
	multiplayer.server_relay=false
	for p in players.values(): p.queue_free()
	players.clear()
	local_player=null
	roster.clear()
	connection_tokens.clear()
	shift_restart_revision=0
	shift_action_peers.clear(); shift_action_pending.clear()
	storage.clear_shift()
	state.clear()
	preview_camera.current=true

func _connected():
	if authority or phase!="connecting" or join_step!=JoinStep.DIAL or connection_deadline<=0: return
	wait_for_join(JoinStep.REGISTER)
	# A client does not necessarily receive peer_connected(1) when relay is
	# disabled. Configure the server endpoint explicitly before its cold boot.
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.get_peer(1).set_timeout(32,ADMISSION_MS,ADMISSION_MS)
	if boot_args.has("--join-test"):
		selected_skin=cast.pool("staff")[OS.get_process_id()%81].key
		reconnect_token=Crypto.new().generate_random_bytes(24).hex_encode()
	_register_employee.rpc_id(1,display_name,selected_role,NETWORK_PROTOCOL,selected_skin,reconnect_token,preload("res://scripts/campaign/road_models.gd").installed_mask())

func _connection_failed():
	if phase!="connecting": return
	_network_failed("未接通。请核对房间是否已开和 UDP 地址。")

func _network_failed(message: String):
	if not network_session.pending_reason.is_empty(): message=network_session.pending_reason
	_reset_network()
	phase="menu"
	network_error=message
	hud.notice_until=0
	world.hide()
	hud.show_menu()
	if is_instance_valid(menu_stage): menu_stage.present_network(hud,network_entry_mode)
	else: hud.notify(message,10)
	if startup_preparation_allowed(): campaign_loading.startup.call_deferred()

func _server_disconnected():
	# Acknowledging our own departure must not reopen the desk and start
	# another street preload after the renderer has stopped.
	if authority or phase in ["menu","closing"]: return
	if "--profile-loading" in boot_args: print("NETWORK_SERVER_DISCONNECTED phase=",phase," loading=",campaign_loading.busy)
	if is_instance_valid(speech): speech.close()
	if is_instance_valid(reception): reception.finish(false)
	if is_instance_valid(campaign): campaign.stop()
	if boot_args.has("--join-test"):
		print("NET_CLIENT_COMPLETE verified=",state.get("verified",0)," power=",state.get("power_done",false))
		get_tree().quit(0)
		return
	_network_failed("与房主的连接已断开。可检查地址后重新加入。")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _peer_connected(id):
	# Imported campaign scenes can take several seconds on a cold cache.
	# Keep the transport alive during that bounded loading pause.
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.get_peer(id).set_timeout(32,ADMISSION_MS,ADMISSION_MS)
		if authority and id>1: network_session.begin_registration(id)

func _peer_disconnected(id):
	# The host's final save already includes the whole party.
	if phase=="closing" or not authority: return
	network_session.registration_deadlines.erase(id)
	if not roster.has(id) and not players.has(id): return
	if is_instance_valid(campaign) and campaign.active: campaign.furniture.release(id,false)
	if is_instance_valid(campaign): campaign.release_fridges(id)
	if is_instance_valid(campaign):
		campaign.ready_peers.erase(id)
		campaign.forget_map_peer(id)
		campaign.slap.set_ready(id,false)
		campaign.slap.spent.erase(id)
		campaign.shoulders.leave(campaign,id)
		var facility=campaign.facility_story
		if campaign.enabled and not campaign.active and is_instance_valid(facility) and facility.should_keep_departure_live(id):
			facility.keep_departure_live(id)
		elif campaign.enabled and not campaign.active and is_instance_valid(facility) and facility.can_write_rolling_checkpoint():
			# The post-removal checkpoint saves the bag and returned quest items together.
			campaign.remember_member(id,false)
		else: campaign.remember_member(id)
	if is_instance_valid(campaign): campaign.member_tokens.erase(id)
	if is_instance_valid(campaign) and campaign.enabled and not campaign.active and is_instance_valid(campaign.facility_story):
		campaign.facility_story.project_bands()
	if is_instance_valid(campaign): campaign.access.c=campaign; campaign.access.finish(id,true)
	if is_instance_valid(campaign) and campaign.active:
		campaign.model.data.get("nutrition",{}).erase(str(id))
		campaign.public=campaign.model.public_view()
	if is_instance_valid(campaign): campaign.release_cargo(id)
	network_session.forget(id)
	shift_action_peers.erase(id); shift_action_pending.erase(id)
	roster.erase(id)
	if players.has(id):
		# Leaving a settled shift must not announce another lost case.
		if phase!="result" or campaign.enabled:
			director.drop_case(players[id])
			expedition.exit_hiding(players[id])
		storage.park_shift(players[id])
		Passage.leave(state,id)
		players[id].queue_free()
		players.erase(id)
	connection_tokens.erase(id)
	if is_instance_valid(campaign) and campaign.enabled and not campaign.active and is_instance_valid(campaign.facility_story):
		# Commit shared containers and the dropped unique case with the saved
		# departing inventory, so disconnect cannot duplicate a recent pickup.
		campaign.facility_story.checkpoint()
	# ENet can deliver several disconnections in one poll. Broadcast after that
	# poll has removed all closed peers, not from inside its disconnect callback.
	_sync_lobby.call_deferred()
	_refresh_campaign_housing.call_deferred()
	if phase=="lobby": _refresh_lobby_seats()
	log_event("员工离线",str(id))

func _refresh_campaign_housing():
	if authority and is_instance_valid(campaign) and campaign.enabled: campaign.rebalance_team()

# Only the host assigns clothes. A new arrival never changes an occupied
# seat, and the fallback belongs to the room, not to the local preferences.
func seat_employee(id: int):
	var used=[]
	for other in roster:
		if other!=id: used.append(roster[other].get("skin",""))
	var member=roster[id]
	member.skin=cast.seat_skin(int(member.role),str(member.get("skin","")),used)

# ENet sees connections before registration and briefly after removal.
# Only admitted guests may receive room transitions or gameplay notices.
func room_peers() -> PackedInt32Array:
	var ids=PackedInt32Array()
	if authority and not practice and multiplayer.has_multiplayer_peer():
		for id in multiplayer.get_peers():
			if roster.has(id): ids.append(id)
	return ids

# Updating a roster does not leave the room. Rebuilding the entire menu
# closes an open save chooser and releases the loading screen's input lock.
func _refresh_lobby_seats():
	var panel=hud.menu_controls.get_node_or_null("NetworkPanel") if is_instance_valid(hud.menu_controls) else null
	if is_instance_valid(panel) and panel.has_node("NetworkMembers"): panel.refresh_members()
	else: hud.show_menu()

func _sync_lobby():
	var state_name=phase
	if phase=="lobby" and not campaign_loading.lobby_destination.is_empty():
		state_name=campaign_loading.lobby_destination
	for id in room_peers(): _lobby_update.rpc_id(id,roster,state_name)

@rpc("any_peer","call_remote","reliable")
func _register_employee(employee_name: String,role: int,protocol_version: int=1,skin: String="",resume_token: String="",fleet_mask: int=0):
	if not authority: return
	var id=multiplayer.get_remote_sender_id()
	if id<=1 or roster.has(id) or network_session.removing.has(id) or id not in multiplayer.get_peers(): return
	if network_session.registration_expired(id): return
	if protocol_version!=NETWORK_PROTOCOL:
		network_session.refuse_registration(id,"房主使用联机协议 %s，请换用相同版本再连接。"%NETWORK_PROTOCOL,12)
		return
	var required=preload("res://scripts/campaign/road_models.gd").installed_mask()
	if (fleet_mask & required)!=required:
		network_session.refuse_registration(id,"缺少房主使用的街区车型。请换用包含相同车辆的完整游戏再加入。",12)
		return
	if phase not in ["lobby","playing"]:
		network_session.refuse_registration(id,"本局已结束。请等房主重新开房后再加入。",8); return
	if multiplayer.multiplayer_peer.refuse_new_connections:
		network_session.refuse_registration(id,"列车已关门，本局无法再加入。",8); return
	if resume_token.length()<32 or resume_token.length()>128:
		network_session.refuse_registration(id,"缺少有效客户端身份，请使用当前版本。",8); return
	if network_session.blocked(resume_token):
		network_session.refuse_registration(id,"该客户端已被房主封禁，请联系房主解除封禁。",10); return
	if roster.size()>=8:
		network_session.refuse_registration(id,"房间已满（8 / 8）。请等待空位后重试。",8)
		return
	if resume_token==reconnect_token or resume_token in connection_tokens.values() or (is_instance_valid(campaign) and campaign.enabled and not campaign.token_available(id,resume_token)):
		network_session.refuse_registration(id,"该战役身份仍在线，或缺少有效重连凭证。请使用独立客户端身份。",8)
		return
	if is_instance_valid(campaign) and campaign.enabled and campaign.model.data.get("stage","")=="home" and campaign.model.data.get("five_day",{}).get("event","")=="E-02":
		var transfer=campaign.model.data.five_day.world.get("evacuation",{})
		var reserved=transfer.get("manifest",{}) if transfer.get("boarded",false) else transfer.get("junction",{}).get("crew",{})
		if (transfer.get("boarded",false) or reserved.size()>=8) and not reserved.has(resume_token.sha256_text()):
			network_session.refuse_registration(id,"接应车已经点名。请用原身份重连，或等全员到达 SAFE-07 后加入。",12)
			return
	if is_instance_valid(campaign) and campaign.enabled and not load("res://scripts/campaign/neighborhood_layout.gd").night_admission(campaign,resume_token):
		network_session.refuse_registration(id,"正在夜袭，入口修复后可加入。本夜已参加的身份可使用原凭证重连。",12)
		return
	roster[id]={"name":employee_name.strip_edges().left(16),"role":clampi(role,0,3),"skin":skin if cast.allowed(skin) else ""}
	network_session.registration_deadlines.erase(id)
	connection_tokens[id]=resume_token
	if is_instance_valid(campaign) and campaign.enabled:
		var saved=campaign.member_identity(resume_token)
		if not saved.is_empty(): roster[id]=saved
	seat_employee(id)
	_sync_lobby()
	if phase=="playing":
		_spawn_player(id)
		_round_boot.rpc_id(id,roster,state,practice)
		if is_instance_valid(campaign) and campaign.enabled:
			campaign.attach_member(id,resume_token)
			campaign.rebalance_team()
			campaign._boot.rpc_id(id,campaign.network_view(campaign.public))
	elif phase=="lobby": _refresh_lobby_seats()
	print("EMPLOYEE_JOINED ",id," count=",roster.size())
	if boot_args.has("--host-test") and roster.size()==8:
		print("NET_TEST_EIGHT_CONNECTED")
		start_round(1947)

@rpc("authority","call_remote","reliable")
func _lobby_update(data: Dictionary,server_phase: String):
	if phase=="connecting" and server_phase=="playing" and join_step==JoinStep.REGISTER and connection_deadline>0 and data.has(multiplayer.get_unique_id()):
		wait_for_join(JoinStep.ROUND)
	roster=data
	if server_phase=="lobby" or server_phase in campaign_loading.LOBBY_SCENES:
		phase="lobby"
		connection_deadline=0
		_refresh_lobby_seats()
		campaign_loading.stage_lobby(server_phase)
	for id in players.keys():
		if not roster.has(id):
			players[id].queue_free()
			players.erase(id)

func _spawn_player(id: int):
	if players.has(id): return
	var p=load("res://scripts/player.gd").new()
	p.game=self
	p.peer_id=id
	p.local=id==multiplayer.get_unique_id()
	p.role=int(roster[id].role)
	p.skin=roster[id].get("skin","")
	if not cast.allowed(p.skin):
		p.skin=cast.uniform(p.role)
		roster[id].skin=p.skin
	p.name_tag=roster[id].name
	p.position=(subway.refs.arrival.global_position if is_instance_valid(subway) and subway.active() else world.layout.SPAWN)+Vector3((players.size()%4-1.5)*.65,0,floorf(players.size()/4.0)*1.1)
	if is_instance_valid(campaign) and campaign.active and is_instance_valid(campaign.map):
		p.position=campaign.map.get_node("Spawn").global_position+Vector3((players.size()%4)*.65,0,floorf(players.size()/4.0)*.85)
	add_child(p)
	p.build()
	players[id]=p
	storage.resume_shift(p)
	if p.local:
		local_player=p
		preview_camera.current=false

# The desk, settings and save chooser never need a floor, cameras or
# threat systems. The normal loader owns their scripts before we install
# them; a direct round / network boot can still enter synchronously.
var round_services_ready=false
func install_round_services():
	if round_services_ready: return
	expedition=load("res://scripts/expedition.gd").new()
	expedition.game=self; expedition.cabinets.game=self
	add_child(expedition)
	director=load("res://scripts/night_director.gd").new()
	director.game=self
	add_child(director)
	director.set_process(false)
	orders=load("res://scripts/work_orders.gd").new()
	orders.game=self
	add_child(orders)
	monsters=load("res://scripts/encounters.gd").new()
	monsters.game=self
	add_child(monsters)
	lockers=load("res://scripts/locker_pressure.gd").new()
	lockers.game=self; add_child(lockers)
	monitoring=load("res://scripts/monitor_system.gd").new()
	monitoring.game=self
	add_child(monitoring)
	subway=load("res://scripts/subway.gd").new(); subway.name="Subway"; subway.game=self; add_child(subway)
	field_devices=load("res://scripts/field_devices.gd").new(); field_devices.game=self; add_child(field_devices)
	reception=load("res://scripts/reception_dialogue.gd").new(); reception.name="ReceptionDialogue"; reception.game=self; add_child(reception)
	facilities=load("res://scripts/facility_tasks.gd").new(); facilities.game=self; add_child(facilities)
	spectator=load("res://scripts/spectator.gd").new(); spectator.game=self; add_child(spectator)
	hud.install_monitor()
	round_services_ready=true

func ensure_facility():
	install_round_services()
	# Network round packets and non-menu starts still need a synchronous
	# entry point. Complete (rather than repeat) any interrupted warmup.
	while not facility_ready: prepare_facility_step()

func prepare_facility_step():
	if facility_ready: return
	install_round_services()
	match facility_step:
		0:
			world.hide()
			world.attach_floor()
		1: world.build()
		2:
			director.build(); director.set_process(true)
			orders.build()
		3: subway.setup()
		4: facilities.build(); field_devices.build()
		5: monitoring.build_regions(); world.add_monitor_screen()
	facility_step+=1
	facility_ready=facility_step==FACILITY_STEPS

# A residential solo round needs the authored spawn/door/relay registry,
# not a second live level. Never take this shortcut for a network packet.
func has_floor_registry() -> bool:
	var floor=world.staged_floor
	return facility_ready or (is_instance_valid(floor) and floor.binding>floor.Binding.REGISTRY)

func start_round(round_seed: int=0,residential_entry: bool=false,campaign_facility: bool=false):
	if not authority: return
	if not (residential_entry and practice and phase=="menu" and has_floor_registry() and campaign_loading.busy):
		ensure_facility()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.refuse_new_connections=false
	hud.backpack.close(false)
	rng.seed=round_seed if round_seed!=0 else int(Time.get_unix_time_from_system())%2147483647
	var seed_value=rng.seed
	var rule_pool=["bell","light","crouch","quiet"]
	var selected: Array=[]
	for i in range(2):
		var index=rng.randi_range(0,rule_pool.size()-1)
		selected.append(rule_pool.pop_at(index))
	var sequences=[[1,3,2],[2,1,3],[3,2,1],[2,3,1]]
	state={"terraced":true,"section_revision":3,"section_file":{},"seed":seed_value,"elapsed":0.0,"remaining":720.0,"rules":selected,"power_done":false,"archive_done":false,"reception_done":false,"repair_step":0,"sequence":sequences[rng.randi_range(0,3)],"repair_next":0.0,"visitor_index":0,"visitor_checked":false,"visitor_number":rng.randi_range(170,990),"parity":rng.randi_range(0,1),"warden":Vector3(0,-100,0),"warden_yaw":0.0,"warden_moving":false,"mimic":Vector3(-5,-8.4,-2.5),"mimic_yaw":0.0,"mimic_active":false,"polluted_channel":rng.randi_range(0,7),"pollution":false,"lamp_tests":{},"replay_entities":[],"result":"","captures":0,"violations":0,"verified":0,"doors":{}}
	# The shared round still owns the roster, equipment, doors and legacy
	# state, but a residential arrival is not a facility shift announcement.
	# Travel with the existing boot packet, including for late joiners.
	if residential_entry: state["residential_entry"]=true
	if campaign_facility: state["facility_entry"]=true
	for key in world.doors: state.doors[key]=false
	lockers.reset()
	expedition.reset()
	storage.reset()
	director.reset()
	orders.reset()
	world.wing.reset()
	monsters.reset()
	monitoring.reset()
	subway.reset(); speech.reset(); reception.reset(); facilities.reset()
	state.remaining=1080.0 if selected_difficulty==0 else 720.0 if selected_difficulty==2 else 900.0
	practice_rescue_used=false
	net_test_stage=0
	net_cast_acks.clear()
	net_monitor_acks.clear()
	practice_rescue_at=0
	patrol_index=0
	chase_peer=0
	history.clear()
	events.clear()
	# A rematch keeps the socket. Only the host has seen every correction;
	# the final position snapshot can arrive after the reliable result.
	var revision=0
	if phase=="result" and not (practice or campaign.enabled or residential_entry or campaign_facility):
		for p in players.values(): revision=maxi(revision,p.position_revision+1)
	for p in players.values(): p.queue_free()
	players.clear()
	local_player=null
	# A continued pre-wardrobe save may contain several copies of the old
	# default. Resolve once before the reliable round boot builds any rigs.
	if not practice:
		var used=[]
		for id in roster:
			var member=roster[id]
			member.skin=cast.seat_skin(int(member.role),str(member.get("skin","")),used)
			used.append(member.skin)
	for id in roster: _spawn_player(id)
	_apply_round_start(revision)
	var initial=state
	if revision>0:
		# Boot only. Older clients converge on the first normal snapshot;
		# a late join on a different socket still starts at revision zero.
		initial=state.duplicate()
		initial["position_revision"]=revision
	for id in room_peers(): _round_boot.rpc_id(id,roster,initial,practice)
	log_event("街区入住" if residential_entry else "夜班开始","种子 %s；%s 人" % [seed_value,roster.size()])

@rpc("authority","call_remote","reliable")
func _round_boot(data: Dictionary,initial: Dictionary,is_practice: bool):
	connection_deadline=0
	ensure_facility()
	roster=data
	state=initial
	practice=is_practice
	for p in players.values(): p.queue_free()
	players.clear()
	local_player=null
	for id in roster: _spawn_player(id)
	var revision=int(initial.get("position_revision",0))
	initial.erase("position_revision")
	_apply_round_start(revision)

func _apply_round_start(revision: int=0):
	shift_restart_revision=revision
	shift_action_pending.clear()
	if revision>0:
		for p in players.values():
			p.position_revision=revision
			if authority and not p.local: shift_action_pending[p.peer_id]=true
	campaign.vitals.reset_actions()
	guidance.reset_round()
	hud.journal_page=0
	var residential=state.get("residential_entry",false)
	world.visible=not residential
	subway.clear_views(); speech.close()
	hud.backpack.storage_seen=-1
	hud.backpack.container=""
	hud.backpack.visible=false
	pointer.release()
	snapshot_sequence=0
	last_snapshot_sequence=0
	walk_clock=0.
	phase="playing"
	if authority and is_instance_valid(campaign_loading.plate): campaign_loading.plate.cancel_label=""
	ui_block=false
	for key in world.doors:
		var door=world.doors[key]
		door.ai_next=0.
		Sliding.sync(door,state,true)
	hud.show_game()
	hud.rules_visible=false
	hud.rules_until=0
	if residential: return
	pointer.refresh()
	if not state.get("facility_entry",false) and not state.get("campaign_mode",false):
		if not authority:
			# Send once even on first admission. This precedes every action on
			# the same reliable channel, independently of the motion stream.
			if not campaign.enabled: request_action(SHIFT_ACTION_BOOT,str(revision))
			# A guest joining mid-shift must retain the host's live speech and probes.
			speech.reset_local(); monitoring.reset_local(); reception.reset()
		hud.monitor_panel.reset_shift()
		sound.effect("bell",-18,.8)
	_refresh_round_navigation.call_deferred()
	if boot_args.has("--join-test"):
		local_player.monitor=true
		local_player.channel=2
		request_action("check_visit")
		request_action("repair_digit","1")
		request_action("extra","emf")

# Exclusive scenes must not swallow a controller's neutral samples or
# leave its synthetic E / Shift down. A real key can take over the slot.
func _discard_field_input(event: InputEvent):
	if event.has_meta(&"field_pad") or event.has_meta(&"field_mouse"): return
	var skip=KEY_NONE
	if event is InputEventKey and event.pressed:
		skip=event.physical_keycode if event.physical_keycode else event.keycode
	if not field_mouse.active.is_empty(): field_mouse.clear(skip)
	if field_pad: field_pad.discard(event,skip)

func _input(event):
	if not pointer.owns_focus():
		# Returning alone still lets background events reach GUI and player nodes.
		if field_pad: field_pad.blur()
		_discard_field_input(event)
		get_viewport().set_input_as_handled()
		return
	if not field_pad and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		# Don't load a texture and a pointer scene on the first idle-stick
		# sample. A controller needs an intentional edge, like mouse capture.
		var neutral=not event.pressed if event is InputEventJoypadButton else absf(event.axis_value)<.32
		if neutral or not is_instance_valid(hud):
			get_viewport().set_input_as_handled()
			return
		field_pad=load("res://scripts/field_pad.gd").new()
		field_pad.name="FieldPad"; add_child(field_pad); field_pad.setup(self)
	if phase=="playing" and is_instance_valid(campaign) and campaign.active and campaign.sharing_robot_feed():
		_discard_field_input(event)
		get_viewport().set_input_as_handled()
		return
	if phase=="menu": campaign_loading.desk_input(event)
	# A modal, hit or seat may have taken over since the press.
	if event is InputEventMouseButton and not event.pressed and field_mouse.release(event.button_index):
		get_viewport().set_input_as_handled()
		return
	# Private views can consume every gameplay event, including the only
	# click that re-arms the mouse after Alt+Tab. Give that gesture (and F1)
	# to the window first, without stealing clicks from open panels.
	if phase=="playing" and not ui_block and is_instance_valid(local_player) and (local_player.restrained() or local_player.traversing or local_player.rail_phase!=""):
		if (event is InputEventMouseButton or event is InputEventKey and event.physical_keycode==KEY_F1) and pointer.input(event):
			if event is InputEventKey: field_mouse.clear()
			get_viewport().set_input_as_handled()
			return
	if phase=="playing" and is_instance_valid(campaign) and campaign.active and campaign.diner_input(event):
		_discard_field_input(event)
		get_viewport().set_input_as_handled()
		return
	if phase=="playing" and is_instance_valid(local_player) and local_player.restrained() and not local_player.lost and not ui_block and not (is_instance_valid(campaign) and campaign.paused):
		var menu=event.is_action("pause") or event.is_action("fullscreen") or event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START
		if not menu:
			_discard_field_input(event)
			if local_player.submerged: campaign.five_day.air.input(campaign,event)
			get_viewport().set_input_as_handled()
			return
	# Suppress gameplay edges before quick slots, melee and world actions.
	# Releases still reach their owners. Keep pause and focus controls usable.
	if not ui_block and is_instance_valid(local_player) and local_player.slap_stunned():
		var locked_key=event is InputEventKey and event.pressed and event.physical_keycode!=KEY_F1 and not event.is_action("pause") and not event.is_action("fullscreen")
		var locked_pad=event is InputEventJoypadButton and event.pressed and event.button_index!=JOY_BUTTON_START
		if locked_key or locked_pad or event is InputEventJoypadMotion or event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
			_discard_field_input(event)
			get_viewport().set_input_as_handled()
			return
	if field_pad and field_pad.input(event):
		get_viewport().set_input_as_handled()
		return
	if phase=="playing" and is_instance_valid(local_player) and not ui_block and not campaign_loading.busy:
		if campaign.active and campaign.public.get("five_day",{}).get("event","")=="E-02" and campaign.five_day.evacuation.journey.input(event,local_player):
			get_viewport().set_input_as_handled(); return
		if is_instance_valid(spectator) and spectator.input(event):
			get_viewport().set_input_as_handled(); return
		if not campaign.paused and not campaign.failure:
			if (local_player.downed or not local_player.recall_dials.is_empty() or (not campaign.enabled and pointer.gameplay())) and campaign.vitals.input(event):
				get_viewport().set_input_as_handled(); return
	if phase=="playing" and is_instance_valid(local_player) and local_player.lost and not ui_block and not campaign.paused:
		if not event.is_action("pause") and not event.is_action("fullscreen"):
			if event is InputEventMouseMotion and pointer.gameplay(): local_player.screen_look(event.screen_relative)
			get_viewport().set_input_as_handled()
			return
	if phase=="playing" and is_instance_valid(campaign) and campaign.active and campaign.public.get("five_day",{}).get("event","")=="D5-04" and campaign.five_day.refuge.breach.input(event):
		get_viewport().set_input_as_handled()
		return
	if field_mouse.input(self,event):
		get_viewport().set_input_as_handled()
		return
	if campaign_loading.busy or campaign_loading.foreground_claimed:
		# Only the visible exit key may reach the sheet's real Button.
		if campaign_loading.plate.targets_exit(event): return
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			campaign_loading.back_out()
		return
	if not is_instance_valid(hud): return
	if is_instance_valid(campaign) and campaign.active and campaign.shoulders.input(campaign,event):
		get_viewport().set_input_as_handled()
		return
	# At home E can spend a bank charge before ChapterDirector sees the
	# event. Let a pending wheel change claim that press first as well.
	if is_instance_valid(campaign) and campaign.enabled and (not campaign.active or event.is_action_pressed("interact")):
		var bag=campaign.campaign_inventory
		if is_instance_valid(bag.belt) and bag.belt.input_during_turn(bag,event):
			get_viewport().set_input_as_handled()
			return
	if hud.grabbed():
		var from_panel=ui_block or hud.backpack.visible
		if from_panel: campaign.phone_facility.break_away()
		if (from_panel and not ui_block and event is InputEventMouseButton) or event.is_action_pressed("inventory") or event.is_action_pressed("terminal") or event.is_action_pressed("rules"):
			get_viewport().set_input_as_handled()
			return
	if hud.recorder.open:
		if hud.recorder.intercept(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(campaign) and campaign.active and is_instance_valid(local_player) and campaign.rides.riders.has(local_player.peer_id) and campaign.rides.input(event):
		get_viewport().set_input_as_handled(); return
	# The desk and standalone pause use the same page keys as the watch.
	# Keep letter keys available for their live keyboard tester.
	if hud.modal=="settings" and event is InputEventKey and event.pressed:
		var page_key=event.physical_keycode if event.physical_keycode else event.keycode
		var watch=phase=="playing" and campaign.enabled and not campaign.active
		if (page_key in [KEY_PAGEUP,KEY_PAGEDOWN] or watch) and load("res://scripts/watch_break.gd").shortcut(hud.modal_controls,event):
			get_viewport().set_input_as_handled(); return
	if hud.modal==hud.CAMPAIGN_OVERWRITE:
		if hud.input_campaign_overwrite(event): get_viewport().set_input_as_handled()
		return # Leave native buttons/focus navigation to the modal's Controls only.
	if is_instance_valid(campaign) and campaign.enabled and campaign.handbook.phone.lock.input(event):
		get_viewport().set_input_as_handled(); return
	if is_instance_valid(campaign) and campaign.enabled and campaign.services.notifications.quick_open_input(event):
		get_viewport().set_input_as_handled(); return
	if is_instance_valid(campaign) and campaign.enabled and is_instance_valid(campaign.handbook.phone.camera_app) and campaign.handbook.phone.camera_app.live:
		if campaign.handbook.phone.camera_app.input(event): get_viewport().set_input_as_handled(); return
		if campaign.campaign_inventory.input(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(campaign) and campaign.enabled and campaign.survival.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(menu_stage) and menu_stage.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(speech) and speech.is_open():
		if speech.input(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(campaign) and campaign.enabled and campaign.phone_power.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(campaign) and campaign.active:
		if campaign.input(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(reception) and reception.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(subway) and subway.ticket_input(event): get_viewport().set_input_as_handled(); return
	if ground and ground.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(field_devices) and field_devices.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(campaign) and campaign.enabled and campaign.phone_facility.input(event): get_viewport().set_input_as_handled(); return
	if is_instance_valid(speech):
		if speech.input(event): get_viewport().set_input_as_handled(); return
		if speech.is_open(): return
	if is_instance_valid(guidance) and pointer.focused and guidance.input(event): get_viewport().set_input_as_handled(); return
	if pointer.input(event): get_viewport().set_input_as_handled(); return
	if not pointer.focused: return
	if hud.backpack and hud.backpack.input(event): get_viewport().set_input_as_handled(); return
	if phase!="playing" or ui_block or not pointer.gameplay() or not is_instance_valid(local_player): return
	var p=local_player
	if event is InputEventMouseButton and not pointer.blocked():
		if p.study.press(p,event):
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not event.has_meta(&"field_pad"):
			if is_instance_valid(campaign) and campaign.enabled and campaign.survival.wants_attack(p):
				campaign.request("melee")
			else:
				hud.backpack.deposit_held(event)
			get_viewport().set_input_as_handled()
			return
	if p.hidden or p.captured or p.monitor or p.death_until>state.get("elapsed",0) or hud.rules_visible: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if guidance.campaign_facility(): return # the campaign belt or an in-world control owns the wheel
			var choices=p.inventory.ORDER.filter(func(k): return k not in ["fuse","tapes","case","terminal","badge"] and p.inventory.available(k,p))
			if choices.is_empty(): return
			var index=choices.find(p.inventory.equipped)
			request_action("inventory_equip",choices[posmod(index+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),choices.size())])
			get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_RIGHT or (event.button_index==MOUSE_BUTTON_LEFT and event.has_meta(&"field_pad")):
			var key=p.inventory.equipped
			if p.inventory.USE_ACTIONS.has(key): request_action(p.inventory.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")
			elif key=="flashlight": p.toggle_flashlight(); sound.effect("switch",-25)
			elif key=="terminal": toggle_monitor()
			elif key=="badge": p.badge_until=state.elapsed+2.5; sound.effect("cloth",-25)
			get_viewport().set_input_as_handled()

func _unhandled_input(event):
	if is_instance_valid(campaign) and campaign.active: return
	if not pointer.owns_focus(): return
	if phase=="playing" and not pointer.gameplay() and not event.is_action_pressed("pause") and not event.is_action_pressed("fullscreen") and not (is_instance_valid(local_player) and local_player.monitor): return
	if phase=="playing" and is_instance_valid(local_player) and local_player.death_until>state.get("elapsed",0): return
	if phase=="playing" and not ui_block and is_instance_valid(local_player):
		if event.is_action_pressed("aid_item"): request_action("use_supply","aid")
		if event.is_action_pressed("lure_item"): request_action("use_supply","lure")
		if event.is_action_pressed("scan"): request_action("scan")
	if event.is_action_pressed("fullscreen"):
		display_settings.toggle(get_window()); save_settings()
	if event.is_action_pressed("pause") and phase=="playing":
		if hud.modal!="": hud.close_modal()
		elif is_instance_valid(local_player) and not ui_block and local_player.has_meta("physical_container") and not local_player.monitor and not local_player.hidden:
			request_action("container_cancel",str(local_player.get_meta("physical_container")))
			pointer.resume_from_ui()
		elif is_instance_valid(local_player) and local_player.hidden:
			request_action("extra",local_player.hide_key)
			pointer.resume_from_ui()
		elif is_instance_valid(local_player) and local_player.monitor:
			local_player.monitor=false
			local_player.stationary_monitor=false
			pointer.resume_from_ui()
		else: hud.toggle_pause()
	if event.is_action_pressed("interact") and phase=="playing" and not ui_block and is_instance_valid(local_player) and not local_player.captured:
		var recipient=load("res://scripts/campaign/physical_items.gd").facility_give_target(local_player,local_player.inventory.equipped)
		if recipient>0:
			request_action("inventory_give",local_player.inventory.equipped+":"+str(recipient)); return
		if local_player.monitor:
			if local_player.stationary_monitor: toggle_monitor()
			return
		if local_player.hidden:
			request_action("extra",local_player.hide_key)
			return
		var key=local_player.aim_target()
		if key=="security":
			hud.rules_visible=false
			local_player.stationary_monitor=true
			local_player.monitor=monitoring.can_operate(local_player)
			if not local_player.monitor: return
			if is_instance_valid(campaign) and campaign.enabled: campaign.phone_facility.enter_station()
			sound.ui("open" if local_player.monitor else "close")
		elif key=="exit" and director.lift_step(local_player)=="equip" and _near(local_player,key):
			request_action("inventory_equip","case")
		elif key=="rescue" and field_devices.available():
			world.terminals.rescue.inquire(self)
		elif key.begins_with("supply_") and state.searched.has(key):
			var pending=storage.intent(local_player,key)
			if pending.get("amount",1)<1: return
			if pending.get("equip",false): request_action("inventory_equip",pending.item)
			else: request_action("container_collect",key)
		elif key.begins_with("door_"):
			# A local attempt, including a locked latch, not a replay of
			# replicated floor motion or an AI request. Airlocks power themselves.
			if key not in Airlock.RAIL and world.doors.has(key) and _near(local_player,key):
				local_player.arm_motion.contact.section(local_player,world.doors[key])
			request_action("door",key)
		elif key.begins_with("hide_") or key in ["emf","coffee","radio"]: request_action("extra",key)

func toggle_monitor():
	if not is_instance_valid(local_player) or phase!="playing": return
	if not local_player.monitor and (local_player.hidden or local_player.captured or local_player.downed or local_player.death_until>state.get("elapsed",0)): return
	if is_instance_valid(campaign) and campaign.enabled and not campaign.active:
		if is_instance_valid(campaign.phone_facility.station): campaign.phone_facility.leave_station()
		elif campaign.modal_key=="handbook": campaign.close_panel()
		else: campaign.handbook.open("terminal")
		return
	if not local_player.monitor and not local_player.inventory.available("terminal",local_player): return
	hud.rules_visible=false
	if local_player.monitor:
		local_player.monitor=false
	elif local_player.battery>0:
		if not monitoring.can_operate(local_player): return
		local_player.monitor=true
	else: hud.notify("终端电量耗尽。安保室可免费查看并充电。",4)
	sound.ui("open" if local_player.monitor else "close")

# The HUD owns the same pause sheet after the facility handoff. Focus
# loss only holds solo time; it must never cast a vote for a network peer.
func facility_paused() -> bool:
	return campaign.enabled and not campaign.active and campaign.paused

func solo_clock_held() -> bool:
	if not practice or phase!="playing" or campaign_loading.busy: return false
	return hud.modal=="settings" or not pointer.owns_focus()

func _physics_process(delta):
	if phase=="connecting" and connection_deadline>0 and Time.get_ticks_msec()>=connection_deadline:
		if join_step==JoinStep.DIAL:
			_network_failed("呼叫超时。请核对房主地址和 UDP 端口。")
		else:
			# Registration may have succeeded on the host. Release the
			# connection just like Esc before offering a same-room retry.
			var reason="等待房主同步进度超时。请重新加入。" if join_step==JoinStep.ROUND else "等待房主确认加入超时。请稍后重试。"
			network_session.leave_with_reason(reason)
		return
	if phase!="playing": return
	if is_instance_valid(campaign_loading) and campaign_loading.busy: return
	if facility_paused():
		# Keep sending the vote and its release even when world time stops.
		if authority: send_field_snapshot(delta)
		return
	if solo_clock_held():
		# Standalone shifts present the rescue strip here, above the HUD.
		if not campaign.enabled and ui_block: campaign.vitals.view.present(campaign,local_player,false)
		return
	ground.sync()
	var campaign_trace=preload("res://scripts/campaign/loading_trace.gd").new("game_fixed_tick") if is_instance_valid(campaign) and campaign.loading_trace_ticks>0 else null
	if campaign.enabled: campaign.survival.tick(delta)
	else:
		campaign.vitals.tick(delta)
		if is_instance_valid(local_player):
			campaign.vitals.view.present(campaign,local_player,phase=="playing" and not ui_block and not local_player.fully_dead() and not local_player.captured and not hud.rules_visible and not local_player.monitor)
	if phase!="playing": return
	if campaign_trace: campaign_trace.mark("survival")
	if is_instance_valid(campaign) and campaign.active:
		campaign.tick(delta)
		if authority and not practice and campaign.active and not campaign.paused and not campaign.failure:
			_tick_walk(delta,true)
		if campaign_trace: campaign_trace.mark("campaign")
		return
	if world.depth and (not authority or subway.active()): world.depth.spans.sync(self)
	if is_instance_valid(local_player):
		input_clock+=delta
		if input_clock>=Walk.INTERVAL:
			input_clock=0
			var p=local_player
			var packet={"grounded":p.grounded,"pos":p.position,"revision":p.position_revision,"yaw":p.yaw,"pitch":p.pitch,"busy":ui_block or hud.rules_visible or not pointer.gameplay(),"badge":p.badge,"crouch":p.crouching,"flashlight":p.flashlight,"monitor":p.monitor,"stationary":p.stationary_monitor,"channel":p.channel,"hold":pointer.gameplay() and not hud.rules_visible and Input.is_action_pressed("interact") and not ui_block and not p.inventory.busy(p),"target":p.aim_target() if not ui_block else ""}
			if state.get("campaign_mode",false):
				packet["field_epoch"]=campaign.session_clock_epoch
				packet["grasp"]=Input.is_action_pressed("interact")
				if p.turn_phase<1. and packet.target=="exit": packet.hold=false
			if p.hidden: packet["quiet"]=not packet.busy and Input.is_action_pressed("sprint")
			if authority: _accept_input(p.peer_id,packet)
			else:
				packet["frame"]=Engine.get_physics_frames()
				_input_packet.rpc_id(1,packet)
		film.set_shader_parameter("danger",local_player.exposure/100.0)
	if not authority: return
	if campaign.vitals.team_downed():
		send_field_snapshot(delta); return
	state.elapsed+=delta
	Airlock.tick(self)
	if not subway.active():
		if world.imprint: world.imprint.tick(self)
		if world.depth: world.depth.tick(self)
	if state.has("intake_arrival") and not state.intake_arrival.has("trip_at"):
		campaign.facility_story.landing.arrival_tick(state)
	subway.tick(delta); speech.tick(delta)
	if phase!="playing": return
	# A clock in an unbroken circuit advances only if someone on the
	# team is still in the ordinary building. Pausing never solves it.
	if subway.active() or not world.depth or not world.depth.isolated(self):
		state.remaining=maxf(0,state.remaining-delta)
	state.pollution=state.elapsed>float(state.get("clean_until",0)) and state.elapsed>24 and fmod(state.elapsed,64.0)>20 and fmod(state.elapsed,64.0)<48
	storage.tick()
	if not subway.active():
		director.tick(delta)
		lockers.tick(delta)
		expedition.tick(delta)
	_tick_players(delta)
	if phase!="playing": return
	if is_instance_valid(campaign.facility_story) and campaign.facility_story.task_pending and not subway.active():
		campaign.facility_story.checkpoint()
	monsters.tick(delta)
	monitoring.tick(delta)
	_tick_mimic(delta)
	history_clock+=delta
	if history_clock>.25:
		history_clock=0
		history.append({"entities":_live_entities(),"time":state.elapsed})
		if history.size()>44: history.pop_front()
		if history.size()>28:
			state.replay_entities=history[history.size()-29].entities
			state.replay_time=history[history.size()-29].time
	if state.remaining<=0 and not subway.frozen(): finish(false,"末班车停运。站台广播开始点你的名字。" if subway.active() else "封楼时间已到。所有临时身份已失效。")
	if not practice and not subway.frozen(): _tick_walk(delta,false)
	send_field_snapshot(delta)
	if boot_args.has("--host-test") and state.elapsed>3 and not state.get("net_supply_check",false):
		state["net_supply_check"]=true
		state.blackout=true
		state.case_ground=true
		state.case_pos=Vector3(0,0,14)
		for id in players:
			if id!=1:
				players[id].supplies.battery=1
				players[id].battery=40
	if boot_args.has("--host-test") and state.elapsed>12:
		var ok=players.size()==8 and not state.visitor_checked
		var drained=0
		var inventory_consumed=0
		var invalid_pickups=0
		for id in players:
			if id!=1 and players[id].battery<97: drained+=1
			if id!=1 and players[id].supplies.battery==0 and players[id].battery>60: inventory_consumed+=1
			if id!=1 and players[id].detector: invalid_pickups+=1
		ok=ok and drained==7
		ok=ok and inventory_consumed==7 and invalid_pickups==0
		ok=ok and net_cast_acks.size()==7
		ok=ok and net_monitor_acks.size()==7
		print("NET_TEST_COMPLETE players=",players.size()," drained_clients=",drained," snapshot_bytes=",snapshot_max_bytes," remote_invalid_rejected=",not state.visitor_checked," passed=",ok)
		var qa_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "res://qa"
		DirAccess.make_dir_recursive_absolute(qa_dir)
		var f=FileAccess.open(qa_dir.path_join("network-report.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"players":players.size(),"clients_with_authoritative_battery_drain":drained,"clients_with_replicated_item_consumption":inventory_consumed,"clients_verified_cast_and_night_state":net_cast_acks.size(),"clients_verified_monitor_marks_and_probes":net_monitor_acks.size(),"invalid_remote_equipment_pickups_rejected":invalid_pickups==0,"invalid_remote_interactions_rejected":not state.visitor_checked,"snapshot_max_bytes":snapshot_max_bytes,"reliable_fallback_threshold":1150,"passed":ok},"  "))
		get_tree().quit(0 if ok else 1)

func send_field_snapshot(delta: float):
	net_clock+=delta
	if net_clock>=.066:
		net_clock=0
		var recipients=room_peers()
		if not recipients.is_empty():
			# A hundred closed doors used to cost more than all player poses.
			# The save stays keyed by name; only the repeated wire image is packed.
			var fields=state.duplicate()
			fields.doors=Sliding.pack(world,state.doors)
			if state.has("door_reverse"): fields.door_reverse=Sliding.pack(world,state.door_reverse)
			var raw=var_to_bytes([fields,_player_snapshots()])
			var payload=PackedByteArray()
			payload.resize(8)
			snapshot_sequence+=1
			payload.encode_u32(0,raw.size())
			payload.encode_u32(4,snapshot_sequence)
			payload.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
			snapshot_max_bytes=maxi(snapshot_max_bytes,payload.size())
			for peer in recipients:
				if payload.size()<1150: _snapshot.rpc_id(peer,payload)
				else: _snapshot_reliable.rpc_id(peer,payload)

@rpc("any_peer","call_remote","reliable")
func _test_cast_ack(skin: String,monster_keys: Array,ground: bool,blackout: bool):
	if not authority or not boot_args.has("--host-test"): return
	var id=multiplayer.get_remote_sender_id()
	var expected=state.monsters.map(func(m): return m.key)
	if players.has(id) and skin==roster[id].get("skin","") and cast.allowed(skin) and monster_keys==expected and ground and blackout:
		net_cast_acks[id]=true

@rpc("any_peer","call_remote","reliable")
func _test_monitor_ack(ch: int,mark_seen: bool,result: String):
	if not authority or not boot_args.has("--host-test"): return
	var id=multiplayer.get_remote_sender_id()
	var probe=state.monitor_probes.get(ch,{})
	if mark_seen and result=="live" and state.monitor_marks.has(id) and probe.get("by",0)==id and probe.get("result","")=="live":
		net_monitor_acks[id]=true

# Send only motion at this cadence. Walking and ridden vehicles each fit
# in a single datagram and neither waits for a reliable story update.
func _tick_walk(delta: float,residential: bool):
	walk_clock+=delta
	if walk_clock<Walk.INTERVAL: return
	walk_clock=0.
	var peers=room_peers()
	if peers.is_empty(): return
	var keys=PackedInt32Array()
	var poses=PackedVector3Array()
	for id in players:
		var p=players[id]
		if not p.free_remote_walk(): continue
		if residential and id!=1 and not campaign.ready_peers.has(id): continue
		var frame=Engine.get_physics_frames() if p.local else p.remote_walk.tick
		if frame<0: continue
		keys.append(id)
		keys.append(frame)
		keys.append(p.trail_revision if residential else p.position_revision)
		poses.append(p.position if p.local else p.target_pos)
		var flags=int(p.grounded)+2*int(p.crouching)+4*int(p.flashlight)
		poses.append(Vector3(p.yaw,p.pitch,flags))
	var riding=campaign.rides.motion_samples() if residential and not campaign.rides.riders.is_empty() else []
	var flying=campaign.aircraft.motion_samples() if residential and not campaign.aircraft.rigs.is_empty() else []
	var vehicles=not riding.is_empty() or not flying.is_empty()
	if keys.is_empty() and not vehicles: return
	var epoch=campaign.session_clock_epoch if residential else -1
	var sequence=campaign.session_clock_sequence if residential else snapshot_sequence
	for id in peers:
		if not residential or campaign.ready_peers.has(id):
			if not keys.is_empty(): _walk_frame.rpc_id(id,state.seed,epoch,sequence,keys,poses)
			if vehicles: _vehicle_frame.rpc_id(id,state.seed,epoch,sequence,state.elapsed,riding,flying)

@rpc("authority","call_remote","unreliable_ordered",6)
func _vehicle_frame(round_seed: int,epoch: int,sequence: int,elapsed: float,riding: Array,flying: Array):
	if authority or phase!="playing" or state.get("seed")!=round_seed: return
	if not is_instance_valid(campaign) or not campaign.active or campaign.receiving_boot or campaign.paused or campaign.failure: return
	if epoch!=campaign.session_clock_epoch or sequence<campaign.received_clock_sequence or not is_finite(elapsed) or elapsed<0.: return
	if riding.size()>8 or flying.size()>8: return
	campaign.rides.receive_motion(elapsed,riding)
	campaign.aircraft.receive_motion(elapsed,flying)

@rpc("authority","call_remote","unreliable_ordered",5)
func _walk_frame(round_seed: int,epoch: int,sequence: int,keys: PackedInt32Array,poses: PackedVector3Array):
	if authority or phase!="playing" or state.get("seed")!=round_seed: return
	var residential=is_instance_valid(campaign) and campaign.active
	if residential:
		if campaign.receiving_boot or campaign.paused or campaign.failure or epoch!=campaign.session_clock_epoch or sequence<campaign.received_clock_sequence: return
	elif epoch!=-1 or sequence<last_snapshot_sequence or subway.frozen(): return
	if keys.size()%3!=0 or keys.size()>24 or poses.size()*3!=keys.size()*2: return
	for i in range(0,keys.size(),3):
		var id=keys[i]
		if not roster.has(id) or not players.has(id): continue
		var p=players[id]
		if p.local or not p.free_remote_walk(): continue
		var revision=p.trail_revision if residential else p.position_revision
		if keys[i+2]!=revision: continue # Wait for the authoritative relocation.
		var frame=keys[i+1]
		if frame<=p.remote_walk.tick and revision==p.remote_walk.revision: continue
		var j=i/3*2
		var at=poses[j]; var look=poses[j+1]
		if not at.is_finite() or not look.is_finite(): continue
		p.remote_walk.push(frame,at,revision)
		p.remote_walk.through=sequence
		p.target_pos=at; p.target_yaw=look.x; p.yaw=look.x; p.pitch=look.y
		var flags=int(look.z)
		p.grounded=bool(flags&1); p.crouching=bool(flags&2); p.flashlight=bool(flags&4)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _input_packet(packet: Dictionary):
	# A late facility packet can't supply the next street's aim or busy bit.
	if not authority or (is_instance_valid(campaign) and campaign.active): return
	if packet.has("field_epoch") and packet.field_epoch!=campaign.session_clock_epoch: return
	_accept_input(multiplayer.get_remote_sender_id(),packet)

func _accept_input(id: int,packet: Dictionary):
	if not players.has(id) or facility_paused(): return
	var p=players[id]
	if phase!="playing" or p.restrained(): return
	if subway.frozen(): return
	var now=Time.get_ticks_msec()/1000.0
	if not p.local:
		if shift_restart_revision>0 and (not packet.has("revision") or not packet.has("pos")): return
		if int(packet.get("revision",p.position_revision))!=p.position_revision: return
	if Freight.aboard(state,id):
		if not p.local:
			p.target_yaw=float(packet.get("yaw",p.yaw))
			if is_finite(p.target_yaw): p.yaw=p.target_yaw
			else: p.target_yaw=p.yaw
			var look=float(packet.get("pitch",p.pitch))
			if is_finite(look): p.pitch=clampf(look,-1.4,1.4)
			p.last_packet=now
		return
	if not p.local and not p.downed and not p.captured and not p.hidden and p.death_until<=state.elapsed:
		var candidate=packet.get("pos",p.last_safe)
		if not candidate is Vector3 or not candidate.is_finite(): return
		if not is_finite(float(packet.get("yaw",p.yaw))) or not is_finite(float(packet.get("pitch",0))): return
		var elapsed=now-p.last_packet
		var dt=clampf(elapsed,.02,.2)
		var accepted=false
		var lane=Passage.lane(state,p)
		if p.dev_flying or p.dev_noclip:
			accepted=p.accept_debug_motion(p.last_safe,candidate,dt)
		elif (Passage.within(lane,candidate,p.motion_guard.FLAT_MAP_TOP) if lane>=0 else Levels.within_band(p.last_safe,candidate,p.motion_guard.FLAT_MAP_TOP)):
			var speed=5.2*p.speed_multiplier()*p.dev_speed
			var window=p.motion_guard.travel_window(elapsed,.35)
			var distance=Vector2(candidate.x-p.last_safe.x,candidate.z-p.last_safe.z).length()
			if distance<=speed*window+.30 and clear_line(p.last_safe+Vector3(0,.85,0),candidate+Vector3(0,.85,0),Passage.sight(p)):
				accepted=p.motion_guard.accept(p,p.last_safe,candidate,maxf(dt,window),speed,now)
				if accepted: p.motion_guard.spend_travel(window,distance,speed)
		if not accepted:
			# A burst can recover on its next sample. For a broken trail, send
			# one revisioned correction via the existing position snapshot;
			# never queue reliable rewinds behind subsequent valid movement.
			if p.trail_rejected_at<0.: p.trail_rejected_at=now
			elif now-p.trail_rejected_at>=.12:
				p.trail_rejected_at=-1.
				p.position_revision+=1
				p.position=p.last_safe; p.target_pos=p.last_safe; p.velocity=Vector3.ZERO
				p.remote_walk.reset()
				p.motion_guard.travel_credit=0.
			return
		p.trail_rejected_at=-1.
		p.velocity=(candidate-p.last_safe)/maxf(.02,dt)
		p.last_safe=candidate
		p.target_pos=candidate
		p.remote_walk.push(int(packet.get("frame",-1)),candidate,p.position_revision)
		# Render rotation interpolates to target_yaw, but authoritative physical
		# interactions need the actual aim of the accepted packet, not spawn yaw.
		p.target_yaw=float(packet.get("yaw",p.yaw))
		p.yaw=p.target_yaw
	p.last_packet=now
	p.pitch=clampf(float(packet.get("pitch",0)),-1.4,1.4)
	p.focus_blocked=bool(packet.get("busy",false))
	p.badge=p.inventory.available("badge",p) and bool(packet.get("badge",false))
	p.crouching=bool(packet.get("crouch",false))
	p.flashlight=bool(packet.get("flashlight",true))
	# Preserve the requested source until validated, even if the desk is out of reach.
	p.stationary_monitor=bool(packet.get("stationary",false))
	p.monitor=bool(packet.get("monitor",false)) and monitoring.can_operate(p)
	p.channel=clampi(int(packet.get("channel",0)),0,7)
	if p.station_latched and not packet.get("grasp",packet.get("hold",false)): p.station_latched=false
	p.task_hold=bool(packet.get("hold",false)) and not p.captured and not p.inventory.bag_open and not p.inventory.busy(p)
	p.task_target=str(packet.get("target",""))
	if p.hidden: expedition.cabinets.breathe(p,not p.focus_blocked and bool(packet.get("quiet",false)))
	if p.revive_target!=0: p.task_hold=false
	if p.downed or p.hidden or p.death_until>state.elapsed:
		p.flashlight=false
		p.task_hold=false

@rpc("authority","call_remote","reliable")
func _correct_position(pos: Vector3):
	if is_instance_valid(local_player): local_player.position=pos

func _player_snapshots() -> Dictionary:
	var data={}
	for id in players:
		var p=players[id]
		data[id]={"grounded":p.grounded,"pos":p.position,"revision":p.position_revision,"pitch":p.pitch,"flashlight":p.flashlight,"yaw":p.rotation.y,"exposure":p.exposure,"battery":p.battery,"captured":p.captured,"hold_key":p.hold_key,"hold_progress":p.hold_progress,"station_latched":p.station_latched,"badge":p.badge,"crouch":p.crouching,"inventory":p.inventory.snapshot(),"hidden":p.hidden,"hide_yaw":p.hide_yaw,"hide_return":p.hide_return,"hide_key":p.hide_key,"hide_cabinet":p.hide_cabinet,"emf_signal":p.emf_signal,"emf_until":p.emf_until,"coffee_until":p.coffee_until,"death_until":p.death_until,"death_source":p.death_source}
		data[id].merge({"death_started":p.death_started,"death_actor":p.death_actor,"death_style":p.death_style,"death_serial":p.death_serial})
		if not p.quiet_rule.cue.is_empty(): data[id]["quiet_cue"]=p.quiet_rule.cue
		if p.has_meta("physical_container"): data[id]["storage_intent"]=p.get_meta("physical_container")
		data[id].merge({"storage_key":p.storage_key,"storage_serial":p.storage_serial,"health":p.health,"hurt_until":p.hurt_until,"downed":p.downed,"revive_target":p.revive_target,"revive_progress":p.revive_progress,"revive_echo":p.revive_echo,"life":campaign.vitals.Life.snapshot(p)})
		data[id].merge({"gaze":p.gaze,"safe_until":p.safe_until,"hide_pressure":p.hide_pressure})
		if id==1 and is_instance_valid(campaign) and campaign.enabled:
			if campaign.developer_tools.shared: data[id]["debug_shared"]=true
			if not campaign.active:
				data[id]["field_epoch"]=campaign.session_clock_epoch
				if not campaign.votes.is_empty(): data[id]["pause_hands"]=campaign.votes.keys()
				if campaign.paused: data[id]["paused"]=true
	return data

@rpc("authority","call_remote","unreliable_ordered",2)
func _snapshot(payload: PackedByteArray):
	_apply_snapshot(payload)

@rpc("authority","call_remote","reliable",3)
func _snapshot_reliable(payload: PackedByteArray):
	_apply_snapshot(payload)

func _apply_snapshot(payload: PackedByteArray):
	# Snapshots travel on independent channels and may overtake boot or finish.
	if phase!="playing" or payload.size()<9: return
	var decoded_size=payload.decode_u32(0)
	var sequence=payload.decode_u32(4)
	if decoded_size<4 or decoded_size>65536 or sequence<=last_snapshot_sequence: return
	var raw=payload.slice(8).decompress(decoded_size,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=decoded_size: return
	var decoded=bytes_to_var(raw)
	if not decoded is Array or decoded.size()!=2: return
	if not decoded[0] is Dictionary or not decoded[1] is Dictionary: return
	# On repeated seeds, reject snapshots from before this restart.
	# Check only the host: a mid-shift arrival can legitimately be at zero.
	if shift_restart_revision>0 and decoded[1].get(1,{}).get("revision",0)<shift_restart_revision: return
	if not state.is_empty() and decoded[0].get("seed",0)!=state.get("seed",0): return
	# Debug jumps keep the seed but restart the snapshot sequence. A packet
	# from the old floor must not displace the new world's first baseline.
	var field_epoch=decoded[1].get(1,{}).get("field_epoch")
	if field_epoch!=null and field_epoch!=campaign.session_clock_epoch: return
	if not Sliding.unpack(world,decoded[0]): return
	last_snapshot_sequence=sequence
	state=decoded[0]
	var poses=decoded[1]
	for id in poses:
		if not players.has(id) and roster.has(id): _spawn_player(id)
		if not players.has(id): continue
		var p=players[id]
		var s=poses[id]
		if id==1 and is_instance_valid(campaign) and campaign.enabled and not campaign.active:
			campaign.developer_tools.receive_access(s.get("debug_shared",false))
			var was_paused=campaign.paused
			var hands=campaign.Rest.count(campaign)
			campaign.public["pause_hands"]=s.get("pause_hands",[])
			campaign.paused=s.get("paused",false)
			campaign.Rest.announce(campaign,was_paused,hands)
		p.exposure=s.exposure
		p.quiet_rule.cue=s.get("quiet_cue","")
		campaign.vitals.Life.apply(p,s.get("life",[]))
		p.downed=bool(s.get("downed",false)); p.revive_target=int(s.get("revive_target",0)); p.revive_progress=float(s.get("revive_progress",0)); p.revive_echo=int(s.get("revive_echo",-1)); p.health=float(s.get("health",p.max_health())); p.hurt_until=float(s.get("hurt_until",0))
		p.battery=s.battery
		p.hold_progress=s.hold_progress
		p.hold_key=s.get("hold_key","")
		p.station_latched=s.get("station_latched",false)
		p.inventory.apply(s.inventory)
		p.storage_key=s.storage_key; p.storage_serial=s.storage_serial
		if s.has("storage_intent"): p.set_meta("physical_container",s.storage_intent)
		elif p.has_meta("physical_container"): p.remove_meta("physical_container")
		if p.hidden!=s.hidden:
			p.position=s.pos; p.hide_look=Vector2.ZERO
			if p.local and not s.hidden: p.yaw=s.yaw; p.pitch=s.get("pitch",0.)
		p.hidden=s.hidden
		p.hide_pressure=s.get("hide_pressure",0.0)
		p.hide_yaw=s.get("hide_yaw",0.0)
		p.hide_key=s.get("hide_key","")
		p.hide_cabinet=s.get("hide_cabinet",{})
		if p.hidden: p.position=s.pos; p.yaw=s.yaw; p.flashlight=false
		p.hide_return=s.get("hide_return",Vector3.ZERO)
		if not (p.collision_mask & Passage.BITS): p.collision_mask=0 if p.hidden else 9
		p.emf_signal=s.emf_signal
		p.emf_until=s.emf_until
		p.coffee_until=s.coffee_until
		p.gaze=s.gaze
		p.safe_until=s.safe_until
		if p.captured!=s.captured or p.position_revision!=s.get("revision",0):
			p.remote_walk.reset()
			p.position=s.pos; p.target_pos=s.pos; p.last_safe=s.pos
			if p.local and p.position_revision==0 and state.get("refuge_until",0.)>state.elapsed:
				p.yaw=s.yaw; p.pitch=s.pitch
			if not p.local or not Seam.align(state,p,s):
				p.velocity=Vector3.ZERO
				if p.local:
					hud.backpack.close(false); hud.close_modal(); hud.rules_visible=false; pointer.release()
		p.position_revision=s.get("revision",0)
		p.captured=s.captured
		p.death_until=s.get("death_until",0.0)
		p.death_source=s.get("death_source",Vector3.ZERO)
		p.death_started=s.get("death_started",0.0)
		p.death_actor=s.get("death_actor","characters/employee")
		p.death_style=s.get("death_style","grab")
		p.death_serial=s.get("death_serial",0)
		if not p.local:
			p.badge=s.badge
			if p.remote_walk.through>=sequence and p.free_remote_walk(): continue
			p.velocity=(s.pos-p.target_pos)/.066
			p.grounded=s.get("grounded",true)
			p.target_pos=s.pos
			p.target_yaw=s.yaw
			p.pitch=s.get("pitch",0.0); p.flashlight=s.get("flashlight",false)
			p.crouching=s.crouch
		if p.local and p.monitor and not monitoring.can_operate(p): p.monitor=false
	for key in state.get("doors",{}): Sliding.sync(world.doors[key],state)
	if boot_args.has("--join-test") and state.get("net_supply_check",false) and net_test_stage==0 and is_instance_valid(local_player) and local_player.supplies.battery>0:
		net_test_stage=1
		request_action("use_supply","battery")
	if boot_args.has("--join-test") and net_test_stage==1 and monsters.views.size()==state.get("monsters",[]).size():
		net_test_stage=2
		var keys=[]
		for i in range(state.monsters.size()): keys.append(monsters.views[str(i)].appearance if monsters.views[str(i)].animated_bones>0 else "")
		_test_cast_ack.rpc_id(1,local_player.avatar.appearance,keys,state.get("case_ground",false),state.get("blackout",false))
		var monitor_channel=roster.keys().find(local_player.peer_id)%8
		request_action("monitor_alert",str(monitor_channel))
		request_action("verify",str(monitor_channel))
	if boot_args.has("--join-test") and net_test_stage==2:
		var monitor_channel=roster.keys().find(local_player.peer_id)%8
		var probe=state.get("monitor_probes",{}).get(monitor_channel,{})
		if probe.get("result","")=="live" and state.get("monitor_marks",{}).has(local_player.peer_id):
			net_test_stage=3
			_test_monitor_ack.rpc_id(1,monitor_channel,true,probe.result)

var RosterClock: Script

func _tick_players(delta):
	var alive=0
	for id in players:
		var p=players[id]
		if p.monitor and not monitoring.can_operate(p): p.monitor=false
		if p.hold_key in RosterClock.PRESS and (p.captured or p.hidden or p.death_until>state.elapsed):
			RosterClock.reset(p)
		if p.captured: continue
		alive+=1
		if p.death_until>state.elapsed or p.hidden or p.downed or Freight.aboard(state,id): continue
		if not p.local and Time.get_ticks_msec()/1000.0-p.last_packet>.5:
			p.task_hold=false
			p.monitor=false
			p.focus_blocked=true
			p.velocity=Vector3.ZERO
		if p.monitor and not p.stationary_monitor:
			p.battery=maxf(0,p.battery-delta*(.67 if p.role==3 else .86))
			if p.battery<=0: p.monitor=false
		var corridor=world.layout.at(p.position).hall
		if corridor and world.depth and world.depth.caught(state,p): corridor=false
		var noisy=state.rules.has("quiet") and p.quiet_rule.tick(self,p,delta)
		var breaking=""
		var part=fmod(state.elapsed,48.0)
		if state.rules.has("bell") and part>=40 and part<44 and corridor and Vector2(p.velocity.x,p.velocity.z).length()>.35:
			breaking="第二声铃响后仍在移动。"
		if is_yellow() and part>=32 and corridor and p.effective_flashlight():
			breaking="黄灯期间的手电被摄像机记录。"
		var gate=absf(p.position.y)<1.84 and absf(p.position.z-world.layout.GATE.z)<.4 and absf(p.position.x-world.layout.GATE.x)<1.5
		if state.rules.has("crouch") and gate and not p.gate_inside and not p.crouching:
			violate(p,25,"红框门记录到未按低姿通行。")
		p.gate_inside=gate
		if breaking!="":
			if p.current_violation!=breaking:
				state.violations+=1
				log_event("身份破绽",p.name_tag+"："+breaking)
			p.exposure=minf(100,p.exposure+delta*13)
			if not state.get("campaign_mode",false) and int(state.elapsed*2)!=int((state.elapsed-delta)*2): notify_player(id,breaking,1.2)
		elif not noisy and p.exposure<65 and (not monsters.on_patrol_floor(p) or monsters.nearest_distance(p.position)>7):
			p.exposure=maxf(0,p.exposure-delta*1.9)
		p.current_violation=breaking
		if RosterClock.step(self,p,delta): continue
		if p.task_hold and _near(p,p.task_target):
			var key=p.task_target
			if p.hold_key!=key:
				p.hold_progress=0
				p.hold_key=key
			if subway.hold(p,key,delta): continue
			if is_instance_valid(campaign) and campaign.facility_hold(p,key,delta): continue
			if world.depth and world.depth.hold(self,p,key,delta): continue
			if facilities.hold(p,key,delta): continue
			if world.wing.hold(p,key,delta): continue
			if director.on_hold(p,key,delta):
				if phase!="playing": return
				continue
			if expedition.on_hold(p,key,delta): continue
			p.hold_progress=0
		else:
			p.hold_progress=0
			p.hold_key=""
	if alive==0 and players.size()>0:
		if practice and not practice_rescue_used:
			if practice_rescue_at==0:
				practice_rescue_at=state.elapsed+7
				broadcast("练习班次：应急复核将在 7 秒后释放你，并扣除 60 秒。",8)
			elif state.elapsed>practice_rescue_at:
				practice_rescue_used=true
				state.remaining=maxf(0,state.remaining-60)
				for p in players.values(): release_player(p)
		else: finish(false,"本层已无有效员工。夜班交接失败。")

func is_yellow() -> bool:
	return not state.is_empty() and not state.get("blackout",false) and state.get("rules",[]).has("light") and fmod(float(state.get("elapsed",0)),48.0)>=30 and fmod(float(state.get("elapsed",0)),48.0)<39

func clear_line(from: Vector3,to: Vector3,mask:=9) -> bool:
	# The AR trail checks all three points of every arrow every frame.
	# Reuse only the query, never the visibility result or world state.
	if from.distance_squared_to(to)<.015*.015: return true
	_sight_ray.from=from; _sight_ray.to=to; _sight_ray.collision_mask=mask
	return get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty()

func station_distance(at: Vector3,key: String) -> float:
	return at.distance_to(Levels.seated(world.targets[key].position))

func within_reach(at: Vector3,key: String,distance: float=Reach.RANGE) -> bool:
	var item=world.targets[key]
	var target=item.position
	var gap=station_distance(at,key)
	if gap>minf(distance,item.get("reach",distance)): return false
	# Face-mounted panels are operated from the aisle, not through the
	# generator or from the narrow gap between it and the wall.
	return not item.has("front") or (at-target).dot(item.front)>maxf(.32,.57*gap)

func _near(p,key: String,distance: float=Reach.RANGE) -> bool:
	if not world.targets.has(key) or p.captured or not Passage.allows(p,key): return false
	# A remote capsule trails its accepted pose. Don't extend desk access
	# until that interpolation catches up.
	var at=p.last_safe if key=="security" and not p.local else p.position
	if not within_reach(at,key,distance): return false
	if key in Airlock.RAIL: return Airlock.reachable(self,p.position,key)
	var item=world.targets[key]
	var eye=at+Vector3.UP*(1.04 if p.crouching else 1.45)
	var face=Reach.nearest(item.area,eye)
	# Closed leaf = layer 8. It is the object being opened, not a wall
	# through which one can reach another room.
	var mask=1 if world.doors.has(key) else Passage.sight(p)
	return clear_line(eye,face,mask)

func request_action(action: String,value: String=""):
	if phase!="playing" or not is_instance_valid(local_player): return
	# Disconnect cleanup may close a UI after transport loss but before reset.
	# A client action is valid only while its server transport is connected.
	if not authority and (not multiplayer.has_multiplayer_peer() or multiplayer.multiplayer_peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED): return
	if authority: _action(local_player.peer_id,action,value)
	else: _action_rpc.rpc_id(1,action,value)

@rpc("any_peer","call_remote","reliable")
func _action_rpc(action: String,value: String):
	if authority: _action(multiplayer.get_remote_sender_id(),action,value)

func _action(id: int,action: String,value: String):
	if action==SHIFT_ACTION_BOOT:
		# Even a marker delayed until settlement proves support before any
		# old commands behind it. Only the current boot can reopen the stream.
		if authority and id>1 and players.has(id) and not campaign.enabled:
			shift_action_peers[id]=true
			if value==str(shift_restart_revision): shift_action_pending.erase(id)
		return
	if phase!="playing" or not players.has(id): return
	if action=="pause_vote":
		if campaign.enabled and not campaign.active: campaign.Rest.act(campaign,id,value)
		return
	if facility_paused(): return
	var p=players[id]
	# A marked guest needn't wait for a pose to use the bag. Unmarked
	# clients keep their original first-valid-pose fallback.
	if shift_action_pending.has(id) and (shift_action_peers.has(id) or p.last_packet<=0.): return
	if p.restrained(): return
	if p.downed or p.revive_target!=0 or p.captured or p.death_until>state.elapsed or subway.frozen(): return
	if speech.action(p,action,value): return
	if action=="ward_ticket":
		if subway.active(): subway.Pulse.issue(subway,p,value)
		return
	if action in ["ground_take","ground_drop","ground_bag"]:
		if not (is_instance_valid(campaign) and campaign.active): ground.transact(p,action,value)
		return
	if action=="drop_case":
		director.drop_case(p)
		return
	if storage.action(p,action,value): return
	if p.inventory.handle(p,action,value): return
	if expedition.action(p,action,value): return
	if p.hidden: return
	if reception.action(p,action,value): return
	if monitoring.action(p,action,value): return
	if orders.action(p,action,value): return
	# A team-mate may already be in the plant while someone else
	# holds the lift. The spare contactor is still locked on mains.
	if action in ["install_fuse","repair_digit"] and load("res://scripts/campaign/safe07_fault.gd").on_grid(state): return
	match action:
		"door":
			if world.doors.has(value) and _near(p,value):
				if world.doors[value].locked:
					notify_player(id,Sliding.SEALED.get(value,"门禁已锁定。"),3.); return
				if value in Airlock.RAIL:
					if Airlock.request(self,value,p.position): p.inventory.begin(p,"interact")
					else: notify_player(id,Airlock.status(state,value),1.8)
					return
				var door=world.doors[value]
				Sliding.command(door,state,not door.opened,p.position)
				p.inventory.begin(p,"interact")
				broadcast_sound("door",world.targets[value].position)
				p.quiet_rule.toggle_door(self,p,value)
		"install_fuse":
			if state.fuses_installed or p.inventory.equipped!="fuse" or p.inventory.amount("fuse",p)<1 or p.inventory.busy(p) or p.inventory.bag_open: return
			if not load("res://scripts/campaign/physical_items.gd").aimed(p,world.targets.get("power",{}).get("area")): return
			p.inventory.counts.fuse-=1; state.team_fuses-=1; state["fuses_inserted"]=int(state.get("fuses_inserted",0))+1
			if p.inventory.counts.fuse==0: p.inventory.equipped="none"
			state.fuses_installed=state.fuses_inserted>=2; p.inventory.begin(p,"interact")
			task_complete("安装保险丝  %d / 2"%state.fuses_inserted,id)
			broadcast_sound("battery_insert",world.targets.power.position)
			campaign.introduce_items(id,[{"key":"fuse","flow":"fit","n":state.fuses_inserted}])
		"repair_digit":
			if not state.fuses_installed or state.power_done or state.elapsed<state.repair_next: return
			if value not in ["1","2","3"] or p.monitor or p.inventory.bag_open: return
			if not _near(p,"power") or not load("res://scripts/campaign/physical_items.gd").aimed(p,world.targets.power.area): return
			# A closed blade cannot be raised a second time, even if two
			# players pull the same breaker on this frame.
			if state.sequence.slice(0,state.repair_step).has(int(value)): return
			p.inventory.begin(p,"interact")
			state["breaker_delay"]=.55 if p.role==2 else .95
			state.repair_next=state.elapsed+state.breaker_delay
			var digit=int(value)
			if digit==state.sequence[state.repair_step]:
				broadcast_sound("switch",world.targets.power.position)
				state.repair_step+=1
				if state.repair_step>=3:
					state.power_done=true
					task_complete("恢复主配电",id)
					broadcast_sound("work",world.targets.power.position)
					log_event("任务完成","配电校准")
			else:
				state.repair_step=0
				state["breaker_trip"]=digit
				violate(p,16,"备用回路跳闸",false)
				broadcast_sound("locker_rattle",world.targets.power.position)
				expedition.noise(p,world.targets.power.position)
				director.add_pressure(15)
		"tool":
			if p.inventory.busy(p) and p.inventory.action!="bag": return
			if p.tool_charges<=0:
				notify_player(id,"本班职业工具已用完。",3)
				return
			if p.role==1:
				var repelled=director.repel(p)
				repelled=monsters.repel(p) or repelled
				if not repelled:
					notify_player(id,"视线内没有可驱散的异常。",4)
					return
			else:
				if p.battery>=100.: return
				p.battery=minf(100,p.battery+40)
			campaign.introduce_items(id,[{"key":"tool","flow":"repel" if p.role==1 else "charge","n":roundi(p.battery)}])
			p.tool_charges-=1
			if p.tool_charges==0 and p.inventory.equipped=="tool": p.inventory.equipped="none"
			p.inventory.begin(p,"tool")

func violate(p,amount: float,reason: String,announce: bool=true):
	p.exposure=minf(100,p.exposure+amount)
	state.violations+=1
	log_event("身份破绽",p.name_tag+"："+reason)
	if announce: notify_player(p.peer_id,reason,5)
	if p.local: sound.effect("threat",-18)

func objectives_done() -> bool:
	if not state.get("archive_done",false) or state.get("orders_done",0)<state.get("orders_required",0): return false
	if state.has("double_entry"): return load("res://scripts/campaign/double_entry.gd").sealed(state)
	return state.get("power_done",false) and state.get("reception_done",false) and world.wing.complete()

func _refresh_round_navigation():
	if nav_ready and nav_subway_enabled==subway.enabled: return
	if subway.enabled:
		await get_tree().physics_frame
		await get_tree().physics_frame
		if quitting: return
	_build_navigation()

func _build_navigation():
	# The four storeys were bound incrementally under the curtain. Only
	# deployed rolling stock depends on the live physics space.
	nav.station_survey(subway,get_world_3d().direct_space_state)
	nav_ready=true
	nav_subway_enabled=subway.enabled

func try_ai_door(from: Vector3,to: Vector3) -> bool:
	for gate in world.layout.portals:
		var center=gate.pos
		if absf(center.y-from.y)>1.6 or center.distance_squared_to(from)>6.25: continue
		var d=world.doors[gate.key]
		var reach=d.root.to_local(from)
		var heading=d.root.to_local(to)-reach
		if absf(heading.z)<.01 or reach.z*heading.z>=-.001: continue
		if absf(reach.x)>gate.width*.5+.25 or absf(reach.z)>1.94: continue
		# A patrol walking parallel to a ward never opens it from the far
		# side of the wall. Wait behind the safety beam until the leaf clears.
		if absf(reach.x+heading.x*absf(reach.z/heading.z))>gate.width*.5: continue
		if d.locked: return false
		if not d.opened and state.elapsed>=float(d.ai_next) and Airlock.reachable(self,from,gate.key):
			if gate.key in Airlock.RAIL:
				Airlock.request(self,gate.key,from)
			else:
				Sliding.command(d,state,true,from)
				d.ai_next=state.elapsed+3.
				broadcast_sound("door",center)
		if d.amount<.92 and absf(reach.z)<(1.14 if d.mechanism=="swing" else .89): return false
	return true

func sees_player(_p) -> bool:
	return false

func reachable_cell(pos: Vector3) -> Vector2i:
	return nav.closest(pos)

func _tick_warden(_delta):
	pass

func _tick_mimic(delta):
	director.tick_mimic(delta)

func clear_interaction_state(p):
	storage.close(p)
	p.inventory.action_until=0
	p.inventory.action=""
	p.task_hold=false; p.task_target=""; p.hold_key=""; p.hold_progress=0
	p.monitor=false; p.stationary_monitor=false; p.badge=false
	p.velocity=Vector3.ZERO; p.collision_mask=9
	p.position_revision+=1
	if p.local:
		hud.backpack.close(false); hud.rules_visible=false; hud.close_modal(); pointer.release()

func capture_player(p):
	if p.captured or p.death_until>state.elapsed: return
	p.death_until=0
	director.drop_case(p)
	expedition.exit_hiding(p)
	p.captured=true
	clear_interaction_state(p)
	p.monitor=false
	p.task_hold=false
	p.hold_progress=0
	p.position=world.layout.CUSTODY
	p.target_pos=p.position
	p.last_safe=p.position
	p.velocity=Vector3.ZERO
	state.captures+=1
	chase_peer=0
	if p.local:
		hud.close_modal()
		sound.effect("threat",-8)
	broadcast("%s 已被收容。到 B1 八角观察厅北面的待核验室门外，按住 E 办理解封。" % p.name_tag,8)
	log_event("员工收容",p.name_tag)

func release_player(p):
	if not p.captured: return
	state.rescues+=1
	p.safe_until=state.elapsed+12
	if practice: practice_rescue_at=0
	p.captured=false
	clear_interaction_state(p)
	p.exposure=18
	p.health=p.max_health(); p.hurt_until=0
	p.position=world.layout.RELEASE
	p.target_pos=p.position
	p.last_safe=p.position
	p.velocity=Vector3.ZERO
	task_complete("救回同伴 · "+p.name_tag)
	log_event("救援完成",p.name_tag)

func finish(success: bool,reason: String):
	if phase!="playing": return
	state.result="success" if success else "failed"
	state.shift_grade=director.grade()
	state.result_reason=reason
	if is_instance_valid(campaign): campaign.record_ending(success,reason)
	_show_round_result()
	if not get_tree().has_group("last_shift_film"): sound.effect("success" if success else "threat",-12)
	log_event("夜班结束",reason)
	for id in room_peers(): _finish_rpc.rpc_id(id,state)
	var file=FileAccess.open("user://last-round.json",FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({"seed":state.seed,"result":state.result,"elapsed":state.elapsed,"players":roster.size(),"events":events},"  "))

@rpc("authority","call_remote","reliable")
func _finish_rpc(data: Dictionary):
	state=data
	_show_round_result()

func _show_round_result():
	phase="result"
	guidance.reset_round()
	ui_block=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if not campaign.enabled:
		# Finish and boot can share a poll. Retire views while their old
		# cameras and players still exist, not on the next render frame.
		spectator.stop()
		if field_devices.inspecting(): field_devices.cabinet.inspection.dismiss()
		speech.reset_local(); reception.reset()
		hud.backpack.close(false); hud.recorder.clear(); hud.rules_visible=false
		hud.monitor_panel.hide()
		for p in players.values():
			p.monitor=false; p.task_hold=false
		pointer.release()
		field_mouse.clear()
		if field_pad: field_pad.stop()
	hud.show_result()

func unfiled_closeout() -> bool:
	# A read-only visit to an old ending must never start a new write.
	if phase!="result" or not authority or not is_instance_valid(campaign) or not campaign.enabled: return false
	var model=campaign.model
	return model.data.get("stage")=="complete" and model.deposit.get("path")==model.save_path and not model.deposit.get("ok",true)

func persist_before_leaving() -> bool:
	if not authority or not is_instance_valid(campaign) or not campaign.enabled or campaign.active: return true
	if unfiled_closeout():
		if campaign.model.save_game(): return true
		hud.notify("结局尚未保存。"+campaign.model.error,8)
		return false
	var story=campaign.facility_story
	# During a wipe or sealed departure we deliberately keep the last
	# playable snapshot. That is different from a failed write during play.
	if not is_instance_valid(story) or not story.can_write_rolling_checkpoint(): return true
	return story.checkpoint()

func return_menu():
	# Keep the live roster, speech and room until the host has a usable save.
	if not persist_before_leaving(): return
	if is_instance_valid(speech): speech.close()
	if is_instance_valid(reception): reception.finish(false)
	# Send the departure before unloading the map, which can stall on cold
	# resources. Keep the roster and peer identity until cleanup is complete.
	var transport=multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if transport and transport.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		for id in multiplayer.get_peers(): transport.disconnect_peer(id)
		transport.host.flush()
	if is_instance_valid(campaign): campaign.stop()
	hud.notice_until=0
	network_error=""
	_reset_network()
	phase="menu"
	ui_block=false
	if is_instance_valid(world): world.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	hud.show_menu()
	if startup_preparation_allowed(): campaign_loading.startup.call_deferred()

func start_campaign(resume: bool=false, local_facility_resume: RefCounted=null):
	var use_facility_resume=phase=="menu" and resume and local_facility_resume!=null
	if phase!="lobby":
		_reset_network()
		authority=true; practice=true
		roster={1:{"name":display_name,"role":selected_role,"skin":selected_skin}}
	if use_facility_resume: campaign.start(true,false,local_facility_resume)
	else: campaign.start(resume)

func log_event(kind: String,message: String):
	events.append({"t":snappedf(float(state.get("elapsed",0)),.1),"kind":kind,"message":message})

func notify_player(id: int,message: String,duration: float=4):
	if id==multiplayer.get_unique_id(): hud.notify(message,duration)
	elif not practice: _message.rpc_id(id,message,duration)

# The reliable room message reaches admitted peers once. Keep completions
# out of snapshots: loading a save or reconnecting must not replay old tasks.
func task_complete(result: String,actor: int=0):
	if not authority or phase!="playing" or result.is_empty(): return
	if state.get("campaign_mode",false) and not subway.active() and is_instance_valid(campaign.facility_story):
		campaign.facility_story.task_completed()
	var by=""
	if roster.size()>1 and roster.has(actor): by=str(roster[actor].name)
	broadcast(hud.tasks.message(result,by),2.)

func broadcast(message: String,duration: float=5):
	hud.notify(message,duration)
	for id in room_peers(): _message.rpc_id(id,message,duration)

@rpc("authority","call_remote","reliable")
func _message(message: String,duration: float):
	if phase=="connecting" and not roster.has(multiplayer.get_unique_id()):
		network_session.refused(message)
		return
	hud.notify(message,duration)

func tape_found(key: String,bonus: bool):
	_tape_report(key,bonus)
	for peer in room_peers(): _tape_report.rpc_id(peer,key,bonus)

@rpc("authority","call_remote","reliable")
func _tape_report(key: String,bonus: bool):
	hud.recorder.receive(key,bonus)

func broadcast_sound(key: String,pos: Vector3):
	sound.spatial(key,pos)
	for peer in room_peers(): _spatial_sound.rpc_id(peer,key,pos)

@rpc("authority","call_remote","reliable")
func _spatial_sound(key: String,pos: Vector3):
	sound.spatial(key,pos)

func _live_entities() -> Array:
	var entities: Array=[]
	for p in players.values():
		if p.hidden or Passage.lane(state,p)>=0: continue
		entities.append({"pos":p.position,"peer":p.peer_id,"type":"player","crouch":p.crouching,"badge":p.badge,"moving":Vector2(p.velocity.x,p.velocity.z).length()>.2})
	for m in state.get("monsters",[]): entities.append({"pos":m.pos,"type":"monster","moving":m.mode in ["walk","run","charge"]})
	if not state.get("reception_done",false): entities.append({"pos":world.reception_npc.position,"type":"visitor","moving":false})
	if state.get("mimic_active",false) and not monitoring.mimic_cloaked(): entities.append({"pos":state.get("mimic",Vector3(0,0,-7)),"type":"mimic","moving":true})
	return entities

func feed_entities(channel: int) -> Array:
	return monitoring.feed(channel).entities
