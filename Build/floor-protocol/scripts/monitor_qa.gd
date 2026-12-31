extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

var game: Node
var checks: Array=[]
var failed=0
var skipped: Array=[]
var output_dir="res://qa/monitor-v06"

func check(ok: bool,label: String):
	checks.append({"name":label,"passed":ok})
	if not ok: failed+=1
	print("MONITOR_", "PASS " if ok else "FAIL ",label)

func advance(seconds: float):
	game.state.elapsed+=seconds
	game.monitoring.tick(seconds)
	game.monitoring.cache.clear()
	await get_tree().process_frame
	await get_tree().process_frame

func screenshot(label: String):
	if DisplayServer.get_name()=="headless": return
	game.hud.notice_until=0
	await get_tree().create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(label+".png"))

func click(at: Vector2,key: int=MOUSE_BUTTON_LEFT):
	var event=InputEventMouseButton.new()
	event.position=game.hud.canvas.get_global_transform_with_canvas()*at
	event.global_position=event.position
	event.button_index=key
	event.pressed=true
	get_viewport().push_input(event,true)
	await get_tree().process_frame
	event=event.duplicate()
	event.pressed=false
	get_viewport().push_input(event,true)
	await get_tree().process_frame

func tap(code: int):
	for down in [true,false]:
		var key=InputEventKey.new()
		key.keycode=code; key.physical_keycode=code; key.pressed=down
		Input.parse_input_event(key)
		await get_tree().process_frame

func deliver_pose(p,changes: Dictionary):
	var state=game.state.duplicate()
	state.doors=game.Sliding.pack(game.world,state.doors)
	var poses=game._player_snapshots()
	poses[p.peer_id].merge(changes,true)
	var raw=var_to_bytes([state,poses])
	var payload=PackedByteArray()
	payload.resize(8)
	payload.encode_u32(0,raw.size()); payload.encode_u32(4,game.last_snapshot_sequence+1)
	payload.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	game._apply_snapshot(payload)

func interrupted_links(p,desk: Vector3):
	var s=game.state
	var station={"monitor":true,"stationary":true}
	var away=game.world.layout.SPAWN
	var count=p.inventory.counts.terminal
	p.position=desk; p.inventory.counts.terminal=0; p.battery=0.
	game._accept_input(p.peer_id,station)
	game.request_action("verify","0")
	check(p.monitor and p.stationary_monitor and s.monitor_probes.has(0) and p.battery==0.,"hardwired_probe_needs_neither_terminal_nor_charge")
	p.inventory.counts.terminal=count; p.battery=10.; p.position=away
	game.request_action("monitor_scan","4")
	check(not p.monitor and not p.stationary_monitor and not s.radar_scans.has(4) and p.battery==10.,"late_desk_action_cannot_spend_portable_charge")
	game._accept_input(p.peer_id,station)
	check(not p.monitor and not p.stationary_monitor,"stale_desk_pose_cannot_fall_back_to_mobile")
	game._accept_input(p.peer_id,{"monitor":true})
	p.inventory.counts.terminal=0
	game.request_action("monitor_scan","4")
	check(not p.monitor and not s.radar_scans.has(4) and p.battery==10.,"terminal_lost_between_pose_and_action")
	p.inventory.counts.terminal=count
	game.toggle_monitor()
	game.request_action("monitor_scan","4")
	game.request_action("monitor_alert","4")
	check(s.radar_scans.has(4) and p.battery==0. and not p.monitor and s.monitor_marks.is_empty(),"final_paid_scan_stands_but_followup_mark_is_rejected")
	await advance(.1)
	check(not game.hud.monitor_panel.visible and not game.pointer.blocked(),"empty_terminal_releases_panel_and_pointer")
	p.position=desk
	game._accept_input(p.peer_id,station)
	deliver_pose(p,{"downed":true})
	check(p.downed and not p.monitor and not p.stationary_monitor,"guest_knockdown_revokes_desk_before_next_pose")
	deliver_pose(p,{"downed":false})
	game._accept_input(p.peer_id,station)
	deliver_pose(p,{"captured":true})
	check(p.captured and not p.monitor and not p.stationary_monitor,"guest_custody_revokes_desk_before_next_pose")
	deliver_pose(p,{"captured":false})
	check(not p.monitor and not game.pointer.blocked(),"release_does_not_reopen_guest_desk")

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	# The boot loader keeps the entire game disabled while warming the
	# menu. A SceneTree timer can expire before the very first HUD tick.
	while not game.can_process(): await get_tree().process_frame
	game.selected_difficulty=2
	game.start_solo()
	game.set_physics_process(false)
	game.director.automatic=false
	game.monsters.automatic=false
	game.state.rules=[]
	var p=game.local_player
	p.set_physics_process(false)
	var m=game.monitoring
	var s=game.state
	await get_tree().create_timer(.3).timeout
	for ch in range(8): check(m.region(m.ANCHORS[ch])==ch,"coverage_anchor_"+str(ch))
	# One plumb line passes through three distinct channels at the same XZ.
	check(m.region(Vector3(-24,0,-5.5))==3 and m.region(Vector3(-24,-4.2,-5.5))==6 and m.region(Vector3(-24,-8.4,-5.5))==2,"three_channels_on_one_plumb_line")
	check(m.region(Vector3(30,0,-13))==4 and m.region(Vector3(30,-4.2,-13))==5 and m.region(Vector3(30,-8.4,-13))==7,"east_wing_coverage")
	check(m.region(game.world.targets.security.position)==0,"security_room_has_monitor_coverage")
	check(m.region(Vector3(-27,-8.4,-22))==-1 and m.region(Vector3(-24,-12.6,-5.5))==-1,"no_impossible_coverage")
	for key in ["power","security","supply_8","archive","reception","exit","relay_office","relay_ward","relay_pump"]:
		var pos=game.world.targets[key].position
		check(m.region(pos)>=0 and m.DECKS[m.region(pos)]==Levels.number(pos),"channel_matches_"+key)
	p.battery=100
	p.channel=1
	var desk=game.world.targets.security.position*Vector3(1,0,1)+Vector3(0,0,1.34)
	p.position=desk
	p.monitor=false
	game.request_action("verify","1")
	check(s.verified==0,"closed_terminal_cannot_operate")
	var entry_cursor=Input.mouse_mode
	game.toggle_monitor()
	await advance(.1)
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"monitor_releases_cursor")
	check(game.hud.monitor_panel.visible and game.hud.feed.visible,"dashboard_and_feed_visible")
	game.request_action("verify","999")
	check(s.verified==0 and p.battery==100,"invalid_channel_rejected")
	game.request_action("verify","1")
	check(s.verified==1 and p.battery==92,"portable_probe_costs_eight_percent")
	check(m.lamp_visible(1),"probe_illuminates_live_feed")
	game.request_action("verify","1")
	check(s.verified==1 and p.battery==92,"probe_spam_does_not_charge_again")
	await advance(3.1)
	check(m.probe_status(1)=="回灯一致","live_roundtrip_reports_consistency")
	await screenshot("01-live-dashboard")
	await advance(21)
	check(m.probe_status(1)=="核验已过期","verification_expires")
	s.pollution=true; s.polluted_channel=1
	s.replay_time=s.elapsed-7
	s.replay_entities=[{"pos":Vector3(-5.5,0,8),"type":"player","peer":p.peer_id,"moving":false,"badge":false}]
	p.position=m.ANCHORS[1]+Vector3(0,0,.7); p.badge=true
	m.cache.clear()
	var replay=m.feed(1)
	check(replay.entities[0].pos==Vector3(-5.5,0,8),"replay_retains_recorded_position")
	check(not replay.entities[0].badge and replay.entities[0].label=="未举证","replay_does_not_leak_live_badge")
	check(replay.time==s.replay_time,"replay_uses_recorded_timestamp")
	check(replay.count==2,"intrusion_included_in_count_and_map")
	game.request_action("verify","1")
	check(not m.lamp_visible(1),"replay_cannot_forge_physical_lamp")
	await advance(3.1)
	check(m.probe_status(1)=="回灯失配","stale_recording_fails_roundtrip")
	await advance(12)
	await screenshot("02-replay-detected")
	var charge=p.battery
	game.request_action("monitor_purge","1")
	check(p.battery==charge-6 and m.reboot_left(1)>5,"purge_charges_and_disconnects")
	check(m.feed(1).offline and m.feed(1).entities.is_empty(),"reboot_hides_all_positions")
	await screenshot("03-reconnecting")
	await advance(6.1)
	check(m.available(1) and not m.corrupted(1),"purge_restores_current_signal")
	check(m.feed(1).entities.any(func(e): return e.pos==p.position and e.badge),"restored_signal_reads_current_badge")
	await advance(35)
	check(m.corrupted(1),"per_channel_clean_window_expires")
	s.pollution=false
	p.badge=false
	s.monsters[0].pos=m.ANCHORS[2]
	s.mimic_active=true; s.mimic=m.ANCHORS[2]+Vector3.RIGHT; s.mimic_started=s.elapsed
	m.cache.clear()
	check(m.feed(2).odd==1,"abnormal_monster_posture_is_detected")
	check(m.feed(2).entities.any(func(e): return e.pos==s.mimic and not e.odd),"mimic_is_not_automatically_identified")
	p.channel=2
	game.request_action("monitor_alert","2")
	check(s.monitor_marks.size()==1 and s.monitor_marks[p.peer_id].danger,"danger_mark_is_authoritative")
	var oldmark=s.monitor_marks[p.peer_id].duplicate()
	game.request_action("monitor_alert","3")
	check(s.monitor_marks[p.peer_id]==oldmark,"shared_mark_rate_limit")
	await advance(3.1)
	game.request_action("monitor_task","2:exit")
	check(s.monitor_marks[p.peer_id]==oldmark,"cross_channel_forged_task_rejected")
	var jobs=m.tasks(2)
	check(not jobs.is_empty(),"actual_unfinished_tasks_present")
	var job=jobs[0]
	game.request_action("monitor_task","2:"+job.key)
	check(s.monitor_marks[p.peer_id].target==job.key and s.monitor_marks[p.peer_id].pos==game.world.targets[job.key].position,"task_mark_matches_real_facility")
	check(m.tasks(1).any(func(task): return task.key=="reception"),"uncompleted_reception_listed")
	s.reception_done=true
	check(not m.tasks(1).any(func(task): return task.key=="reception"),"completed_task_disappears")
	if not s.has("double_entry"):
		for i in range(6):
			if s.orders[i].active and not s.orders[i].seen:
				var key="order_note_"+str(i)
				var c=m.region(game.world.targets[key].position)
				check(m.tasks(c).any(func(task): return task.key==key and "尚未" in task.detail),"unknown_order_keeps_solution_hidden_"+str(i))
	p.stationary_monitor=true
	p.position=Vector3(0,0,12)
	var before=s.monitor_lure_next
	s.power_done=true
	game.request_action("monitor_lure","4")
	check(s.monitor_lure_next==before,"remote_cannot_spoof_fixed_console")
	p.position=desk
	game._accept_input(p.peer_id,{"monitor":true,"stationary":true})
	check(p.monitor and m.fixed(p),"operator_is_at_the_physical_security_desk")
	s.power_done=false
	game.request_action("monitor_lure","4")
	check(s.monitor_lure_next==before,"lure_requires_power")
	s.power_done=true
	game.request_action("monitor_lure","4")
	check(s.noise_at==s.elapsed+3 and s.noise_pos==m.ANCHORS[4],"speaker_drives_real_noise_system")
	var lure_next=s.monitor_lure_next
	game.request_action("monitor_lure","5")
	check(s.monitor_lure_next==lure_next and s.noise_pos==m.ANCHORS[4],"speaker_cooldown_is_shared")
	await advance(3.1)
	game.expedition.tick(.01)
	check(s.noise_active,"delayed_lure_starts_playback")
	# An actual listener follows the navigation path toward the remote source.
	var listener=s.monsters[0]
	listener.kind="listener"; listener.pos=Vector3(30,0,-6); listener.home=0; listener.mode="walk"
	var old_position=listener.pos
	var old_distance=listener.pos.distance_to(s.noise_pos)
	game.monsters.automatic=true
	for i in range(12): game.monsters.tick(.15)
	game.monsters.automatic=false
	check(listener.pos!=old_position and listener.pos.distance_to(s.noise_pos)<old_distance,"listener_moves_toward_remote_lure")
	p.channel=4
	await screenshot("04-fixed-speaker")
	# Physical clicks and wheel input exercise the real resizable Control.
	if DisplayServer.get_name()!="headless":
		await click(Vector2(128,132+72+63*5+20))
		check(p.channel==5,"mouse_selects_channel")
		await click(Vector2(450,350),MOUSE_BUTTON_WHEEL_DOWN)
		check(p.channel==6,"wheel_selects_next_channel")
	else:
		skipped.append_array(["mouse_selects_channel", "wheel_selects_next_channel"])
		p.channel=6
	await advance(40)
	check(s.monitor_marks.is_empty(),"old_team_mark_expires")
	var oldcharge=p.battery
	game.request_action("verify","6")
	check(p.battery==oldcharge,"nearby_fixed_probe_is_free")
	for code in [KEY_8,KEY_V,KEY_Q]: await tap(code)
	check(p.channel==7,"keyboard_switches_channel")
	check(s.monitor_probes.get(7,{}).get("result","")=="pending","V_key_starts_real_probe")
	check(s.monitor_marks.get(p.peer_id,{}).get("ch",-1)==7,"Q_key_marks_selected_channel")
	var panel=game.hud.monitor_panel
	if DisplayServer.get_name()=="headless": panel.radar_mode=true
	else: await click(panel.position+Vector2(1160,590))
	check(panel.radar_mode and panel.KEYS.monitor_scan=="V" and panel.KEYS.monitor_reveal=="C","radar_keys_match_the_two_visible_commands")
	var verified=s.verified
	await tap(KEY_V)
	check(s.radar_scans.get(7,{}).get("pending",false) and s.verified==verified,"radar_V_samples_instead_of_repeating_video_verification")
	await advance(2.6)
	await tap(KEY_C)
	check(s.radar_reveal_next>s.elapsed and m.available(7) and p.battery==oldcharge,"radar_C_pulses_instead_of_rebooting_the_fixed_line")
	if DisplayServer.get_name()!="headless":
		await click(Vector2(48+1190,132+31))
		check(not p.monitor,"close_button_returns_to_world")
		await advance(.1)
		check(not game.pointer.blocked() and Input.mouse_mode==entry_cursor,"closing_restores_entry_cursor_without_forcing_capture")
	else:
		skipped.append_array(["close_button_returns_to_world", "closing_restores_entry_cursor_without_forcing_capture"])
		game.toggle_monitor()
	p.monitor=true; p.hidden=true
	var old=s.verified
	game.request_action("verify","5")
	check(s.verified==old,"hidden_operator_cannot_send_commands")
	p.hidden=false; p.captured=true
	game.request_action("verify","5")
	check(s.verified==old,"captured_operator_cannot_send_commands")
	p.captured=false
	p.monitor=false; p.death_until=s.elapsed+1
	game.toggle_monitor()
	check(not p.monitor,"execution_cannot_be_obscured_by_monitor")
	p.death_until=0
	game.monitoring.reset()
	check(s.monitor_marks.is_empty() and s.monitor_probes.is_empty() and s.monitor_lure_next==0,"new_round_resets_operator_state")
	await interrupted_links(p,desk)
	var file=FileAccess.open(output_dir.path_join("monitor-report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failed":failed,"skipped":skipped,"renderer":RenderingServer.get_current_rendering_method(),"resolution":str(get_viewport().size),"logical_resolution":str(get_viewport().get_visible_rect().size)},"  "))
	print("MONITOR_COMPLETE checks=",checks.size()," failed=",failed)
	get_tree().quit(0 if failed==0 else 1)
