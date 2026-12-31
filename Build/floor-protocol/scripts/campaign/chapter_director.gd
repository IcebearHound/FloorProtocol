extends Node
const FieldInput=preload("res://scripts/field_mouse.gd")
const EastSignal=preload("res://scripts/campaign/east_signal.gd")
const ExitGate=preload("res://scripts/campaign/house_exit_gate.gd")
const SupplyGain=preload("res://scripts/campaign/supply_gain.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
const DoorSwing=preload("res://scripts/campaign/door_swing.gd")
const Adverts=preload("res://scripts/campaign/advert_gaze.gd")
const Focus=preload("res://scripts/interaction_focus.gd")
const Walk=preload("res://scripts/remote_walk.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
var home_scene=Layout.SCENE
var compound_gates=preload("res://scripts/campaign/compound_gates.gd").new()
var _five_day
var five_day:
	get:
		if _five_day==null: _five_day=load("res://scripts/campaign/five_day_world.gd").new()
		return _five_day
	set(value): _five_day=value
var access=preload("res://scripts/campaign/huaiyin_access.gd").new()
var ready_peers={}
var slap=preload("res://scripts/campaign/team_slap.gd").new()
var shoulders=preload("res://scripts/campaign/shoulder_ride.gd").new()
var boot_generation=0
var session_clock_epoch=0
var session_clock_sequence=0
var received_clock_sequence=-1
var published_revision=-1
const MAX_LIVE_BYTES=1024*1024
var receiving_boot=false
var arrival_epoch=-1
const Rest=preload("res://scripts/campaign/rest_ballot.gd")
const LIVE_FIELDS=["pause_hands","five_day","bath_assault","exchange","slot_watch","hatch_waiting","radio_waiting","window_transfer_active","physical_items","compound_gates","clock","total_time","power","door","house_flags","health","nutrition","cargo","companions","spiderbot","threat_position","threat_yaw","neighborhood_threats","watch","elevator","furniture_sessions","ride_frames","team_slap","shoulder_ride","inbreath"]
var aim_frame=-1
var aim_pose=Transform3D.IDENTITY
var aim_key=""
var aim_queries=0
var presenting_aim=false
var aim_near_shape:=SphereShape3D.new()
var aim_near_query:=PhysicsShapeQueryParameters3D.new()
var aim_near_radius: float=-1.
const CameraMount=preload("res://scripts/campaign/camera_mount.gd")
const Progression=preload("res://scripts/campaign/progression.gd")
var survival=preload("res://scripts/campaign/survival.gd").new()
var boundary=preload("res://scripts/campaign/district_boundary.gd").new()
var companions=preload("res://scripts/campaign/companions.gd").new()
var _spiderbot
var spiderbot:
	get:
		if _spiderbot==null:
			_spiderbot=load("res://scripts/campaign/spiderbot.gd").new()
			# Controller ownership does not depend on a residential actor or map.
			_spiderbot.c=self
		return _spiderbot
	set(value): _spiderbot=value
var civic_view=preload("res://scripts/campaign/civic_view.gd").new()
const Fruit=preload("res://scripts/campaign/still_life.gd")
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
var nutrition_view=preload("res://scripts/campaign/nutrition_view.gd").new()
var nutrition_cooldowns={}
var vitals=preload("res://scripts/campaign/vitals.gd").new()
const Domestic=preload("res://scripts/campaign/domestic.gd")
var developer_tools=preload("res://scripts/campaign/developer_tools.gd").new()
var campaign_inventory=preload("res://scripts/campaign/campaign_inventory.gd").new()
var push_clock=0.0
var loading_trace_ticks=0
var stamina_status: Label
var item_intro=preload("res://scripts/campaign/item_introduction.gd").new()
var stock_slip: Control
var actions=preload("res://scripts/campaign/scene_actions.gd").new()
const Till=preload("res://scripts/campaign/neighborhood_till.gd")
const Arc=preload("res://scripts/campaign/arc_catalog.gd")
var counter: Till
var wardrobe=preload("res://scripts/campaign/wardrobe.gd").new()
var character_panel=preload("res://scripts/campaign/character_panel.gd").new()
var elevator=preload("res://scripts/campaign/elevator.gd").new()
var services
var phone_power
var social
var phone_facility=preload("res://scripts/campaign/phone_facility.gd").new()
var _handbook
var handbook:
	get:
		if _handbook==null: _handbook=load("res://scripts/campaign/handbook.gd").new()
		return _handbook
	set(value): _handbook=value
var _neighborhood_environment
var neighborhood_environment:
	get:
		if _neighborhood_environment==null: _neighborhood_environment=load("res://scripts/campaign/neighborhood_environment.gd").new()
		return _neighborhood_environment
	set(value): _neighborhood_environment=value
# The desk needs the save reader, not a street's furniture and receiver
# scripts. Runtime.SHARED owns those types before the first chapter bind.
var _home_lighting
var home_lighting:
	get:
		if _home_lighting==null: _home_lighting=load("res://scripts/campaign/home_lighting.gd").new()
		return _home_lighting
	set(value): _home_lighting=value
const State=preload("res://scripts/campaign/campaign_state.gd")
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
const Closeout=preload("res://scripts/campaign/facility_closeout.gd")
const RollCall=preload("res://scripts/campaign/operator_roll.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
const ORIGIN=Vector3(3000,0,0)
const ResidentialCast=preload("res://scripts/campaign/residential_cast.gd")
const RESIDENT_SKINS=ResidentialCast.SKINS
const TITLES={"home":"熟人","intake":"SAFE-07","safe_night":"安稳的一夜","morning":"次日 · 八点二十","facility":"本层失守","complete":"南出口"}
var game
var model=State.new()
var enabled=false
var active=false
var public={}
var map: Node3D
var map_kind=""
var targets={}
var door_nodes={}
var ui: CanvasLayer
var title: Label
var field_heading: Label
var field_reason: Label
var objective: Label
var objective_hud: VBoxContainer
var detail_focus=0.
var instrument
var field_calm=preload("res://scripts/campaign/field_calm.gd").new()
var task_progress: Label
var task_progress_bar: ProgressBar
var hatch_meter
var milestone_receipt
var milestones=preload("res://scripts/campaign/story_milestones.gd").new()
var inquiry=preload("res://scripts/campaign/field_inquiry.gd").new()
var task_focus=preload("res://scripts/campaign/task_focus.gd").new()
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
var interaction_indicator: PanelContainer
var prompt: Label
var icon_hints
var door_clock: Label
var notice: Label
var panel: PanelContainer
var panel_body: VBoxContainer
var field_panel=preload("res://scripts/campaign/field_panel.gd").new()
var crosshair: Label
var modal_key=""
var content_station=""
var fridge_users={}
var notice_time=0.0
var notice_kind=""
const SAFE07_NIGHT_NOTICE="safe07_night"
const SAFE07_RECORD_NOTICE="safe07_record:"
var net_clock=0.0
var autosave_clock=0.0
var ambient_clock=0.0
# Look down a clear aisle from each bed, not into the chair by the third desk.
const ARRIVAL_YAW=[1.02,1.02,-PI/2,PI/8,5*PI/8,-3*PI/8,-PI/8,PI/8]
var npc: Node3D
var life_view=preload("res://scripts/campaign/life_presentation.gd").new()
var furniture=preload("res://scripts/campaign/furniture_interaction.gd").new()
var fence_vault=preload("res://scripts/campaign/fence_vault.gd").new()
var aircraft=preload("res://scripts/campaign/drone_link.gd").new()
var rides=preload("res://scripts/campaign/ride_control.gd").new()
var camera_install=preload("res://scripts/campaign/camera_install.gd").new()
var dialogue_times={}
var dialogue_audio=preload("res://scripts/campaign/dialogue_audio.gd").new()
const Delivery=preload("res://scripts/campaign/community_delivery.gd")
var pursuer: Node3D
var cameras={}
var camera_view: SubViewport
var camera_feed: TextureRect
var channel="entry"
var stage_seen=""
var paused=false
var votes={}
var cached_environment: Environment
var environment: Environment
var optical_night_environment: Environment
var optical_environment_source: Environment
var environment_signature=[]
var failure=false
var public_revision=0
var member_tokens={}
var map_pins={}
var pin_times={}
var threat_nav=AStarGrid2D.new()
var threat_nav_ready=false
var threat_nav_clock=0.0
var optical_views={}
var optical_samples={}
const Cadence=preload("res://scripts/campaign/optical_cadence.gd")
var optical_cadence=Cadence.new()
var camera_status: Label
var switchboard
var facility_story: Node
var vent_view: SubViewport
var optical_archive: Node
var residential_life: Node
var household_view: Node
var residential_space=preload("res://scripts/campaign/residential_space.gd").new()
var safe07=preload("res://scripts/campaign/safe07_intake.gd").new()
var signatures=preload("res://scripts/campaign/signature_work.gd").new()
var district_view=preload("res://scripts/campaign/district_view.gd").new()

func _init():
	vitals.c=self; survival.c=self
	developer_tools.c=self; developer_tools.name="DeveloperTools"; add_child(developer_tools)
	aim_near_query.shape=aim_near_shape
	aim_near_query.collision_mask=0xffffffff
	aim_near_query.collide_with_areas=true; aim_near_query.collide_with_bodies=false
	aim_near_query.margin=.05
	model.save_path=State.initial_slot()

func _exit_tree():
	model.finish_hand()
	if _home_lighting!=null: _home_lighting.reset()
	if _handbook!=null: _handbook.phone.dispose()
	campaign_inventory.icon_cache.clear()
	load("res://scripts/campaign/item_catalog.gd").icon_cache.clear()
	load("res://scripts/campaign/inventory_skin.gd").cache.clear()

func start(resume: bool=false, recover_facility_entry: bool=false, local_facility_resume: State=null):
	var trace=load("res://scripts/campaign/loading_trace.gd").new("campaign")
	if not game.authority: return
	var regroup=false
	ready_peers.clear()
	if resume:
		if local_facility_resume!=null:
			# Local Continue already read and normalized this exact save before choosing its scene.
			if not game.practice or recover_facility_entry or local_facility_resume.save_path!=model.save_path or local_facility_resume.data.get("stage","")!="facility":
				game.hud.notify("没有可用的战役存档，或存档版本不兼容。",8); return
			model.data=local_facility_resume.data
		elif game.phase=="menu" and game.campaign_loading.busy:
			if not model.load_entry(game.campaign_loading.archive_reads): game.hud.notify(model.error,8); return
		elif not model.load_game(): game.hud.notify(model.error,8); return
		if recover_facility_entry:
			if not model.can_recover_facility_entry(game.reconnect_token.sha256_text()):
				game.hud.notify("设施入口检查点不可用。请返回主菜单。",8); return
			model.restore_checkpoint()
		if game.phase=="result" and game.state.get("result","")=="failed":
			regroup=game.state.get("facility_wipe",false) and model.data.stage=="facility"
			vitals.recover_downed_on_retry()
	else:
		var seed_value=int(Time.get_unix_time_from_system())%2147483647
		if game.campaign_loading.prepared_start():
			model.data=game.campaign_loading.prepared_initial.duplicate(true)
		else: model.begin_five_day(seed_value)
	elevator.c=self
	if model.data.stage=="home": elevator.prepare()
	member_tokens.clear(); member_tokens[1]=game.reconnect_token.sha256_text()
	model.connected_members=member_tokens
	model.local_wallet_token=member_tokens[1]; load("res://scripts/campaign/phone_accounts.gd").ensure(model.data,member_tokens[1],resume)
	for id in game.connection_tokens: member_tokens[id]=game.connection_tokens[id].sha256_text()
	if resume:
		for id in member_tokens:
			var identity=model.data.get("members",{}).get(member_tokens[id],{}).get("identity",{})
			if not identity.is_empty(): game.roster[id]=identity.duplicate(true)
		if not model.data.get("cargo",{}).is_empty():
			var cargo=model.data.cargo; var owner_token=cargo.get("token",""); cargo.holder=0
			for id in member_tokens:
				if member_tokens[id]==owner_token: cargo.holder=id
		load("res://scripts/campaign/five_day_repair_tool.gd").recover(model.data)
		load("res://scripts/campaign/five_day_emergency_boards.gd").recover(model.data)
		resume_story_cargo(model.data,member_tokens)
		preload("res://scripts/campaign/physical_items.gd").reclaim_story_items(self)
	trace.mark("state")
	game.start_round(int(model.data.seed),model.data.stage not in ["facility","complete"],model.data.stage=="facility")
	if model.data.stage=="home":
		rides.Round.starter(model.data,game.players.size())
		if model.data.get("checkpoint",{}).has("five_day") and not model.data.checkpoint.has("watch_round"):
			model.data.checkpoint.watch_round=model.data.watch_round.duplicate(true)
	trace.mark("start_round")
	enabled=true
	_boot(model.public_view())
	if not enabled: return
	trace.mark("boot")
	_send_boot()
	if resume: attach_member(1,game.reconnect_token)
	if not regroup: model.save_game()
	member_tokens[1]=game.reconnect_token.sha256_text()
	for id in game.connection_tokens:
		if game.players.has(id): attach_member(id,game.connection_tokens[id])
	# attach_member restores the exact rolling pose again, including for
	# guests with new connection IDs. Only move them once all bags are bound.
	if regroup:
		if game.subway.active(): model.save_game()
		else: facility_story.retry_at_refuge()

static func resume_story_cargo(data: Dictionary,tokens: Dictionary):
	var cargo=data.get("five_day",{}).get("world",{}).get("cargo",{})
	if cargo.is_empty() or cargo.get("stored",false): return
	var was_carried=int(cargo.get("holder",0))>0
	var owner=str(cargo.get("token",""))
	cargo.holder=0; cargo.token=""
	# Numeric peer ids can be reused by another person after loading. Only a
	# unique connected identity may resume custody of the one existing box.
	if not was_carried: return
	var matches=[]
	if owner.length()==64:
		for id in tokens:
			if int(id)>0 and str(tokens[id])==owner: matches.append(int(id))
	if matches.size()==1:
		cargo.holder=matches[0]; cargo.token=owner; return
	# No original carrier is connected. Use the same release height as G,
	# rather than leaving the saved hand-height box floating in midair.
	var at=cargo.get("position",[])
	if at.size()==3: at[1]=float(at[1])-.55

func _send_boot():
	var peers=game.room_peers()
	if peers.is_empty(): return
	var view=network_view(model.public_view())
	for id in peers: _boot.rpc_id(id,view)

@rpc("authority","call_remote","reliable")
func _boot(view: Dictionary,save_entry: bool=true):
	votes.clear()
	developer_tools.reset()
	# A mission jump can cross the facility boundary in either direction
	# without returning to the desk. Retire the old story on every peer.
	if is_instance_valid(facility_story):
		if not facility_story.is_queued_for_deletion(): facility_story.dispose()
		facility_story=null
	if not game.authority: developer_tools.shared=view.get("debug_shared",false)
	slap.reset()
	shoulders.reset(self)
	rides.c=self; rides.reset()
	aircraft.c=self; aircraft.reset()
	fence_vault.reset()
	milestones.reset()
	inquiry.reset()
	game.hud.tasks.clear()
	task_focus.reset()
	for p in game.players.values():
		if p.local: p.advert.reset(p,Adverts.receipts(self,p.peer_id) if game.authority else {})
		p.trail_revision=0; p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
		p.focus_blocked=not p.local
		p.motion_guard.travel_credit=0.
		p.remote_walk.reset()
		p.campaign_pose_history.clear()
	if game.authority:
		session_clock_epoch+=1; session_clock_sequence=0
		ready_peers.clear()
	else:
		receiving_boot=true
		# Adopt the host's session before asynchronous map loading. Campaign
		# total_time is durable story time, not the clock used by live actions.
		var clock=view.get("session_clock",{})
		session_clock_epoch=int(clock.get("epoch",0))
		received_clock_sequence=int(clock.get("sequence",-1))
		game.state.elapsed=float(clock.get("elapsed",game.state.get("elapsed",0)))
	var prepared_start=game.authority and game.campaign_loading.prepared_start()
	dialogue_audio.c=self
	if not prepared_start and (view.stage!="facility" or _five_day!=null): five_day.reset()
	furniture.c=self
	furniture.reset(prepared_start)
	safe07.reset()
	signatures.reset()
	# Only a live crossing can carry the lift and its passengers downstairs.
	# Rebooting intake also needs the original closed sensor doors, not a
	# second set of service fixtures bound to their last animated poses.
	if is_instance_valid(map) and (view.stage=="facility" or map_kind=="intake"):
		if is_instance_valid(handbook.phone.camera_app): handbook.phone.camera_app.discard_prepared(map)
		if map_kind=="home" and _home_lighting!=null: _home_lighting.reset()
		map.queue_free()
		map=null; map_kind=""; targets.clear(); door_nodes.clear()
	dialogue_audio.reset()
	life_view.reset()
	item_intro.pending.clear(); item_intro.current={}
	boot_generation+=1
	var generation=boot_generation
	var remote_loading=null
	if not game.authority and view.stage not in ["facility","complete"]:
		# Keep both reading and scene assembly incremental so ENet and the
		# loading screen keep updating on remote clients as well as the host.
		var path="res://scenes/safe07_intake.tscn" if view.stage in ["intake","safe_night","morning"] else home_scene
		var kind="intake" if view.stage in ["intake","safe_night","morning"] else "home"
		var loading=game.campaign_loading
		remote_loading=loading
		game.guidance.set_process(false)
		if is_instance_valid(game.local_player): game.local_player.set_physics_process(false)
		var prepared=await loading.receive_round(path,map_kind!=kind or not is_instance_valid(map))
		if generation!=boot_generation: return
		if not prepared: boot_failed(); return
		if is_instance_valid(game.local_player): game.local_player.set_physics_process(true)
	loading_trace_ticks=2 if "--profile-loading" in OS.get_cmdline_user_args() else 0
	var trace=load("res://scripts/campaign/loading_trace.gd").new("boot")
	if is_instance_valid(survival.ration): survival.ration.cancel()
	nutrition_cooldowns.clear(); nutrition_view.reset(); vitals.c=self; vitals.reset_actions()
	survival.clear_impact()
	if game.authority:
		model.data.nutrition={}
		for id in member_tokens:
			if game.players.has(id): Nutrition.bind(model.data,id,member_tokens[id])
		if model.data.has("five_day"):
			preload("res://scripts/campaign/physical_items.gd").reconcile(self)
		view=model.public_view()
	civic_view.reset()
	reset_map_pins()
	if not prepared_start: spiderbot.reset()
	if view.has("spiderbot"): view.spiderbot.operator=0
	if not prepared_start: companions.reset()
	survival.cooldowns.clear()
	wardrobe.c=self; wardrobe.reset()
	fridge_users.clear()
	elevator.c=self; elevator.reset()
	enabled=true; active=true; public=view; paused=false; failure=false
	public_revision=int(view.get("revision",0))
	if not is_instance_valid(optical_archive):
		optical_archive=load("res://scripts/campaign/optical_archive.gd").new(); optical_archive.chapter=self; add_child(optical_archive)
	if not is_instance_valid(residential_life):
		residential_life=load("res://scripts/campaign/residential_life.gd").new(); residential_life.chapter=self; add_child(residential_life)
	if not is_instance_valid(household_view):
		household_view=load("res://scripts/campaign/household_view.gd").new(); household_view.chapter=self; add_child(household_view)
	game.hud.canvas.hide(); game.hud.rules_visible=false
	game.guidance.set_process(false)
	if not is_instance_valid(ui): build_ui()
	# Establish the host's personal receipt baseline before playable actions.
	if game.authority and is_instance_valid(social):
		social.stamps.erase(game.multiplayer.get_unique_id()); social.publish()
	ui.show()
	stage_seen=""
	if public.stage=="complete":
		active=false; ui.hide(); game.hud.canvas.show()
		apply_completed_result(public)
		game.phase="result"; game.hud.show_result(); return
	trace.mark("ui_and_controllers")
	update_stage(true)
	var at_hatch=sealed_refuge() and public.five_day.event=="D5-06"
	if at_hatch:
		five_day.hatch_struggle.begin_attempt()
		for p in game.players.values(): face_treadle(p)
	if map_kind=="home" and is_instance_valid(map): load("res://scripts/campaign/static_shadow_batches.gd").apply(map)
	rides.reconcile()
	if not game.authority: rides.receive({})
	for actor in game.players.values():
		if actor.inventory.equipped=="flashlight" and actor.inventory.amount("flashlight",actor)==0: actor.inventory.equipped="none"
	trace.mark("update_stage")
	nutrition_view.prepare(self)
	trace.mark("nutrition")
	# The lobby snapshot can be seconds old on a rejoin. Uncover the room
	# only after this attempt's reliable state and spawn arrive, in order.
	if remote_loading!=null:
		var light_ticket=remote_loading.generation
		remote_loading.caption.text="正在准备画面 · 室内灯光"
		if map_kind=="home":
			if not await home_lighting.warmup(remote_loading,light_ticket): return
		if generation!=boot_generation: return
		if not await remote_loading.finish_sensors(remote_loading.generation): return
		if generation!=boot_generation: return
	if not game.authority:
		# A fast guest can reach the door before the host finishes its
		# first light pass. Keep ENet's cold-start window through the
		# reliable spawn confirmation, not just our own asset loading.
		arrival_epoch=-1
		receiving_boot=false
		if trace.enabled: print("ARRIVAL_READY t=",Time.get_ticks_msec()," epoch=",session_clock_epoch)
		_campaign_ready.rpc_id(1,session_clock_epoch)
		if remote_loading!=null:
			remote_loading.caption.text="正在同步避险室" if at_hatch else "正在确认位置"
			var started=Time.get_ticks_msec()
			while arrival_epoch!=session_clock_epoch and generation==boot_generation:
				var waiting_ms=Time.get_ticks_msec()-started
				if waiting_ms>=120000: break
				if waiting_ms>4000: remote_loading.caption.text="等待房主确认位置"
				await get_tree().process_frame
			if generation!=boot_generation: return
			if arrival_epoch!=session_clock_epoch:
				game.return_menu()
				game.network_error="位置同步超时。请重新连接房主。"
				game.menu_stage.present_network(game.hud,"join")
				return
			await remote_loading.first_sight(remote_loading.generation)
			if generation!=boot_generation: return
			remote_loading.finish(true)
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			multiplayer.multiplayer_peer.get_peer(1).set_timeout(32,15000,120000)
		if remote_loading!=null and failure:
			open_panel("failure")
			return
	if game.authority:
		for id in game.players: vitals.bind(game.players[id],member_tokens.get(id,""))
		rebalance_team()
	if public.stage=="facility": enter_facility(save_entry); return
	close_panel()

func boot_failed():
	if "--profile-loading" in OS.get_cmdline_user_args(): print("CAMPAIGN_BOOT_FAILED")
	game.return_menu()
	game.hud.notify("街区读取失败，请检查游戏文件后重新连接。",8)

func stop(closing: bool=false):
	survival.clear_impact()
	field_calm.clear(self)
	model.finish_hand()
	slap.reset()
	shoulders.reset(self)
	rides.reset()
	aircraft.reset()
	fence_vault.reset()
	receiving_boot=false; received_clock_sequence=-1
	if _home_lighting!=null: _home_lighting.reset()
	if _handbook!=null and _handbook.phone.camera_app: _handbook.phone.camera_app.release_sensors()
	# Only a return to the desk can reuse this city's render state.
	if not closing and is_instance_valid(map): load("res://scripts/campaign/huaiyin_render_budget.gd").set_quality(map,1)
	aim_frame=-1; aim_key=""
	if _five_day!=null: _five_day.reset()
	if is_instance_valid(phone_power): phone_power.reset()
	actions.finish(true); camera_install.c=self; camera_install.cancel()
	furniture.c=self; furniture.reset(); dialogue_audio.reset()
	life_view.reset()
	if is_instance_valid(services): services.notifications.reset()
	item_intro.pending.clear(); item_intro.current={}
	boot_generation+=1
	if not closing and is_instance_valid(game.campaign_loading): game.campaign_loading.cancel()
	# Tear down the actual modal before freeing its optical views. Hiding only
	# the CanvasLayer leaves a live panel and viewport textures across modes.
	if is_instance_valid(panel):
		close_panel(true)
		clear_panel()
	ready_peers.clear()
	fridge_users.clear()
	access.c=self; access.reset()
	vitals.reset_actions()
	nutrition_view.reset(); nutrition_cooldowns.clear()
	civic_view.reset()
	reset_map_pins()
	if _spiderbot!=null: _spiderbot.reset()
	companions.reset()
	elevator.c=self; elevator.reset()
	developer_tools.reset()
	wardrobe.c=self; wardrobe.reset()
	actions.finish()
	enabled=false; active=false; paused=false; failure=false
	votes.clear()
	if is_instance_valid(residential_life): residential_life.previous_day=0
	clear_optics()
	if is_instance_valid(facility_story): facility_story.dispose()
	if is_instance_valid(map): map.queue_free()
	map=null; map_kind=""; targets.clear(); cameras.clear()
	if is_instance_valid(ui): ui.hide()
	member_tokens.clear()
	if closing: return
	if is_instance_valid(game.local_player):
		game.local_player.set_physics_process(true)
		game.local_player.camera.environment=null; game.local_player.avatar.hide(); mesh_layers(game.local_player.avatar,1)
	game.world.show(); game.hud.canvas.show(); game.guidance.set_process(true)
	game.ui_block=false
	game.pointer.release()

func member_identity(token: String) -> Dictionary:
	if token.length()<32 or not game.authority: return {}
	return model.data.get("members",{}).get(token.sha256_text(),{}).get("identity",{}).duplicate(true)

func token_available(id: int,token: String) -> bool:
	if token.length()<32: return false
	var hashed=token.sha256_text()
	for other in member_tokens:
		if other!=id and member_tokens[other]==hashed and game.players.has(other): return false
	return true

# Once the team locks the bathroom a bedroom is not a reachable spawn.
# The platform and evacuation routes still own their saved underground poses.
func sealed_refuge() -> bool:
	if not Layout.active(self) or not public.get("flags",{}).get("five_bath_locked",false): return false
	return public.get("five_day",{}).get("event","")=="E-01" or State.FiveDay.refuge_door_locked(public,"bath_door")

func arrival_position(id: int) -> Vector3:
	return Layout.bathroom_spawn(self,id) if sealed_refuge() else Layout.spawn(self,id)

func face_treadle(player):
	if not sealed_refuge() or public.five_day.event!="D5-06" or not targets.has("five_pressure_0"): return
	var delta=targets.five_pressure_0.global_position-player.global_position-Vector3.UP*1.64
	player.yaw=atan2(-delta.x,-delta.z)
	player.target_yaw=player.yaw
	player.pitch=clampf(atan2(delta.y,Vector2(delta.x,delta.z).length()),-1.25,0.)

func attach_member(id: int,token: String):
	if not game.authority or not enabled or not token_available(id,token): return
	var hashed=token.sha256_text()
	member_tokens[id]=hashed
	load("res://scripts/campaign/phone_accounts.gd").ensure(model.data,hashed)
	if is_instance_valid(social): social.stamps.erase(id); social.publish()
	if story_active() and model.data.five_day.injury.get("token","")==hashed: model.data.five_day.injury.actor=id
	load("res://scripts/campaign/physical_items.gd").reconcile(self,id)
	Nutrition.bind(model.data,id,hashed); public=model.public_view()
	if game.players.has(id): vitals.bind(game.players[id],hashed)
	if not active and is_instance_valid(facility_story):
		facility_story.restore_member(id,hashed,true)
		# Existing facility guests no longer consume residential _update.
		# They need the new peer-to-bag mapping before offering that unit.
		if id!=1 and public.get("supplies",{}).get("defibrillator",0)>0:
			for peer in game.room_peers():
				if peer!=id: _progression_view.rpc_id(peer,public)
		return
	var saved=model.data.get("members",{}).get(hashed,{})
	if game.players.has(id) and saved.has("personal_inventory"): game.players[id].inventory.restore(saved.personal_inventory,float(game.state.get("elapsed",0)))
	if game.players.has(id) and game.players[id].inventory.equipped=="flashlight" and game.players[id].inventory.amount("flashlight",game.players[id])==0:
		game.players[id].inventory.equipped="none"
	# Inventory restore is complete before normalizing a mounted care torch.
	if five_day.enabled() and model.data.five_day.event=="D5-07": five_day.medical_care.normalize_mounted_flashlight()
	if game.players.has(id): game.players[id].home_outfit=clampi(int(saved.get("outfit",0)),0,2)
	if Layout.active(self): Layout.assign(self)
	if five_day.enabled() and model.data.five_day.event=="E-02" and five_day.evacuation.state().get("boarded",false):
		five_day.evacuation.restore_passenger(id); sync_state(); return
	var old_house=str(saved.get("home",{}).get("house","")); var old_position=saved.get("position",[])
	# Public ladder/hospital landings survive household rebalancing. Normal
	# bounds, collision and support validation still runs before restoring.
	var public_landing=false
	if Layout.active(self) and saved.get("access_landing",false) and old_position.size()==3:
		public_landing=not Layout.contains_home(self,Vector3(old_position[0],old_position[1],old_position[2]))
	if Layout.active(self) and saved.get("hospital_landing",false) and old_position.size()==3:
		public_landing=load("res://scripts/campaign/huaiyin_hospital.gd").contains(map,Vector3(old_position[0],old_position[1],old_position[2]))
	if Layout.active(self) and saved.get("metro_landing",false) and old_position.size()==3:
		public_landing=load("res://scripts/campaign/huaiyin_metro_layout.gd").contains(map,Vector3(old_position[0],old_position[1],old_position[2]))
	if Layout.active(self) and game.players.has(id) and (saved.get("layout_revision","")!=Layout.REVISION or saved.get("stage","")!=public.stage or (old_house!=Layout.assignment(self,id).house and not public_landing)):
		var fresh=arrival_position(id)
		game.players[id].position=fresh; game.players[id].target_pos=fresh; game.players[id].last_safe=fresh
		face_treadle(game.players[id])
		if id!=1: _restore_pose.rpc_id(id,fresh)
		sync_state(); return
	if saved.get("stage","")!=public.stage or not game.players.has(id): return
	var xyz=saved.get("position",[])
	if xyz.size()!=3: return
	var pos=Vector3(xyz[0],xyz[1],xyz[2])
	if map.has_meta("apartment_revision"):
		pos=load("res://scripts/campaign/huaiyin_apartment.gd").migrate_saved_position(map,pos,int(saved.get("apartment_revision",1)))
	# The freshly instanced map needs a physics sync before testing a saved pose.
	var generation=boot_generation
	var walker=game.players[id]
	await get_tree().physics_frame
	await get_tree().physics_frame
	if generation!=boot_generation or not active or not is_instance_valid(walker) or game.players.get(id)!=walker or member_tokens.get(id,"")!=hashed: return
	var fallback=arrival_position(id) if Layout.active(self) else map.get_node("Spawn").global_position+Vector3((game.players.keys().find(id)%4)*.6,0,0)
	if five_day.enabled() and public.five_day.event=="D5-03" and pos.y<ORIGIN.y-2.0:
		pos=five_day.underground.repair.restore_position(pos,fallback)
	elif five_day.enabled() and five_day.evacuation.route_position(pos): pos=five_day.evacuation.restore_position(pos,fallback)
	elif five_day.enabled() and five_day.false_platform.route_position(pos): pos=five_day.false_platform.restore_position(pos,fallback)
	else:
		pos=residential_space.restore_position(self,pos,fallback)
		if sealed_refuge() and not Layout.in_bathroom(self,pos): pos=fallback
		elif map_kind=="home" and not sealed_refuge():
			pos=preload("res://scripts/campaign/walking_recovery.gd").beside_party(self,walker,pos)
	game.players[id].position=pos; game.players[id].target_pos=pos
	face_treadle(game.players[id])
	game.players[id].last_safe=pos
	if id!=1: _restore_pose.rpc_id(id,pos)
	sync_state()

# Checking availability must not instantiate the whole residential world.
# Shared HUD, phone and roster callbacks also run on a direct facility save.
func story_active() -> bool:
	return _five_day!=null and _five_day.enabled()

func rebalance_team():
	if not game.authority or not enabled: return
	# A different crew must give fresh consent. A departure is not a vote.
	votes.clear()
	for id in ready_peers.keys():
		if not game.players.has(id): ready_peers.erase(id)
	if active and Layout.active(self): Layout.assign(self)
	if active and story_active() and model.data.five_day.event=="E-02":
		var evacuation=five_day.evacuation.state()
		if evacuation.get("boarded",false) and not evacuation.get("arrived",false):
			# Departed passengers retain custody across a disconnect, including
			# the injured identity. Transit waits for their own reconnect token.
			for id in game.players: five_day.evacuation.restore_passenger(id)
	var changed=load("res://scripts/campaign/team_scaling.gd").update(model.data,game.players.keys())
	if changed:
		model.data.revision=int(model.data.get("revision",0))+1
	public=model.public_view()
	sync_state()

@rpc("authority","call_remote","reliable")
func _seventh_tap(uv: Vector2):
	if is_instance_valid(elevator.landing_door): elevator.landing_door.tap(uv)

@rpc("authority","call_remote","unreliable_ordered")
func _evacuation_pose(pos: Vector3):
	if not active or not is_instance_valid(game.local_player) or not pos.is_finite(): return
	if public.get("stage","")!="home" or public.get("five_day",{}).get("world",{}).get("evacuation",{}).get("arrived",false): return
	if public.get("five_day",{}).get("event","")!="E-02" or not public.get("five_day",{}).get("world",{}).get("evacuation",{}).get("boarded",false): return
	var p=game.local_player; p.traversing=true; p.collision_mask=0; p.velocity=Vector3.ZERO
	p.position=pos; p.target_pos=pos; p.last_safe=pos; p.campaign_pose_history.clear()

@rpc("authority","call_remote","reliable")
func _evacuation_release():
	if not is_instance_valid(game.local_player): return
	var p=game.local_player; p.traversing=false; p.collision_mask=9; p.velocity=Vector3.ZERO; p.campaign_pose_history.clear()

func rehouse_player(id: int,pos: Vector3,notify:=true):
	var p=game.players[id]
	wardrobe.occupied_house.erase(id)
	p.hidden=false; p.hide_key=""; p.collision_mask=9; p.lift_riding=false; p.velocity=Vector3.ZERO
	p.position=pos; p.target_pos=pos; p.last_safe=pos
	if notify and id!=1 and not game.practice: _housing_pose.rpc_id(id,pos)

@rpc("authority","call_remote","reliable")
func _bridge_turn(epoch: int,revision: int,at: Vector3,words: String):
	if not active or epoch!=session_clock_epoch or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if revision<=p.trail_revision: return
	five_day.evacuation.route.passage.place(self,p,revision,at,words)
	send_pose(p)

@rpc("authority","call_remote","reliable")
func _forecourt_step(epoch: int,revision: int,at: Vector3):
	if not active or epoch!=session_clock_epoch or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if revision<=p.trail_revision: return
	five_day.fuel.passage.place(self,p,revision,at)
	send_pose(p)

@rpc("authority","call_remote","reliable")
func _seventh_step(epoch: int,revision: int,entering: bool):
	if not active or epoch!=session_clock_epoch or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if revision<=p.trail_revision: return
	five_day.seventh.cross(p,revision,entering)
	send_pose(p)

@rpc("authority","call_remote","reliable")
func _housing_pose(pos: Vector3):
	if not active or not is_instance_valid(game.local_player): return
	var p=game.local_player; p.hidden=false; p.hide_key=""; p.collision_mask=9; p.lift_riding=false; p.velocity=Vector3.ZERO
	p.campaign_pose_history.clear()
	p.position=pos; p.target_pos=pos; p.last_safe=pos

@rpc("authority","call_remote","reliable")
func _restore_pose(pos: Vector3,ready_epoch: int=-1):
	if ready_epoch>=0 and ready_epoch!=session_clock_epoch: return
	if not active or not is_instance_valid(game.local_player): return
	var p=game.local_player; p.position=pos; p.target_pos=pos; p.last_safe=pos
	p.campaign_pose_history.clear()
	if ready_epoch>=0:
		arrival_epoch=ready_epoch
		if "--profile-loading" in OS.get_cmdline_user_args(): print("ARRIVAL_RESTORED t=",Time.get_ticks_msec()," epoch=",ready_epoch)
	# The first authoritative pose is also sent for brand new players and
	# safe spawn fallbacks. It is an acknowledgement, not a restore notice.
	if sealed_refuge(): face_treadle(p)

func remember_member(id: int,persist: bool=true,hand_only: bool=false):
	if not enabled or not game.authority or not member_tokens.has(id) or not game.players.has(id): return
	# A disconnect during the departure or result can only write a personal
	# row. Never graft that later bag or pose onto the last playable world.
	if not active and is_instance_valid(facility_story) and model.data.has("facility_snapshot"):
		if game.phase=="result" or game.subway.frozen(): return
	var p=game.players[id]
	vitals.remember(p)
	if not model.data.has("members"): model.data.members={}
	var saved_position=access.saved_position(id,p.hide_return if wardrobe.hidden(p) else elevator.save_position(p))
	saved_position=furniture.saved_position(p,saved_position)
	if not p.wind_lift.is_empty(): saved_position=p.wind_lift.foot
	if fence_vault.sessions.has(id): saved_position=fence_vault.sessions[id].start
	if rides.riders.has(id): saved_position=rides.saved_position(id)
	if story_active():
		saved_position=five_day.refuge.breach.crew.saved_position(id,saved_position)
	# The room can vanish while someone is offline. Resume at its threshold
	# with their last reply intact, even if the household has moved on.
	if story_active() and five_day.seventh.inside(saved_position): saved_position=five_day.seventh.landing()
	if story_active(): saved_position=five_day.fuel.passage.saved_position(self,p,saved_position)
	model.data.members[member_tokens[id]]={"identity":game.roster[id].duplicate(true),"stage":public.stage,"position":[saved_position.x,saved_position.y,saved_position.z],"outfit":p.home_outfit,"layout_revision":Layout.REVISION if Layout.active(self) else ""}
	if access.riders.has(id): model.data.members[member_tokens[id]]["access_landing"]=true
	model.data.members[member_tokens[id]]["personal_inventory"]=p.inventory.snapshot()
	if active and is_instance_valid(map) and map.has_meta("apartment_revision"):
		model.data.members[member_tokens[id]]["apartment_revision"]=int(map.get_meta("apartment_revision"))
	if active and is_instance_valid(map) and load("res://scripts/campaign/huaiyin_hospital.gd").contains(map,saved_position): model.data.members[member_tokens[id]]["hospital_landing"]=true
	if active and is_instance_valid(map) and load("res://scripts/campaign/huaiyin_metro_layout.gd").contains(map,saved_position): model.data.members[member_tokens[id]]["metro_landing"]=true
	if Layout.active(self): model.data.members[member_tokens[id]].home=Layout.assignment(self,id).duplicate()
	if not active and is_instance_valid(facility_story): facility_story.remember_player(id)
	if persist:
		if hand_only and model.get_script()==State: model.save_hand()
		else: model.save_game()

func remember_members(persist: bool=true):
	for id in member_tokens: remember_member(id,persist)

func release_cargo(id: int):
	if not enabled or not active or not game.authority: return
	if _five_day!=null: five_day.refuge.breach.leave(id)
	var returned=[]
	if not member_tokens.has(id) and preload("res://scripts/campaign/physical_items.gd").reclaim_story_items(self,returned):
		public=model.public_view(); model.save_game()
		introduce_items(1,returned)
	rides.leave(id)
	if five_day.enabled() and five_day.window.emergency.release(id,model.data):
		public=model.public_view(); model.save_game(); sync_state()
	if five_day.enabled() and five_day.evacuation.route.release(id):
		public=model.public_view(); model.save_game(); sync_state()
	if not Household.carrying(model.data,id): return
	if five_day.enabled():
		five_day.drop_cargo(id)
		public=model.public_view(); model.save_game(); sync_state()
		return
	var cargo=model.data.cargo
	if game.players.has(id):
		var pos=game.players[id].position-ORIGIN; cargo.position=[pos.x,pos.y,pos.z]
	cargo.holder=0; cargo.token=""
	public=model.public_view(); model.save_game(); sync_state()

func label(text: String,size: int=20) -> Label:
	var l=Label.new(); l.text=text; l.add_theme_font_size_override("font_size",size); l.add_theme_color_override("font_color",Color("f1ede6")); l.add_theme_color_override("font_shadow_color",Color("131216")); l.add_theme_constant_override("shadow_offset_x",1); l.add_theme_constant_override("shadow_offset_y",2); l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; return l

func build_ui():
	ui=CanvasLayer.new(); ui.layer=8; add_child(ui)
	var screen=Control.new(); screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.mouse_filter=Control.MOUSE_FILTER_IGNORE; screen.theme=game.hud.theme; screen.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; ui.add_child(screen)
	build_objective_hud(screen)
	crosshair=label("",18); crosshair.name="AimPoint"; screen.add_child(crosshair)
	crosshair.mouse_filter=Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.draw.connect(func():
		var center=crosshair.size*.5
		crosshair.draw_circle(center,3.5,Color(0,0,0,.65),true,-1,true)
		crosshair.draw_circle(center,2.1,Color("#fff2db"),true,-1,true))
	prompt=label("",20); prompt.position=Vector2(360,690); prompt.size=Vector2(720,90); prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; screen.add_child(prompt)
	icon_hints=load("res://scripts/campaign/context_icons.gd").new(); icon_hints.source=prompt; screen.add_child(icon_hints)
	interaction_indicator=load("res://scripts/interaction_indicator.gd").new(); screen.add_child(interaction_indicator); icon_hints.indicator=interaction_indicator
	notice=label("",18); notice.position=Vector2(340,748); notice.size=Vector2(760,48); notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; screen.add_child(notice)
	notice.set_anchor(SIDE_LEFT,.5,false); notice.set_anchor(SIDE_RIGHT,.5,false)
	notice.offset_left=-380; notice.offset_right=380
	stamina_status=label("",16); stamina_status.position=Vector2(52,830); stamina_status.size=Vector2(360,35); screen.add_child(stamina_status)
	panel=PanelContainer.new(); panel.position=Vector2(245,158); panel.size=Vector2(950,595)
	panel.add_theme_stylebox_override("panel",game.hud.Adwit.box("panel"))
	screen.add_child(panel)
	door_clock=label("",21); door_clock.name="SealCountdown"; door_clock.hide()
	door_clock.mouse_filter=Control.MOUSE_FILTER_IGNORE
	door_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	door_clock.add_theme_constant_override("outline_size",6)
	door_clock.add_theme_color_override("font_color",Color("ffca82"))
	screen.add_child(door_clock); door_clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	door_clock.offset_top=62; door_clock.offset_bottom=98
	var margin=MarginContainer.new(); margin.add_theme_constant_override("margin_left",26); margin.add_theme_constant_override("margin_right",26); margin.add_theme_constant_override("margin_top",20); margin.add_theme_constant_override("margin_bottom",20); panel.add_child(margin)
	var scroll=ScrollContainer.new(); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; margin.add_child(scroll)
	panel_body=VBoxContainer.new(); panel_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; panel_body.add_theme_constant_override("separation",12); scroll.add_child(panel_body)
	panel.hide()
	item_intro.c=self
	life_view.c=self; fence_vault.c=self
	phone_power=load("res://scripts/campaign/phone_power.gd").new(); phone_power.name="PhonePower"; phone_power.c=self; add_child(phone_power)
	services=load("res://scripts/campaign/phone_services.gd").new(); services.name="PhoneServices"; services.c=self; add_child(services)
	social=load("res://scripts/campaign/phone_social.gd").new(); social.name="PhoneSocial"; social.c=self; add_child(social)
	phone_facility.c=self; actions.setup(self,screen); handbook.setup(self,screen); campaign_inventory.setup(self,screen)
	interaction_indicator.follow_campaign_caption(actions.textbox)
	icon_hints.caption=actions.textbox; icon_hints.modal=panel
	var feedback=preload("res://scripts/campaign/context_icons.gd").new()
	feedback.source=notice; feedback.is_notice=true; feedback.caption=actions.textbox; feedback.modal=panel
	screen.add_child(feedback)
	var alarm=preload("res://scripts/deposit_imprint.gd").new()
	screen.add_child(alarm); alarm.listen(self,true)
	survival.setup(self,screen)
	boundary.setup(self,screen)

func build_objective_hud(screen: Control):
	objective_hud=VBoxContainer.new()
	objective_hud.name="DayAndTask"
	objective_hud.position=Vector2(36,32)
	objective_hud.size.x=358
	objective_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	objective_hud.add_theme_constant_override("separation",0)
	screen.add_child(objective_hud)
	instrument=preload("res://scripts/campaign/field_instrument.gd").new()
	objective_hud.add_child(instrument)
	var body=VBoxContainer.new()
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation",4)
	instrument.add_child(body)
	var heading=HBoxContainer.new()
	heading.add_theme_constant_override("separation",10)
	body.add_child(heading)
	field_heading=label("",19)
	field_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preload("res://scripts/registry_skin.gd").type(field_heading,instrument.FACE,19,instrument.WARM)
	heading.add_child(field_heading)
	title=label("",17)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	preload("res://scripts/registry_skin.gd").type(title,instrument.TYPE,17,instrument.BONE)
	heading.add_child(title)
	field_reason=label("",17)
	field_reason.name="TaskReason"
	preload("res://scripts/registry_skin.gd").type(field_reason,instrument.FACE,17,Color("ded5c8"))
	field_reason.add_theme_constant_override("line_spacing",0)
	body.add_child(field_reason)
	objective=label("",20)
	objective.add_theme_font_override("font",instrument.FACE)
	objective.add_theme_color_override("font_color",Color("fff6e9"))
	objective.add_theme_constant_override("shadow_offset_y",1)
	objective.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	objective.add_theme_constant_override("line_spacing",2)
	body.add_child(objective)
	body.add_child(instrument.via)
	task_progress=label("",16)
	task_progress.add_theme_color_override("font_color",Color("e3dbcf"))
	body.add_child(task_progress)
	task_progress_bar=instrument.scale_bar
	body.add_child(task_progress_bar)
	hatch_meter=preload("res://scripts/campaign/hatch_meter.gd").new()
	objective_hud.add_child(hatch_meter)
	hatch_meter.hide()
	milestone_receipt=preload("res://scripts/campaign/field_readback.gd").new()
	objective_hud.add_child(milestone_receipt)
	# This read-only overlay must never intercept first-person mouse input.
	for control in objective_hud.find_children("*","Control",true,false):
		control.mouse_filter=Control.MOUSE_FILTER_IGNORE

const FieldBrief=preload("res://scripts/campaign/field_brief.gd")

const StoryFocus=preload("res://scripts/campaign/five_day_experience.gd")

func in_conversation() -> bool:
	return not actions.talking.is_empty() or not dialogue_audio.current.is_empty() or not dialogue_audio.pending.is_empty()

func scene_has_floor() -> bool:
	return in_conversation() or StoryFocus.foreground_scene(public) or (State.FiveDay.active(public) and (five_day.seventh.in_scene() or public.five_day.get("world",{}).get("fuel",{}).has("road")))

func refresh_objective_hud(delta: float=0.0):
	var home_story=State.FiveDay.active(public)
	var dial=home_lighting.dial
	if home_story:
		var day=dial.shown/1440 if dial.moving else int(public.day)
		var minute=dial.minute_now() if dial.moving else State.FiveDay.minute(public)
		title.text="DAY %02d    %s"%[day,dial.format_time(minute)]
	else: title.text="SAFE-07"
	var sealing=home_story and Workflow.sealing(public.five_day)
	var retreat=sealing or (home_story and public.five_day.event=="D3-04" and float(public.five_day.gate_remaining)>=0)
	# The resident can still be speaking when the player takes the trolley.
	if is_instance_valid(actions.textbox):
		var counter=is_instance_valid(actions.evidence_focus) and actions.evidence_focus.visible
		actions.textbox.field_baseline=171. if five_day.evacuation.ride.active(public) else 233. if retreat else 864. if counter else 739.
	if sealing:
		var seconds=ceili(public.five_day.world.get("lure",{}).get("close_remaining",30.))
		title.text="封门   00:%02d"%seconds
		door_clock.text=title.text+"    待关："+Workflow.door_list(public.five_day)
	elif retreat:
		title.text="东门   00:%02d"%ceili(public.five_day.gate_remaining)
	door_clock.visible=sealing and panel.visible and not paused
	# While marked, the single eye/countdown replaces the objective and
	# the route back to the very handle the player needs to flee.
	var marked=home_story and is_instance_valid(game.local_player) and five_day.Hunt.replaces_objective(public,game.local_player.peer_id)
	objective_hud.visible=not marked and camera_install.key.is_empty() and not five_day.evacuation.ride.active(public) and not five_day.night.quiet_hud(public) and not five_day.medical_care.rest.showing_clock() and not (home_story and is_instance_valid(game.local_player) and five_day.pizza.seated(game.local_player.peer_id)) and not panel.visible and actions.talking.is_empty() and not (is_instance_valid(game.local_player) and wardrobe.hidden(game.local_player))
	# Let the first view and the expanding procession play without a quest
	# banner. Only restore walking help if nobody has approached for a while.
	if home_story and public.five_day.event=="D2-03":
		var road=public.five_day.world.get("fuel",{}).get("road",{})
		if not road.is_empty() and (road.wave>=0. or public.five_day.event_seconds-road.opened<6.): objective_hud.hide()
	# Only count things a person can count in the room. Future branching
	# steps are not a progress meter and reveal scares before they happen.
	var work=Workflow.work_progress(public) if home_story else {}
	if home_story and public.five_day.event!="D4-02" and public.five_day.get("world",{}).has("watch_link"):
		var link=public.five_day.world.watch_link
		var present=link.live.size(); var total=link.posts.size()
		work={"text":"已打开监控 %d / %d"%[present,total],"fraction":float(present)/total,"bars":[[present,total]]}
	var side_goal=""
	var brief=[]
	if home_story and not retreat and State.Civic.Archive.pinned(self) and is_instance_valid(game.local_player):
		if not State.Civic.Archive.follow(public,game.local_player.peer_id).is_empty():
			side_goal=State.Civic.Archive.goal(public,game.local_player.peer_id)
			brief=[State.Civic.Archive.TITLE,State.Civic.Archive.reason(public)]
			work={}
	if home_story and side_goal.is_empty() and not retreat and not handbook.tracked_place.is_empty():
		var lost=handbook.missing_item(handbook.tracked_place)
		if not lost.is_empty():
			side_goal="先捡回"+campaign_inventory.item_title(lost.item)
			brief=["找回任务物品","下一步要用的东西落在了地上。"]
			work={}
	var on_tester=false
	if home_story and side_goal.is_empty() and public.five_day.event=="D4-02" and not public.five_day.done.has("cameras"):
		var coverage=five_day.preparation.surveillance.marked_progress()
		if not coverage.is_empty():
			work=coverage
			brief=FieldBrief.story(public.five_day,"cameras",public.get("evidence",{}))
			brief[1]="联防机位 · %d/%d"%coverage.bars[0]
			# At the tester the socket diagram is already beside the keys.
			# Keep the heading and bearing; take the strip along when leaving.
			on_tester=is_instance_valid(icon_hints) and icon_hints.is_visible_in_tree() and not icon_hints.drawn_sites.is_empty()
	# Keep pressure, escape timers and new evidence independent of the lens.
	# Only the wayfinding instrument and centre dot recede with it.
	detail_focus=0.
	if home_story and not game.ui_block and not retreat and public.five_day.event!="D5-06" and is_instance_valid(game.local_player):
		var lens=game.local_player.study
		if lens.projected!=0.: detail_focus=smoothstep(.05,.94,lens.phase)
	instrument.modulate.a=1.-detail_focus
	crosshair.modulate.a=1.-.84*detail_focus
	var action=side_goal
	var investigating=false
	var bedside=furniture.sleep_status(game.local_player.peer_id) if is_instance_valid(game.local_player) and not public.get("furniture_sessions",{}).is_empty() else ""
	if sealing:
		brief=FieldBrief.story(public.five_day,"close")
		action=Workflow.seal_action(public.five_day)
	elif not bedside.is_empty():
		brief=["准备入睡",""]
		action=bedside
		work={}
		side_goal=""
	elif home_story:
		if State.FiveDay.running_home(public.five_day):
			brief=FieldBrief.story(public.five_day)
			action=goal_text()
			side_goal=""; work={}
		var reply=five_day.seventh.guide()
		if reply.is_empty(): reply=five_day.air.guide(self)
		if not reply.is_empty():
			brief=[reply[0],reply[1]]
			action=reply[2]
			side_goal=""; work={}
		if brief.is_empty():
			var parallel=public.five_day.event in Workflow.WORK_EVENTS
			var focus=task_focus.current(self).get("id","") if parallel else State.FiveDay.primary(State.FiveDay.available_rows(public)).get("id","")
			# A listening puzzle can own the soundtrack without owning the
			# controls (notably the laundry). Only actual speech pauses it.
			var reading=not objective_hud.visible or paused or failure or game.ui_block or in_conversation() or detail_focus>.1
			var hold=public.five_day.get("holds",{}).get(focus,{})
			var working=not hold.is_empty() and not hold.get("released",false) and int(hold.get("actor",0))==game.multiplayer.get_unique_id()
			var retrieving=is_instance_valid(phone_power) and not phone_power.needed_dock().is_empty()
			if public.five_day.event=="D5-05" and is_instance_valid(game.local_player):
				# If the archive is unavailable or the receiver has been moved,
				# the usable alternative takes precedence over its puzzle clue.
				retrieving=retrieving or not five_day.refuge_radio.next_step().is_empty()
			var witness=0
			if public.five_day.event=="D1-02" and public.five_day.done.has("threshold"):
				witness=int(public.five_day.get("world",{}).get("invitation",{}).get("observer",0))
			var assisting=witness!=0 and witness!=game.multiplayer.get_unique_id()
			if not retrieving and not assisting and not public.five_day.failed:
				inquiry.tick(public,focus,0. if reading or working else delta,instrument.meters)
				investigating=not inquiry.key.is_empty()
			if investigating:
				brief=[inquiry.heading(),""]
			else:
				brief=FieldBrief.story(public.five_day,focus if parallel else "",public.get("evidence",{}))
		if action.is_empty(): action=goal_text() if investigating else direct_goal()
	elif public.stage in SafeGuide.STAGES:
		var step=safe_guidance()
		# Once aboard, the manifest and the lights in the car take over;
		# the bearing to the cabin floor would point behind the passenger.
		if step.key=="transfer_lift" and is_instance_valid(safe07.transfer) and is_instance_valid(game.local_player):
			var lift=safe07.transfer
			if lift.aboard(game.local_player.global_position-lift.global_position,public.safe07_dispatch.has("full_at")):
				objective_hud.hide()
		var patient=safe07.patient_token(game.multiplayer.get_unique_id()) if step.key=="medical" and safe07.enabled() else ""
		brief=SafeGuide.brief(public,step.key,patient)
		action=step.text
	else: brief=["",""]
	if not investigating: inquiry.reset()
	field_heading.text=brief[0]
	field_reason.text=brief[1]
	# Do not print the answer over the person who is about to give it.
	field_reason.visible=not field_reason.text.is_empty() and not in_conversation()
	# Let the departing speaker finish before naming a new destination.
	# A skipped line, action by a teammate or urgent escape always wins.
	if home_story and public.five_day.done.is_empty() and side_goal.is_empty() and not paused:
		var event=public.five_day.event
		var leaving=dialogue_audio.current.get("handoff_to","")==event
		if not leaving and not dialogue_audio.pending.is_empty():
			leaving=dialogue_audio.pending.front().get("handoff_to","")==event
		if leaving and not StoryFocus.foreground_scene(public): objective_hud.hide()
	instrument.context(self,home_story,retreat,work,not side_goal.is_empty())
	objective.text=instrument.action_line(action)+Rest.stream(self)
	var status=work.get("text","")
	var holding=home_story and public.five_day.event=="D5-06"
	# The bite can land several physics ticks before the next render.
	# Project its owner now, not from last frame's interaction card.
	if holding and preload("res://scripts/campaign/five_day_hatch_escape.gd").trapped(public.five_day,game.multiplayer.get_unique_id()):
		# The local struggle already shows the required key and pressure.
		# Teammates keep their own objectives and pressure gauge.
		objective_hud.hide()
	if home_story and is_instance_valid(interaction_indicator) and interaction_indicator.visible and (interaction_indicator.current.has("wrap") or interaction_indicator.current.has("crossing")):
		objective_hud.hide()
	hatch_meter.visible=holding
	if holding: hatch_meter.show_load(self)
	task_progress_bar.visible=not holding and not on_tester and not status.is_empty()
	task_progress.visible=task_progress_bar.visible and not instrument.has_diagram()
	task_progress.text=status
	if task_progress_bar.visible: task_progress_bar.value=100.0*work.fraction
	var can_present=objective_hud.visible and not paused and not failure and not game.ui_block and not scene_has_floor()
	var wallet=social.wallet_receipt_context() if is_instance_valid(social) else {}
	var lines=milestones.tick(public,0.0 if paused else delta,can_present,wallet)
	milestone_receipt.present(lines,milestones,can_present)
	# The porcelain already has a spatial pour. Let it play alone.
	if milestones.findings.fresh and milestone_receipt.bearing!="threshold" and is_instance_valid(game.local_player) and is_instance_valid(game.sound):
		game.sound.ui("tab",&"finding")

func visible_completion_receipt() -> Dictionary:
	if not State.FiveDay.active(public) or paused or failure or public.five_day.get("failed",false) or not milestone_receipt.is_visible_in_tree(): return {}
	return milestones.visible_receipt(public,milestone_receipt.text)

func matches_completion_card(card: Dictionary,receipt: Dictionary) -> bool:
	return not receipt.is_empty() and card.get("source","")=="five_day" and card.get("event","")==receipt.event and card.get("id","")==receipt.id

func refresh_story_notice(receipt: Dictionary):
	# Only an actually visible card for this newly transcribed record can
	# replace its bottom receipt. Quiet, queued, or unrelated cards cannot.
	if notice_kind.begins_with(SAFE07_RECORD_NOTICE) and services.notifications.presents_fact(notice_kind.trim_prefix(SAFE07_RECORD_NOTICE)):
		notice.text=""; notice_time=0; notice_kind=""
	if not receipt.is_empty() and notice_kind=="activity" and notice.text==receipt.title:
		# Never swallow a failed or unrelated hold. A direct action has
		# no hold card; the just-committed result itself is its receipt.
		var held=interaction_indicator.current
		if held.is_empty() or (matches_completion_card(held,receipt) and held.get("status","")!="failed"):
			notice.text=""; notice_time=0; notice_kind=""
	# This caption follows the replicated shot rather than a seven-second
	# message which could arrive late or outlive the camera override.
	if five_day.night.door_view(public) and not five_day.night.skip_camera:
		notice_kind="door_view"; notice_time=.2
		notice.text="咔嚓。插销断了。　长按空格自由转头"
		notice.visible=not panel.visible and actions.talking.is_empty()
		return
	if notice_kind=="door_view":
		notice_kind=""; notice.text=""; notice_time=0
	if notice_kind=="bridge_turn" and public.get("five_day",{}).get("event","")!="E-01":
		notice_kind=""; notice.text=""; notice_time=0
	notice.visible=objective_hud.visible and not vitals.view.busy()

func clinic_door_hint(key: String) -> String:
	var story: Dictionary=public.get("five_day",{})
	if story.get("event","")!="D3-02" or not story.get("world",{}).get("clinic",{}).get("isolated",false): return ""
	var clinic=five_day.clinic
	if key!=clinic.DOOR or public.get("flags",{}).get(clinic.DOOR+"_open",false): return ""
	# E still gives the route explanation, but the isolated leaf will not open.
	return "[ E ] 试试门闩"

# Populate the same visible props as the first live ticks, before selecting
# thermal proxies. Never advance the world, send a pose or grant an item.
func prepare_field_props():
	if not active or game.phase!="playing": return
	if campaign_inventory.inventory_ready(): campaign_inventory.attach_backpacks()
	if enabled and is_instance_valid(social): social.attach_handsets()
	civic_view.update(self)
	elevator.prepare_fittings()
	# Third-person papers are real geometry. Attach them before the
	# thermal registry settles, not during the covered first-person draw.
	if public.get("stage")=="home" and State.FiveDay.active(public):
		var p=game.local_player
		if is_instance_valid(p) and is_instance_valid(p.held_arms) and is_instance_valid(p.equipment) and p.equipment.chains.has("right"):
			p.arm_motion.prepare_world_papers()

func refresh_loaded_hud():
	# Commit presentation before the loading curtain is removed, even when
	# no physics tick or gameplay gesture has occurred since activation.
	if not active or not is_instance_valid(game.local_player): return
	refresh_objective_hud()
	survival.refresh_hud()
	handbook.tick()
	campaign_inventory.tick()
	if State.FiveDay.active(public): five_day.update_visuals(0)
	update_interaction_prompt()

func message(text: String,duration: float=7,kind: String=""):
	if kind.begins_with("arc:") and panel.visible and (modal_key==Arc.COUNTER or (modal_key=="handbook" and handbook.page==Arc.APP)):
		var gallery=panel_body.get_node_or_null("ArcGallery")
		if gallery and gallery.receive(text,kind): return
	if modal_key==Till.KEY and is_instance_valid(counter) and counter.receive(text,kind):return
	if kind=="bottle_blocked":
		# A rejected cast belongs to the sight. Never replace a story
		# message or keep a seven-second warning over a valid throw.
		var guide=five_day.clinks.guide
		if is_instance_valid(guide): guide.blocked(text)
		game.sound.ui("error")
		return
	if kind.begins_with(SupplyGain.PREFIX):
		survival.supply_gain.start(kind.trim_prefix(SupplyGain.PREFIX),text)
		game.sound.ui_notice(text)
		return
	if kind=="map_pin_rejected":
		# Local requests dispatch their one error cue in request_map_pin; the
		# remote reliable notice dispatches the same semantic cue on arrival.
		if not game.authority:
			handbook.resolve_map_pin(false)
			game.sound.ui("error")
	elif actions.talking.is_empty(): game.sound.ui_notice(text)
	if is_instance_valid(notice): notice.text=text
	notice_kind=kind
	if kind==SAFE07_RECORD_NOTICE+"morning_list" and actions.talking=="meal":
		actions.finish()
	else:
		actions.reply(text,"activity" if kind=="map_pin_rejected" else kind)
	notice_time=duration

func heading(text: String):
	if actions.gathering: return
	var heading_label=label(text,27); load("res://scripts/horror_typography.gd").apply(heading_label); panel_body.add_child(heading_label)
func paragraph(text: String):
	if actions.gathering: actions.descriptions.append(text); return
	var body_label=label(text,19)
	if modal_key=="failure": load("res://scripts/horror_typography.gd").apply(body_label)
	panel_body.add_child(body_label)
func option(text: String,action: String,value: String="",station: String=""):
	if Layout.active(self) and not content_station.is_empty():
		if station.is_empty(): station=content_station
		elif station in Layout.HOME_KEYS: station=Layout.scoped(Layout.house_for_key(content_station),station)
	if actions.gathering: actions.add(text,action,value,station); return
	var submit=func(): request(action,value,station if station!="" else modal_key)
	if action=="five_lure" and modal_key=="handbook":
		# This switch lives beside the camera selector, not in the field menu.
		var switch=Button.new(); switch.text=text; switch.pressed.connect(submit); panel_body.add_child(switch)
	else: field_panel.verb(self,text,action,submit)

func clear_panel():
	aircraft.screen.leave()
	counter=null
	field_panel.clear()
	panel_body.size_flags_vertical=Control.SIZE_FILL
	handbook.phone.retain_inventory_view()
	for n in panel_body.get_children():
		if n==handbook.phone.inventory_view: continue
		panel_body.remove_child(n); n.queue_free()
	camera_feed=null
	camera_status=null; switchboard=null
	if is_instance_valid(vent_view): vent_view.queue_free(); vent_view=null
	if camera_view: camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func sharing_robot_feed() -> bool:
	return _five_day!=null and is_instance_valid(_five_day.lure.loss.transmission)

func close_panel(teardown: bool=false):
	if not teardown and sharing_robot_feed() and not failure: return
	camera_install.c=self; camera_install.cancel()
	if actions.mandatory() and active and not failure: return
	if not teardown and modal_key=="five_refuge_radio" and five_day.enabled() and public.five_day.event=="D5-05":
		# End voluntary time lapse on input, not on the next rendered frame.
		five_day.refuge_radio.pulse=0.
		request("five_refuge_radio","stop","")
	if modal_key in ["pause",Till.KEY,Arc.COUNTER,"five_ledger",State.Civic.Archive.MODAL,RollCall.KEY] or (modal_key=="item_intro" and panel_body.has_node("ResidentRegister")): clear_panel()
	if modal_key=="five_broadcast_record":
		# Hiding the panel alone leaves a playing decoder and a muted room.
		clear_panel()
	if modal_key=="five_broadcast_master":
		for video in panel_body.find_children("*","VideoStreamPlayer",true,false):
			video.stop(); video.get_parent().remove_child(video); video.queue_free()
	var was_open=panel.visible or handbook.phone.camera_app.live or not actions.talking.is_empty()
	var storage_key=modal_key if panel.visible and is_instance_valid(wardrobe.cabinets.rig(modal_key)) else ""
	var fridge_key=modal_key if panel.visible and Layout.base_key(modal_key)=="fridge" else ""
	spiderbot.leave()
	actions.finish()
	if was_open: game.sound.ui("close",&"inventory" if modal_key=="handbook" and handbook.page=="inventory" else &"")
	handbook.phone.closed(teardown)
	modal_key=""; panel.hide(); game.ui_block=game.campaign_loading.busy
	if not teardown and not storage_key.is_empty(): request("cabinet","storage_close",storage_key)
	if not teardown and not fridge_key.is_empty(): request("fridge","close",fridge_key)
	if was_open: game.pointer.resume_from_ui()
	handbook.phone.reset_layout(false)
	if camera_view: camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func open_panel(key: String):
	if actions.mandatory() and key!=actions.talking and not failure: return
	if panel.visible and modal_key!=key and (is_instance_valid(wardrobe.cabinets.rig(modal_key)) or Layout.base_key(modal_key)=="fridge"): close_panel()
	if key==Arc.COUNTER: return # Private quotes survive unrelated public revisions.
	if key==Till.KEY:
		if is_instance_valid(counter):counter.refresh()
		return
	if Till.branch(self,key):
		if not Till.hint(self,key).is_empty():
			var surface=Till.new()
			surface.open(self,key)
			counter=surface
		return
	if key=="monitor": handbook.open("terminal"); return
	if key=="handbook": handbook.open(handbook.page); return
	if key=="developer": developer_tools.open(); return
	if key=="item_intro": item_intro.build(); return
	if Layout.base_key(key)=="journal": item_intro.show_journal(); return
	if key=="evidence": handbook.open("evidence"); return
	if key not in ["field_choices","pause","failure","monitor","lift_control","five_group_replay","five_intrusion_replay","five_lower_stock","five_fixed_alarm","five_broadcast_record","five_broadcast_master","five_archive","five_refuge_radio","five_false_retry","five_evac_record","five_extra_pickup","five_extra_package","five_ledger",State.Civic.Archive.MODAL,RollCall.KEY] and not five_day.medical_care.supports_panel(key) and Layout.base_key(key) not in ["bath_storage","fridge"] and not is_instance_valid(wardrobe.cabinets.rig(key)):
		if actions.conversation(key): actions.begin(key)
		else: actions.collect(key,true)
		return
	actions.finish(key=="failure")
	services.notifications.clear_toast()
	if key=="failure":
		dialogue_audio.interrupt_presentation(); dialogue_audio.pending.clear()
		actions.textbox.hide(); actions.transcript_until=0
	handbook.phone.reset_layout()
	if not panel.visible or modal_key!=key: game.sound.ui("error" if key=="failure" else "open")
	modal_key=key; clear_panel(); panel.show(); game.ui_block=true; game.pointer.suspend()
	field_panel.begin(self,key)
	if key=="field_choices": return
	build_content(key)
	field_panel.finish(self)

func build_content(key: String):
	if key==RollCall.KEY:
		RollCall.new().install(self); return
	if key==State.Civic.Archive.MODAL:
		preload("res://scripts/campaign/registry_loupe.gd").new().install(self); return
	var previous=content_station; content_station=key
	if five_day.panel(Layout.base_key(key)): content_station=previous; return
	if is_instance_valid(wardrobe.cabinets.rig(key)):
		wardrobe.cabinets.panel(key); content_station=previous; return
	_build_content(Layout.base_key(key))
	content_station=previous

func _build_content(key: String):
	if home_lighting.operable(key):
		option(home_lighting.hint(key).trim_prefix("[ E ] "),"home_light","toggle",key); return
	if key.begins_with("compound_"):
		var gate=key.trim_suffix("_right")
		if five_day.camp.owns_gate(gate): return
		var opening=float(compound_gates.state(gate).target)>.5
		option("合上折叠门" if opening else "打开折叠门","compound_gate","",key); return
	if key.begins_with("charger_"):
		option("拿回手机" if phone_power.state().get("source","")==key else "放上手机充电","phone_dock",key,key); return
	if key=="pause": load("res://scripts/settings_ui.gd").campaign(self); return
	if key=="fridge": Domestic.panel(self,key); return
	if key=="bath_storage":
		if not actions.gathering: load("res://scripts/campaign/emergency_storage.gd").panel(self,content_station)
		return
	if key.begins_with("water_") and Layout.active(self):
		var tap=actions.Water.offer(self,key)
		if not actions.gathering:
			var gauge=actions.Water.new()
			gauge.bind(tap,false)
			panel_body.add_child(gauge)
		if tap.fill:
			# In the slot list Fill stays second even at full hydration. Input
			# and the rendered plate both check the live per-player offer.
			if tap.drink or actions.gathering: option("饮用","water_source","drink",key)
			option("装瓶带走","water_source","fill",key)
		return
	if Layout.active(self) and civic_view.panel(self,key): return
	if key=="spider_dock":
		option("配对 / 部署机器狗","spider","dock",key); option("上传检修报告 / 领取报酬","spider","report",key); return
	if key=="spiderbot":
		option("连接手机遥控","spider","connect",key); option("收进背包","spider","pack",key); option("更换备用电池","spider","battery",key); return
	if key=="pet_keeper":
		option("聊聊寄养服务","pet","intro",key)
		# The five-day story blocks the old neighbour job chain at the host.
		if not five_day.enabled(): option("问问小黑的照护委托","job_visit","feeding",key)
		if not State.Companions.on_duty(public) or not State.Companions.mine(public,game.multiplayer.get_unique_id()).is_empty(): return
		for species in State.Companions.KINDS:
			var caption="接回"+State.Companions.NAMES[species]
			if species=="shepherd": caption+=" · 德国牧羊犬"
			caption+=" · ¥%s"%State.Companions.PRICES[species]
			if species=="dog" and not five_day.enabled(): caption+="（照护委托可免费领养）"
			option(caption,"pet","buy:"+species,key)
		return
	if key.begins_with("pet_") and State.Companions.valid_key(key.trim_prefix("pet_")):
		var pet_id=key.trim_prefix("pet_")
		var pet=public.get("companions",{}).get(pet_id,{})
		var peer=game.multiplayer.get_unique_id()
		var nickname=State.Companions.label(pet_id,pet,peer)
		if pet.is_empty():
			option("认识"+nickname,"pet_profile",pet_id,key)
			return
		option("抚摸"+nickname,"pet","pet:"+pet_id,key)
		if pet.get("owner_peer",peer)==peer:
			option("跟随我","pet","follow:"+pet_id,key)
			option("原地等待","pet","stay:"+pet_id,key)
		if not State.Companions.fed_today(pet,public.day):
			option("喂食 · 食物 ×1","pet","feed:"+pet_id,key)
		return
	if key.begins_with("job_"):
		var parsed=State.Jobs.parse_target(key)
		if not parsed.is_empty():
			var text=State.Jobs.verb(parsed[0],parsed[1])
			if key=="job_laundry_2" and float(State.Jobs.state(public,"laundry").get("ready_at",0))>float(public.total_time): text="清洗中 / 查看剩余时间"
			option(text,"job_work",key,key)
		return
	if key=="lift_control": elevator.options(); return
	if key.begins_with("lift_call_"):
		var level=key.trim_prefix("lift_call_")
		if elevator.callable_floor(int(level)): option("呼叫电梯","lift",level,key)
		return
	if key!="failure": heading(TITLES.get(public.stage,"本层须知"))
	var stage=str(public.stage); var day=int(public.day); var daily="d%s_"%day
	match key:
		"journal", "evidence":
			paragraph("线索按日期与来源保存。请把来访者的说法与其他记录对照。")
			for fact in public.evidence.values(): paragraph("第 %s 天 · %s\n%s"%[fact.day,fact.source,fact.text])
		"pantry":
			# The portable station has its own socket and a later low-cell
			# action. The old one-off UPS cannot be installed on the stove.
			if not State.FiveDay.active(public):
				paragraph(inventory_text())
				option("备用供电 · 电池 ×1","ups")
		"bath_storage":
			if not actions.gathering: load("res://scripts/campaign/emergency_storage.gd").panel(self,content_station)
		"register", "medical": pass # Ordinary E performs personal work at the physical desks.
		"meal":
			if stage=="morning":
				if not public.evidence.has("morning_list"):
					option("第十三份留着。我在碗底画个圈。","morning","list")
					option("这份撤掉吧。餐票给我。","morning","withdraw")
		"sleep": pass # Door E and each assigned bed own the safe rest sequence.
		"morning_log":
			if stage=="morning": option("查看陈医生本轮独立门禁记录","morning","log")
		"alarm":
			if stage=="morning" and not public.has("safe07_dispatch") and public.evidence.has("morning_list") and public.evidence.has("morning_log"):
				option("碗底有圈。倒回八点二十。" if public.evidence.has("morning_bowl") else "票已经退了。放一遍原片。","morning","alarm")
		"monitor": build_monitor()
		"failure": preload("res://scripts/campaign/checkpoint_view.gd").show_in(self)
		_:
			if key.begins_with("neighbor_"):
				var index=int(key.trim_prefix("neighbor_"))
				heading(State.RESIDENTS[index][0]); paragraph(State.RESIDENTS[index][1])
				option("聊聊近况","talk",str(index))
				for job_key in State.Jobs.ORDER:
					if State.Jobs.JOBS[job_key].person==index: option(State.Jobs.JOBS[job_key].title+" / 询问进展","job_visit",job_key,key)
			if key.begins_with("camera_") and not five_day.enabled():
				var cam=key.trim_prefix("camera_")
				paragraph("门口看清核验位置，电梯预警来人，客厅保留破门后的室内记录。安装座位置与视野固定，可现场拆回。")
				option("拆回摄像头" if public.cameras.has(cam) else "安装摄像头","remove" if public.cameras.has(cam) else "install",cam)
				if public.cameras.has(cam): option("现场更换电池 · 电池 ×1","camera_battery",cam)
	Domestic.panel(self,key)
	if is_instance_valid(household_view): household_view.panel(key)
	if key not in ["pause","failure"]: option("收起 · 继续现场行动","close")

func item_name(key: String) -> String:
	return load("res://scripts/campaign/item_catalog.gd").title(key)

func inventory_text() -> String:
	var parts=[]
	for k in public.supplies: parts.append(item_name(k)+" ×"+str(public.supplies[k]))
	return "共用物资："+" · ".join(parts)+"\n本人生命 %s / 门框固定 %s / 保管箱 B-07"%[roundi(game.local_player.health),public.reinforcement]

func reset_map_pins():
	map_pins.clear(); pin_times.clear()
	if _handbook!=null: _handbook.reset_map_tracking()

func forget_map_peer(id: int):
	# The last guest can leave without another baseline being sent.
	map_pins.erase(str(id)); map_pins.erase(id)
	pin_times.erase(id)

func allow_map_placement(id: int) -> bool:
	var now=Time.get_ticks_msec()
	if now-int(pin_times.get(id,-1000))<200: return false
	pin_times[id]=now
	return true

func request_map_pin(at: Vector2,remove: bool=false,pin_layer: int=0):
	if game.authority:
		var committed=place_map_pin(game.multiplayer.get_unique_id(),at,remove,pin_layer)
		if committed: handbook.map_route_mode="task" if remove else "pin"
		else: game.sound.ui("error")
		return committed
	# Reject an accidental double tap locally, before queuing a request.
	if not remove and not allow_map_placement(game.multiplayer.get_unique_id()):
		game.sound.ui("error")
		return false
	if remove: handbook.map_route_mode="task"
	else: handbook.pending_pins+=1
	_map_pin.rpc_id(1,at,remove,pin_layer)
	return null

@rpc("any_peer","call_remote","reliable")
func _map_pin(at: Vector2,remove: bool,pin_layer: int=0):
	if game.authority: place_map_pin(multiplayer.get_remote_sender_id(),at,remove,pin_layer)

func place_map_pin(id: int,at: Vector2,remove: bool=false,pin_layer: int=0) -> bool:
	if not game.authority or not active or game.phase!="playing" or not Layout.active(self) or not game.players.has(id): return false
	if remove:
		# A withdrawal needs no placement query. Allow immediate right-click
		# undo but never rebroadcast repeated removals of a missing pin.
		if not map_pins.has(str(id)) and not map_pins.has(id): return true
		map_pins.erase(str(id)); map_pins.erase(id)
	else:
		if not allow_map_placement(id):
			# Two clicks spaced on the client can arrive in one host poll.
			if id!=game.multiplayer.get_unique_id(): return reject_map_pin(id,"标点未更新：操作太快，请稍后重试。")
			return false
		var area=residential_space.bounds(self)
		if not at.is_finite() or not Rect2(area.position.x-2,area.position.z,area.size.x+4,area.size.z+2).has_point(at): return reject_map_pin(id,"标点未更新：位置超出地图范围。原标点已保留。")
		if pin_layer not in [0,1]: return reject_map_pin(id,"标点未更新：请选择地面或地下层。原标点已保留。")
		var landing=map_pin_landing(at,pin_layer)
		if not landing.is_finite(): return reject_map_pin(id,"标点未更新：所选楼层没有可站立的落脚点，或导航尚未就绪。请换个位置或稍后重试；原标点已保留。")
		# Even re-selecting an identical, parked pin must differ from a
		# periodic baseline. Keep the existing RPC and old 2D rows readable.
		var serial=int(map_pins.get(str(id),map_pins.get(id,{})).get("serial",0))+1
		map_pins.erase(id)
		map_pins[str(id)]={"x":landing.x,"y":landing.y,"z":landing.z,"layer":pin_layer,"name":str(game.roster.get(id,{}).get("name","队友")).left(24),"serial":serial}
	for peer in game.room_peers(): _map_pin_view.rpc_id(peer,map_pins)
	if not remove and pin_layer==0 and five_day.enabled(): five_day.record_map_pin(id,at)
	return true

func reject_map_pin(id: int,reason: String) -> bool:
	# Only _map_pin_view accepts a pin. A rejection retires one click on
	# the same reliable channel, without changing anyone's published mark.
	send_message(id,reason,"map_pin_rejected")
	return false

func map_pin_landing(at: Vector2,pin_layer: int) -> Vector3:
	# The phone offers ground/underground, never an inferred upper storey.
	# Physics finds real surfaces; navigation and clearance decide which can stand.
	if pin_layer not in [0,1] or not is_instance_valid(map): return Vector3.INF
	var region=map.get_node_or_null("Navigation")
	if not region: return Vector3.INF
	var nav=region.neighborhood_map
	if not nav.is_valid() or NavigationServer3D.map_get_iteration_id(nav)==0: return Vector3.INF
	var area=residential_space.bounds(self)
	var allowed=Rect2(area.position.x-2,area.position.z,area.size.x+4,area.size.z+2)
	var top=1.5 if pin_layer==0 else -.5
	# BANK bounds the search only. It is never used as the accepted pin height.
	var bottom=-.5 if pin_layer==0 else minf(area.position.y,five_day.underground.well.BANK-2.0)
	var cursor=top
	var space=game.get_world_3d().direct_space_state
	for _attempt in 12:
		if cursor<=bottom: break
		var ray=PhysicsRayQueryParameters3D.create(map.to_global(Vector3(at.x,cursor,at.y)),map.to_global(Vector3(at.x,bottom,at.y)),9)
		var hit=space.intersect_ray(ray)
		if hit.is_empty(): break
		var support=map.to_local(hit.position)
		cursor=support.y-.05
		if hit.normal.y<=.65: continue
		var point=NavigationServer3D.map_get_closest_point(nav,hit.position)
		if not point.is_finite(): continue
		var local=map.to_local(point)
		if local.y<bottom or local.y>=top or (local.y<-.5)!=(pin_layer==1): continue
		if not allowed.has_point(Vector2(local.x,local.z)): continue
		if absf(local.y-support.y)>.65 or Vector2(local.x-at.x,local.z-at.y).length()>1.25: continue
		# Ownership repeats a district-wide nearest query; reject cheap layer,
		# domain and snap mismatches first, then retain independent stand tests.
		if not NavigationServer3D.map_get_closest_point_owner(nav,point).is_valid(): continue
		if not residential_space.supported(self,point) or not space.intersect_shape(residential_space.query(point),1).is_empty(): continue
		return local
	return Vector3.INF

@rpc("authority","call_remote","reliable")
func _map_pin_view(pins: Dictionary):
	if not active: return
	var id=game.multiplayer.get_unique_id()
	var previous=map_pins.get(str(id),map_pins.get(id,{}))
	map_pins=pins.duplicate(true)
	handbook.map_pin_update(previous,map_pins.get(str(id),map_pins.get(id,{})))

func request(action: String,value: String="",station: String=""):
	if action=="five_reserve" and (value.begins_with("take:") or value.begins_with("gear_take:")):
		set_meta("physical_pickup",value); close_panel(); return
	if action=="five_archive" and value=="open" and five_day.enabled(): five_day.underground.open_archive(); return
	if action=="five_broadcast" and five_day.enabled() and five_day.tv.local_action(value,station): return
	if action=="five_refuge_radio_page" and five_day.enabled():
		if value=="full": five_day.tv.open_record()
		elif value in five_day.refuge_radio.LENGTH: five_day.refuge_radio.open(value)
		return
	if action=="leave" and not game.authority: game.return_menu(); return
	if action=="close":
		if game.practice: paused=false
		close_panel(); return
	if game.authority: perform(game.multiplayer.get_unique_id(),action,value,station)
	elif active and arrival_epoch==session_clock_epoch and is_instance_valid(game.local_player):
		var p=game.local_player
		_request.rpc_id(1,action,value,station,arrival_epoch,p.trail_revision,Vector2(p.yaw,p.pitch),p.crouching)
	else: _request.rpc_id(1,action,value,station)

@rpc("any_peer","call_remote","reliable")
func _request(action: String,value: String,station: String,epoch: int=-1,revision: int=0,look: Vector2=Vector2.ZERO,crouch: bool=false):
	if not game.authority: return
	var id=multiplayer.get_remote_sender_id()
	if not game.players.has(id): return
	if action=="advert_seen":
		# Private contact does not submit a new pose or open a transaction.
		if epoch==session_clock_epoch and ready_peers.has(id): Adverts.remember(self,id,value)
		return
	if action=="five_breach" and (epoch!=session_clock_epoch or not ready_peers.has(id)): return
	if active and _five_day!=null and five_day.refuge.breach.blocks(action): return
	if active and EastSignal.blocks(model.data.get("five_day",{}),action,value): return
	if action=="five_return":
		if active and epoch==session_clock_epoch and ready_peers.has(id): five_day.air.choose(five_day,id,value)
		return
	if game.players[id].restrained() and action not in ["retry","save","menu","pause_vote","leave"]: return
	# A phone request from the street must not arrive as a facility move.
	if action=="unstuck" and (epoch>=0)!=active: return
	if action=="paper_pen" and epoch<0: return
	# A social cue must never rewrite the avatar's pose or enter a wallet transaction.
	if action=="team_slap":
		if epoch==session_clock_epoch: slap.receive(self,id,value,station,revision,look)
		return
	if action=="shoulder_ride":
		if epoch==session_clock_epoch: shoulders.receive(self,id,value,station,revision,look)
		return
	if active and game.players[id].perch.active() and action not in ["retry","save","menu","pause_vote","leave"]: return
	if active and slap.stunned(self,id) and action not in ["save","menu","pause_vote","leave"]: return
	# E can beat the next motion datagram, especially on a quick turn.
	# Use the aim at the press, but always raycast from the last validated
	# body. The client cannot supply a hit, an owner or a pickup position.
	if (action in ["five_letter","five_cast","five_seventh","fleet",Arc.ACTION,RollCall.ACTION] or action.begins_with("night_") or action.begins_with("ride_")) and epoch<0: return
	if active and game.players[id].rail_phase!="" and action not in ["retry","save","menu","pause_vote","leave"] and epoch<0: return
	if epoch>=0:
		var p=game.players[id]
		if epoch!=session_clock_epoch or not ready_peers.has(id) or not look.is_finite(): return
		if action!="five_breach" and active and not paused and not failure and p.rail_phase=="" and not p.restrained() and not p.downed and not p.hidden and not p.traversing and not p.lift_riding and not life_view.sleeping and furniture.session(id).is_empty():
			if revision!=p.trail_revision: return
			p.yaw=look.x; p.target_yaw=p.yaw; p.pitch=clampf(look.y,-1.4,1.4); p.crouching=crouch
	perform(id,action,value,station)

func permitted(action: String,value: String,station: String) -> bool:
	if action=="reinforce": return Layout.base_key(station)=="home_door" and value.is_empty() and State.can_reinforce_frame(model.data,Layout.house_for_key(station))
	station=Layout.base_key(station)
	if action=="home_light": return value=="toggle" and home_lighting.operable(station)
	if action=="taste_fruit": return station in Fruit.TARGETS and value.is_empty()
	if action=="water_source": return station.begins_with("water_") and value in ["drink","fill"]
	if action.begins_with("civic_"): return State.Civic.permitted(action,value,station)
	if action=="cache": return station=="bath_storage" and load("res://scripts/campaign/emergency_storage.gd").permitted(value)
	if action=="pet": return companions.Rules.permitted(value,station)
	if action.begins_with("job_"): return State.Jobs.permitted(action,value,station)
	if action in ["fridge","radio","block_power"]: return Domestic.permitted(action,value,station)
	if action.begins_with("home_"): return Household.STATIONS.get(action,"!") == station
	if station=="alarm" and model.data.has("safe07_dispatch"): return false
	var choices={"register":["intake:register"],"medical":["intake:medical"],"meal":["intake:meal","morning:list","morning:withdraw"],"sleep":["sleep:","wake:"],"morning_log":["morning:log"],"alarm":["morning:alarm"]}
	if station=="shop": return action=="buy" and value in Till.Rules.Catalog.SHOP_ITEMS
	if station.begins_with("neighbor_"): return action=="talk" and value==station.trim_prefix("neighbor_")
	if station.begins_with("camera_"): return action in ["install","remove","camera_battery"] and value==station.trim_prefix("camera_")
	return (action+":"+value) in choices.get(station,[])

func nutrition_feedback(id: int,item: String,station: String="",mode: String="drink"):
	nutrition_cooldowns[id]=float(model.data.total_time)+1.9
	_nutrition_effect(id,item,station,mode)
	for peer in game.room_peers(): _nutrition_effect.rpc_id(peer,id,item,station,mode)

@rpc("authority","call_remote","reliable")
func _nutrition_effect(id: int,item: String,station: String,mode: String):
	if not active: return
	if not game.authority and id==game.multiplayer.get_unique_id():
		nutrition_cooldowns[id]=float(public.total_time)+1.9
	# The server has spent a real item. Leave the bag for the hand animation
	# only on this player, never on a refused request or a different page.
	if station.is_empty() and id==game.multiplayer.get_unique_id() and modal_key=="handbook" and handbook.page=="inventory" and panel.visible:
		close_panel()
	nutrition_view.play(self,id,item,station,mode)

func perform(id: int,action: String,value: String,station: String):
	if active and _five_day!=null and five_day.refuge.breach.blocks(action): return
	if active and EastSignal.blocks(model.data.get("five_day",{}),action,value): return
	if active and _five_day!=null and game.players.has(id) and model.data.get("five_day",{}).get("event","")=="E-02":
		var journey=five_day.evacuation.journey
		if action in ["night_rescue","night_step","night_seen"]:
			journey.request(id,action,value,station)
			return
		if journey.blocked(game.players[id],action): return
	if active and game.players.has(id) and game.players[id].perch.active() and action not in ["retry","save","menu","pause_vote","leave"]: return
	if action=="five_return":
		if active: five_day.air.choose(five_day,id,value)
		return
	if game.players.has(id) and game.players[id].restrained() and action not in ["retry","save","menu","pause_vote","leave"]: return
	if action=="unstuck":
		preload("res://scripts/campaign/walking_recovery.gd").request(self,id)
		return
	if fence_vault.sessions.has(id) and action not in ["retry","save","menu","pause_vote"]: return
	if action==Arc.ACTION:
		preload("res://scripts/campaign/arc_sales.gd").request(self,id,value,station)
		return
	if rides.riders.has(id) and action not in ["ride_park","ride_take","retry","save","menu","pause_vote","leave"]:
		if not rides.phone_request(id,action,value,station): return
	if action=="fleet":
		if enabled: preload("res://scripts/campaign/fleet_logistics.gd").request(self,id,value,station)
		return
	if action=="drone":
		if enabled: aircraft.transact(id,value,station)
		return
	if action in ["ride_order","ride_mount","ride_park","ride_fuel","ride_find","ride_paint","ride_take"]:
		rides.transact(id,action,value,station)
		return
	if action=="five_exchange":
		if _five_day!=null and active and enabled and game.authority: five_day.transact(id,action,value,station)
		return
	if action=="paper_pen":
		if active and enabled and game.authority: signatures.sample(self,id,value,station)
		return
	# Up to eight live lenses send short pulses together. An observation
	# cannot transfer an item or spend money; use the same world guards
	# without taking two inventory snapshots for every optical sample.
	if action=="five_view" and model.data.get("five_day",{}).get("event","") in ["D4-02","D4-03","D4-04"]:
		if active and enabled and game.authority and game.players.has(id) and State.FiveDay.active(model.data):
			five_day.transact(id,action,value,station)
		return
	# Heartbeats only steer a live hold. Do not rebuild the entire wallet,
	# roster and receipt history ten times a second. Vitals settles once.
	if action in ["revive_hold","offer_echo","answer_echo","release_life","recall"]:
		if not game.authority or not game.players.has(id) or game.phase!="playing": return
		if action=="release_life": vitals.line.give_up(vitals,id,value=="1")
		elif action=="recall": vitals.line.tune(vitals,id,int(value),station)
		elif action=="answer_echo": vitals.answer(id,int(value),int(station))
		else: vitals.request(id,int(value),action=="offer_echo",int(station))
		return
	# Decode before the ordinary aim, station and wallet checks. Direct
	# legacy interactions still send the unqualified job key.
	if action=="civic_visit" and ":" in value:
		var job_key=value.get_slice(":",0)
		if not State.Civic.JOBS.has(job_key): return
		if value!=State.Civic.visit_request(model.data,job_key):
			send_message(id,"委托进度变了，请重新选择。","activity")
			return
		value=job_key
	# A refused retry has no inventory effects. A successful boot binds the
	# restored ledger, not the one from the failed attempt.
	if action!="retry": load("res://scripts/campaign/physical_items.gd").reconcile(self,id)
	var physical=load("res://scripts/campaign/physical_items.gd")
	if game.authority and active and game.players.has(id):
		var reason=physical.legacy_guard(self,id,action,value,station)
		if not reason.is_empty(): send_message(id,reason,"activity"); return
	# Bind an item receipt to the fresh speech committed by this exact handoff.
	# The existing addressed receipt RPC carries the serial, not another line.
	var handoff={}
	if game.authority and active and action=="five_act":
		match [value,station]:
			["D4-02/pickup","parcel_desk"]: handoff={"station":station,"voice_source":"node","source_key":"parcel_courier"}
			["D2-03/power","fuel_counter"]: handoff={"station":"five_fuel_counter","voice_source":"actor","source_key":"fuel_staff"}
	var offer_linen=action=="five_act" and value=="D3-01/donate" and active and model.data.get("five_day",{}).get("event","")=="D3-01" and not model.data.five_day.done.has("donate")
	var handoff_before=int(model.data.get("dialogue_serial",0)) if not handoff.is_empty() else -1
	var physical_before={"flags":model.data.get("flags",{}).duplicate(true),"neighbor_jobs":model.data.get("neighbor_jobs",{}).duplicate(true)}
	var catalog=load("res://scripts/campaign/item_catalog.gd")
	var held=catalog.contents(model.data,id) if game.authority and active else {}
	var baseline=model.data.get("evidence",{}).has("resident_0")
	var personal=game.authority and enabled and game.players.has(id) and member_tokens.has(id) and action not in ["retry","save","menu","pause_vote"]
	if personal: model.begin_wallet(str(member_tokens[id]))
	_perform_action(id,action,value,station)
	# The boot reconciles the restored bags. Replaying a before/after
	# transfer here could give a teammate's saved radio or key to the host.
	if action=="retry": return
	if game.authority and active: physical.legacy_effect(self,id,physical_before)
	load("res://scripts/campaign/physical_items.gd").reconcile(self,id)
	if personal:
		model.end_wallet(); public=model.public_view(); social.publish()
	if not game.authority or not active or action in ["retry","menu","save","cache","fridge","cabinet"]: return
	if action in ["ground_take","ground_drop","ground_bag"]: return
	if offer_linen and model.data.five_day.done.has("donate") and int(physical.owned(model.data,id).get("cloth",0))>0:
		equip_owned_item(id,"cloth")
	var entries=[]; var after=catalog.contents(model.data,id)
	for key in after:
		if int(after[key])>int(held.get(key,0)):
			if key=="rattle":
				introduce_items(id,[{"key":key,"flow":"make","count":1}])
				continue
			# The counter hands the coat directly to the operator. Pack the
			# ticket with it; do not make them hunt in the bag one step later.
			if key=="dirty_sheet" and action=="five_act" and value=="D2-02/ticket":
				equip_owned_item(id,key)
			if key=="portable_power" and action=="five_act" and value=="D2-03/power":
				equip_owned_item(id,key)
			# A conserved box changing hands on the ground isn't a new item.
			# Keep the original counter introduction; don't freeze movement
			# with that modal again while carrying it out of 101.
			if value=="pickup" and ((key=="parcel" and action=="five_cargo") or (key=="contaminated_parcel" and action=="five_night_cargo")):
				equip_owned_item(id,key)
				send_message(id,"已接手包裹" if key=="parcel" else "已接手污染包","activity"); continue
			var entry={"key":key,"count":int(after[key])-int(held.get(key,0)),"cargo":model.data.get("cargo",{}).get("item","")}
			# Picking the case off the moving guide stows it. Leave the player's
			# hands free for the lift, not a second take-or-stow question.
			if action in ["buy","civic_buy"]:entry["stowed"]=true
			if action in ["physical_reserve","five_reserve"] and value.get_slice(":",0) in ["take","gear_take"]:
				entry["reserve"]=true
			entries.append(entry)
	if not baseline and model.data.get("evidence",{}).has("resident_0"): entries.append({"key":"journal","count":1})
	if entries.is_empty(): return
	if handoff_before>=0:
		var records=model.data.get("dialogue_log",[])
		for i in range(records.size()-1,-1,-1):
			var record=records[i]
			var serial=int(record.get("id",0))
			if serial<=handoff_before: break
			if int(record.get("actor",0))==id and record.get("station","")==handoff.station and record.get("voice_source","")==handoff.voice_source and record.get("source_key","")==handoff.source_key:
				for entry in entries: entry["caption_id"]=serial
				break
	introduce_items(id,entries)

func introduce_items(id: int,entries: Array):
	if id==game.multiplayer.get_unique_id(): _introduce_items(entries)
	elif not game.practice: _introduce_items.rpc_id(id,entries)

@rpc("authority","call_remote","reliable")
func _introduce_items(entries: Array):
	if not entries.is_empty() and entries[0].has("flow"):
		# A transfer changes possession, not discovery. It must never open
		# a modal or take the key the player is already holding.
		if game.phase!="playing" or not is_instance_valid(game.local_player): return
		if entries[0].has("ground_id"):
			game.local_player.arm_motion.contact.stock(game.local_player,entries[0])
		var layer=panel.get_parent() if enabled and is_instance_valid(panel) else game.hud.canvas
		if not is_instance_valid(stock_slip) or stock_slip.is_queued_for_deletion() or stock_slip.get_parent()!=layer:
			if is_instance_valid(stock_slip): stock_slip.queue_free()
			stock_slip=preload("res://scripts/stock_receipt.gd").new()
			layer.add_child(stock_slip)
		stock_slip.issue(self,entries)
		return
	item_intro.pending.append_array(entries)

func equip_owned_item(id: int,value: String,hand_only: bool=false):
	var p=game.players[id]
	if p.downed or p.hidden or nutrition_view.effects.has(id): return
	if value!="none" and not p.inventory.available(value,p): return
	p.monitor=false; p.stationary_monitor=false; p.inventory.bag_open=false
	if value!="phone": social.perform(id,"pose","")
	if p.inventory.equipped!=value:
		p.inventory.equipped=value; p.inventory.begin(p,"equip")
	remember_member(id,true,hand_only); sync_state()

func close_fridge(id: int,station: String):
	# Closing a previously authorized storage session is cleanup, not a new
	# interaction ray. An open door or a displaced player must not prevent Esc.
	if not game.authority or not fridge_users.get(station,[]).has(id): return
	fridge_users[station].erase(id)
	if not fridge_users[station].is_empty(): return
	fridge_users.erase(station)
	Domestic.flags(model.data,Layout.house_for_key(station)).fridge_open=false
	model.data.revision=int(model.data.get("revision",0))+1
	public=model.public_view(); model.save_game(); sync_state()

func release_fridges(id: int):
	for station in fridge_users.keys(): close_fridge(id,station)

# Local host only, never a guest request. In co-op Esc opens the sheet
# but the ballot must have stopped the world before anyone can rewind.
func retry_night_watch() -> String:
	if not game.authority or not enabled or not active or not paused or failure or modal_key!="pause" or not panel.visible:
		return "现场未暂停，不能重试。"
	var shift=preload("res://scripts/campaign/camera_watch_shift.gd")
	var fault=shift.night_fault(model.data)
	if fault.is_empty() or not shift.usable_entry(model.data,fault): return "当前没有能解除故障的检查点。"
	if not _restore_checkpoint(): return model.error
	return ""

func _restore_checkpoint() -> bool:
	var well_retry=model.data.get("five_day",{}).get("event","") in ["D3-04","D5-03","D5-05","D5-06"] or model.data.get("five_day",{}).get("failure","")=="breach"
	if not model.restore_checkpoint(): return false
	if well_retry: ready_peers.clear()
	vitals.recover_downed_on_retry()
	preload("res://scripts/campaign/physical_items.gd").reclaim_story_items(self)
	# Ordinary retries keep the existing player nodes. Rewind their hands
	# with the stored items, never the parcel dropped in the failed run.
	# Well checkpoints restore full member records via attach_member below.
	if not well_retry:
		for peer in game.players:
			var inv=game.players[peer].inventory
			var saved=model.data.get("members",{}).get(member_tokens.get(peer,""),{})
			var bag=saved.get("personal_inventory")
			if bag==null:
				bag=inv.snapshot()
				bag.equipped="none"
			inv.restore(bag,float(game.state.get("elapsed",0)))
	# Bind charge and dock state to the restored profiles before the first
	# monitor shortcut. A hold from the discarded attempt cannot observe.
	if is_instance_valid(phone_power):
		phone_power.modes.clear()
		phone_power.mode=""
		for peer in game.players: phone_power.ensure(peer)
	_boot(model.public_view())
	if Layout.night_locked(model.data): five_day.preparation.sleep.return_to_beds()
	if five_day.enabled() and five_day.evacuation.Release.wait_checkpoint(model.data):
		five_day.evacuation.Release.regroup(five_day.evacuation)
	_send_boot()
	if well_retry:
		attach_member(1,game.reconnect_token)
		for peer in game.connection_tokens:
			if game.players.has(peer): attach_member(int(peer),game.connection_tokens[peer])
	return true

func _perform_action(id: int,action: String,value: String,station: String):
	if enabled and game.authority and game.players.has(id) and (action in ["phone_buy","cart_checkout","delivery_send"] or (action=="five_phone" and station in ["phone","phone_shop"]) or (action=="five_delivery" and value.get_slice(":",0) in ["add","checkout","express","dispatch","cancel","callback"])):
		phone_power.ensure(id)
		var custody=phone_power.custody_hint(id)
		if not custody.is_empty(): send_message(id,custody); return
		var voice=(action=="five_phone" and station=="phone") or (action=="five_delivery" and value.get_slice(":",0)=="callback")
		var connected=phone_power.voice_online(id) if voice else phone_power.online(id)
		if not connected: send_message(id,"当前无法拨通。请检查手机电量并关闭飞行模式。" if voice else "手机离线。请连接已修好的 Wi-Fi，或使用已购买的蜂窝时长包。"); return
	if State.FiveDay.active(model.data) and enabled and active and game.authority:
		if int(model.data.day)>=5 and action in ["phone_buy","cart_checkout"]: send_message(id,"街面围困，社区配送与商店采购已停止。请利用屋内储备。"); return
		if action=="remove" and value=="entry": send_message(id,"门前机位正在承担来访留证，先保留摄像头和机内电池。"); return
		if action=="remove" and value in five_day.preparation.surveillance.SITES: send_message(id,"此机位用于整夜警戒，请保留已安装的设备。"); return
		if action.begins_with("five_"):
			five_day.transact(id,action,value,station); return
		if action=="home_drop": five_day.drop_cargo(id); five_day.commit(); return
		# The five-day shop and collection points use five_delivery. Never
		# charge a stale team cart whose courier cannot run in this campaign.
		if action in ["phone_buy","cart_remove","cart_checkout"]:
			send_message(id,"请重新打开手机商城，核对当前购物车。"); return
		if action in ["judge","rest","home_parcel","home_delivery","home_manifest","observe","job_visit","job_work","delivery_send","delivery_claim"]:
			send_message(id,"请先完成当前目标。"); return
	if action=="compound_gate" and enabled and active: compound_gates.request(id,station); return
	if action=="phone_dock": phone_power.perform(id,"dock",station); return
	if action=="fridge" and value=="close":
		close_fridge(id,station); return
	# Esc can follow a pause vote or incapacitation. Release only this
	# resident's existing drawer, never an archive, new open or transfer.
	if action=="cabinet" and value=="storage_close" and wardrobe.cabinets.storage_users.get(id)==station:
		if enabled and active and game.authority and game.players.has(id):
			wardrobe.cabinets.transact(id,value,station)
		return
	if enabled and game.authority and game.players.has(id):
		if game.players[id].downed and action not in ["save","menu","pause_vote","retry"]: return
		if game.players[id].revive_target!=0 and action not in ["save","menu","pause_vote","retry"]: return
	if enabled and active and game.authority and game.players.has(id) and action=="spider": spiderbot.transact(id,value,station); return
	if enabled and game.authority and game.phase=="playing" and game.players.has(id):
		if action=="character": character_panel.c=self; character_panel.apply(id,value); return
		if action=="upgrade": purchase_upgrade(id,value); return
		if action=="melee": survival.melee(game.players[id]); return
	if not enabled or not active or not game.players.has(id): return
	if action in ["save","menu"]:
		if id!=1: send_message(id,"战役由房主保存；离开后请联系原房主继续。"); return
		remember_members(false)
		var saved=model.save_game()
		# While the host has pause open the archive owns this cue. A notice
		# behind the menu should not turn into stale text on unpausing.
		var report="战役已保存。" if saved else model.error
		if modal_key=="pause" and panel.visible:
			if saved: game.sound.ui_notice(report)
			else: game.sound.ui("error")
		else: send_message(id,report)
		if not saved: return
		if action=="menu": game.return_menu()
		return
	if action=="pause_vote": Rest.act(self,id,value); return
	if action=="retry":
		if not failure or id!=1 or not game.authority: return
		if not _restore_checkpoint(): preload("res://scripts/campaign/checkpoint_view.gd").refused(self,model.error)
		return
	if failure or (paused and not game.practice): return
	if life_view.sleeping: return
	safe07.c=self
	if action==RollCall.ACTION: RollCall.strike(safe07,id,value,station); return
	if safe07.handles(action): safe07.perform(id,action,value,station); return
	if action=="dialogue_begin":
		if not targets.has(station) or not actions.conversation(station) or not Reach.accessible(game.players[id],targets[station]): return
		var stamp=str(id)+":"+station; var now=Time.get_ticks_msec()
		if now-int(dialogue_times.get(stamp,-10000))<2500: return
		dialogue_times[stamp]=now
		var base=Layout.base_key(station); var greeting=State.Voice.greeting(base,model.data)
		if greeting.is_empty(): return
		var speaker=State.Voice.speaker(base)
		if speaker.is_empty(): speaker=str(targets[station].get_meta("title","社区居民"))
		model.record_dialogue(speaker,greeting,id,station)
		model.data.revision=int(model.data.get("revision",0))+1; public=model.public_view(); sync_state(); return
	if action=="install_angle": camera_install.c=self; camera_install.perform(id,value,station); return
	if action=="fence_vault": fence_vault.request(id); return
	if action=="furniture": furniture.c=self; furniture.transact(id,value,station); return
	if action=="lift": elevator.request(id,value,station); return
	if action=="cabinet": wardrobe.cabinets.transact(id,value,station); return
	if action=="wardrobe":
		if Layout.base_key(station)=="wardrobe": wardrobe.transact(id,value,station)
		return
	if wardrobe.hidden(game.players[id]): send_message(id,"请先离开衣柜。"); return
	if game.players[id].lift_riding: send_message(id,"请等电梯停稳后操作。"); return
	if action in ["delivery_send","delivery_claim"]:
		if model.data.stage!="home": return
		var house=Layout.assignment(self,id).house
		var response=""
		if action=="delivery_send": response=Delivery.dispatch(model,house)
		else:
			var entry=targets.get(Layout.scoped(house,"home_door"))
			if not is_instance_valid(entry) or not Reach.accessible(game.players[id],entry): return
			response=Delivery.claim(model,house)
		model.data.revision=int(model.data.get("revision",0))+1; public=model.public_view(); model.save_game(); sync_state(); send_message(id,response); return
	if action in ["phone_buy","cart_remove","cart_checkout"]:
		if model.data.stage!="home" or model.data.day>5: send_message(id,"社区配送已停止。"); return
		var response=Delivery.checkout(model,value) if action=="cart_checkout" else Delivery.remove(model,value) if action=="cart_remove" else Delivery.order(model,value,Layout.assignment(self,id).house)
		model.data.revision=int(model.data.get("revision",0))+1; public=model.public_view(); model.save_game(); sync_state(); send_message(id,response); return
	if action in ["ground_take","ground_drop","ground_bag"]:
		game.ground.transact(game.players[id],action,value); return
	if action=="physical_give":
		load("res://scripts/campaign/physical_items.gd").transfer(self,id,int(station),value); return
	if action=="physical_reserve" and five_day.enabled():
		five_day.preparation.reserve.request(id,value); return
	if action=="physical_clinic_load" and five_day.enabled():
		var physical=load("res://scripts/campaign/physical_items.gd")
		var f=model.data.five_day; var job=five_day.Rules.find_task(model.data,"trolley")
		if f.event!="D3-02" or job.is_empty() or not five_day.Rules.available(model.data,job) or f.world.clinic.get("crate_loaded",false): return
		if not physical.held(self,id,"clinic_crate") or not physical.aimed(game.players.get(id),five_day.station_target("hospital_trolley")): send_message(id,"先从背包拿出密封医疗箱，对准用品车按 E。"); return
		physical.bag(model.data,member_tokens[id]).clinic_crate=0; f.world.clinic.crate_loaded=true
		game.players[id].inventory.equipped="none"; five_day.commit(); send_message(id,"已把密封医疗箱放上用品车。按住 E 握把推车。"); return
	if action=="equip_item":
		if station=="phone_return":
			var holder=game.players[id]
			if holder.inventory.equipped!="phone" or holder.captured or holder.traversing or holder.revive_target!=0 or not holder.inventory.available(value,holder): return
		equip_owned_item(id,value,true); return
	if action=="field_ration":
		var offer=preload("res://scripts/campaign/field_ration.gd")
		if paused or value.is_empty() or not offer.free_hands(self,game.players[id],model.data) or value!=offer.choose(model.data,id,game.players.size()): return
		action="use_item"
	if action=="use_item":
		var user=game.players[id]
		if user.inventory.amount(value,user)<1: return
		if Household.carrying(model.data,id): send_message(id,"先放下手中的物资，再使用物品。"); return
		if float(model.data.total_time)<float(nutrition_cooldowns.get(id,0)):
			send_message(id,"等手里的动作做完再用。","activity")
			return
		var stock=int(model.data.supplies.get(value,0))
		var before=SupplyGain.readings(model.data,user,value)
		var response: String
		var kind=""
		if Nutrition.FOODS.has(value): response=Nutrition.consume(model,id,value)
		elif campaign_inventory.Catalog.DEFINITIONS.get(value,{}).has("heal"): response=vitals.heal(user,value)
		else: response=campaign_inventory.use_item(model,value)
		if int(model.data.supplies.get(value,0))<stock:
			if value=="water" and State.FiveDay.active(model.data):
				preload("res://scripts/campaign/rattle_bottle.gd").save_empty(model.data,id)
			preload("res://scripts/campaign/physical_items.gd").reconcile(self,id)
			nutrition_feedback(id,value)
			var gain=SupplyGain.change(before,SupplyGain.readings(model.data,user,value))
			if not gain.is_empty():
				response=gain
				kind=SupplyGain.PREFIX+value
		model.data.revision=int(model.data.get("revision",0))+1
		public=model.public_view(); model.save_game(); sync_state()
		send_message(id,response,kind)
		return
	if action=="home_drop":
		var p=game.players[id]; var pos=p.position-ORIGIN
		var delivery=targets.get("door_302")
		var at_door=is_instance_valid(delivery) and absf(p.global_position.y-(delivery.global_position.y-1.0))<1.0 and Reach.accessible(p,delivery,1.8)
		var drop_action="home_delivery" if at_door and model.data.cargo.get("item","")=="parcel" else "home_drop"
		var response=model.act(drop_action,value,{"id":id,"position":[pos.x,pos.y,pos.z]})
		model.data.revision=int(model.data.get("revision",0))+1
		public=model.public_view(); household_view.update(); model.save_game(); sync_state(); send_message(id,response); return
	if not permitted(action,value,station) or not targets.has(station): return
	if action in ["civic_work","home_pickup","home_parcel","home_water"] and float(model.data.total_time)<float(nutrition_cooldowns.get(id,0)): return
	if Layout.active(self) and station=="HouseB:visitor" and (action=="judge" or action=="observe" and value=="door"):
		send_message(id,"今日来访登记在 A 栋，请到实际来访门前核验。"); return
	var p=game.players[id]; var target=targets[station]
	if (station.begins_with("neighbor_") or station.begins_with("job_") or station.begins_with("pet_") or station=="parcel_desk") and (not target.is_visible_in_tree() or target.collision_layer==0): send_message(id,"作业点状态已更新，请按当前提示继续。" if station.begins_with("job_") else "这里暂时无人接待。"); return
	var sale=action in ["buy","civic_buy"]
	var ticket=Till.PREFIX+station+":"+value+":" if sale else ""
	if not Reach.accessible(p,target):
		# Use the same eye and surface as the prompt, not the distance from the feet.
		var eye: Vector3=p.global_position+Reach.EYE_OFFSET
		var far:=eye.distance_to(Reach.nearest(target,eye))>Reach.limit_for(station)
		send_message(id,"请到现场操作，距离太远。" if far else "中间有遮挡，请走到设备前。",ticket)
		return
	if action=="civic_ticket":
		if not Till.Rules.available(model.data,station) or State.Civic.Ticket.seen(model.data,station):return
		if p.downed or p.captured or p.traversing or not target.is_visible_in_tree() or target.collision_layer==0:return
	if action=="civic_info" and not Till.Rules.available(model.data,station):return
	if sale:
		var reason=Till.Rules.refusal(model.data,station,value,int(model.data.funds)*100,game.players.size()==1)
		if not target.is_visible_in_tree() or target.collision_layer==0: reason="柜台已关闭"
		if p.downed or p.captured or p.traversing:reason="目前无法购买"
		if not reason.is_empty():
			send_message(id,reason,ticket)
			return
	if action=="home_light":
		var refusal=home_lighting.toggle(model,station)
		if not refusal.is_empty():
			send_message(id,refusal,"unavailable")
			return
		model.data.revision=int(model.data.get("revision",0))+1; public=model.public_view()
		home_lighting.tick(); model.save_game(); sync_state()
		game.sound.spatial("switch",target.global_position,-23)
		return
	if action=="taste_fruit":
		if target.is_visible_in_tree() and target.collision_layer==4: Fruit.take(self,p,station)
		return
	if action=="water_source":
		if float(model.data.total_time)<float(nutrition_cooldowns.get(id,0)): return
		if Household.carrying(model.data,id): send_message(id,"先放下手中的物资，再取水。"); return
		var before=Nutrition.source(model.data,station).remaining
		var readings=SupplyGain.readings(model.data,p,"water")
		var response=Nutrition.draw(model,id,station,value)
		if Nutrition.source(model.data,station).remaining>=before:
			send_message(id,response); return
		# The bottle belongs to this resident in the very first disk write,
		# including when a guest filled it. The pickup strip shows +1.
		if value=="fill": preload("res://scripts/campaign/physical_items.gd").reconcile(self,id)
		nutrition_feedback(id,"water",station,value)
		model.data.revision=int(model.data.get("revision",0))+1
		public=model.public_view(); model.save_game(); sync_state()
		if value=="drink":
			var gain=SupplyGain.change(readings,SupplyGain.readings(model.data,p,"water"))
			send_message(id,gain,SupplyGain.PREFIX+"dispenser")
		return
	if action=="cache" and Layout.active(self):
		var house=Layout.house_node(self,Layout.house_for_key(station))
		var upstairs: AABB=house.get_meta("upper_bathroom_bounds",AABB())
		if not upstairs.has_point(house.to_local(p.global_position)):
			send_message(id,"请进入对应房屋的卫生间，再把物资放进储备柜。"); return
	var stock_before=int(model.data.supplies.get(value,0)) if sale else 0
	var legacy_health=float(model.data.health)
	var before=str(model.data.stage)
	var morning_record: String=State.SAFE07_MORNING_RECORDS.get(value,"") if before=="morning" and action=="morning" else ""
	var new_morning_record=not morning_record.is_empty() and not model.has_fact(morning_record)
	if action=="job_visit" and station in door_keys(): game.sound.spatial("door",target.global_position,-25)
	var local_pos=p.position-ORIGIN
	var old_day=int(model.data.day)
	var response=model.act(action,value,{"id":id,"station":station,"token":member_tokens.get(id,""),"position":[local_pos.x,local_pos.y,local_pos.z],"house":Layout.house_for_key(station),"layout_revision":Layout.REVISION if Layout.active(self) else "","job_room_valid":Layout.active(self) and Layout.job_space(self,station,game.players[id].global_position)})
	if action=="civic_work" and value==State.Civic.Archive.DESK and p.inventory.equipped==State.Civic.Archive.FILE and State.Civic.Archive.state(model.data).get("step",0)==2:
		p.inventory.equipped="none"
		p.inventory.begin(p,"interact")
		remember_member(id,false)
	if sale or (action in ["fridge","cache"] and value.get_slice(":",0)=="take"):
		# The first save precedes sync_state: record who bought or withdrew the item.
		load("res://scripts/campaign/physical_items.gd").reconcile(self,id)
	if sale and int(model.data.supplies.get(value,0))==stock_before+1:
		ticket+="ok"
		response=Till.Rules.Catalog.title(value)+"  ×1"
	if action=="radio" and value=="pickup" and five_day.enabled() and Domestic.radio_location(model.data)=="packed":
		response="收好收音机了。储备箱在一楼卫生间的洗衣机旁。"
	if float(model.data.health)!=legacy_health:
		var change=float(model.data.health)-legacy_health
		if change<0: vitals.damage(p,-change)
		else: p.health=minf(p.max_health(),p.health+change); vitals.remember(p)
	model.data["revision"]=int(model.data.get("revision",0))+1
	public=model.public_view()
	# A close-up can commit between physics ticks. Hide the taken ticket
	# and serving before the camera cuts back to the counter.
	if new_morning_record and safe07.enabled(): safe07.visuals(0.)
	if response=="FAIL": failure=true
	if action=="fridge" and value=="open" and Domestic.flags(public,Layout.house_for_key(station)).get("fridge_open",false):
		if not fridge_users.has(station): fridge_users[station]=[]
		if id not in fridge_users[station]: fridge_users[station].append(id)
	update_stage()
	if is_instance_valid(household_view): household_view.update()
	civic_view.update(self)
	if action.begins_with("civic_"): model.save_game()
	if before!=public.stage or action=="morning" or action.begins_with("home_") or action.begins_with("job_") or action in ["buy","pet","install","remove","intake","fridge","radio","block_power","cache"]: model.save_game()
	sync_state()
	if action=="morning" and value=="alarm" and public.has("safe07_dispatch"):
		# The line cuts out. Put the listener back on their own feet; the
		# handset, car indicators and the actual motor carry the reply.
		if actions.talking=="alarm": actions.finish(true)
		if modal_key=="alarm": close_panel()
		return
	if failure: open_panel("failure")
	elif public.stage=="facility":
		# The response remains in the phone transcript. The landing now
		# presents the handoff for the whole party, not just the caller.
		enter_facility()
		return
	elif modal_key!="":
		if before!=public.stage or action=="rest": close_panel()
		elif modal_key not in ["field_choices","pause"] and (modal_key!="handbook" or handbook.page!="inventory"): open_panel(modal_key)
	if action=="civic_ticket":return
	var notice_source=SAFE07_RECORD_NOTICE+morning_record if new_morning_record and response==State.SAFE07_TRANSCRIBED and model.has_fact(morning_record) else ""
	send_message(id,response if response!="FAIL" else "内门被打开了。可以从核验前恢复。",ticket if sale else notice_source)

func _facility_threat_script() -> Script: return load("res://scripts/facility_threat_view.gd")

func _present_facility_threat(text: String,kind: String) -> bool:
	if kind not in ["facility_gazer","facility_listener","facility_isolated"]: return false
	if not game.guidance.campaign_facility(): return true
	var player=game.local_player
	if is_instance_valid(player) and not player.downed and not player.captured:
		game.sound.ui_notice(text)
		_facility_threat_script().show_from(self,kind)
	return true

func send_message(id: int,text: String,kind: String=""):
	# Peer 0 means the whole party. A call_remote broadcast never loops
	# back to the host, and in solo play there is no network call at all.
	var local_id=game.multiplayer.get_unique_id()
	if id==0 or id==local_id: _notice(text,kind)
	if id!=local_id and not game.practice: _notice.rpc_id(id,text,kind)

@rpc("authority","call_remote","reliable")
func _notice(text: String,kind: String=""):
	if _present_facility_threat(text,kind): return
	if five_day.receive_hold_feedback(text,kind): return
	if not active: game.hud.notify(text,5)
	elif kind=="unavailable": message(text,2.5,"activity")
	else: message(text,7,kind)

var handling_input=false
var input_aim_cache={}

# Only an offline projection can cut its own clock. A host is still a
# member of a shared screening, even if nobody else has connected yet.
func solo_screening() -> bool:
	return game.authority and game.practice and game.players.size()==1 and game.multiplayer.multiplayer_peer is OfflineMultiplayerPeer

# Before the mouse / pad adapters can open bags, operate the counter
# again, or treat the turn as an inspection. Never swallow pause or F1.
func diner_input(event: InputEvent) -> bool:
	if _five_day==null or failure or paused or game.campaign_loading.busy: return false
	if not EastSignal.running(public.get("five_day",{})): return false
	if panel.visible and modal_key=="pause": return false
	if five_day.pizza.cinema.input(event): return true
	if event.is_action_pressed("pause") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START):
		five_day.pizza.cinema.finish(self)
		paused=game.practice
		open_panel("pause")
	elif event.is_action_pressed("fullscreen"):
		game.display_settings.toggle(game.get_window())
		game.save_settings()
	elif event is InputEventKey and event.pressed and event.physical_keycode==KEY_F1:
		game.pointer.release()
	return true

func input(event: InputEvent) -> bool:
	if sharing_robot_feed(): return true
	if active and is_instance_valid(campaign_inventory.belt) and campaign_inventory.belt.input_during_turn(campaign_inventory,event): return true
	if (event is InputEventKey or event is InputEventMouseButton) and not event.is_echo():
		var hold_code=FieldInput.code(event)
		if _five_day!=null and not five_day.local_hold.is_empty() and hold_code==five_day.hold_key(five_day.hold_event,five_day.local_hold):
			if event.pressed or not five_day.holding_task(): five_day.cancel_local_hold()
		if hold_code==KEY_F2 and event.pressed and active and game.auto_watch and not game.ui_block and game.pointer.gameplay() and not event.is_command_or_control_pressed() and not event.alt_pressed:
			field_calm.glance()
			return true
	# The action chain may ask for the same target in many handlers. Each new
	# input event starts fresh; authority never reuses the displayed HUD query.
	var previous=handling_input; var previous_cache=input_aim_cache
	handling_input=true; input_aim_cache={}
	var consumed=dispatch_input(event)
	if game.ui_block: cancel_stock_selection()
	if game.ui_block and _five_day!=null and not five_day.local_hold.is_empty(): five_day.cancel_local_hold()
	if consumed and event.is_action_pressed("jump") and is_instance_valid(game.local_player):
		game.local_player.consume_jump()
	handling_input=previous; input_aim_cache=previous_cache
	return consumed

func cancel_stock_selection():
	if has_meta("physical_pickup"): remove_meta("physical_pickup")
	if _five_day!=null and _five_day.preparation.reserve.packing.active():
		_five_day.preparation.reserve.packing.cancel(self)

func dispatch_input(event: InputEvent) -> bool:
	if not active: return false
	if modal_key=="handbook" and panel.visible and handbook.page=="drone" and event is InputEventKey:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if aircraft.screen.key_event(event,code): return true
		if code in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: return true
	# A settings tab owns the keyboard as well as the pointer. B, J and
	# Tab must not replace the panel underneath a still-paused world.
	if modal_key=="pause" and panel.visible and not failure:
		if not game.pointer.focused: return false
		if event.is_action_pressed("pause"): request("close"); return true
		if event.is_action_pressed("fullscreen"):
			game.display_settings.toggle(game.get_window()); game.save_settings(); return true
		return load("res://scripts/watch_break.gd").shortcut(panel_body,event)
	if _five_day!=null and five_day.refuge.breach.input(event): return true
	if not game.ui_block and _five_day!=null and five_day.alley.locked(public,game.multiplayer.get_unique_id()):
		if event is InputEventKey and event.pressed and not event.is_action_pressed("pause") and not event.is_action_pressed("fullscreen"): return true
	if not rides.vehicles.is_empty() and rides.input(event): return true
	if not game.ui_block and is_instance_valid(game.local_player) and fence_vault.sessions.has(game.local_player.peer_id) and fence_vault.input(event,game.local_player): return true
	if _five_day!=null and is_instance_valid(five_day.clinic.extension_view): return five_day.clinic.extension_view.key_input(event)
	if _five_day!=null and is_instance_valid(five_day.exchange.view): return five_day.exchange.view.key_input(event)
	if dialogue_audio.replay.input(event): return true
	if panel.visible and game.pointer.focused:
		if actions.CabinetPolicy.storage(modal_key) or Layout.base_key(modal_key)=="fridge":
			if event.is_action_pressed("pause"): close_panel(); return true
			if event.is_action("interact"): return true
		if modal_key==RollCall.KEY:
			var book=panel_body.get_node_or_null("OperatorRoll")
			if book and book.key_input(event): return true
		if modal_key=="five_ledger" and five_day.carbon.key_input(event): return true
		if modal_key==State.Civic.Archive.MODAL:
			var bench=panel_body.get_node_or_null("PhotoBench")
			if bench and bench.key_input(event): return true
		if modal_key=="handbook" and event is InputEventKey:
			var editor=get_viewport().gui_get_focus_owner() as LineEdit
			if editor and panel.is_ancestor_of(editor) and handbook.phone.needs_phone(handbook.page):
				# The input method owns its pending conversion. Otherwise a
				# plain Tab (including LB) still puts the phone away.
				if editor.has_ime_text(): return false
				if event.is_action_pressed("terminal",false,true): close_panel(); return true
		if campaign_inventory.bag_input(event): return true
		if modal_key=="handbook" and event.is_action_pressed("pause") and handbook.phone.back_in_page(): return true
		if modal_key=="handbook" and five_day.enabled():
			if handbook.page=="gate_monitor" and five_day.evacuation.observation.key_input(event): return true
			if five_day.phone.call_key(self,event): return true
		if modal_key=="item_intro":
			var register=panel_body.get_node_or_null("ResidentRegister")
			if register and register.key_input(event): return true
		if modal_key=="lift_control" and elevator.key_input(event): return true
		if modal_key==Till.KEY and is_instance_valid(counter) and counter.key_input(event):return true
		if field_panel.input(self,event): return true
		if modal_key=="five_broadcast_master" and is_instance_valid(five_day.tv.transport) and five_day.tv.transport.key_input(event): return true
		if modal_key=="five_broadcast_record" and is_instance_valid(five_day.tv.tuner) and five_day.tv.tuner.key_input(event): return true
		if modal_key=="five_intrusion_replay" and is_instance_valid(five_day.intrusion.replay_deck) and five_day.intrusion.replay_deck.key_input(event): return true
		if modal_key=="five_group_replay" and is_instance_valid(five_day.group_visit.replay_deck) and five_day.group_visit.replay_deck.key_input(event): return true
		if modal_key in ["five_refuge_radio","five_evac_record"] and is_instance_valid(five_day.refuge_radio.deck) and five_day.refuge_radio.deck.key_input(event): return true
	if has_meta("physical_pickup") and not game.ui_block and event.is_action_pressed("pause"):
		remove_meta("physical_pickup"); return true
	if (modal_key=="five_lower_stock" or five_day.preparation.reserve.packing.active()) and five_day.preparation.reserve.packing.input(five_day.preparation.reserve,event): return true
	# A seated camera must not operate the door behind the mat. The same
	# input owner handles support, the night shift and rising from either.
	var bedside=five_day.medical_care.rest
	if not game.ui_block and game.pointer.gameplay() and (five_day.pizza.seated(game.multiplayer.get_unique_id()) or bedside.holding()):
		if bedside.holding():
			if bedside.input(event) or event is InputEventMouseButton: return true
		if event is InputEventKey and event.pressed:
			var seated_key=event.physical_keycode if event.physical_keycode else event.keycode
			if not bedside.holding() and seated_key in [KEY_SPACE,KEY_ESCAPE]:
				if not event.echo: request("five_meal_cancel","")
				return true
			if seated_key==KEY_F:
				if not event.echo and five_day.pizza.can_raise(game.multiplayer.get_unique_id()): request("five_meal_toast","")
				return true
			if seated_key in [KEY_E,KEY_Q,KEY_G,KEY_C,KEY_V,KEY_B,KEY_TAB,KEY_R,KEY_J,KEY_T,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6]: return true
	# A seated gaze can cross the archive or a delivery. It cannot
	# operate them. Give Esc/Space to the seat before any of those handlers.
	if event is InputEventKey and is_instance_valid(game.local_player) and not furniture.session(game.local_player.peer_id).is_empty():
		if furniture.input(event): return true
	# The trapped hand owns its keys before any doors, bags or tool slots
	# behind the camera. Pause, full screen and chat remain available.
	if event is InputEventKey and not game.ui_block and game.pointer.gameplay() and preload("res://scripts/campaign/five_day_hatch_escape.gd").trapped(public.get("five_day",{}),game.multiplayer.get_unique_id()):
		if five_day.hatch_struggle.escape.input(event): return true
	if slap.input(self,event): return true
	if game.ground.input(event): return true
	if is_instance_valid(item_intro.grip) and item_intro.grip.input(self,event): return true
	if load("res://scripts/campaign/physical_items.gd").input(self,event): return true
	# Hiding owns cabinet input before story hotspots can operate a door or UI.
	if is_instance_valid(game.local_player) and wardrobe.hidden(game.local_player) and game.pointer.gameplay() and event is InputEventKey and event.pressed and not event.echo:
		var hide_code=event.physical_keycode if event.physical_keycode else event.keycode
		if hide_code==KEY_ESCAPE and not game.ui_block:
			request("wardrobe","leave","wardrobe"); return true
		if hide_code in [KEY_E,KEY_Q,KEY_C,KEY_V]: return true
	if not game.ui_block and actions.talking.is_empty() and game.pointer.gameplay() and event is InputEventKey and event.pressed and not event.echo:
		var cabinet_code=event.physical_keycode if event.physical_keycode else event.keycode
		if cabinet_code in [KEY_E,KEY_C,KEY_V]:
			var aimed_cabinet=wardrobe.cabinets.rig(aim())
			if is_instance_valid(aimed_cabinet) and aimed_cabinet.can_hide:
				if cabinet_code==KEY_E and not actions.CabinetPolicy.storage(aimed_cabinet.key): request("cabinet","hide",aimed_cabinet.key); return true
				if cabinet_code in [KEY_C,KEY_V]: return true
	if services.notifications.input(event): return true
	if furniture.input(event): return true
	# A recapture, turn or marker click must never double as a world command.
	if FieldInput.pressed(event)==MOUSE_BUTTON_LEFT and not game.ui_block and actions.talking.is_empty():
		if game.pointer.input(event): return true
		if not game.pointer.gameplay() or game.pointer.blocked() or paused or failure: return false
		var player=game.local_player
		if not is_instance_valid(player) or player.hidden or player.downed or player.captured: return true
		if not furniture.session(player.peer_id).is_empty() or five_day.pizza.seated(player.peer_id) or five_day.medical_care.rest.holding(): return true
		if player.shoulder.turn(player): return true
		if is_instance_valid(handbook.markers) and handbook.markers.inspect(): return true
	if Till.browse(self,event):return true
	if five_day.input(event): return true
	if life_view.sleeping and not event.is_action_pressed("fullscreen"): return true
	if get_viewport().gui_get_focus_owner() is LineEdit and not event.is_action_pressed("pause"): return false
	camera_install.c=self
	if camera_install.input(event): return true
	if not actions.talking.is_empty() and actions.mandatory(): return actions.input(event)
	if spiderbot.input(event): return true
	if is_instance_valid(switchboard) and switchboard.input(event): return true
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_F10 and not failure:
		if modal_key=="handbook" and handbook.page=="debug": close_panel()
		else: developer_tools.open()
		return true
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_B and not failure:
		if modal_key=="handbook" and handbook.page=="inventory": close_panel()
		else: handbook.open("inventory")
		return true
	if not failure and (game.pointer.gameplay() or (modal_key=="handbook" and panel.visible)) and campaign_inventory.input(event): return true
	if is_instance_valid(game.local_player) and (game.local_player.downed or vitals.target(game.local_player)!=null) and event.is_action("interact"): return true
	if not failure and game.pointer.focused and (game.pointer.gameplay() or not actions.talking.is_empty()) and actions.input(event): return true
	if failure:
		if not panel.visible or modal_key!="failure": open_panel("failure")
		elif panel.get_parent().has_node("LostDeparture") and panel.get_parent().get_node("LostDeparture").playing: return true
		elif game.authority and event.is_action_pressed("pause") and preload("res://scripts/campaign/checkpoint_view.gd").can_leave(self):
			game.return_menu()
			return true
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R and panel.get_parent().has_node("LostDeparture"):
			panel.get_parent().get_node("LostDeparture").play()
		elif game.authority and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			request("retry")
		return event is InputEventKey
	if game.pointer.input(event): return true
	if not game.pointer.focused: return false
	if event.is_action_pressed("fullscreen"):
		game.display_settings.toggle(game.get_window()); game.save_settings(); return true
	if event.is_action_pressed("pause"):
		if panel.visible and modal_key!="failure": paused=false if game.practice else paused; close_panel()
		elif not failure: paused=game.practice; open_panel("pause")
		return true
	if event.is_action_pressed("rules"): handbook.open("evidence"); return true
	if event.is_action_pressed("terminal"):
		if modal_key=="handbook": close_panel()
		elif phone_power.away_from_dock(): handbook.open("pocket")
		else: handbook.open()
		return true
	if FieldInput.pressed(event)==MOUSE_BUTTON_LEFT and game.pointer.gameplay() and not game.ui_block:
		if not is_instance_valid(wardrobe.cabinets.rig(aim())) and actions.offer_peephole(aim()):
			if five_day.enabled(): actions.begin(peephole_key())
			else: open_panel(peephole_key())
		return true
	if event.is_action_pressed("interact") and game.pointer.gameplay() and not game.ui_block:
		if game.local_player.traversing: return true
		var key=aim()
		if key.begins_with("access_"):
			access.c=self
			if game.authority: access.request(1,key)
			else: _access_request.rpc_id(1,key)
		elif key in door_keys(): request_door(key)
		elif key!="": actions.collect(key,true)
		return true
	# Only a spare click, after cursor recapture, dialogue and field props.
	if event is InputEventMouseButton and is_instance_valid(game.local_player):
		var player=game.local_player
		if event.pressed and event.has_meta(&"field_pad") and event.button_index==MOUSE_BUTTON_MIDDLE and player.shoulder.turn(player): return true
		return player.study.press(player,event)
	return false

func door_keys() -> Array:
	return door_nodes.keys()

@rpc("any_peer","call_remote","reliable")
func _access_request(key: String):
	access.c=self; access.request(multiplayer.get_remote_sender_id(),key)

@rpc("authority","call_remote","reliable")
func _access_begin(id: int,key: String,token: int):
	access.c=self; access.begin(id,key,token)

@rpc("any_peer","call_remote","reliable")
func _access_input(token: int,axis: float,yaw: float,pitch: float):
	access.c=self; access.set_input(multiplayer.get_remote_sender_id(),token,axis,yaw,pitch)

func door_pivot(key: String) -> Node3D:
	var node=door_nodes.get(key)
	return node as Node3D if is_instance_valid(node) else null

func looking_into_carrier(camera: Camera3D) -> bool:
	if not five_day.enabled() or public.five_day.event!="D3-01" or not public.five_day.done.has("donate"): return false
	var box=targets.five_linen_drop.global_position-camera.global_position
	return box.length_squared()<9. and (-camera.global_basis.z).dot(box.normalized())>.92

func near_peephole() -> bool:
	if map_kind!="home" or not is_instance_valid(game.local_player) or not targets.has("visitor"): return false
	var p=game.local_player; var local_pos=p.position-ORIGIN
	if looking_into_carrier(p.camera): return false
	if Layout.active(self): return not peephole_key().is_empty()
	return local_pos.z<6 and Reach.accessible(p,targets.visitor,2.3)
func peephole_key() -> String:
	if not Layout.active(self): return "visitor"
	var p=game.local_player
	for house in Layout.HOUSES:
		var key=Layout.scoped(house,"visitor")
		if Layout.contains_home(self,p.global_position,house) and targets.has(key) and Reach.accessible(p,targets[key],2.3): return key
	return ""

func build_peephole():
	if actions.gathering: return
	vent_view=SubViewport.new(); vent_view.size=Vector2i(560,300); vent_view.world_3d=game.get_world_3d(); add_child(vent_view)
	vent_view.use_occlusion_culling=get_viewport().use_occlusion_culling
	var cam=Camera3D.new(); cam.fov=110; cam.environment=environment; cam.cull_mask=5; vent_view.add_child(cam); cam.position=ORIGIN+Vector3(0,1.59,6.14); cam.look_at(ORIGIN+Vector3(.65,1.55,8))
	if Layout.active(self):
		cam.global_transform=preload("res://scripts/campaign/five_day_delivery_peek.gd").view_pose(self,Layout.house_for_key(content_station))
	var texture=TextureRect.new(); texture.custom_minimum_size=Vector2(820,270); texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; texture.texture=vent_view.get_texture(); panel_body.add_child(texture)
	var material=ShaderMaterial.new(); material.shader=load("res://shaders/peephole.gdshader"); texture.material=material
	paragraph("猫眼 · 门外实时光学视野 / 不消耗电力。关门仍可观察；左键查看，E 开关门，Esc 离开。")

func aim() -> String:
	if not handling_input or not is_instance_valid(game.local_player): return query_aim()
	var p=game.local_player; var pose=p.camera.global_transform
	var revision=int(public.get("revision",0))
	if input_aim_cache.has("key") and input_aim_cache.pose==pose and input_aim_cache.player_pose==p.global_transform and input_aim_cache.revision==revision:
		return input_aim_cache.key
	var key=query_aim()
	input_aim_cache={"key":key,"pose":pose,"player_pose":p.global_transform,"revision":revision}
	return key
func query_aim() -> String:
	aim_queries+=1
	if not is_instance_valid(game.local_player): return ""
	var p=game.local_player; var camera=p.camera
	if five_day.enabled():
		if five_day.invitation.offered(public.five_day) and five_day.invitation.viewing_tea(p): return ""
		if public.five_day.event=="D5-07" and five_day.medical_care.rest.holding():
			return "bath" if five_day.medical_care.rest.role(public.five_day,p.peer_id)=="support" else ""
		if public.five_day.event=="D5-07" and is_instance_valid(five_day.medical_care.patient) and five_day.medical_care.at_wrist(p): return "five_patient"
		if public.five_day.event=="D5-06" and five_day.hatch_struggle.planted(): return five_day.hatch_struggle.local_edge
		if public.five_day.event=="D2-03" and five_day.fuel.grip_target(p): return "five_fuel_cart"
		if public.five_day.event=="D3-04":
			var station=five_day.camp.grip_target(p)
			if not station.is_empty(): return station
		var grip=five_day.clinic.grip_target(p)
		if not grip.is_empty(): return grip
	var q=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_basis.z*Reach.RANGE,13); q.collide_with_areas=true; q.exclude=[p.get_rid()]
	var self_wrap=five_day.enabled() and public.five_day.event=="D5-07" and five_day.medical_care.looking_down(p)
	if self_wrap: q.exclude=[p.get_rid(),five_day.medical_care.patient.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(q)
	hit=preload("res://scripts/campaign/physical_items.gd").at_front_door(p,q,hit)
	if five_day.enabled() and not hit.is_empty() and hit.collider is Area3D and hit.collider.get_meta("campaign_target","")==five_day.repair_tool.CABINET:
		var rig=wardrobe.cabinets.rig(five_day.repair_tool.CABINET)
		if is_instance_valid(rig) and rig.reached_opening(1.):
			var inner_q=PhysicsRayQueryParameters3D.create(q.from,q.to,13); inner_q.collide_with_areas=true; inner_q.exclude=[p.get_rid(),hit.collider.get_rid()]
			var inner_hit=p.get_world_3d().direct_space_state.intersect_ray(inner_q)
			if not inner_hit.is_empty() and inner_hit.collider is Area3D and inner_hit.collider.get_meta("campaign_target","") in ["five_router","five_window_boards"]: hit=inner_hit
	# Chair groups can include the whole seating corner (even the ottoman).
	# Only ignore that interaction volume, never solid scenery or another seat.
	if not hit.is_empty() and hit.collider is Area3D and furniture.furniture.has(hit.collider.get_meta("campaign_target","")):
		var detail_q=PhysicsRayQueryParameters3D.create(q.from,q.to,13)
		detail_q.collide_with_areas=true; detail_q.exclude=[p.get_rid(),hit.collider.get_rid()]
		var detail=p.get_world_3d().direct_space_state.intersect_ray(detail_q)
		if not detail.is_empty() and detail.collider is Area3D:
			var prop=str(detail.collider.get_meta("campaign_target",""))
			if targets.get(prop)==detail.collider and not furniture.furniture.has(prop) and Layout.base_key(prop)!="visitor" and Reach.accessible(p,detail.collider):
				hit=detail
	# The open 101 frame has a fixed door interaction volume across its opening.
	# A directly aimed dropped parcel takes priority, with the original solid LOS.
	if five_day.enabled() and not hit.is_empty() and hit.collider is Area3D:
		var invitation=five_day.invitation; var f=public.five_day
		var frame=invitation.unit.get_node_or_null("DoorFrame/FrameInteraction_npc_302") if is_instance_valid(invitation.unit) else null
		var parcel=five_day.moving_parcel; var cargo=f.world.get("cargo",{})
		if hit.collider==frame and f.event=="D1-02" and f.branches.get("invitation","")=="enter" and f.done.has("enter") and invitation.door_open():
			if is_instance_valid(parcel) and parcel==targets.get("five_cargo") and int(cargo.get("holder",0))==0 and not cargo.get("stored",false):
				var precise_q=PhysicsRayQueryParameters3D.create(q.from,q.to,13); precise_q.collide_with_areas=true; precise_q.exclude=[p.get_rid(),frame.get_rid()]
				var precise_hit=p.get_world_3d().direct_space_state.intersect_ray(precise_q)
				if not precise_hit.is_empty() and precise_hit.collider==parcel and Reach.accessible(p,parcel,2.2): hit=precise_hit
	# Original bath/radio interaction volumes overlap the small story props.
	# The reserve area overlaps supplies at night and the case at departure.
	# Prefer a directly aimed, physically reachable prop behind those areas;
	# preserve both original interactions and every solid collision.
	if five_day.enabled():
		var broad=hit; var exclusions=q.exclude.duplicate()
		var stock_props=preload("res://scripts/campaign/physical_items.gd").RESERVE_PROPS.get(public.five_day.event,[])
		var inspect_stock=not stock_props.is_empty()
		var through_stock=false
		for pass_index in (3 if inspect_stock else 2):
			if broad.is_empty() or not broad.collider is Area3D: break
			var broad_key=str(broad.collider.get_meta("campaign_target",""))
			if broad_key not in ["bath","pipe"] and not (inspect_stock and broad_key=="five_lower_stock"): break
			if broad_key=="five_lower_stock": through_stock=true
			exclusions.append(broad.collider.get_rid()); q.exclude=exclusions
			broad=p.get_world_3d().direct_space_state.intersect_ray(q)
			if not broad.is_empty():
				var precise_key=str(broad.collider.get_meta("campaign_target",""))
				if inspect_stock and precise_key=="five_lower_stock" and broad.collider is Area3D:
					# Keep the original reserve interaction if no supply is hit.
					if targets.has(precise_key) and Reach.accessible(p,targets[precise_key]): hit=broad
					continue
				if through_stock and precise_key not in stock_props: continue
				if precise_key.begins_with("five_") and targets.has(precise_key) and Reach.accessible(p,targets[precise_key]): hit=broad; break
	if not hit.is_empty():
		var key=str(hit.collider.get_meta("campaign_target",hit.collider.get_meta("door_target","")))
		if State.FiveDay.refuge_door_locked(public,key) or five_day.preparation.boarding.sealed_window(public,key): return ""
		if Layout.base_key(key)!="visitor" and targets.has(key) and Reach.accessible(p,targets[key]): return key
	if five_day.enabled() and five_day.dispatch.pending==p.peer_id and five_day.counter_pickup.points_at_box(five_day,q.from,q.to if hit.is_empty() else hit.position) and Reach.accessible(p,targets.parcel_desk):
		return "parcel_desk"
	if five_day.enabled() and five_day.preparation.boarding.blocks_assist(hit,q.from,q.to):
		return "five_warm_print" if five_day.preparation.boarding.warm_print(hit) else ""
	# Looking down into the loaded tote must not offer to close the door
	# behind the player. Direct door hits still operate the real leaf.
	if looking_into_carrier(camera) and public.five_day.done.has("place"): return ""
	# The cry has no interaction volume. Don't offer a door pull from
	# behind the camera while turning towards the taxi.
	if five_day.enabled() and public.five_day.event=="D2-03" and public.five_day.done.has("cart") and not public.five_day.done.has("empty"):
		if five_day.fuel.passage.inside(p.position) or five_day.fuel.passage.sees_bay(self,p): return ""
	if self_wrap: return "five_patient"
	return assisted_aim(p,q.from,-camera.global_basis.z,hit,Reach.RANGE)

func assisted_aim(p,eye: Vector3,forward: Vector3,hit: Dictionary,reach: float,physical_only:=false) -> String:
	# A door can still be pulled shut from the side. At the bedside, keep
	# proximity for story rests, not a permanent rest prompt over the scenery.
	var best=""; var score:=INF
	var edge: Vector3=eye+forward*reach if hit.is_empty() else hit.position
	var broad_range:=reach+eye.distance_to(p.global_position+Reach.EYE_OFFSET)
	var candidates: Array=nearby_aim_keys(p.camera,broad_range) if presenting_aim and not handling_input and not physical_only else targets.keys()
	for key in candidates:
		var target: Node3D=targets[key]
		if not Focus.active(target): continue
		if not Reach.may_be_near(target,eye,broad_range): continue
		var base_key:=Layout.base_key(key)
		if base_key=="visitor": continue
		var at:=Reach.nearest(target,eye); var distance:=eye.distance_to(at)
		var alignment:=forward.dot((at-eye).normalized())
		var nearby:=false
		var side_pull:=false
		if door_nodes.has(key):
			# Direct hits have already won. Don't reach through a closer counter
			# or let a door three metres away win a 24 degree near miss.
			if distance>=1.9:
				if not hit.is_empty() and eye.distance_to(hit.position)+.16<distance: continue
			elif public.flags.get(key+"_open",false):
				# Pull a leaf from the side, or behind you *while escaping*.
				# A stationary player looking into a room isn't facing the exit.
				var away:=(eye-at).normalized()
				nearby=alignment>.15 or p.velocity.dot(away)>.66
				side_pull=nearby and alignment<=.91
		if base_key=="bed" and distance<2.0:
			nearby=(forward.y<-.2 and alignment>.5) or not State.FiveDay.tasks(public,"bed").is_empty()
		# A spent target on this crowded bench must not hand its prompt to
		# the next slot. These actions require a direct hit above.
		if key in Fruit.TARGETS or key.begins_with("five_fuel_line_") or key.begins_with("five_fuel_card_"): continue
		# The palm-sized charging pad used to capture the whole window at spawn.
		# Keep direct hits, but only assist a deliberate glance within pickup reach.
		if key.begins_with("charger_") and (distance>phone_power.PICKUP_RANGE or alignment<.993): continue
		# Don't pull E down to the switch or handset while reading the clock.
		# A direct hit on either has already won above.
		if key in ["home_light_living","phone"] and is_instance_valid(home_lighting.memory):
			if home_lighting.memory.points_at_clock(eye,edge): continue
		# Give the whole visible surface and its own attendant priority over
		# a nearer but off-axis station. Keep the broad cone out of the small
		# gaps around the telephone, screen, receiver and seat.
		var compact: bool=base_key in ["journal","phone","television","portable_radio","fridge","five_hall_set"] or key.begins_with("five_tv_") or key.begins_with("furniture_") or key.begins_with("water_")
		var pad:=Focus.margin(distance,compact)
		# Only assist a near miss on the bezel, not the lamp or empty wall.
		if base_key=="computer":
			compact=true; pad=.045
		# Measure a small switch from the edges of its plate. No attraction
		# across a wall corner, or from a broad story cone on a missed switch.
		if key.begins_with("home_light_"):
			compact=true; pad=.18
		if key in ["hospital_reception","hospital_billing","hospital_pharmacy","hospital_sampling","hospital_lab","five_medical_table","five_medical_phone","five_medical_nurse","five_visit_carbon","five_visit_relay"]:
			compact=true; pad=.16
		if door_nodes.has(key): pad=.24
		var cost:=Focus.surface(target,eye,edge,pad)
		if door_nodes.has(key) and distance>=1.9 and alignment<.996 and not is_finite(cost): continue
		var actor:=Focus.attendant(self,key,target)
		if actor: cost=minf(cost,Focus.person(p,actor,eye,edge))
		if not is_finite(cost) and (physical_only or compact or not (nearby or alignment>.91)): continue
		# Aimed items beat the optional shoulder pull. A direct ray to
		# the door or its moving peer is handled before the assist pass.
		var candidate_score:=distance+(broad_range if side_pull else -.4 if nearby else 0.)
		if is_finite(cost): candidate_score=cost-1.
		# The speakers sit a palm apart. Keep a direct hit, but don't let
		# the nearer cabinet steal a glance above the rack or at its twin.
		if key in ["pipe","five_wired_speaker"] and public.get("five_day",{}).get("event","")=="D5-05":
			var facing:=forward.dot(eye.direction_to(target.global_position))
			if facing<.996: continue
			candidate_score=(cost-1. if is_finite(cost) else distance)+(1.-facing)*22.
		# Only a contender needs the story locks and the final LOS test.
		if not candidate_score<score: continue
		if State.FiveDay.refuge_door_locked(public,key) or five_day.preparation.boarding.sealed_window(public,key): continue
		if base_key=="portable_radio" and Domestic.radio_location(public,Layout.house_for_key(key))!="living": continue
		if Reach.accessible(p,target,reach):
			best=key; score=candidate_score
	return best

func nearby_aim_keys(camera: Camera3D,range_limit: float) -> Array:
	# The physics broad phase already tracks live Area3D shapes, including the
	# moving secondary surfaces of doors. Keep the original exact scoring and
	# line-of-sight tests below, without scanning the entire district each draw.
	# Compare the requested value, not the shape's narrower real_t readback.
	if aim_near_radius!=range_limit:
		aim_near_shape.radius=range_limit
		aim_near_radius=range_limit
	aim_near_query.transform=Transform3D(Basis.IDENTITY,camera.global_position)
	var limit=maxi(128,targets.size()*4)
	var hits:=camera.get_world_3d().direct_space_state.intersect_shape(aim_near_query,limit)
	if hits.size()>=limit: return targets.keys() # Never lose a candidate through truncation.
	var found:={}
	for hit in hits:
		var key:=str(hit.collider.get_meta(&"campaign_target",""))
		if targets.has(key): found[key]=true
	if found.size()<2: return found.keys()
	# A single pass preserves tie order even after a live target is removed
	# and reinserted. Don't search all district keys on each sort comparison.
	var keys=[]
	for key in targets:
		if found.has(key): keys.append(str(key)) # Dot assignments can register a StringName.
	return keys

func presentation_aim() -> String:
	if not is_instance_valid(game.local_player): return ""
	var pose=game.local_player.camera.global_transform
	var frame=Engine.get_process_frames()
	if aim_frame!=frame or aim_pose!=pose:
		aim_frame=frame; aim_pose=pose
		presenting_aim=true; aim_key=aim(); presenting_aim=false
	return aim_key

func purchase_upgrade(id: int,offer: String):
	var p=game.players[id]
	if failure or paused or p.captured or p.hidden or p.death_until>game.state.elapsed or game.subway.frozen(): return
	var old=int(model.data.funds); var response=Progression.buy(model,offer)
	if old!=int(model.data.funds):
		model.data.revision=int(model.data.get("revision",0))+1; public=model.public_view()
		if active: model.save_game(); sync_state()
		else:
			if is_instance_valid(facility_story): facility_story.checkpoint()
			for peer in game.room_peers(): _progression_view.rpc_id(peer,public)
	send_message(id,response)

@rpc("authority","call_remote","reliable")
func _character_changed(id: int,display_name: String,outfit: int):
	if not game.players.has(id) or not game.roster.has(id): return
	var p=game.players[id]; p.name_tag=display_name; p.home_outfit=clampi(outfit,0,2); game.roster[id].name=display_name
	wardrobe.apply_outfit(p)
	if p.local: game.display_name=display_name; game.save_settings()

@rpc("authority","call_remote","reliable")
func _progression_view(view: Dictionary):
	if not enabled: return
	public=view; public_revision=int(view.get("revision",0))

@rpc("authority","call_remote","reliable")
func _survival_feedback(id: int,kind: String,hit: Dictionary):
	if enabled and game.phase=="playing" and (hit.is_empty() or int(hit.epoch)==session_clock_epoch and hit.residential==active):
		survival.feedback(id,kind,hit)

func request_door(key: String,source: String=""):
	# The five-day world and general controls both land here, before sending
	# the real request. Never echo a blocked tap on another player's client.
	if ExitGate.locked(public,key):
		icon_hints.rattle()
		if is_instance_valid(game.local_player): game.local_player.arm_motion.contact.door(game.local_player,door_pivot(key))
		preload("res://scripts/world_interaction_audio.gd").play(self,targets.get(key),"lock_cam")
		message(ExitGate.refusal(public,key),3.5,"activity")
		return
	var leaf=door_pivot(key)
	if is_instance_valid(leaf) and leaf.get_meta("door_obstructed",false):
		message("请让开门板滑动路径。" if leaf.get_meta("door_motion","")=="sliding" else "请让开门板下方。",2.5,"activity")
	if key=="home_door" and five_day.enabled() and five_day.latch_held(public,key):
		icon_hints.rattle()
		var pivot=door_pivot(key)
		var latch=pivot.get_node_or_null("Latch") if is_instance_valid(pivot) else null
		if is_instance_valid(latch) and latch.test_bolt():
			if is_instance_valid(game.local_player): game.local_player.arm_motion.contact.door(game.local_player,pivot)
			preload("res://scripts/world_interaction_audio.gd").play(self,latch,"lock_cam")
	if game.authority: door_action(1,key,false,source)
	else: _door_request.rpc_id(1,key,source)

@rpc("any_peer","call_remote","reliable")
func _door_request(key: String,source: String=""):
	if game.authority: door_action(multiplayer.get_remote_sender_id(),key,false,source)

func door_action(id: int,key: String,push: bool=false,source: String="",by_robot: bool=false):
	if _five_day!=null and not five_day.refuge.breach.live.is_empty(): return
	if slap.stunned(self,id): return
	if game.players.has(id) and game.players[id].restrained(): return
	if push: return # Doors only respond to deliberate interaction.
	if not active or paused or failure or not game.players.has(id) or not targets.has(key): return
	if key not in door_keys(): return
	var target=targets[key]
	if not source.is_empty() and source!=key:
		if not targets.has(source) or str(targets[source].get_meta("door_proxy",""))!=key: return
	var operator_position=game.players[id].global_position
	if by_robot:
		if not game.authority or not spiderbot.controls(id) or not spiderbot.window_transfer.is_empty(): return
		if spiderbot.door_target()!=key: return
		if five_day.enabled() and not five_day.visitor_gate(model.data,key).is_empty():
			send_message(id,"有人在门外，请亲自答复。"); return
		operator_position=spiderbot.actor.global_position
	elif not Reach.accessible(game.players[id],target):
		send_message(id,"请靠近门扇或对应锁扣操作。"); return
	if game.players[id].downed or game.players[id].revive_target!=0: return
	if safe07.enabled() and key in safe07.DOORS and public.stage=="safe_night" and public.get("sleep_scene",{}).has("safe07_points"):
		send_message(id,"寝室已经安顿好，今晚安心休息。"); return
	if State.FiveDay.active(model.data):
		# A tested home bolt already answered on key-down. A visitor
		# decision can instead turn the real leaf inside the interceptor.
		var tested=key=="home_door" and five_day.latch_held(public,key)
		if five_day.door_intercept(id,key):
			if not tested and not by_robot: touch_door(id,key)
			return
	if push and model.flag(key+"_open"): return
	if key.begins_with("npc_") and not neighbor_access(key,id):
		touch_door(id,key)
		if not push: send_message(id,"这是邻居的私人住所，需要该住户的委托与对应房门钥匙。")
		return
	if Layout.base_key(key)=="home_door" and model.data.stage!="home": return
	var pivot=door_pivot(key)
	if Layout.base_key(key)=="bath_window" and not spiderbot.window_transfer.is_empty():
		send_message(id,"机器狗正在通过窗户，请稍候。"); return
	var to_angle=0.0
	if not model.flag(key+"_open") and pivot:
		to_angle=float(pivot.get_meta("open_angle")) if pivot.get_meta("door_motion","") in ["overhead","shutter","sliding","bath_window"] else DoorSwing.opening_angle(pivot,targets[key],operator_position)
	model.data.flags[key+"_angle"]=to_angle
	model.data.flags[key+"_open"]=not model.flag(key+"_open")
	if by_robot: spiderbot.mark_action(id,"开门" if model.flag(key+"_open") else "关门")
	publish_door(key,0 if by_robot else id)

# A host-triggered shutter shares the manual door state and spatial cue.
# Operator zero omits the hand animation on every peer.
func publish_door(key: String,id: int=0):
	if model.flag(key+"_open") and State.FiveDay.active(model.data): five_day.Hunt.opened(five_day,key)
	public=model.public_view(); sync_state()
	# Only a committed action emits; state loading/animation never replays it.
	_door_cue(key,session_clock_epoch,id)
	if not game.practice:
		for peer in game.players:
			if peer!=1 and ready_peers.has(peer): _door_cue.rpc_id(peer,key,session_clock_epoch,id)
	safe07.c=self; safe07.door_changed(id,key)

# Silent operator-only contact. Story guards own the outcome and sound.
func touch_door(id: int,key: String):
	if game.players[id].local: _door_cue(key,session_clock_epoch,id,false,true)
	elif not game.practice and ready_peers.has(id): _door_cue.rpc_id(id,key,session_clock_epoch,id,false,true)

@rpc("authority","call_remote","reliable")
func _door_cue(key: String,epoch: int,operator: int=0,cabinet: bool=false,quiet: bool=false):
	if epoch!=session_clock_epoch or game.phase!="playing" or not active or paused or failure or receiving_boot: return
	if is_instance_valid(game.campaign_loading) and game.campaign_loading.busy: return
	var listener=game.local_player
	if not is_instance_valid(listener) or not listener.is_inside_tree(): return
	if cabinet:
		# Cabinets already emit spatial sound from their moving rig.
		var rig=wardrobe.cabinets.rig(key)
		if listener.peer_id==operator and is_instance_valid(rig): listener.arm_motion.contact.cabinet(listener,rig)
		return
	var target=targets.get(key)
	if typeof(target)!=TYPE_OBJECT or not is_instance_valid(target): return
	if not target is Node3D: return
	var pivot=door_pivot(key)
	if not is_instance_valid(target) or not target.is_inside_tree() or not is_instance_valid(pivot) or not pivot.is_inside_tree(): return
	if not is_instance_valid(map) or not map.is_ancestor_of(target) or not map.is_ancestor_of(pivot): return
	# The reliable committed snapshot precedes this cue. Even a distant
	# observer runs the same hinge; only the operator draws a hand.
	var swing=null
	if operator>0 and not quiet and map_kind=="home":
		swing=DoorSwing.engage(pivot,bool(public.flags.get(key+"_open",false)),epoch)
	if listener.global_position.distance_squared_to(target.global_position)>22.0*22.0: return
	if operator>0 and listener.peer_id==operator: listener.arm_motion.contact.door(listener,pivot,swing)
	if quiet or not is_instance_valid(game.sound): return
	if public.get("five_day",{}).get("event","")=="D3-06":
		if key=="garage_front": game.sound.spatial("slat_unroll",target.global_position,-17); return
		if key=="garden_door_left": game.sound.spatial("lock_slide",target.global_position,-16); return
	game.sound.spatial("door",target.global_position,-22)

func neighbor_access(key: String,id: int=0) -> bool:
	if five_day.enabled() and five_day.invitation.can_operate_door(key,id): return true
	if id>0 and model.data.has("physical_items") and load("res://scripts/campaign/physical_items.gd").owned(model.data,id).get(key+"_key",0)<=0: return false
	return bool(model.data.flags.get(key+"_invited",false)) and bool(model.data.flags.get(key+"_key",false))

func _apply_window_canopy_lighting():
	# The live neighbourhood takes ownership after static_scene_prepared.
	# Leave that shared bake (and neighbouring instances) untouched.
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var tree=map.get_node_or_null("Ground/GardenLandscape/PlantBatches/Canopy1_-1_-1") as MultiMeshInstance3D
	if tree==null or tree.multimesh==null or tree.multimesh.instance_count!=1: return
	if tree.has_meta("window_canopy_adjusted_leaf_side"): return
	var adjusted=_window_canopy_lighting_mesh(tree.multimesh.mesh as ArrayMesh)
	if adjusted==null: return
	var batch=tree.multimesh.duplicate() as MultiMesh
	batch.mesh=adjusted
	tree.multimesh=batch
	tree.set_meta("window_canopy_adjusted_leaf_side",true)

func _window_canopy_lighting_mesh(source: ArrayMesh) -> ArrayMesh:
	if source==null or source.get_surface_count()!=1 or source.surface_get_array_len(0)!=64 or source.surface_get_array_index_len(0)!=96: return null
	var material=source.surface_get_material(0) as StandardMaterial3D
	if material==null or not material.albedo_texture or material.albedo_texture.resource_path!="res://huaiyin_v6/assets/house/Tree.png": return null
	if material.cull_mode!=BaseMaterial3D.CULL_DISABLED or material.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or material.normal_enabled: return null
	var format=source.surface_get_format(0)
	if format&Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES or not format&Mesh.ARRAY_FORMAT_NORMAL: return null
	var surfaces: Array=source.get("_surfaces").duplicate(true)
	var arrays=source.surface_get_arrays(0)
	var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	if indices.slice(30,42)!=PackedInt32Array([10,11,12,12,39,10,40,13,41,41,42,40]): return null
	var bytes: PackedByteArray=surfaces[0].vertex_data
	var stride=RenderingServer.mesh_surface_get_format_normal_tangent_stride(format,positions.size())
	var offset=RenderingServer.mesh_surface_get_format_offset(format,positions.size(),Mesh.ARRAY_NORMAL)
	for i in [10,11,12,39,13,40,41,42]:
		# Leave the "lit from the side" scene response and opposing winding
		# untouched; gently turn these baked leaf normals away from the Sun.
		var normal=normals[i].rotated(Vector3.UP,deg_to_rad(-23.0 if i in [10,11,12,39] else -29.0))
		var packed=normal.octahedron_encode()*65535.0
		bytes.encode_u16(offset+i*stride,clampi(int(packed.x),0,65535))
		bytes.encode_u16(offset+i*stride+2,clampi(int(packed.y),0,65535))
	surfaces[0].vertex_data=bytes
	# All 16 card triangles have exact reversed-winding UV-identical twins.
	# Keep the correct winding in every view. This applies the authored
	# side-specific normals without drawing a flipped duplicate over them.
	var front_material=material.duplicate() as StandardMaterial3D
	front_material.cull_mode=BaseMaterial3D.CULL_BACK
	surfaces[0].material=front_material
	var result=source.duplicate() as ArrayMesh
	result.clear_surfaces()
	result.set("_surfaces",surfaces)
	result.shadow_mesh=source.shadow_mesh
	return result
func update_stage(force: bool=false):
	var stage=str(public.stage)
	var kind="intake" if stage in ["intake","safe_night","morning"] else "home"
	if stage in ["facility","complete"]: return
	var stage_trace=load("res://scripts/campaign/loading_trace.gd").new("stage_setup") if force or not is_instance_valid(map) or stage_seen!=stage else null
	if map_kind!=kind or not is_instance_valid(map):
		access.c=self; access.reset()
		var trace=load("res://scripts/campaign/loading_trace.gd").new("map")
		if is_instance_valid(map):
			if map_kind=="home" and kind=="intake":
				# Clients receive the new map, not the authority's arrive effect.
				# Retire the optical stage and the seat before replacing that map.
				if _five_day!=null:
					five_day.evacuation.journey.clear()
					five_day.evacuation.release_passengers()
				# The street is detached before it is freed in slices. Unbind hand
				# sampling and node-added callbacks while the old house is still live.
				if _home_lighting!=null: _home_lighting.reset()
				game.campaign_loading.leave_street(map)
			else: map.queue_free()
		var path="res://scenes/safe07_intake.tscn" if kind=="intake" else home_scene
		map=game.campaign_loading.take_map(path)
		var packed=load(path) if not is_instance_valid(map) else null
		trace.mark("resource")
		if packed: map=packed.instantiate()
		trace.mark("instantiate")
		actions.finish()
		clear_optics()
		map.position=ORIGIN
		if map.get_parent()!=self: add_child(map)
		var activation=map.get_meta("startup_activation",{}) if prepared_start_available(map) else {}
		if map.has_meta("startup_activation"): map.remove_meta("startup_activation")
		map_kind=kind; targets=activation.get("targets",{}); door_nodes=activation.get("door_nodes",{}); cameras=activation.get("cameras",{}); npc=activation.get("npc"); pursuer=null; threat_nav_ready=false
		load("res://scripts/campaign/neighborhood_preparation.gd").apply_layout(map)
		load("res://scripts/campaign/campaign_space.gd").prepare(map)
		trace.mark("runtime_layout")
		if kind=="home": load("res://scripts/campaign/neighborhood_preparation.gd").apply_render(map)
		if kind=="home":
			_apply_window_canopy_lighting()
			home_lighting.setup(self)
			# Lighting is prepared after the staged interaction snapshot. Bind
			# its original wall panels when that map becomes the live chapter.
			var lighting_root=map.get_node_or_null("Buildings/HouseA/HomeLighting")
			if is_instance_valid(lighting_root): collect_targets(lighting_root)
			var orchard=map.get_node_or_null("Buildings/HouseA/Orchard")
			if orchard: collect_targets(orchard)
		handbook.phone.camera_app.prime_direct_map(map,path)
		if activation.is_empty(): collect_targets(map)
		if kind=="home":
			var motors=load("res://scripts/campaign/arc_showroom.gd").install(map)
			if motors: motors.activate(self)
		if kind=="home": preload("res://scripts/campaign/huaiyin_home_props.gd").fit_sights(self)
		nutrition_view.bind_water(self)
		compound_gates.setup(self)
		if Layout.active(self):
			Layout.assign(self)
			if game.authority: elevator.prepare(); public=model.public_view()
		game.world.hide()
		trace.mark("targets_and_housing")
		if activation.is_empty(): create_npc(kind)
		trace.mark("residents")
		force=true
	if kind=="intake": safe07.setup(self)
	if force:
		wardrobe.reset()
		elevator.reset()
		var spawn=map.get_node("Spawn").global_position
		for i in range(game.players.size()):
			var p=game.players.values()[i]; p.position=spawn+Vector3((i%4)*.6,0,floorf(i/4.0)*.8); p.target_pos=p.position; p.last_safe=p.position; p.yaw=0; p.pitch=0; p.grounded=true; p.motion_guard.air_since=-1
			if Layout.active(self):
				p.position=arrival_position(game.players.keys()[i]); p.target_pos=p.position; p.last_safe=p.position
				if public.get("five_day",{}).get("event","")=="D1-01" and public.five_day.done.is_empty():
					p.yaw=ARRIVAL_YAW[int(Layout.assignment(self,p.peer_id).slot)]
					p.target_yaw=p.yaw; p.pitch=-.09
	if stage_seen!=stage:
		stage_seen=stage
		if stage=="safe_night": message("门禁已锁好，走廊有值守人员。今晚安全，可以整理记录后休息。",12,SAFE07_NIGHT_NOTICE)
		elif stage=="morning" and notice_kind==SAFE07_NIGHT_NOTICE:
			# Only the outgoing stage's notice expires. Speech and any newer notice have their own lifetime.
			notice.text=""; notice_time=0; notice_kind=""
	var signature=[map.get_instance_id(),public.stage,public.day,Household.evening(public)]
	if stage_trace: stage_trace.mark("map_and_spawn")
	if environment_signature!=signature:
		# Only the light changed on this live street. The v6 street and
		# player share the environment updated below. Map loads, stage
		# transitions and explicit refreshes keep their original barriers.
		var light_change=(active and not force and kind=="home" and map.is_inside_tree()
			and map.get_meta("layout_revision","")==Layout.REVISION
			and environment_signature.slice(0,3)==signature.slice(0,3))
		environment_signature=signature
		update_environment(); district_view.update(self); neighborhood_environment.update(self)
		game.RenderQuality.environment(environment,game.graphics_quality,game.graphics_detail)
		# A warmed solo street still has an opaque loading sheet and a
		# guaranteed handoff frame. Keep the live environment immediate.
		var loader=game.campaign_loading
		if loader.activating_prepared and loader.background_paused and map.get_meta("startup_warmed",false):
			map.set_meta("entry_samplers_pending",true)
		elif light_change and not loader.busy and (game.render_quality_ticket==null or game.render_quality_ticket.done):
			# Revisit newly mounted materials and secondary cameras without
			# blocking input for a full city walk. A settings edit cancels it.
			game.render_quality_ticket=game.DeferredQuality.scene_deferred(map,game.graphics_quality,1200,game.graphics_detail)
		else:
			game.RenderQuality.scene(map,game.graphics_quality,game.graphics_detail)
	refresh_shop_shift()
	home_lighting.tick()
	if stage_trace: stage_trace.mark("environment")
	companions.setup(self)
	if stage_trace: stage_trace.mark("companions")
	spiderbot.setup(self)
	if stage_trace: stage_trace.mark("robot")
	if is_instance_valid(household_view): household_view.update()
	if is_instance_valid(game.local_player): game.local_player.avatar.show(); mesh_layers(game.local_player.avatar,4)
	if stage_trace: stage_trace.mark("story_and_household")
	five_day.setup(self)
	furniture.c=self; furniture.setup()

func prepared_start_available(scene: Node3D) -> bool:
	return game.campaign_loading.activating_prepared and game.campaign_loading.startup_prepared_for(scene)

func mesh_layers(node: Node,value: int):
	if node is GeometryInstance3D: load("res://scripts/render_layers.gd").set_mask(node,value)
	for child in node.get_children(): mesh_layers(child,value)

func build_vent_view():
	if actions.gathering: return
	if map_kind!="home": return
	vent_view=SubViewport.new(); vent_view.size=Vector2i(640,270); vent_view.world_3d=game.get_world_3d(); add_child(vent_view)
	vent_view.use_occlusion_culling=get_viewport().use_occlusion_culling
	var cam=Camera3D.new(); cam.fov=75; cam.environment=environment; cam.cull_mask=5; vent_view.add_child(cam); cam.position=ORIGIN+Vector3(6.85,1.87,-1.88); cam.look_at(ORIGIN+Vector3(4,1.35,.3))
	if Layout.active(self):
		var home=Layout.house_for_key(content_station); cam.position=Layout.home_point(self,"VentEye",home); cam.look_at(Layout.home_point(self,"VentLook",home))
	var texture=TextureRect.new(); texture.custom_minimum_size=Vector2(820,270); texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; texture.texture=vent_view.get_texture(); panel_body.add_child(texture)
	paragraph("通风格栅外的洗衣间与内门外侧 · 自然观察不耗电。" if Layout.active(self) else "通风格栅外的客厅 · 自然观察不耗电。")

func collect_entry_targets(root: Node):
	if not root.has_meta("startup_targets"):
		collect_targets(root); return
	var live=[]
	for path in root.get_meta("startup_targets"):
		var node=root.get_node_or_null(path)
		if not node:
			collect_targets(root); return
		live.append(node)
	for node in live: bind_target(node)
	# The cast and any other dynamic roots arrived after the static pages.
	for i in range(root.get_meta("startup_children"),root.get_child_count()):
		collect_targets(root.get_child(i))

func collect_targets(n: Node):
	bind_target(n)
	for child in n.get_children(): collect_targets(child)

func bind_target(n: Node):
	if n is Area3D and n.has_meta("campaign_target") and not n.get_meta("door_secondary",false): targets[n.get_meta("campaign_target")]=n
	if n is Area3D:
		var radius=4.0
		for child in n.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var half=child.shape.size*.5; var shape_basis=child.global_basis
				# Triangle inequality also bounds rotated and sheared boxes.
				var extent=shape_basis.x.length()*half.x+shape_basis.y.length()*half.y+shape_basis.z.length()*half.z
				radius=maxf(radius,child.global_position.distance_to(n.global_position)+extent)
		n.set_meta("reach_extent",radius)
		var basis=n.global_basis
		n.set_meta("reach_basis_scale",Vector3(basis.x.length(),basis.y.length(),basis.z.length()))
	if n is Node3D and n.get_meta("hinge",false): door_nodes[str(n.get_meta("door_key",n.name))]=n

func create_npc(kind: String):
	var skins=game.cast.pool("staff")
	if kind=="home" and Layout.active(self):
		var placeholders=map.find_children("*","Node3D",true,false).filter(func(n):return n.get_meta("campaign_resident_placeholder",false))
		for placeholder in placeholders: placeholder.free()
	for i in range(3 if kind=="intake" else 6):
		var actor
		if kind=="home":
			var prepared=map.get_meta("prepared_residents",[])
			if i<prepared.size(): actor=map.get_node_or_null(prepared[i])
			if not is_instance_valid(actor):
				actor=load(ResidentialCast.scene(i)).instantiate(); map.add_child(actor)
			if actor.appearance!=ResidentialCast.SKINS[i]: actor.change_appearance(ResidentialCast.SKINS[i],false)
		else:
			actor=load("res://scripts/staff_avatar.gd").new(); map.add_child(actor)
			actor.build(false,i%4,"cast/psx/Character_17_Female_Police" if i==0 else "cast/psx/Character_25_Doctor" if i==1 else skins[(i*11+7)%skins.size()].key)
		if kind=="intake":
			actor.transform=map.marker("actor_"+str(i))
		else:
			actor.position=map.to_local(Layout.resident_home(self,i)) if Layout.active(self) else State.Jobs.HOMES[i]
			actor.rotation.y=PI
		if i==0: npc=actor
		actor.set_meta("resident_index",i)
		if kind=="home":
			actor.add_to_group("residential_actors")
			var area=Area3D.new(); area.name="Conversation"; area.position=Vector3(0,1.65 if i==3 else 1.15,0); area.collision_layer=4; area.collision_mask=0; actor.add_child(area)
			var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.65,1.4,.65); area.add_child(shape)
			area.set_meta("campaign_target","neighbor_"+str(i)); area.set_meta("title",State.RESIDENTS[i][0]+" / 交谈与互助"); targets["neighbor_"+str(i)]=area
	if map.has_meta("prepared_residents"): map.remove_meta("prepared_residents")

# The D4 route is authorized by the existing community callback. The ordinary
# visitor index is legacy casting, not a service roster.
func day4_shop_service() -> bool:
	return State.FiveDay.active(public) and public.five_day.event=="D4-02" and public.five_day.done.has("route") and not public.five_day.failed

func attended_checkout() -> bool:
	return day4_shop_service() or (State.FiveDay.active(public) and public.five_day.event=="D1-05" and not public.five_day.failed)

func refresh_shop_shift():
	var area=targets.get("neighbor_3")
	if not is_instance_valid(area): return
	var keeper=area.get_parent()
	if int(keeper.get_meta("resident_index",-1))!=3: return
	var counter=targets.get("shop")
	if attended_checkout():
		if not keeper.visible: keeper.show()
		if not keeper.has_meta("day4_shop_shift"):
			keeper.set_meta("day4_shop_shift",keeper.global_rotation.y)
			if is_instance_valid(counter):
				# The authored interaction area is on the clerk's side. Leave
				# the ray target there, but direct customers to the accessible
				# east side of the real checkout, clear of the register/aisle.
				var customer=counter.to_global(Vector3(2.57,-1.18,0))
				counter.set_meta("day4_original_approach",counter.get_meta("approach",counter.position))
				counter.set_meta("approach",counter.get_parent().to_local(customer))
				var to_customer=customer-keeper.global_position
				keeper.global_rotation.y=atan2(to_customer.x,to_customer.z)
	elif keeper.has_meta("day4_shop_shift"):
		# Restore the other days' approach, even in a reused campaign scene.
		if is_instance_valid(counter) and counter.has_meta("day4_original_approach"):
			counter.set_meta("approach",counter.get_meta("day4_original_approach"))
			counter.remove_meta("day4_original_approach")
		keeper.global_rotation.y=float(keeper.get_meta("day4_shop_shift"))
		keeper.visible=public.stage=="home" and (int(public.visitor)==3 or public.day<=2)
		keeper.remove_meta("day4_shop_shift")

func update_environment():
	if not is_instance_valid(game.local_player): return
	# The street's WorldEnvironment may still be alive while the last
	# passenger arrives. Do not carry its sky, rain or AO profile through
	# the airlock, or mutate it for a player reconnecting in SAFE-07.
	if not environment or (map_kind=="intake" and not environment.get_meta("service_lighting",false)):
		environment=Environment.new(); environment.background_mode=Environment.BG_COLOR; environment.background_color=Color("161d21")
		environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; environment.ambient_light_color=Color("c7cfce")
		if map_kind=="intake":
			load("res://scripts/campaign/night_masks.gd").indoor_finish(environment,1.67)
		else:
			environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		environment.ssao_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"; environment.ssao_radius=.7; environment.ssao_intensity=1.3
		environment.fog_enabled=true; environment.fog_light_color=Color("243331"); environment.fog_density=.009
	var safe=public.stage in ["intake","safe_night"]
	environment.ambient_light_energy=(.128 if public.stage=="intake" else .05 if safe else .081) if map_kind=="intake" else maxf(.08,.27-float(public.day)*.025)
	game.local_player.camera.environment=environment
	for n in map.get_children():
		if n is Light3D and map_kind!="intake": n.light_energy=maxf(.22,.68-float(public.day)*.055)
		if n.has_meta("resident_index") and map_kind=="home":
			var index=int(n.get_meta("resident_index"))
			var five_day_ordinary=State.FiveDay.active(public) and n.get_meta("five_day_ordinary",false)
			n.visible=not (five_day_ordinary and index in [0,2]) and ((public.stage=="home" and (index==int(public.visitor) or public.day<=2)))
			var conversation=n.get_node_or_null("Conversation")
			# Five-day stations and visitors own their choices. A later task refresh
			# must not revive legacy dialogue areas over the shop/medical targets.
			if conversation: conversation.collision_layer=4 if n.visible and public.stage=="home" and not five_day_ordinary else 0

func device_optical_environment() -> Environment:
	# Camera-local low-light gain: keep the actual scene and occlusion, without
	# increasing the player's world illumination or creating shared scene lights.
	var night=Household.evening(public)
	if not environment or not night: return environment
	if optical_environment_source!=environment or not optical_night_environment:
		optical_environment_source=environment
		optical_night_environment=environment.duplicate(false)
		optical_night_environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		optical_night_environment.ambient_light_color=Color("b9d3c9")
		optical_night_environment.ambient_light_energy=.48
		optical_night_environment.ambient_light_sky_contribution=0.0
	# The neighborhood switches its sky at dusk; only share that read-only sky.
	optical_night_environment.sky=environment.sky
	optical_night_environment.background_mode=environment.background_mode
	optical_night_environment.background_color=environment.background_color
	optical_night_environment.fog_enabled=environment.fog_enabled
	optical_night_environment.fog_density=environment.fog_density
	return optical_night_environment

const SafeGuide=preload("res://scripts/campaign/safe07_field_guide.gd")

func safe_guidance() -> Dictionary:
	var peer=game.multiplayer.get_unique_id() if game.is_inside_tree() else 1
	var bed=int(public.get("safe07",{}).get("live",{}).get(str(peer),{}).get("bed",-1))
	var inside=false
	if bed>=0 and is_instance_valid(map) and is_instance_valid(game.local_player):
		inside=safe07.inside_room(game.local_player,bed)
	return SafeGuide.step(public,peer,inside)

func goal_text() -> String:
	if inquiry.current(public):
		# Opening the shared drawer is real progress even though taking
		# the paper is the only step that earns a task receipt.
		if inquiry.key=="D5-02/folder" and five_day.underground.drawer_ready(): return direct_goal()
		return inquiry.line()
	return direct_goal()

func direct_goal() -> String:
	if State.FiveDay.active(public):
		if State.FiveDay.running_home(public.five_day):
			if is_instance_valid(game.local_player) and five_day.alley.inside(game.local_player) and not public.five_day.world.alley.get("arrived",false):
				return "等同伴跑回家！"
			return State.FiveDay.task_instruction(public,{},game.multiplayer.get_unique_id())
		if public.five_day.event=="D1-01" and public.five_day.done.has("admit") and not public.five_day.done.has("pliers"):
			var passage=State.FiveDay.repair_passage(public)
			if not passage.is_empty(): return passage
			var tool=public.five_day.get("world",{}).get("repair_tool",{})
			if tool.get("mode","")!="repairing" and public.flags.get("cabinets",{}).get("cabinet_housea_side",{}).get("open",false) and is_instance_valid(game.local_player):
				if game.local_player.inventory.equipped=="repair_pliers": return "把电线钳递给周师傅"
				if game.local_player.inventory.amount("repair_pliers",game.local_player)>0: return "对准周师傅，取出电线钳"
		if public.five_day.event=="D2-03" and public.five_day.done.has("power") and not public.five_day.done.has("charge"):
			var outlet=five_day.fuel.charge_panel
			if outlet.closed:
				return "等五格灯全亮" if outlet.actor_id==game.multiplayer.get_unique_id() else "同伴正在给备用电源充电"
			if outlet.plug and outlet.plug.visible:
				return "接上电源，继续充电" if outlet.last_level>0. else "把电源接上墙座"
		if public.five_day.event=="D1-03":
			var boards=public.five_day.world.get("emergency_boards",{})
			if boards.get("mode","")=="held" and int(boards.holder)!=game.multiplayer.get_unique_id():
				return "同伴正在搬板，留意侧窗"
		if public.five_day.event=="D1-02":
			var greeting=five_day.invitation.first_question(public.five_day)
			if not greeting.is_empty(): return greeting
			var pickup=five_day.counter_pickup.goal(five_day)
			if not pickup.is_empty(): return pickup
		if public.five_day.event=="E-02" and is_instance_valid(five_day.evacuation.transfer):
			var next=five_day.evacuation.transfer.next_step()
			if not next.is_empty(): return next
		if public.five_day.event=="E-01" and is_instance_valid(five_day.evacuation.lane):
			var step=five_day.evacuation.lane.next_step()
			if not step.is_empty(): return step.title
		if public.five_day.event=="D5-07" and is_instance_valid(game.local_player):
			var step=five_day.medical_care.next_step()
			if not step.is_empty(): return step.title
		if public.five_day.event=="D5-06" and is_instance_valid(game.local_player):
			return five_day.hatch_struggle.goal()
		if public.five_day.event=="D5-05" and is_instance_valid(game.local_player):
			var step=five_day.refuge_radio.next_step()
			if not step.is_empty(): return step.title
		if public.five_day.event=="D5-04" and is_instance_valid(game.local_player):
			var step=five_day.refuge.next_step()
			if not step.is_empty(): return step.title
		if public.five_day.event=="D5-03" and is_instance_valid(game.local_player):
			var step=five_day.underground.repair.next_step(public.five_day,game.local_player)
			if not step.is_empty(): return step.title
		if public.five_day.event=="D5-02":
			var f=public.five_day
			if not f.done.has("folder") and five_day.underground.drawer_ready(): return "拿走蓝色文件夹"
			if f.done.has("indicator") and not f.done.has("route"):
				return "对准卫生间盖板，按 E 核对入口" if five_day.underground.knows_route() else "对准盖板按 R，沿图找去车站的路"
			if f.done.has("route") and f.world.has("underground"):
				return State.FiveDay.Survey.lock_hint(f.world.underground.locks)
		if public.five_day.event=="D3-04" and not public.five_day.done.has("arrive") and not public.five_day.done.has("survivor") and is_instance_valid(game.local_player) and is_instance_valid(targets.get("five_camp_survivor")):
			if game.local_player.global_position.distance_to(targets.five_camp_survivor.global_position)<8. and not public.five_day.holds.has("survivor"): return "有人摔倒了，拉她一把？"
		if public.five_day.event=="D3-03" and five_day.pizza.seated(game.multiplayer.get_unique_id()): return "趁热吃"
		if is_instance_valid(phone_power) and not phone_power.needed_dock().is_empty():
			if five_day.phone_intro.current(public)=="wifi_check": return "取回手机，检查住处的网络"
			return "先到%s取回手机"%phone_power.dock_location()
		if public.five_day.event=="D2-03" and handbook.tracked_event=="D2-03" and five_day.fuel.Shift.calling(public.five_day):
			var lead=five_day.fuel.Shift.inquiry(public.five_day,handbook.tracked_place)
			if not lead.is_empty(): return lead
		if public.five_day.event=="D4-02" and is_instance_valid(game.local_player):
			var marked=five_day.preparation.surveillance.marked_goal()
			if not marked.is_empty(): return marked
		if public.five_day.event in ["D4-02","D4-03","D4-04"]:
			var duty=preload("res://scripts/campaign/camera_watch_shift.gd").objective(self)
			if not duty.is_empty(): return duty
		if str(public.five_day.event) in Workflow.WORK_EVENTS:
			var task=task_focus.current(self)
			if public.five_day.event in ["D4-02","D4-04"] and task.get("id","")=="rest":
				var reason=five_day.preparation.bedtime_blocker(public,game.multiplayer.get_unique_id())
				if not reason.is_empty(): return reason
			return State.FiveDay.action_words(public,task) if not task.is_empty() else ""
		if public.five_day.event=="D3-02":
			var next=State.FiveDay.tasks(public)
			if not next.is_empty() and next[0].id=="extension":
				var opening=handbook.extension_opening("five_medical_phone")
				var player=game.local_player
				if is_instance_valid(opening) and is_instance_valid(player) and opening.to_local(player.global_position).z<0:
					return "从药房旁的侧门回大厅\n院内电话在挂号窗口旁边"
				return "用挂号窗口旁的院内电话打给留观区\n问问桂兰在哪儿"
		return State.FiveDay.objective(public,game.multiplayer.get_unique_id() if game.is_inside_tree() else 0)
	if public.stage in SafeGuide.STAGES: return safe_guidance().text
	return ""

func silence_street():
	_five_day.tv.hold_playback()
	_five_day.alley.silence()
	if is_instance_valid(_five_day.camp.patrol): _five_day.camp.patrol.silence()

func _process(delta: float):
	model.finish_hand(false)
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_presentation",false) else null
	# The first menu frame has no active hold. Going through the lazy getter
	# here would build the entire campaign before its incremental loader.
	if game.phase!="playing" or game.campaign_loading.busy:
		if _five_day!=null:
			silence_street()
			_five_day.clear_hold_attempt()
		return
	# Slow rendered frames may run several fixed ticks. Read-only HUD work
	# belongs to the final visible state, not each intermediate simulation step.
	if enabled: survival.refresh_hud(delta)
	if trace: trace.mark("presentation/survival_hud")
	if not active:
		field_calm.clear(self)
		if _five_day!=null:
			silence_street()
			_five_day.clear_hold_attempt()
		return
	if game.solo_clock_held():
		# The fixed tick normally retires these gestures. A solo window
		# can regain focus and receive a fresh E before that tick runs.
		cancel_stock_selection()
		if is_instance_valid(campaign_inventory.belt) and campaign_inventory.belt.visible: campaign_inventory.belt.cancel()
		signatures.suspend()
		if _five_day!=null:
			if not _five_day.local_hold.is_empty() or not _five_day.inputs.is_empty(): _five_day.suspend_holds()
			silence_street()
			five_day.pizza.cinema.finish(self)
			five_day.refuge.breach.film.suspend()
		return
	# Advance once per rendered frame, not once per physics catch-up tick.
	if home_lighting.dial.moving and not paused and not failure:
		home_lighting.dial.advance(delta)
		home_lighting.tick()
	handbook.tick()
	if trace: trace.mark("presentation/handbook")
	campaign_inventory.tick()
	if trace: trace.mark("presentation/inventory")
	update_cameras()
	if trace: trace.mark("presentation/cameras")
	if is_instance_valid(household_view): household_view.update()
	if trace: trace.mark("presentation/household")
	if State.FiveDay.active(public):
		five_day.air.veil(self)
		if paused or failure:
			silence_street()
			five_day.evacuation.journey.suspend()
			five_day.pizza.cinema.finish(self)
			five_day.refuge.breach.film.suspend()
			five_day.evacuation.route.cargo_audio={}
			five_day.medical_care.rest.suspend()
		else: five_day.update_visuals(delta)
	if trace: trace.mark("presentation/five_day_visuals")
	if is_instance_valid(stamina_status): stamina_status.visible=false
	refresh_objective_hud(delta)
	# While seated, the cup and the stand-up key are the only controls.
	# Do not put the aiming dot in the middle of the split in the pie.
	var no_aim=is_instance_valid(game.local_player) and (wardrobe.hidden(game.local_player) or five_day.pizza.seated(game.local_player.peer_id))
	crosshair.visible=not no_aim and camera_install.key.is_empty() and not panel.visible and not five_day.medical_care.rest.holding() and actions.talking.is_empty()
	if preload("res://scripts/campaign/five_day_hatch_escape.gd").trapped(public.get("five_day",{}),game.multiplayer.get_unique_id()):
		campaign_inventory.slots.hide(); handbook.quickbar.hide(); crosshair.hide()
	if handbook.phone.camera_app.live:
		campaign_inventory.slots.hide(); handbook.quickbar.hide(); handbook.stamina.hide(); crosshair.hide()
	var receipt=visible_completion_receipt()
	refresh_story_notice(receipt)
	if trace: trace.mark("presentation/objective_hud")
	# Select the prompt after this frame's physics steps. Slow frames can run
	# several fixed ticks; only the final camera pose is ever displayed.
	slap.present(self,delta)
	shoulders.present(self)
	update_interaction_prompt(receipt)
	# While the player is actually working, print the operation once,
	# beside the key. The counter remains visible above the room.
	var cue=interaction_indicator
	var repeated=not paused and is_instance_valid(cue) and cue.title_label.is_visible_in_tree() and cue.current.get("source","")=="five_day" and cue.current.get("event","")==instrument.stage and cue.title_label.text in [objective.text,instrument.last_goal]
	if not icon_hints.work.is_empty() and not objective.text.is_empty() and objective.text in prompt.text: repeated=true
	if instrument.stage=="E-02" and not paused and not failure and not prompt.text.is_empty():
		var desk=five_day.evacuation.transfer
		if is_instance_valid(desk) and not aim_key.is_empty() and aim_key==desk.counter_key(public.five_day):
			if prompt.text==objective.text or (prompt.text.begins_with("[ E ] ") and prompt.text==desk.hint(aim_key)):
				repeated=true
	if not repeated and instrument.stage=="D1-01" and not paused and not failure and prompt.text.ends_with("递给周师傅") and objective.text=="把电线钳递给周师傅":
		repeated=true
	objective.visible=not repeated
	instrument.compact=repeated and not task_progress_bar.visible and not instrument.via.visible and instrument.remaining<0
	field_calm.advance(self,delta)
	if trace: trace.mark("presentation/interaction_prompt")

func update_interaction_prompt(receipt: Dictionary={}):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_presentation",false) else null
	icon_hints.work={}
	icon_hints.leaf=null
	icon_hints.unavailable=""
	icon_hints.drive_axis=null
	icon_hints.grip={}
	icon_hints.cell={}
	icon_hints.tap={}
	icon_hints.pad=null
	icon_hints.above_hands=false
	icon_hints.resting=false
	if not camera_install.key.is_empty() or vitals.view.busy() or handbook.phone.camera_app.live:
		prompt.text=""
		icon_hints.sites=[]; icon_hints.handle=null
		interaction_indicator.reset()
		return
	icon_hints.sites=[]
	icon_hints.handle=null
	# No world prompt is displayed behind a panel. Still invalidate a held
	# action immediately, and query the live pose again as soon as it closes.
	if is_instance_valid(game.local_player) and game.local_player.perch.active():
		crosshair.hide()
		five_day.refresh_hold_attempt("")
		interaction_indicator.reset()
		prompt.text=""
		return
	if panel.visible or (is_instance_valid(slap.palm) and slap.palm.stunned()):
		five_day.refresh_hold_attempt("")
		interaction_indicator.reset()
		prompt.text=""
		return
	if _five_day!=null and five_day.carbon.listening():
		# The paper itself is moving. Don't cover the fingertips with the
		# ordinary open/peek tips; the door and its keys remain live.
		crosshair.hide()
		interaction_indicator.reset()
		prompt.text=""
		return
	# Regaining focus is not a click. While the pointer is released, don't
	# expose the door, held-item or installation action behind the cursor.
	if not panel.visible and actions.talking.is_empty() and not game.pointer.gameplay() and not game.pointer.blocked() and not paused and not failure and not game.local_player.downed:
		five_day.refresh_hold_attempt("")
		interaction_indicator.reset()
		prompt.text="[ 鼠标左键 ] 控制视角  [ Esc ] 暂停 / 保存"
		return
	if not panel.visible and actions.talking.is_empty() and not paused and not failure and not game.ui_block and game.pointer.gameplay():
		var player=game.local_player
		if is_instance_valid(player) and not player.downed and not player.captured:
			var seated=rides.riders.has(player.peer_id)
			var fuel_meter=rides.service.meter(self,player)
			if not fuel_meter.is_empty():
				five_day.refresh_hold_attempt("")
				interaction_indicator.present(fuel_meter)
				prompt.text=""
				return
			var vehicle={} if seated else rides.offer(player)
			if seated or not vehicle.is_empty():
				five_day.refresh_hold_attempt("")
				interaction_indicator.reset()
				if seated: crosshair.hide()
				prompt.text=vehicle.get("hint","")
				icon_hints.unavailable=vehicle.get("unavailable","")
				return
			var climbing=fence_vault.sessions.has(player.peer_id)
			var rail_hint="" if climbing else fence_vault.hint(player)
			if climbing or not rail_hint.is_empty():
				five_day.refresh_hold_attempt("")
				interaction_indicator.reset()
				if climbing: crosshair.hide()
				prompt.text=rail_hint
				if not climbing and not fence_vault.reason(player).is_empty(): icon_hints.unavailable="空格"
				return
			if trace: trace.mark("prompt/motion")
			if not furniture.session(player.peer_id).is_empty():
				five_day.refresh_hold_attempt("")
				interaction_indicator.reset()
				crosshair.hide()
				icon_hints.resting=true
				prompt.text=furniture.hint("")
				return
			if five_day.night.door_view(public) or five_day.pizza.seated(player.peer_id) or five_day.medical_care.rest.sleeping():
				five_day.refresh_hold_attempt("")
				if is_instance_valid(interaction_indicator): interaction_indicator.reset()
				prompt.text=""
				return
			# The bundle fills the lower half of the field. Leave its straps
			# and the way they rest in both hands clear while opening a door.
			if player.inventory.equipped=="contaminated_parcel": icon_hints.above_hands=true
			var grip_hint=five_day.interaction.grip_exit(public,player.peer_id,player.yaw)
			if not grip_hint.is_empty():
				# Do not advertise picking up the dropped box or opening another
				# object over the arm the player is physically trying to release.
				five_day.refresh_hold_attempt("")
				if is_instance_valid(interaction_indicator): interaction_indicator.reset()
				if notice_kind=="activity" and notice.text==preload("res://scripts/campaign/five_day_story_feedback.gd").MIXED_ACTIVITY["D1-02/threshold"]:
					notice.text=""; notice_time=0.; notice_kind=""
				icon_hints.grip=grip_hint
				prompt.text=grip_hint.hint
				return
			var pickup=game.ground.offer(player)
			if not pickup.is_empty() and player.revive_target==0:
				five_day.refresh_hold_attempt("")
				interaction_indicator.reset()
				prompt.text=pickup.hint
				icon_hints.unavailable=pickup.get("unavailable","")
				return
	if trace: trace.mark("prompt/grip_pickup")
	var key=actions.talking if not actions.talking.is_empty() else presentation_aim()
	if trace: trace.mark("prompt/aim")
	if key=="five_patient" and public.get("five_day",{}).get("event","")=="D5-07":
		icon_hints.above_hands=five_day.medical_care.bottle_in_hand()
	if key in safe07.DOORS and is_instance_valid(safe07.service_view) and safe07.service_view.comparing>0.:
		icon_hints.handle=safe07.fittings.levers.get(key)
		crosshair.hide()
	five_day.refresh_hold_attempt(key)
	icon_hints.leaf=door_pivot(key)
	if icon_hints.leaf:
		icon_hints.requested_open=public.flags.get(key+"_open",false)
	if trace: trace.mark("prompt/door")
	prompt.text=actions.context_hints(key) if not panel.visible and actions.talking.is_empty() else ""
	if trace: trace.mark("prompt/context")
	if not panel.visible and actions.talking.is_empty():
		if key=="diner_service" and is_instance_valid(five_day.preparation.sack) and five_day.preparation.sack.handoff>=0.:
			prompt.text=""
		elif Till.branch(self,key):prompt.text=Till.hint(self,key)
		elif five_day.owns(key):prompt.text=five_day.hint(key)
	if trace: trace.mark("prompt/story")
	if not panel.visible and actions.talking.is_empty():
		var door_hint=clinic_door_hint(key)
		if not door_hint.is_empty():
			prompt.text="" if dialogue_audio.current.get("source_key","") in ["clinic_patient","clinic_echo"] else door_hint
	if trace: trace.mark("prompt/clinic")
	var physical_hint=load("res://scripts/campaign/physical_items.gd").hint(self)
	if not physical_hint.is_empty() and not panel.visible and actions.talking.is_empty(): prompt.text=physical_hint
	if trace: trace.mark("prompt/physical")
	var furniture_hint=furniture.hint(key)
	if not furniture_hint.is_empty() and not panel.visible and not prompt.text.split("\n").has(furniture_hint): prompt.text+=("\n" if not prompt.text.is_empty() else "")+furniture_hint
	if not panel.visible and five_day.enabled() and game.local_player.peer_id==int(public.five_day.injury.get("actor",0)) and not five_day.hatch_struggle.escape.hint().is_empty(): prompt.text=five_day.hatch_struggle.escape.hint()
	if trace: trace.mark("prompt/furniture")
	if not panel.visible and actions.talking.is_empty() and not State.FiveDay.active(public) and Household.carrying(public,game.multiplayer.get_unique_id()):
		prompt.text+="\n[ G ] 放下"+("饮水箱" if public.cargo.item=="water" else "代收包裹")
	if not panel.visible and actions.talking.is_empty() and State.FiveDay.active(public) and key=="five_cargo":
		var cargo=public.five_day.world.get("cargo",{})
		prompt.text="[ E ] 捡起包裹" if int(cargo.get("holder",-1))==0 and not cargo.get("stored",false) else "[ E ] 接手包裹"
	if prompt.text.is_empty() and not panel.visible and actions.talking.is_empty() and game.players.size()==2 and public.get("five_day",{}).get("event","")=="E-01" and public.five_day.done.has("steps"):
		var route=five_day.evacuation.route
		var p_local=game.local_player
		if route.pair.near(p_local) and route.carrying(public,p_local.peer_id) and p_local!=route.support_patient() and route.live_player(p_local) and p_local.inventory.equipped=="evac_toolbox":
			prompt.text="[ G ] 放下工具箱"
	var rescue_hint=vitals.hint(game.local_player)
	if not panel.visible and not rescue_hint.is_empty(): prompt.text=rescue_hint
	if wardrobe.hidden(game.local_player) and not panel.visible:
		var phase=game.local_player.hide_cabinet.get("phase","inside")
		if game.local_player.hide_cabinet.has("hunter"): prompt.text=""
		elif phase=="inside":
			var sound=five_day.closet_sound(game.local_player)
			prompt.text=(sound+"　" if not sound.is_empty() else "")+"[ Esc ] 离开柜子"
		else: prompt.text="正在离开柜子…" if phase in ["exit_open","exit"] else "正在进入柜子…"
	if game.local_player.traversing and not panel.visible:
		var transfer=public.get("five_day",{}).get("world",{}).get("evacuation",{})
		if public.stage=="home" and transfer.get("boarded",false) and not transfer.get("arrived",false):
			prompt.text=five_day.evacuation.ride.prompt(game.local_player,transfer)
			if transfer.get("ride_seconds",0.)<five_day.evacuation.Departure.DURATION:
				if is_instance_valid(interaction_indicator): interaction_indicator.reset()
				return
		else: prompt.text="[ W ] 上行  [ S ] 下行"
	if trace: trace.mark("prompt/rest")
	update_interaction_indicator(key,receipt)
	if trace: trace.mark("prompt/indicator")
	if not physical_hint.is_empty() and not panel.visible and actions.talking.is_empty(): prompt.text=physical_hint
	# A connected charger leaves E free for the world. A new connection
	# takes priority only while the player actually holds a usable cell.
	if not panel.visible and actions.talking.is_empty() and not paused and not failure and not game.ui_block and game.pointer.gameplay() and phone_power.carried() and phone_power.holding_bank(game.local_player):
		var connect=phone_power.ready_bank(game.local_player)
		if connect or (prompt.text.is_empty() and phone_power.state().get("source","")=="bank"):
			prompt.text="[ E ] 连接手机" if connect else "随身充电"
			icon_hints.pad=phone_power
	if key.begins_with("charger_") and key==phone_power.state().get("source","") and phone_power.can_pickup() and prompt.text.begins_with("[ E ] 拿回手机"):
		icon_hints.pad=phone_power
	if not prompt.text.is_empty() and physical_hint.is_empty() and rescue_hint.is_empty() and not icon_hints.pad:
		icon_hints.unavailable=actions.unavailable_key(key)
	if key in ["spider_dock","spiderbot"] and five_day.enabled() and five_day.preparation.robot.flat():
		icon_hints.unavailable="R"
	if key.begins_with("water_") and Layout.active(self) and not prompt.text.is_empty():
		icon_hints.tap=actions.Water.offer(self,key)
	if key in ["five_fixed_alarm","pantry"] and five_day.enabled() and not prompt.text.is_empty():
		icon_hints.cell=five_day.preparation.offer(key)
	if key=="five_camera_console" and five_day.enabled() and not prompt.text.is_empty() and prompt.text==five_day.preparation.surveillance.hint(key):
		icon_hints.sites=five_day.preparation.surveillance.coverage()
	if trace: trace.mark("prompt/power")

func update_interaction_indicator(key: String,receipt: Dictionary={}):
	if not is_instance_valid(interaction_indicator): return
	var p=game.local_player
	if not active or game.phase!="playing" or paused or failure or panel.visible or not actions.talking.is_empty() or game.ui_block or not game.pointer.gameplay() or p.hidden or p.downed or p.captured:
		interaction_indicator.reset(); return
	var feedback=load("res://scripts/interaction_feedback.gd")
	var data=feedback.campaign(self,key)
	if icon_hints.inline_work(data):
		if not icon_hints.work.is_empty(): five_day.explain_hold(data)
		interaction_indicator.reset()
		return
	present_interaction(data,receipt,feedback.outcome(game,interaction_indicator.current))
	if data.is_empty(): return
	if data.has("wrap"):
		# Only one primary verb before pressing. During the hold the six
		# laps and the left palm show the work; leave the wound unobscured.
		if data.status not in ["idle","paused"]: prompt.text=""
		return
	if data.source in ["revive","escape","assist","pressure","lift","ladder","packing","crossing"]: prompt.text=""
	elif prompt.text.begins_with("[ 按住 E ] "):
		var lines=prompt.text.split("\n"); lines.remove_at(0); prompt.text="\n".join(lines)

func present_interaction(data: Dictionary,receipt: Dictionary,outcome: String):
	var previous: Dictionary=interaction_indicator.current
	if previous.get("event","") in ["D3-04","D5-06","D5-07"] and outcome=="complete":
		interaction_indicator.reset(); outcome=""
	if matches_completion_card(previous,receipt) and (outcome=="complete" or previous.get("status","")=="complete") and outcome!="failed":
		# A newer actionable card can take over in this very frame.
		interaction_indicator.reset(); outcome=""
	interaction_indicator.present(data,outcome)

func tick(delta: float):
	var trace=load("res://scripts/campaign/loading_trace.gd").new("first_tick") if loading_trace_ticks>0 else null
	loading_trace_ticks=maxi(0,loading_trace_ticks-1)
	if active and game.authority: refresh_field_focus()
	if active: civic_view.update(self)
	if not active: return
	# No live hands remain. Keep the rescue clock and poses in sync, but do
	# not let an unrelated story timer terminate a downed player's window.
	if game.authority and vitals.team_downed() and not failure and not paused:
		net_clock+=delta
		if net_clock>=.1:
			net_clock=0.; sync_state(false)
		return
	companions.tick(delta)
	spiderbot.tick(delta)
	compound_gates.c=self; compound_gates.tick(delta)
	boundary.tick()
	if trace: trace.mark("civic_companions_boundary")
	notice_time-=delta
	if notice_time<=0: notice.text=""
	dialogue_audio.tick()
	actions.tick(); item_intro.tick()
	var stock=five_day.preparation.reserve
	if stock.packing.active(): stock.packing.tick(stock,delta)
	if is_instance_valid(survival.ration): survival.ration.tick(self,delta)
	if has_meta("physical_pickup") and (paused or failure or game.ui_block or not game.pointer.gameplay() or aim()!="five_lower_stock"): remove_meta("physical_pickup")
	if trace: trace.mark("aim")
	var detail=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if trace and get_meta("profile_fixed_detail",false) else null
	update_doors(delta)
	if detail: detail.mark("fixed/update_doors")
	Domestic.update(self,delta)
	if detail: detail.mark("fixed/domestic")
	home_lighting.tick()
	if detail: detail.mark("fixed/home_lighting")
	wardrobe.tick(delta)
	if detail: detail.mark("fixed/wardrobe")
	furniture.tick()
	if detail: detail.mark("fixed/furniture")
	elevator.tick(delta)
	if detail: detail.mark("fixed/elevator")
	if trace: trace.mark("doors_cameras")
	var resolved_slap=slap.tick(self)
	var released=shoulders.tick(self,delta)
	aircraft.tick(delta)
	if paused or failure:
		rides.suspend()
		signatures.suspend()
		if five_day.enabled():
			five_day.suspend_holds()
			five_day.tv.cinema.finish(); five_day.siege.close_peek()
			five_day.exchange.suspend(); five_day.clinic.close_extension()
		access.c=self; access.tick(0); return
	access.c=self; access.tick(delta)
	fence_vault.tick(delta)
	rides.tick(delta)
	if trace: trace.mark("access")
	signatures.tick(self,delta)
	safe07.c=self; safe07.tick(delta)
	if not active: return # The transfer completed on this very tick.
	if trace: trace.mark("safe07")
	nutrition_view.tick(self,delta)
	if trace: trace.mark("nutrition_view")
	if State.FiveDay.active(public): five_day.tick(delta,true)
	else:
		life_view.tick(delta)
	if trace: trace.mark("residential_life")
	if game.authority:
		detail=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if trace and get_meta("profile_fixed_detail",false) else null
		model.data.clock+=delta; model.data.total_time+=delta; game.state.elapsed+=delta
		social.bank.step(social)
		if detail: detail.mark("fixed/time")
		Nutrition.tick(model.data,delta,game.players,vitals.nutrition_protected_ids())
		if detail: detail.mark("fixed/nutrition")
		vitals.deprivation_tick(delta)
		if detail: detail.mark("fixed/deprivation")
		var cargo=model.data.get("cargo",{})
		if not cargo.is_empty() and game.players.has(int(cargo.get("holder",0))):
			var cp=game.players[int(cargo.holder)].position-ORIGIN
			cargo.position=[cp.x,cp.y,cp.z]
		if detail: detail.mark("fixed/cargo")
		if model.data.stage=="home" and model.data.day>=4: model.data.power=maxf(0,model.data.power-delta*Household.power_rate(model.data))
		if detail: detail.mark("fixed/power")
		# The due sync publishes after custody reconciliation. Keep wallet
		# settlement here; autosave retains its original pre-save projection.
		var publish_in_sync=net_clock+delta>.1 and autosave_clock+delta<=60
		if publish_in_sync: model.settle_wallet()
		else: public=model.public_view()
		if detail: detail.mark("fixed/public_view_deferred_to_sync" if publish_in_sync else "fixed/public_view")
		autosave_clock+=delta
		if autosave_clock>60: autosave_clock=0; model.save_game()
		if detail: detail.mark("fixed/autosave")
	if trace: trace.mark("authoritative_state")
	net_clock+=delta
	if game.authority and (resolved_slap or released or net_clock>.1):
		net_clock=0
		sync_state(resolved_slap or released)
	elif not game.authority and net_clock>=Walk.INTERVAL:
		net_clock=0
		if is_instance_valid(game.local_player): send_pose(game.local_player)
	if trace: trace.mark("network_state")

func update_doors(delta: float):
	const Separation=preload("res://scripts/campaign/door_separation.gd")
	const BathWindow=preload("res://scripts/campaign/bathroom_window.gd")
	const Shutter=preload("res://scripts/campaign/garage_shutter.gd")
	const Doors=preload("res://scripts/campaign/huaiyin_doors.gd")
	if map_kind=="intake":
		# SAFE-07's original room leaves follow the same deliberate door flags
		# and collision-safe swing as home doors, before bed consent checks.
		for key in safe07.DOORS:
			var pivot=door_pivot(key)
			if not is_instance_valid(pivot): continue
			var opened=bool(public.flags.get(key+"_open",false))
			var angle=float(public.flags.get(key+"_angle",pivot.get_meta("open_angle",PI*.5))) if opened else 0.0
			Separation.advance(self,pivot,angle,delta)
		safe07.hall.update(self,delta)
		return
	if map_kind!="home": return
	for key in door_nodes:
		var pivot=door_pivot(key)
		if not pivot: continue
		var open=public.flags.get(key+"_open",false)
		if key in ["home_door","bath_door"] and _five_day!=null and five_day.refuge.breach.drive_leaf(pivot,key):
			Doors.update_navigation(pivot,open)
			continue
		if not open and residential_life.resident_using_door(key): open=true
		var kind=Layout.base_key(key)
		if kind in ExitGate.Rules.OTHER_EXITS:
			var locked=ExitGate.locked(public,key)
			ExitGate.update(self,key,pivot,locked)
			if locked: open=false
		var motion=pivot.get_meta("door_motion","")
		var angle=float(public.flags.get(key+"_angle",pivot.get_meta("open_angle",PI*.52))) if open else 0.0
		if motion=="bath_window":
			BathWindow.advance(pivot,open,delta)
			continue
		if open and absf(angle)<.1: angle=PI*.52
		if motion=="shutter":
			var target=five_day.night.shutter_target() if key=="garage_front" and five_day.enabled() else -1.0
			Shutter.advance(pivot,open,delta,target,targets.get(key),rides.vehicles)
			Doors.update_navigation(pivot,open)
			continue
		if motion=="sliding":
			Doors.advance_sliding(pivot,open,delta)
			Doors.update_navigation(pivot,open)
			continue
		if motion=="overhead":
			Doors.advance_overhead(pivot,angle,delta)
			Doors.update_navigation(pivot,open)
			continue
		DoorSwing.advance(self,pivot,angle,delta)
		Doors.update_navigation(pivot,open)
		if kind=="home_door":
			for i in range(3):
				var brace=pivot.get_node_or_null("Reinforcement_"+str(i))
				if brace: brace.visible=i<int(Domestic.flags(public,"HouseB").get("reinforcement",0) if Layout.house_for_key(key)=="HouseB" else public.reinforcement)

func rebuild_threat_nav():
	threat_nav.region=Rect2i(-15,-15,55,39); threat_nav.cell_size=Vector2(.5,.5); threat_nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER; threat_nav.update()
	var q=PhysicsShapeQueryParameters3D.new(); var sphere=SphereShape3D.new(); sphere.radius=.25; q.shape=sphere; q.collision_mask=1
	for x in range(-15,40):
		for z in range(-15,24):
			q.transform=Transform3D(Basis.IDENTITY,ORIGIN+Vector3(x*.5,1,z*.5))
			threat_nav.set_point_solid(Vector2i(x,z),not game.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty())
	threat_nav_ready=true

@rpc("any_peer","call_remote","reliable")
func _campaign_ready(epoch: int):
	if epoch!=session_clock_epoch: return
	var id=multiplayer.get_remote_sender_id()
	if not game.authority or not enabled or not game.players.has(id): return
	# A direct facility boot replaces the street's ready set too. Restore
	# the guest's phone and wallet without sending a residential spawn.
	if not active:
		if public.stage=="facility" and is_instance_valid(facility_story):
			ready_peers[id]=true
			social.stamps.erase(id); social.publish()
			phone_power.publish()
		return
	ready_peers[id]=true
	if public.get("five_day",{}).get("event","")=="D5-06":
		five_day.hatch_struggle.waiting.erase(id)
		five_day.hatch_struggle.refresh_crew()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.get_peer(id).set_timeout(32,15000,120000)
	if "--profile-loading" in OS.get_cmdline_user_args(): print("CAMPAIGN_PEER_READY ",id)
	# A pre-ready publish may already have cached this account's signature.
	# Send its baseline before subsequent reliable personal transactions.
	if is_instance_valid(social): social.stamps.erase(id)
	sync_state()
	_restore_pose.rpc_id(id,game.players[id].position,epoch)
	if "--profile-loading" in OS.get_cmdline_user_args(): print("ARRIVAL_SENT t=",Time.get_ticks_msec()," epoch=",epoch)

func network_view(view: Dictionary) -> Dictionary:
	var result=view.duplicate()
	var event=view.get("five_day",{}).get("event","")
	if developer_tools.shared: result["debug_shared"]=true
	result["pause_hands"]=votes.keys()
	if State.FiveDay.active(view):
		result["team_slap"]=slap.snapshot(self)
		result["shoulder_ride"]=shoulders.snapshot()
	result["ride_frames"]=rides.snapshot()
	result["arc_stock"]=Arc.installed()
	if _five_day!=null and five_day.enabled():
		result["exchange"]=five_day.exchange.party
		result["slot_watch"]=five_day.carbon.watch
		result["inbreath"]=five_day.air.snapshot(event)
		if event=="D5-04": result["bath_assault"]=five_day.refuge.breach.snapshot()
		if not five_day.clinks.throwing.is_empty(): result["bottle_cast"]=five_day.clinks.throwing
	result["window_transfer_active"]=_spiderbot!=null and not _spiderbot.window_transfer.is_empty()
	session_clock_sequence+=1
	if event=="D5-06":
		result["hatch_waiting"]=five_day.hatch_struggle.waiting.size()
	elif event=="D5-05":
		result["radio_waiting"]=five_day.refuge_radio.votes()
	result["session_clock"]={"epoch":session_clock_epoch,"sequence":session_clock_sequence,"elapsed":float(game.state.get("elapsed",0))}
	return result

# Used only while serializing a movement packet. Fork just the path to
# historical evidence; the rest is read synchronously by var_to_bytes().
static func motion_day(day: Dictionary) -> Dictionary:
	var world=day.get("world",{})
	var packet=day
	for key in ["group_visit","intrusion"]:
		var clip=world.get(key)
		if not clip is Dictionary or not clip.has("frames"): continue
		if is_same(packet,day):
			packet=day.duplicate()
			packet.world=world.duplicate()
		packet.world[key]=clip.duplicate()
		packet.world[key].erase("frames")
	return packet

func sync_state(reliable: bool=true):
	load("res://scripts/campaign/physical_items.gd").reconcile(self)
	if game.authority: public=model.public_view()
	if game.authority and is_instance_valid(social): social.publish()
	if game.practice: return
	var recipients=game.players.keys().filter(func(id): return id!=1 and ready_peers.has(id))
	if recipients.is_empty(): return
	var positions={}
	var snapshot_view=network_view(public)
	for id in game.players:
		var p=game.players[id]; positions[id]=[p.position,p.yaw,p.pitch,p.flashlight,p.crouching,p.velocity,p.grounded,-1,wardrobe.hidden(p),p.hide_return,p.hide_yaw,p.home_outfit,p.lift_riding,p.lift_offset,p.health,p.downed,p.revive_target,p.revive_progress,access.snapshot(id),p.inventory.snapshot(),wardrobe.cabinets.snapshot(id),p.revive_echo]
		positions[id].append(fence_vault.sessions.get(id,{}))
		positions[id].append(p.trail_revision)
		positions[id].append(vitals.Life.snapshot(p))
		if signatures.poses.has(id): positions[id].append(signatures.poses[id])
	# Each peer receives a baseline in _campaign_ready. If a revision
	# changed outside an explicit action, publish that baseline first too.
	if reliable or published_revision!=int(public.get("revision",0)):
		published_revision=int(public.get("revision",0))
		for id in map_pins.keys():
			if not game.players.has(int(id)): map_pins.erase(id)
		for id in recipients:
			var personal=snapshot_view
			var prints=Adverts.receipts(self,id)
			if not prints.is_empty():
				personal=snapshot_view.duplicate()
				personal["advert_seen"]=prints
			_update.rpc_id(id,personal,positions,paused,failure)
			_map_pin_view.rpc_id(id,map_pins)
	else:
		# Written evidence changes through reliable actions. Frequent packets only
		# carry live simulation fields, so accumulated testimony cannot exceed MTU.
		var live={"revision":int(public.get("revision",0)),"session_clock":snapshot_view.session_clock}
		for key in LIVE_FIELDS:
			if snapshot_view.has(key): live[key]=snapshot_view[key]
		# Historical JPEG evidence is sent with reliable actions/late-join state,
		# never repeated in the movement stream. Receivers retain their clip.
		if live.has("five_day"): live.five_day=motion_day(live.five_day)
		# Late chapters exceed a datagram even without the clips. Use the
		# same compressed delta on the ordered reliable channel, not the
		# entire dialogue / evidence archive ten times per second.
		var raw=var_to_bytes([live,positions,paused,failure])
		var packet=raw.compress(FileAccess.COMPRESSION_DEFLATE)
		for id in recipients:
			if raw.size()>MAX_LIVE_BYTES or packet.size()>MAX_LIVE_BYTES:
				_update.rpc_id(id,snapshot_view,positions,paused,failure)
			elif packet.size()>1200: _large_live_update.rpc_id(id,packet)
			else: _stream_update.rpc_id(id,packet)

@rpc("authority","call_remote","unreliable_ordered",4)
func _stream_update(packet: PackedByteArray):
	if packet.size()>1200: return
	apply_live(packet)

@rpc("authority","call_remote","reliable")
func _large_live_update(packet: PackedByteArray):
	if packet.size()>MAX_LIVE_BYTES: return
	apply_live(packet)

func apply_live(packet: PackedByteArray):
	var decoded=bytes_to_var(packet.decompress_dynamic(MAX_LIVE_BYTES,FileAccess.COMPRESSION_DEFLATE))
	if not decoded is Array or decoded.size()!=4: return
	var live=decoded[0]
	var clock=live.get("session_clock",{})
	if int(clock.get("epoch",-1))!=session_clock_epoch or int(clock.get("sequence",-1))<=received_clock_sequence: return
	# Wait for the corresponding reliable action before merging live fields.
	if int(live.get("revision",0))!=public_revision: return
	# Only the delta encoder intentionally strips frames. A clip whose
	# only field is frames becomes {} on the wire; keep its local record.
	for clip in ["group_visit","intrusion"]:
		var group=live.get("five_day",{}).get("world",{}).get(clip)
		var previous=public.get("five_day",{}).get("world",{}).get(clip,{})
		if group is Dictionary and not group.has("frames") and previous.has("frames"):
			group["frames"]=previous.frames
	var merged=public.duplicate(); merged.merge(live,true)
	_update(merged,decoded[1],decoded[2],decoded[3])

@rpc("authority","call_remote","reliable")
func _update(view: Dictionary,positions: Dictionary,is_paused: bool,failed: bool):
	# After the facility handoff, ordinary Game snapshots own its new clock.
	if not enabled or receiving_boot or (not active and public.get("stage","")=="facility"): return
	if not game.authority and view.has("session_clock"):
		var clock=view.session_clock
		if int(clock.get("epoch",-1))!=session_clock_epoch: return
		var sequence=int(clock.get("sequence",-1)); var elapsed=float(clock.get("elapsed",-1))
		if not is_finite(elapsed) or elapsed<0: return
		if sequence>received_clock_sequence:
			received_clock_sequence=sequence
			game.state.elapsed=maxf(float(game.state.get("elapsed",0)),elapsed)
		else:
			# Reliable evidence may arrive after newer channel-4 motion. Keep
			# that evidence, but never rewind live poses, equipment or the clock.
			if int(view.get("revision",0))<public_revision: return
			view=view.duplicate(true)
			var incoming_clips={}
			for clip in ["group_visit","intrusion"]:
				incoming_clips[clip]=view.get("five_day",{}).get("world",{}).get(clip,{}).get("frames",[])
			for key in LIVE_FIELDS:
				if public.has(key): view[key]=public[key].duplicate(true) if public[key] is Dictionary else public[key]
			for clip in incoming_clips:
				var group=view.get("five_day",{}).get("world",{}).get(clip,{})
				if not group.is_empty() and group.get("frames",[]).is_empty() and not incoming_clips[clip].is_empty(): group["frames"]=incoming_clips[clip]
			view["session_clock"]=public.get("session_clock",clock)
			positions={}; is_paused=paused; failed=failure
	var old_stage=str(public.get("stage","")); var old_day=int(public.get("day",0)); var changed=int(view.get("revision",0))!=public_revision or paused!=is_paused
	public_revision=int(view.get("revision",0))
	var previous_furniture=public.get("furniture_sessions",{})
	if view.has("advert_seen") and is_instance_valid(game.local_player):
		# An older reliable baseline must not erase a just-seen print.
		game.local_player.advert.seen.merge(view.advert_seen)
		view.erase("advert_seen")
	public=view; paused=is_paused; failure=failed
	developer_tools.receive_access(view.get("debug_shared",false))
	if view.has("bottle_cast"):
		if _five_day!=null and five_day.enabled(): five_day.clinks.launch(five_day,view.bottle_cast)
		public.erase("bottle_cast")
	for id in positions:
		# Unreliable motion can arrive after the reliable roster has removed a
		# disconnected member. It must not recreate an unregistered player.
		if not game.roster.has(id): continue
		if not game.players.has(id): game._spawn_player(id)
		var p=game.players[id]; var pose=positions[id]
		if pose.size()>25: signatures.poses[id]=pose[25]
		else: signatures.poses.erase(id)
		furniture.receive(p,previous_furniture.get(str(id),{}),pose[0])
		if pose.size()>17:
			if p.downed!=bool(pose[15]):
				p.position=pose[0]; p.velocity=Vector3.ZERO
				if map_kind=="home" and not pose[12] and not pose[8] and not p.traversing:
					preload("res://scripts/campaign/walking_recovery.gd").patient_transition(p,bool(pose[15]),bool(pose[6]))
			p.health=pose[14]; p.downed=pose[15]; p.revive_target=int(pose[16]); p.revive_progress=pose[17]
			p.revive_echo=int(pose[21]) if pose.size()>21 else -1
			vitals.Life.apply(p,pose[24] if pose.size()>24 else [])
		var was_riding=p.lift_riding
		if was_riding!=bool(pose[12]):
			p.position=pose[0]; p.target_pos=pose[0]
			elevator.transfer(p,bool(pose[12]))
		if not p.local or not was_riding or not p.lift_riding or p.lift_offset.distance_to(pose[13])>.45: p.lift_offset=pose[13]
		if p.hidden!=bool(pose[8]): p.position=pose[0]; p.target_pos=pose[0]; p.velocity=Vector3.ZERO; p.yaw=pose[1]
		if bool(pose[8]): p.yaw=pose[1]
		p.hidden=bool(pose[8]); p.hide_key="home_wardrobe" if p.hidden else ""; p.hide_return=pose[9]; p.hide_yaw=pose[10]; p.home_outfit=clampi(int(pose[11]),0,2); p.collision_mask=0 if p.hidden or p.traversing else 9
		if pose.size()>18: access.c=self; access.receive(id,pose[18],pose[0])
		if pose.size()>19: p.inventory.apply(pose[19])
		if pose.size()>20: wardrobe.cabinets.receive(p,pose[20],pose[0])
		if pose.size()>22: fence_vault.receive(p,pose[22],pose[0])
		if pose.size()>23 and (not p.local or rides.riders.has(id)) and p.trail_revision<pose[23]:
			p.trail_revision=pose[23]
			p.remote_walk.reset()
			var turned=public.get("five_day",{}).get("event","")=="E-01" and p.position.distance_squared_to(pose[0])>16.
			if not p.local and five_day.enabled() and (turned or five_day.seventh.inside(p.position)!=five_day.seventh.inside(pose[0]) or five_day.fuel.passage.inside(p.position)!=five_day.fuel.passage.inside(pose[0])):
				if turned: p.face_yaw(pose[1])
				p.position=pose[0]; p.reset_physics_interpolation()
		# The independent walk channel may already be ahead of this reliable
		# baseline. Keep the inventory and interactions, not its older stride.
		if not p.local and p.remote_walk.through>=0 and p.remote_walk.through>=received_clock_sequence and p.free_remote_walk(): continue
		if p.local and _five_day!=null and five_day.alley.locked(public,id):
			# Reconcile movement predicted during the breaker round trip.
			p.position=pose[0]; p.target_pos=pose[0]; p.velocity=Vector3.ZERO
			p.campaign_pose_history.clear()
		if not p.local: p.target_pos=pose[0]; p.target_yaw=pose[1]; p.pitch=pose[2]; p.flashlight=pose[3]; p.crouching=pose[4]; p.velocity=pose[5]; p.grounded=pose[6]; p.yaw=pose[1]
	shoulders.apply_snapshot(self,positions)
	if _five_day!=null: five_day.air.receive(five_day,positions)
	update_stage()
	rides.receive(positions)
	if public.stage=="facility" and active: enter_facility()
	if failure and modal_key!="failure": open_panel("failure")
	elif old_stage!=public.stage or old_day!=int(public.day): close_panel()
	elif changed and panel.visible and not get_viewport().gui_is_dragging() and modal_key not in ["handbook","pause"]:
		# The lifted handset follows the live circuit itself. Remounting on
		# the answer packet would turn this call into an unsolicited replay.
		if modal_key=="five_evac_record" and five_day.evacuation.record_key=="five_evac_phone": return
		open_panel(modal_key)

# Residential play returns before the facility input loop. Carry the same
# covered-view state with the pose instead of counting a parked view as eyes.
func field_covered(p) -> bool:
	return game.ui_block or game.hud.rules_visible or p.inventory.bag_open or p.monitor or not game.pointer.gameplay() \
		or (is_instance_valid(panel) and panel.visible) or not actions.talking.is_empty()

func refresh_field_focus():
	var now=Time.get_ticks_msec()*.001
	for id in game.players:
		var p=game.players[id]
		if p.local: p.focus_blocked=field_covered(p)
		elif not ready_peers.has(id) or p.trail_accepted_at<0. or now-p.trail_accepted_at>.5:
			p.focus_blocked=true

func send_pose(p):
	if p.lost or not p.wind_lift.is_empty() or p.rail_phase!="" or rides.riders.has(p.peer_id): return
	_pose.rpc_id(1,session_clock_epoch,p.trail_revision,p.position,p.yaw,p.pitch,p.flashlight,p.crouching,p.campaign_pose_history,Engine.get_physics_frames(),field_covered(p))

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _drone_command(epoch: int,motion: Vector3,pan: Vector2,boost: bool):
	var id=multiplayer.get_remote_sender_id()
	if active and ready_peers.has(id): aircraft.steer(id,epoch,motion,pan,boost)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _carriage_stride(epoch: int,axis: Vector2,yaw: float,choice: int):
	var id=multiplayer.get_remote_sender_id()
	if not game.authority or not active or paused or failure or epoch!=session_clock_epoch or not ready_peers.has(id): return
	if _five_day!=null: five_day.evacuation.ride.aisle.accept(five_day.evacuation,id,axis,yaw,choice)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _night_stride(epoch: int,serial: int,axis: Vector2,gaze: Vector2,sprint: bool):
	var id=multiplayer.get_remote_sender_id()
	if not game.authority or not active or paused or failure or epoch!=session_clock_epoch or not ready_peers.has(id): return
	if _five_day!=null: five_day.evacuation.journey.accept(id,serial,axis,gaze,sprint)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _lost_stride(epoch: int,serial: int,axis: Vector2,gaze: Vector2,playing: bool):
	var id=multiplayer.get_remote_sender_id()
	if not game.authority or not active or paused or failure or epoch!=session_clock_epoch or not ready_peers.has(id): return
	if _five_day!=null: five_day.air.lost.accept(id,serial,axis,gaze,playing)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _ride_command(epoch: int,generation: int,move: Vector2,sprint: bool,brake: bool):
	var id=multiplayer.get_remote_sender_id()
	if not active or paused or failure or not ready_peers.has(id): return
	rides.accept(id,epoch,generation,move,sprint,brake)

# Keep the same channel for successive trails, separate from actions and voice.
@rpc("any_peer","call_remote","unreliable_ordered",1)
func _pose(epoch: int,revision: int,pos: Vector3,yaw: float,pitch: float,flashlight: bool,crouch: bool,history: PackedVector3Array,frame: int,covered: bool):
	if game.quitting or not game.authority or not active or paused or failure: return
	var id=multiplayer.get_remote_sender_id()
	if epoch!=session_clock_epoch or not ready_peers.has(id) or not game.players.has(id): return
	var p=game.players[id]
	if p.restrained() or p.rail_phase!="": return
	if revision!=p.trail_revision or not pos.is_finite() or not is_finite(yaw) or not is_finite(pitch): return
	var now=Time.get_ticks_msec()/1000.0
	# Losing focus can stop a sighting immediately. Only an accepted view
	# can restore it; a rejected jump or stale correction cannot.
	if covered: p.focus_blocked=true
	if p.perch.active():
		crouch=false
		if p.perch.rider:
			p.trail_accepted_at=now; p.focus_blocked=covered
			p.yaw=yaw; p.pitch=clampf(pitch,-1.4,1.4)
			return
	if EastSignal.running(model.data.get("five_day",{})) or slap.stunned(self,id) or (_five_day!=null and (five_day.alley.locked(model.data,id) or five_day.refuge.breach.fixed(id) or five_day.medical_care.rest.fixed(model.data.get("five_day",{}),id))):
		# Keep receiving heartbeats without banking travel time or steering
		# the struck body from a packet already in flight at contact.
		p.trail_accepted_at=now; p.focus_blocked=true
		p.motion_guard.travel_credit=0.
		p.velocity=Vector3.ZERO
		p.remote_walk.push(frame,p.position,revision)
		return
	var elapsed=now-p.trail_accepted_at if p.trail_accepted_at>=0 else .1
	var dt=clampf(elapsed,.01,.5)
	if p.trail_accepted_at<0: p.motion_guard.travel_credit=0.
	# Only a carriage stride can move a passenger; ignore world-space trails.
	if p.traversing and five_day.evacuation.ride.active(public) and five_day.evacuation.ride.slot(public,id)>=0:
		p.trail_accepted_at=now
		p.yaw=yaw; p.pitch=clampf(pitch,-1.4,1.4)
		return
	if p.traversing and access.drain(p):
		# A ladder ride lasts longer than the ordinary view heartbeat.
		# Accept focus only, and only near the host's rail. The tokened
		# ladder input still owns motion and gaze, never these walk poses.
		if pos.distance_to(p.position)<=.75:
			p.trail_accepted_at=now
			p.focus_blocked=covered
		return
	if p.downed or wardrobe.hidden(p) or p.traversing or life_view.sleeping or not furniture.session(p.peer_id).is_empty() or fence_vault.pose(p): return
	if p.lift_riding:
		if elevator.accept_motion(p,pos,dt):
			p.trail_accepted_at=now; p.focus_blocked=covered
		p.yaw=yaw; p.target_yaw=yaw; p.pitch=clampf(pitch,-1.4,1.4); p.flashlight=flashlight; return
	var speed=(3.1 if Household.carrying(public,id) else 5.6)*Progression.speed(model.data)
	speed*=p.dev_speed
	if not (p.dev_flying or p.dev_noclip) and map_kind=="home" and boundary.margin(pos)<0 and boundary.margin(p.position)<8 and pos.distance_to(p.position)<=speed*dt+.3:
		boundary.return_player(p); return
	var held=five_day.enabled() and is_finite(five_day.invitation.speed(id))
	var accepted_start=p.target_pos if held else p.position
	# Only the host can change floors. A new trail on the road still has
	# the ordinary speed, capsule sweep, jump and history requirements.
	var permitted=residential_space.contains(self,pos)
	if five_day.enabled() and five_day.fuel.passage.inside(p.position):
		permitted=five_day.fuel.passage.inside(pos) and model.data.five_day.world.get("fuel",{}).has("road")
	if not permitted or not accept_pose_path(p,pos,history,elapsed,speed,now,accepted_start):
		# A single delayed sample can catch up. A broken trail cannot: the
		# client predicts locally and normally ignores its own position in snapshots.
		if p.trail_rejected_at<0: p.trail_rejected_at=now
		elif now-p.trail_rejected_at>=.2:
			p.trail_rejected_at=-1.; p.trail_accepted_at=-1.
			p.trail_revision+=1
			if not held: p.velocity=Vector3.ZERO
			_correct_trail.rpc_id(id,epoch,p.trail_revision,accepted_start)
		return
	p.trail_rejected_at=-1.; p.trail_accepted_at=now; p.focus_blocked=covered
	if not held:
		p.velocity=(pos-p.position)/dt
		p.position=pos
		p.remote_walk.push(frame,pos,revision)
	else: p.remote_walk.reset()
	p.target_pos=pos; p.yaw=yaw; p.target_yaw=yaw; p.pitch=clampf(pitch,-1.4,1.4); p.flashlight=flashlight; p.crouching=crouch

@rpc("authority","call_remote","reliable")
func _correct_trail(epoch: int,revision: int,pos: Vector3):
	if not active or epoch!=session_clock_epoch or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if revision<=p.trail_revision: return
	p.trail_revision=revision
	p.campaign_pose_history.clear()
	if p.downed or p.hidden or p.traversing or p.lift_riding or life_view.sleeping or not furniture.session(p.peer_id).is_empty() or five_day.medical_care.rest.holding() or fence_vault.pose(p): return
	p.position=pos; p.target_pos=pos; p.last_safe=pos; p.velocity=Vector3.ZERO
	send_pose(p)

func accept_pose_path(p,pos: Vector3,history: PackedVector3Array,dt: float,speed: float,now: float,accepted_start: Vector3=Vector3.INF) -> bool:
	var origin=accepted_start if accepted_start.is_finite() else p.position
	if history.size()>32: return false
	if p.dev_flying or p.dev_noclip:
		return p.accept_debug_motion(origin,pos,clampf(dt,.01,.5))
	# A short rolling trail retains physical corner turns and individual stair
	# steps, including across a dropped packet. Authority still checks every
	# capsule sweep and the total travelled distance against elapsed host time.
	var start=0
	for i in history.size():
		if not history[i].is_finite(): return false
		if history[i].distance_squared_to(origin)<.0001: start=i+1
	var trail=history.slice(start)
	if trail.is_empty() or trail[-1].distance_to(pos)>.001: trail.append(pos)
	var distance=0.0; var before=origin
	for at in trail:
		distance+=Vector2(at.x-before.x,at.z-before.z).length(); before=at
	var guard=p.motion_guard
	var window=guard.travel_window(dt,.5)
	if distance>speed*window+.35: return false
	dt=clampf(dt,.01,.5)
	var saved=[guard.air_since,guard.takeoff_y,guard.peak_y,p.grounded]
	before=origin
	for i in trail.size():
		if not guard.accept(p,before,trail[i],dt/trail.size(),speed,now-dt+dt*(i+1)/trail.size()):
			guard.air_since=saved[0]; guard.takeoff_y=saved[1]; guard.peak_y=saved[2]; p.grounded=saved[3]; return false
		before=trail[i]
	guard.spend_travel(window,distance,speed)
	return true

@rpc("authority","call_remote","reliable")
func _door_unstuck(epoch: int,revision: int,pos: Vector3):
	if not enabled or not active or epoch!=session_clock_epoch or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if revision<=p.trail_revision: return
	p.trail_revision=revision
	p.campaign_pose_history.clear()
	if p.hidden or p.traversing or p.lift_riding: return
	load("res://scripts/campaign/door_separation.gd").place(p,pos)
	p.reset_physics_interpolation()

@rpc("authority","call_remote","reliable")
func _boundary_return(pos: Vector3):
	if not enabled or not active or not is_instance_valid(game.local_player): return
	var p=game.local_player; p.position=pos; p.target_pos=pos; p.last_safe=pos; p.velocity=Vector3.ZERO

@rpc("any_peer","call_remote","unreliable_ordered")
func _spider_drive(motion: Vector3):
	if game.authority and active: spiderbot.submit(multiplayer.get_remote_sender_id(),motion)
@rpc("authority","call_remote","reliable")
func _spider_open():
	if active: handbook.open("spiderbot")
@rpc("authority","call_remote","reliable")
func _five_group_replay():
	if active and five_day.enabled(): five_day.group_visit.open_replay()
@rpc("authority","call_remote","reliable")
func _five_intrusion_replay():
	if active and five_day.enabled(): five_day.intrusion.open_replay()
func build_monitor(robot_entry: Button=null):
	if actions.gathering: return
	if public.cameras.is_empty():
		if robot_entry!=null: panel_body.add_child(robot_entry)
		paragraph("尚未安装。到门口、电梯或客厅安装座布设摄像头。"); return
	if not public.cameras.has(channel): channel=public.cameras.keys()[0]
	var toolbar: HBoxContainer
	var stage=panel_body
	if modal_key=="handbook" and handbook.page=="monitor":
		panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
		switchboard=preload("res://scripts/campaign/camera_switchboard.gd").new()
		panel_body.add_child(switchboard); switchboard.build(self)
		stage=switchboard.stage
		toolbar=HBoxContainer.new(); toolbar.add_theme_constant_override("separation",12)
		panel_body.add_child(toolbar); toolbar.add_child(switchboard.hint)
		if robot_entry!=null:
			robot_entry.accessibility_name=robot_entry.text
			robot_entry.text="机器狗镜头" if not public.spiderbot.get("destroyed",false) else "最后位置"
			robot_entry.custom_minimum_size.x=174; robot_entry.size_flags_horizontal=Control.SIZE_FILL
			toolbar.add_child(robot_entry)
			switchboard.robot_view=robot_entry
	else:
		var selector=OptionButton.new()
		selector.custom_minimum_size.y=42; selector.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		panel_body.add_child(selector)
		for key in public.cameras:
			selector.add_item(Layout.camera_label(key) if Layout.active(self) else {"entry":"玄关","elevator":"楼道","living":"客厅"}.get(key,key))
			selector.set_item_metadata(selector.item_count-1,key)
			if key==channel: selector.select(selector.item_count-1)
		selector.item_selected.connect(func(index):
			channel=str(selector.get_item_metadata(index)); open_panel("monitor"))
	update_cameras()
	if not optical_views.has(channel): paragraph("该区域没有可用连接。"); return
	camera_view=optical_views[channel]
	camera_feed=TextureRect.new()
	camera_feed.custom_minimum_size=Vector2(0,220) if toolbar!=null else Vector2(820,225)
	camera_feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	camera_feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	camera_feed.texture=camera_view.get_texture()
	if toolbar!=null:
		camera_feed.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.add_child(camera_feed)
	var online=Household.camera_online(public,channel)
	camera_status=label("在线 · 现场影像" if online else "信号中断 · 请使用低耗能管道和通风观察",18)
	if is_instance_valid(optical_archive) and toolbar!=null:
		var playback=VBoxContainer.new()
		playback.add_theme_constant_override("separation",6)
		stage.add_child(playback)
		optical_archive.build(playback,camera_feed,camera_status)
	else:
		if is_instance_valid(optical_archive): optical_archive.build(panel_body,camera_feed)
		panel_body.add_child(camera_status)
	camera_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS if online else SubViewport.UPDATE_DISABLED
	if five_day.enabled(): five_day.preparation.surveillance.monitor_controls(toolbar)
	update_cameras()

func note_optical_sample(key: String):
	optical_samples[key]=float(public.total_time)
	if is_instance_valid(optical_archive): optical_archive.note_sample(key,public)

func mount_views() -> Dictionary:
	var views={"entry":[Vector3(-1.6,2.3,5.4),Vector3(.5,1.3,7.5)],"elevator":[Vector3(7.5,2.3,8.8),Vector3(-4,1.2,7.7)],"living":[Vector3(4,2.3,4.8),Vector3(-2,1.2,0)]}
	if Layout.active(self): views=Layout.camera_views(self)
	else:
		for key in views: views[key]=[ORIGIN+views[key][0],ORIGIN+views[key][1]]
	return views

func update_cameras():
	if map_kind!="home" or not is_instance_valid(map): return
	var views={}
	var background=[]
	var online=Household.cameras_online(public)
	var environment=device_optical_environment() if not public.cameras.is_empty() else null
	# A historical frame is already an ImageTexture. Keep recording every
	# channel at its normal background cadence while replay is on screen.
	var live_requested=(modal_key in ["monitor","computer"] or modal_key=="handbook" and handbook.page=="monitor" and handbook.phone.device_online("monitor")) and panel.visible
	live_requested=live_requested and (not is_instance_valid(optical_archive) or optical_archive.selected<0)
	for key in public.cameras:
		if not targets.has("camera_"+key): continue
		if not optical_views.has(key):
			# Mount transforms matter only when fitting a lens, not each frame.
			if views.is_empty(): views=mount_views()
			if not views.has(key): continue
			var v=SubViewport.new(); v.size=Vector2i(384,216); v.world_3d=game.get_world_3d(); v.render_target_update_mode=SubViewport.UPDATE_DISABLED; add_child(v)
			# A monitor sees the same walls and openings as the player.
			v.use_occlusion_culling=get_viewport().use_occlusion_culling
			load("res://scripts/campaign/horror_presentation.gd").camera_fx(v,game.horror_fx)
			var cam=Camera3D.new(); cam.name="OpticalCamera"; cam.fov=78; cam.environment=environment; cam.cull_mask=5; v.add_child(cam); cam.position=views[key][0]; cam.look_at(views[key][1]); optical_views[key]=v
			if five_day.enabled() and key=="yard": cam.fov=95
			var camera_target=targets["camera_"+key]
			var housing=CameraMount.build(map,map.to_local(camera_target.global_position),views[key][1],camera_target.get_meta("surface_normal",Vector3.DOWN)); cameras[key]=housing
			home_lighting.prepare_camera(housing,str(key))
			CameraMount.align_lens(cam,housing,views[key][1])
			var base=map.get_node_or_null("CCTVBase_"+key)
			if base: base.hide()
		var v=optical_views[key]
		var optical_camera=v.get_node("OpticalCamera") as Camera3D
		if optical_camera.environment!=environment: optical_camera.environment=environment
		if not online or not Household.camera_online(public,key):
			v.render_target_update_mode=SubViewport.UPDATE_DISABLED
		elif live_requested and key==channel:
			v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			note_optical_sample(str(key))
		else:
			if v.render_target_update_mode==SubViewport.UPDATE_ALWAYS: v.render_target_update_mode=SubViewport.UPDATE_DISABLED
			background.append(key)
	var due=optical_cadence.next(background,optical_samples,float(public.total_time),Engine.get_process_frames())
	if not due.is_empty():
		optical_views[due].render_target_update_mode=SubViewport.UPDATE_ONCE
		note_optical_sample(due)
	for key in optical_views.keys():
		if not public.cameras.has(key):
			optical_views[key].queue_free(); optical_views.erase(key); optical_samples.erase(key)
			if is_instance_valid(optical_archive): optical_archive.remove_channel(str(key))
			if cameras.has(key): cameras[key].queue_free(); cameras.erase(key)
			var base=map.get_node_or_null("CCTVBase_"+key)
			if base: base.show()
	if is_instance_valid(camera_status):
		online=Household.camera_online(public,channel)
		var recording="后台录制中" if is_instance_valid(optical_archive) and optical_archive.selected>=0 else "录制中"
		camera_status.text=recording if online else "失联    /    %s 秒前的画面"%maxi(0,int(float(public.total_time)-float(optical_samples.get(channel,public.total_time)))) if optical_samples.has(channel) else "失联    /    无画面"

func clear_optics():
	if is_instance_valid(optical_archive): optical_archive.clear()
	for v in optical_views.values(): v.queue_free()
	optical_views.clear(); optical_samples.clear(); optical_cadence=Cadence.new(); camera_view=null; cameras.clear()

func enter_facility(save_entry: bool=true):
	var by_lift=map_kind=="intake" and public.has("safe07_dispatch")
	var arriving_car=safe07.transfer.cabin if by_lift else null
	var departure={}
	if by_lift:
		# Lower-floor play does not tick the intake's transcript clock.
		# Retire that overlay with the intercom; keep its phone log intact.
		dialogue_audio.pending.clear()
		dialogue_audio.interrupt_presentation()
		actions.textbox.hide(); actions.transcript_until=0
		var origin=safe07.transfer.global_position
		for p in game.players.values():
			var at=p.global_position if game.authority or p.local else p.target_pos
			departure[p.peer_id]=at-origin
	shoulders.reset(self)
	# Build the facility's walkable grid when it first becomes the playable
	# world, never in the residential arrival frame. Ordinary shifts are unchanged.
	game.state.erase("facility_entry")
	if game.state.erase("residential_entry"): game._refresh_round_navigation.call_deferred()
	if game.authority: spiderbot.release(0)
	if _spiderbot!=null: _spiderbot.reset()
	survival.cooldowns.clear()
	developer_tools.reset(true)
	votes.clear()
	active=false; paused=false; close_panel(); ui.hide()
	if map_kind=="intake": game.campaign_loading.crossing("facility","SAFE-07 交接区",by_lift)
	# The whole reception is retiring. Sever its thermal registry once,
	# before node_removed would prune those sources one at a time.
	if is_instance_valid(map) and is_instance_valid(handbook.phone.camera_app):
		handbook.phone.camera_app.discard_prepared(map)
	game.world.show(); game.hud.canvas.show(); game.guidance.set_process(true)
	game.local_player.camera.environment=null
	game.local_player.avatar.hide(); mesh_layers(game.local_player.avatar,1)
	if is_instance_valid(map): map.queue_free()
	map=null; map_kind=""
	clear_optics()
	for i in range(game.players.size()):
		var p=game.players.values()[i]
		var row=Vector3((i%4-1.5)*.65,0,floorf(i/4.0))
		if by_lift:
			# Opposed landings: preserve each rider's place and view *in the car*.
			var at=departure[p.peer_id]
			if preload("res://scripts/campaign/safe07_transfer.gd").aboard(at,true):
				at=Vector3(-at.x,at.y,-at.z)
			else:
				at=row+Vector3.BACK*1.32
			p.yaw=wrapf(p.yaw+PI,-PI,PI); p.target_yaw=p.yaw
			p.position=preload("res://scripts/campaign/dispatch_car.gd").LANDING+at
			p.velocity=Vector3.ZERO
			if game.authority: p.position_revision+=1
			p.campaign_pose_history.clear()
			p.reset_physics_interpolation()
		else: p.position=game.world.layout.SPAWN+row
		p.target_pos=p.position; p.last_safe=p.position
		p.remote_walk.reset()
		p.motion_guard.travel_credit=0.; p.trail_rejected_at=-1.
	if game.authority:
		game.state.elapsed=0; game.state.remaining=1800
		game.state["campaign_custody"]=public.custody.duplicate(true)
		game.state["campaign_neighbors"]=public.saved_neighbors.duplicate()
		game.state["campaign_evidence_count"]=public.evidence.size()
		for p in game.players.values(): p.battery=100
	if by_lift:
		game.state.elapsed=0.
		game.state["campaign_mode"]=true
		game.state["intake_arrival"]={"count":game.players.size()}
	if is_instance_valid(facility_story): facility_story.dispose()
	facility_story=load("res://scripts/campaign/facility_story.gd").new(); facility_story.game=game; facility_story.chapter=self; add_child(facility_story)
	facility_story.setup(arriving_car)
	if not game.authority: return
	if not model.data.has("facility_snapshot"):
		if save_entry: facility_story.checkpoint()
	elif not facility_story.restore():
		# Never checkpoint the just-built, empty scene over a rejected resume.
		enabled=false
		game.return_menu()
		game.hud.notify("设施存档读取失败，已保留原进度。",8)

func facility_hold(p,key: String,delta: float) -> bool:
	return facility_story.hold(p,key,delta) if enabled and not active and is_instance_valid(facility_story) else false

func apply_completed_result(view: Dictionary,arrival: bool=false):
	var receipt=Closeout.present(view)
	receipt.premiere=receipt.premiere and arrival
	game.state["campaign_closeout"]=receipt
	game.state.result="success"
	game.state.result_reason=preload("res://scripts/campaign/five_day_evacuation_checks.gd").departure_story(view)
	game.state.shift_grade=receipt.grade
	game.state["campaign_summary"]=receipt.summary

func record_ending(success: bool,reason: String):
	if not enabled or not game.authority: return
	if success:
		model.data.stage="complete"; model.data.outcome=reason; model.data.route=game.state.get("campaign_route","elevator"); model.data.rescues=model.data.saved_neighbors.size()
		var receipt=Closeout.at_completion(game.subway.closed_doors_receipt,game.state)
		if receipt.is_empty(): model.data.erase("facility_closeout")
		else: model.data["facility_closeout"]=receipt
		model.save_game()
		apply_completed_result(model.data,true)
	else: model.data.stage="facility"; model.save_game()
