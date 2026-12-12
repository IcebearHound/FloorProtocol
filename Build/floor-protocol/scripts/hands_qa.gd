extends Node

var game: Node
var output_dir="res://qa/hands-v061"
var checks: Array=[]
var failed=0
var frame_times: Array=[]
var sample=false
var last_tick=0

func check(ok: bool,label: String):
	checks.append({"name":label,"passed":ok})
	if not ok: failed+=1
	print("HANDS_","PASS " if ok else "FAIL ",label)

func settle(seconds: float=.35):
	await get_tree().create_timer(seconds).timeout

func shot(label: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(label+".png"))

func _process(_delta):
	var tick=Time.get_ticks_usec()
	if sample and last_tick>0: frame_times.append((tick-last_tick)/1000.0)
	last_tick=tick

func alignment(label: String):
	var p=game.local_player; var a=p.arm_motion
	check(not p.held_arms.visible and p.held_arms.get_child_count()==0,label+"_no_first_person_arm_geometry")
	check((a.light_obstructed or p.lamp.position.distance_to(p.held_light.transform*a.LENS)<.0005) and p.lamp.basis.z.dot(p.held_light.basis.z.normalized())>.9999,label+"_beam_follows_lens")
	check((-p.held_light.basis.z).normalized().dot(Vector3.FORWARD)>.95,label+"_flashlight_faces_forward")

func concealed(label: String):
	var p=game.local_player
	check(not p.held_light.visible and not p.held_arms.visible and not p.held_detector.visible and not p.arm_motion.overlay.visible,label+"_no_floating_equipment")
	check(p.arm_motion.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,label+"_render_paused")

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.state.rules=[]; game.state.elapsed=200.0; game.state.next_overheat=999.0
	game.hud.notice_until=0
	var p=game.local_player
	p.position=Vector3(.5,0,12); p.yaw=0; p.pitch=0
	await settle(.6)
	check(p.held_light.get_meta("asset_key")=="equipment/machined_flashlight","detailed_flashlight_scene_loaded")
	check(p.held_arms.get_child_count()==0,"first_person_arms_removed")
	check(p.arm_motion.viewport.find_world_3d()!=p.get_world_3d(),"viewmodel_has_separate_depth_buffer")
	check(p.arm_motion.surface.mouse_filter==Control.MOUSE_FILTER_IGNORE,"viewmodel_does_not_intercept_hud_input")
	check(p.arm_motion.viewport.size==Vector2i(get_viewport().get_visible_rect().size),"viewmodel_matches_logical_resolution")
	check(p.arm_motion.viewport.mesh_lod_threshold==0.0,"viewmodel_retains_finger_geometry")
	alignment("idle"); await shot("01-idle")
	p.pitch=-1.35; await settle()
	alignment("look_down"); await shot("02-look-down")
	p.pitch=1.35; p.yaw=1.2; await settle()
	alignment("look_up"); await shot("03-look-up")
	p.pitch=0; p.yaw=0; p.position=game.world.layout.SPAWN
	Input.action_press("forward"); Input.action_press("sprint")
	await settle(.5)
	check(p.velocity.length()>4.0,"sprint_controls_unchanged")
	alignment("sprint"); await shot("04-sprint")
	last_tick=Time.get_ticks_usec(); sample=true; await settle(2.5); sample=false
	Input.action_release("forward"); Input.action_release("sprint")
	Input.action_press("crouch"); await settle()
	check(p.crouching and p.camera.position.y<1.15,"crouch_controls_unchanged")
	alignment("crouch"); await shot("05-crouch")
	Input.action_release("crouch")
	p.detector=true; p.emf_until=6.0; await settle(.6)
	check(p.held_detector.visible,"scan_countdown_works_after_200_seconds")
	var face=p.held_detector.basis.y.normalized()
	check(face.dot((-p.held_detector.position).normalized())>.6,"detector_display_faces_player")
	check(p.held_detector.position.z<-.3,"detector_visible_in_front_of_camera")
	alignment("scan"); await shot("06-detector")
	game.expedition.tick(6.1); await settle()
	check(not p.held_detector.visible,"expired_scan_stows_detector")
	p.task_hold=true; await settle(.5)
	alignment("repair"); await shot("07-repair")
	p.task_hold=false
	Input.action_press("badge"); await settle()
	check(p.arm_motion.item_models.badge.visible,"badge_model_displayed"); await shot("08-badge")
	Input.action_release("badge"); await settle()
	game.toggle_monitor(); await settle()
	check(not p.held_detector.visible,"monitor_stows_detector"); await shot("09-monitor")
	game.toggle_monitor(); await settle()
	check(not p.held_arms.visible and p.held_light.visible and not game.pointer.engaged,"monitor_restores_equipment_without_recapturing_pointer")
	p.position=game.world.targets.hide_archive.position+Vector3(0,-1.28,.7); p.last_safe=p.position
	game.request_action("extra","hide_archive"); await settle()
	check(p.hidden,"locker_entry_succeeds")
	concealed("locker"); await shot("10-locker")
	game.request_action("extra","hide_archive"); await settle()
	check(not p.hidden and not p.held_arms.visible,"locker_exit_restores_hands")
	p.position=Vector3(1.20,0,12); p.yaw=-PI/2; p.pitch=-.15
	await settle(); alignment("near_wall"); await shot("11-near-wall")
	var to_lamp=PhysicsRayQueryParameters3D.create(p.camera.global_position,p.lamp.global_position,1)
	check(p.get_world_3d().direct_space_state.intersect_ray(to_lamp).is_empty(),"light_origin_does_not_cross_wall")
	p.detector=true; p.emf_until=6
	p.death_until=game.state.elapsed+1.6; p.death_source=p.global_position+Vector3(0,1.6,-1)
	await settle(); check(not p.held_arms.visible and not p.held_detector.visible,"execution_stows_equipment"); await shot("12-execution")
	check(not p.lamp.visible,"execution_stows_spotlight")
	p.death_until=0; p.captured=true; await settle()
	concealed("captured")
	p.captured=false; p.detector=false; p.emf_until=0; p.flashlight=false
	p.position=Vector3(.5,0,12); p.yaw=0; p.pitch=0
	await settle(); check(not p.lamp.visible and p.held_light.visible,"flashlight_off_keeps_physical_prop")
	await shot("13-flashlight-off")
	# Restart and resize exercise signal ownership, not just the first spawn.
	var old_surface=p.arm_motion.surface
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	await settle(.5)
	check(not is_instance_valid(old_surface),"restart_frees_previous_overlay")
	get_viewport().size_changed.emit(); await settle()
	p=game.local_player
	check(p.arm_motion.viewport.size==Vector2i(get_viewport().get_visible_rect().size),"new_player_resize_callback_valid")
	check(not p.held_arms.visible and p.held_light.visible,"restart_builds_valid_hands")
	var performance={}
	if not frame_times.is_empty():
		frame_times.sort()
		var sum=0.0
		for ms in frame_times: sum+=ms
		performance={"method":"Time.get_ticks_usec between rendered process callbacks; sprint; 2.5 seconds","frames":frame_times.size(),"average_fps":1000.0/(sum/frame_times.size()),"p95_ms":frame_times[int(frame_times.size()*.95)],"max_ms":frame_times[-1]}
	var report={"release":"0.6.2","renderer":RenderingServer.get_current_rendering_method(),"resolution":str(get_viewport().size),"headless":DisplayServer.get_name()=="headless","failed":failed,"checks":checks,"frame_sample":performance}
	FileAccess.open(output_dir.path_join("hands-report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print("HANDS_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)
