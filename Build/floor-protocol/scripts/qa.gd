extends Node

var game: Node
var checks: Array=[]
var failed=0
var frames: Array=[]
var output_dir="res://qa"

func check(condition: bool,name: String,detail: String=""):
	checks.append({"name":name,"passed":condition,"detail":detail})
	if not condition: failed+=1
	print("QA_", "PASS " if condition else "FAIL ",name," ",detail)

func wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

func screenshot(name: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var image=get_viewport().get_texture().get_image()
	image.save_png(output_dir.path_join(name+".png"))
	print("SCREENSHOT ",name)

const SectionProbe=preload("res://scripts/section_probe.gd")
func pose(pos: Vector3,look: Vector3):
	SectionProbe.face(game.local_player,pos,look)

func approach(key: String,with_path:=false) -> bool:
	var hit=SectionProbe.find(game,key,with_path)
	check(not hit.is_empty(),"reachable_"+key,str(hit))
	return not hit.is_empty()

func settle():
	var until=game.local_player.inventory.action_until
	if until>game.state.elapsed: await wait(until-game.state.elapsed+.09)

func key(code: int,pressed: bool):
	var event=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
		output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.8)
	await screenshot("01-menu")
	game.hud.open_modal("cast")
	await wait(.4)
	check(game.hud.modal_controls.get_child(0).cells.size()==81,"employee_grid_81_normal_skins")
	await screenshot("18-character-gallery")
	game.hud.close_modal()
	game.start_solo()
	# Disable spontaneous events only for isolated regressions; night_qa drives
	# the real director through its warning, hunt and recovery transitions.
	game.director.automatic=false
	game.monsters.automatic=false
	game.state.rules=["bell","crouch"]
	game.hud.rules_visible=false
	game.hud.notice_until=0
	await wait(.3)
	var p=game.local_player
	check(game.players.size()==1,"single_player_created")
	check(game.world.targets.size()>=9,"all_interactions_present",str(game.world.targets.keys()))
	approach("reception",true)
	pose(game.world.layout.SPAWN,game.world.layout.SPAWN+Vector3(0,1.64,-4))
	await screenshot("02-corridor")
	var start=p.position
	Input.action_press("forward")
	await wait(1.0)
	Input.action_release("forward")
	await wait(.15)
	var distance=p.position.distance_to(start)
	check(distance>2.5 and distance<3.25,"walk_speed_and_braking","distance="+str(distance))
	check(Vector2(p.velocity.x,p.velocity.z).length()<.2,"movement_stops_promptly")
	# Walk into the stainless guide rail beside the inbound lock.
	pose(Vector3(-4,0,6),Vector3(-4,1.64,2))
	Input.action_press("right")
	await wait(1.1)
	Input.action_release("right")
	check(p.position.x< -2.26 and p.position.x> -3.5,"wall_collision",str(p.position))
	game.request_action("check_visit")
	check(not game.state.visitor_checked,"remote_interaction_rejected")
	approach("reception")
	await wait(.25)
	check(p.aim_target()=="reception","reception_raycast_target",p.aim_target())
	key(KEY_E,true)
	await wait(.15)
	key(KEY_E,false)
	check(game.reception.talking and game.hud.modal.is_empty(),"E_opens_face_to_face_reception")
	await screenshot("03-reception")
	game.request_action("submit_visit","admit")
	check(game.state.visitor_index==0,"must_verify_before_admission")
	for i in range(game.state.visitor_required):
		game.request_action("check_visit")
		check(game.state.visitor_checked,"visitor_uv_check_"+str(i))
		game.request_action("crosscheck_visit")
		var correct="admit" if game.director.visitor_valid() else "reject"
		game.request_action("submit_visit",correct)
	check(game.state.reception_done,"reception_complete")
	game.reception.finish(true)
	approach("security")
	await wait(.2)
	check(p.aim_target()=="security","security_raycast_target",p.aim_target())
	key(KEY_E,true)
	await wait(.15)
	key(KEY_E,false)
	check(p.monitor and p.stationary_monitor,"fixed_monitor_open")
	var battery=p.battery
	await wait(.5)
	check(absf(p.battery-battery)<.1,"fixed_monitor_free_power")
	await screenshot("04-monitor")
	game.toggle_monitor()
	game.toggle_monitor()
	check(p.monitor and not p.stationary_monitor,"portable_monitor_open")
	await wait(.5)
	check(p.battery<battery-.2,"portable_monitor_drains_battery")
	game.request_action("verify","0")
	check(game.state.verified==1,"physical_lamp_verification")
	game.toggle_monitor()
	await load("res://scripts/content_qa.gd").new().run(self)
	await load("res://scripts/orders_qa.gd").new().run(self)
	approach("door_power")
	await wait(.15)
	game.request_action("door","door_power")
	await wait(.7)
	check(game.world.doors.door_power.opened,"power_door_opens")
	approach("power",true)
	await wait(.2)
	check(p.aim_target()=="power","power_raycast_target",p.aim_target())
	await settle()
	game.request_action("inventory_equip","fuse")
	await settle()
	for slot in 2:
		game.request_action("install_fuse")
		await settle()
		check(int(game.state.get("fuses_inserted",0))==slot+1,"installed_"+str(slot))
	game.field_devices.cabinet.inspection.begin()
	await screenshot("05-power")
	for digit in game.state.sequence:
		game.request_action("repair_digit",str(digit))
		await wait(1.02)
	check(game.state.power_done,"power_calibration_complete")
	game.field_devices.cabinet.inspection.dismiss()
	approach("door_archive")
	await wait(.15)
	game.request_action("door","door_archive")
	await wait(.7)
	approach("archive")
	await wait(.2)
	check(p.aim_target()=="archive","archive_raycast_target",p.aim_target())
	key(KEY_E,true)
	await wait(3.25)
	key(KEY_E,false)
	check(game.state.archive_done,"archive_hold_to_collect")
	await screenshot("06-archive")
	for relay in game.world.wing.RELAY_POS:
		for job in game.facilities.DEPENDENCIES[relay]:
			approach(job)
			await settle()
			key(KEY_E,true)
			await wait(game.facilities.JOBS[job].duration+.45)
			key(KEY_E,false)
			await wait(.14)
			check(game.state.facility_done.get(job,false),"completed_"+job)
		approach(relay)
		await wait(.15)
		check(p.aim_target()==relay,"relay_raycast_"+relay,p.aim_target())
		key(KEY_E,true)
		await wait(4.25)
		key(KEY_E,false)
		check(game.state.wing_relays[relay],"relay_actual_hold_"+relay)
	approach("archive")
	check(game.objectives_done(),"all_objectives_complete")
	await load("res://scripts/night_qa.gd").new().run(self)
	# Host rule adjudication through actual movement at the sensor arch.
	var arch=game.world.layout.GATE
	pose(arch+Vector3.BACK*.83,arch+Vector3.UP*1.64+Vector3.FORWARD)
	p.exposure=0
	p.gate_inside=false
	Input.action_press("forward")
	await wait(.26)
	Input.action_release("forward")
	check(p.exposure>20,"crouch_rule_sensor_detects_violation",str(p.exposure))
	game.capture_player(p)
	check(p.captured and p.position.x<-3,"capture_moves_to_holding")
	game.release_player(p)
	check(not p.captured and p.exposure<25,"rescue_restores_identity")
	# A teammate is a scene fixture here; the separate network suite uses real clients.
	game.roster[99]={"name":"救援测试员工","role":3}
	game._spawn_player(99)
	game.capture_player(game.players[99])
	approach("rescue")
	await wait(.2)
	check(p.aim_target()=="rescue","rescue_raycast_target",p.aim_target())
	key(KEY_E,true)
	await wait(4.3)
	key(KEY_E,false)
	check(not game.players[99].captured,"actual_hold_releases_teammate")
	game.players[99].queue_free()
	game.players.erase(99)
	game.roster.erase(99)
	game.state.rules=[]
	game.nav_ready=true
	game.capture_player(p)
	game.release_player(p)
	# Old footage contains a historical state, not a static decoration.
	check(game.history.size()>28,"surveillance_history_recorded",str(game.history.size()))
	game.state.elapsed=30
	game.state.polluted_channel=3
	p.monitor=true
	p.stationary_monitor=false
	p.channel=3
	pose(Vector3(0,0,14),Vector3(0,1.6,11))
	await wait(.3)
	await screenshot("07-corrupted-feed")
	p.monitor=false
	game.state.rules=[]
	# Capture dropped the real dossier earlier. Recover it through the raycast.
	approach("dossier")
	await wait(.2)
	check(p.aim_target()=="dossier","dropped_dossier_raycast",p.aim_target())
	key(KEY_E,true)
	await wait(1.05)
	key(KEY_E,false)
	check(game.state.case_carrier==p.peer_id,"dossier_recovered_after_capture")
	await settle()
	if p.inventory.equipped!="case":
		game.request_action("inventory_equip","case")
		await settle()
	approach("exit")
	await wait(.25)
	check(p.aim_target()=="exit","exit_raycast_target",p.aim_target())
	key(KEY_E,true)
	await wait(3.25)
	key(KEY_E,false)
	check(game.phase=="playing" and game.state.elevator_called and game.state.case_delivered,"elevator_requires_wait_after_delivery")
	await screenshot("21-elevator-wait")
	await wait(18)
	key(KEY_E,true)
	await wait(2.25)
	key(KEY_E,false)
	check(game.phase=="result" and game.state.result=="success","complete_round_escape")
	await screenshot("08-result")
	# A closer real-engine view for visual review of the NPC and lighting.
	game.phase="playing"
	game.hud.show_game()
	game.hud.notice_until=0
	game.nav_ready=false
	game.state.warden=Vector3(0,0,12.4)
	game.state.warden_yaw=0
	pose(Vector3(0,0,15.3),Vector3(0,1.95,12.4))
	await wait(.5)
	await screenshot("09-monster-era-corridor")
	pose(Vector3(-18.76,-4.2,-10.38),Vector3(-22.13,-2.73,-13.))
	game.state.mimic_active=false
	await wait(.4)
	await screenshot("14-medical-overview")
	pose(Vector3(26.85,0,-4.14),Vector3(20.98,1.27,-6.87))
	await wait(.4)
	await screenshot("15-breakroom-overview")
	pose(Vector3(-32.87,-8.4,-11.28),Vector3(-38.06,-7.21,-13.47))
	await wait(.4)
	await screenshot("16-equipment-overview")
	game.state.reception_done=false
	pose(Vector3(-9,0,12.54),game.world.reception_npc.global_position+Vector3.UP*1.5)
	await wait(.4)
	await screenshot("17-staff-model")
	var usage={}
	collect_usage(game,usage)
	var report={"checks":checks,"failed":failed,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_video_adapter_name(),"asset_usage":usage,"fps_samples":frames}
	var file=FileAccess.open(output_dir.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print("QA_COMPLETE failed=",failed)
	get_tree().quit(1 if failed else 0)

func collect_usage(node: Node,usage: Dictionary):
	if node.has_meta("asset_key"):
		var key=node.get_meta("asset_key")
		usage[key]=int(usage.get(key,0))+1
	for child in node.get_children(): collect_usage(child,usage)

func _process(_delta):
	if game.phase=="playing" and Engine.get_frames_drawn()%30==0:
		frames.append({"fps":Engine.get_frames_per_second(),"frame_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000,"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
