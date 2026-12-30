extends "res://scripts/floor_qa.gd"
const TerminalFace=preload("res://scripts/campaign/terminal_display.gd")
const Caps=preload("res://scripts/pad_caps.gd")

func find_approach(key: String) -> bool:
	var at=game.world.targets[key].position
	for x in range(-5,6):
		for z in range(-5,6):
			var pos=Levels.ground(roundf(at.x*2)*.5+x*.5,roundf(at.z*2)*.5+z*.5)
			var cell=game.reachable_cell(pos)
			if Vector2(pos.x,pos.z).distance_to(Vector2(cell)*.5)>.1: continue
			if game.world.layout.at(pos).id=="holding": continue
			pose(pos,at)
			if game._near(game.local_player,key) and game.local_player.aim_target()==key:
				approaches[key]=pos; return true
	return false

func held(key: String,seconds: float):
	var p=game.local_player
	for i in range(ceili(seconds/.05)):
		game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":true,"target":p.aim_target()})
		game._tick_players(.05)
		game.state.elapsed+=.05

func service_screens(p):
	var s=game.state
	var panels=game.world.terminals
	var initial=p.battery
	check(find_approach("charge"),"dock_reachable_above_counter")
	p.battery=80.
	held("charge",.4); panels.charge.sync(game)
	check(panels.charge.engaged and is_equal_approx(panels.charge.progress,p.battery/100.),"dock_uses_personal_battery")
	held("charge",1.); panels.charge.sync(game)
	check(p.battery==100. and panels.charge.detail.text=="已充满","dock_stops_at_capacity")
	game._accept_input(p.peer_id,{"hold":false,"pitch":p.pitch})
	game._tick_players(.05); p.battery=initial
	check(find_approach("radio"),"broadcast_reachable_above_counter")
	game.request_action("extra","radio"); panels.radio.sync(game)
	check(panels.radio.status.text=="待开播","broadcast_tracks_pending_noise")
	s.elapsed+=game.expedition.SOUND_DELAY
	game.expedition.tick(.05); panels.radio.sync(game)
	check(s.noise_active and panels.radio.status.text=="广播中","broadcast_tracks_live_noise")
	s.elapsed+=game.expedition.SOUND_SPAN
	game.expedition.tick(.05); panels.radio.sync(game)
	check(not s.noise_active and panels.radio.status.text=="复位中","broadcast_tracks_cooldown")
	check(find_approach("coffee"),"coffee_reachable_above_spout")
	game.request_action("extra","coffee"); panels.coffee.sync(game)
	check(p.coffee_until>s.elapsed and s.coffee_next>s.elapsed and panels.coffee.status.text=="已出杯","dispenser_confirms_actual_buff")
	s.elapsed+=game.expedition.SOUND_DELAY
	game.expedition.tick(.05); panels.radio.sync(game)
	check(panels.radio.status.text!="广播中","dispenser_noise_is_not_another_broadcast")
	s.elapsed=maxf(s.radio_next,s.noise_until)
	game.expedition.tick(.05); panels.radio.sync(game)
	check(panels.radio.status.text=="就绪","broadcast_ready_after_reset")

func _ready():
	output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "res://qa/shift-probe"
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--shift-net-host") or game.boot_args.has("--shift-net-client"):
		await shift_network(); return
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	for key in game.world.doors:
		game.world.doors[key].opened=true; game.state.doors[key]=true
	await wait(.7); game._build_navigation()
	game.roster[77]={"name":"救援测试员","role":3,"skin":p.skin}
	game._spawn_player(77)
	var ally=game.players[77]; ally.set_physics_process(false)
	check(find_approach("rescue"),"rescue_panel_accessible")
	var reader=game.world.terminals.rescue
	var was_active=Caps.active; var was_cursor=Caps.cursor
	Caps.cursor=false; Caps.active=false; reader.sync(game)
	check(reader.plate==TerminalFace.Plate.KEY and reader.keycap.visible and reader.keycap.text=="E","identity_ready_has_keyboard_cap")
	Caps.active=true; reader.sync(game)
	check(reader.keycap.text=="RT" and reader.action.text=="查验本人身份","identity_key_switch_does_not_rewrite_caption")
	Caps.active=was_active; Caps.cursor=was_cursor; reader.sync(game)
	var initial_exposure=p.exposure
	var releases=game.state.rescues
	p.exposure=76. # Above passive recovery; an empty hold cannot heal.
	reader.inquire(game)
	check(reader.engaged and reader.status.text=="核验中","empty_station_reads_local_identity")
	check(reader.plate==TerminalFace.Plate.SCAN and not reader.keycap.visible,"identity_scan_hides_input")
	held("rescue",.85); reader.sync(game)
	check(reader.detail.text=="个人暴露度" and reader.status.text=="76%" and reader.action.text.begins_with(game.ROLES[p.role]),"identity_uses_real_role_and_exposure")
	check(reader.plate==TerminalFace.Plate.BADGE and reader.face.get_shader_parameter("strip_map")==TerminalFace.Readings,"identity_badge_uses_receipt_art")
	held("rescue",3.65)
	check(p.exposure==76. and game.state.rescues==releases and p.hold_progress==0.,"empty_station_does_not_bank_a_release")
	p.exposure=initial_exposure
	game.capture_player(ally)
	held("rescue",.65); reader.sync(game)
	check(ally.captured and reader.engaged and is_equal_approx(reader.progress,p.hold_progress/game.expedition.rescue_time(p)),"occupied_station_tracks_hold")
	check(reader.plate==TerminalFace.Plate.DOWN and reader.keycap.visible and reader.face.get_shader_parameter("strip_map")==TerminalFace.Actions,"release_pressed_art_tracks_real_hold")
	game._accept_input(p.peer_id,{"hold":false,"target":"","pitch":p.pitch})
	game._tick_players(.05); reader.sync(game)
	check(ally.captured and reader.progress==0.,"interrupted_scan_returns_to_ready")
	check(reader.plate==TerminalFace.Plate.KEY and reader.keycap.visible,"interrupted_release_restores_key")
	held("rescue",4.5)
	reader.sync(game)
	check(reader.status.text=="已解封" and game.state.rescues==releases+1,"one_release_receipt")
	check(reader.plate==TerminalFace.Plate.DONE and not reader.keycap.visible,"release_receipt_is_not_a_second_action")
	check(not ally.captured,"actual_hold_rescues_teammate",p.hold_progress)
	# Capturing a player with a container open must not strand the bag lock.
	p.inventory.bag_open=true; game.capture_player(p); game.release_player(p)
	game.capture_player(ally); find_approach("rescue"); held("rescue",4.5)
	check(not ally.captured,"rescued_player_can_rescue_again_after_bag_capture",p.inventory.bag_open)
	service_screens(p)
	for key in ["supply_6","supply_9"]:
		p.inventory.bag_open=false; p.inventory.action_until=0
		check(find_approach(key),"fuse_box_accessible_"+key)
		p.hold_progress=0; held(key,2.1)
		check(p.storage_key==key,"hold_opens_fuse_container_"+key,p.storage_key)
		check(game.state.containers[key].items.get("fuse",0)==1,"fuse_generated_"+key)
		var before=p.inventory.amount("fuse",p)
		game.storage.action(p,"container_transfer","take:"+key+":fuse:1")
		check(p.storage_key.is_empty() and not p.inventory.bag_open and p.inventory.amount("fuse",p)==before,"selecting_a_fuse_only_closes_the_bag_"+key)
		game.hud.backpack.close(false)
		var yaw=p.yaw; p.yaw+=PI
		game.storage.action(p,"container_collect",key)
		check(p.inventory.amount("fuse",p)==before,"looking_away_cannot_take_fuse_"+key)
		p.yaw=yaw
		game.storage.action(p,"container_collect",key)
		check(p.inventory.amount("fuse",p)==before+1 and not p.has_meta("physical_container"),"immediate_aimed_E_takes_one_fuse_"+key,p.inventory.amount("fuse",p))
	check(game.state.team_fuses==2,"both_fuses_taken_through_storage")
	game.release_player(ally)
	await wait(.15)
	var packet_angle=wrapf(ally.yaw+1.37,-PI,PI)
	game._accept_input(ally.peer_id,{"pos":ally.last_safe,"revision":ally.position_revision,"yaw":packet_angle,"pitch":.21})
	check(is_equal_approx(ally.yaw,packet_angle) and is_equal_approx(ally.pitch,.21),"remote_physic_aim_matches_accepted_view")
	for key in game.facilities.JOBS:
		check(find_approach(key),"facility_accessible_"+key)
		p.inventory.action_until=0; held(key,7)
		check(not game.state.facility_done.get(key,false),"facility_requires_power_"+key)
	game.state.power_done=true
	find_approach("facility_outlet"); held("facility_outlet",5)
	check(not game.state.facility_done.get("facility_outlet",false),"outlet_requires_inlet")
	for key in game.world.wing.RELAY_POS:
		find_approach(key); held(key,5)
		check(not game.state.wing_relays[key],"relay_requires_local_facility_"+key)
	for key in game.facilities.JOBS:
		find_approach(key); p.hold_progress=0
		var duration=game.facilities.JOBS[key].duration
		if key in ["facility_dense","facility_hub"]:
			var screen=game.world.terminals[key]
			held(key,duration*.5); screen.sync(game)
			check(screen.engaged and is_equal_approx(screen.progress,.5),"live_work_progress_"+key)
			held(key,duration*.5+.2); screen.sync(game)
			check(not screen.engaged and screen.progress==1.,"work_receipt_"+key)
		else: held(key,duration+.2)
		check(game.state.facility_done.get(key,false),"held_facility_completes_"+key)
	var reward=game.state.remaining
	find_approach("facility_dense"); held("facility_dense",7)
	check(game.state.remaining==reward,"optional_time_reward_cannot_be_farmed")
	check(game.state.monitor_clean.size()==8,"hub_calibration_cleans_all_channels")
	for key in game.world.wing.RELAY_POS:
		find_approach(key); held(key,4.2)
	check(game.world.wing.complete(),"facility_chain_unlocks_all_relays")
	game.guidance.refresh()
	check(not game.guidance.entries.any(func(job): return job.key.begins_with("facility_") or job.key.begins_with("relay_")),"completed_tasks_leave_guidance")
	game.state.power_done=false; game.state.fuses_installed=false; game.state.team_fuses=0
	game.state.containers.supply_0.items.fuse=2; game.guidance.refresh()
	check(game.guidance.entries.any(func(job): return job.key=="supply_0"),"guidance_tracks_fuses_moved_to_another_box")
	game.state.containers.supply_0.items.fuse=0
	game.capture_player(p); await wait(.15)
	check(game.spectator.active and game.spectator.target_id==77,"capture_enters_teammate_spectator")
	check(game.spectator.camera.current and not p.camera.current,"spectator_owns_render_camera")
	var prisoner_position=p.position
	ally.position=Vector3(0,0,8); ally.rotation.y=.7; ally.pitch=.3
	await wait(.15)
	check(game.spectator.camera.global_position.distance_to(ally.position+Vector3(0,1.64,0))<.05,"spectator_follows_teammate")
	check(absf(game.spectator.camera.global_rotation.x-.3)<.02,"spectator_pitch_matches_teammate")
	check(p.position==prisoner_position,"spectating_never_moves_captive_body")
	game.hud.notice_until=0; await shot("03-spectator")
	ally.hidden=true; ally.hide_yaw=1.1; await wait(.1)
	check(game.spectator.camera.cull_mask==1048571 and not game.spectator.lamp.visible,"spectator_respects_locker_view")
	ally.hidden=false
	game.capture_player(ally); await wait(.1)
	check(game.spectator.target_id==0 and p.camera.current,"no_alive_target_returns_to_custody_view")
	game.release_player(ally); await wait(.1)
	game.roster[78]={"name":"另一位同事","role":3,"skin":p.skin}; game._spawn_player(78)
	game.spectator.cycle(1); await wait(.1)
	check(game.spectator.target_id==78,"spectator_switches_target")
	game.players[78].queue_free(); game.players.erase(78); await wait(.15)
	check(game.spectator.target_id==77,"spectator_recovers_on_disconnect")
	game.release_player(p); await wait(.15)
	check(not game.spectator.active and p.camera.current and not p.inventory.bag_open,"rescue_restores_camera_and_unblocks_interactions")
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"rescue_does_not_steal_mouse")
	game.state.power_done=false; game.state.team_fuses=0; game.state.containers.supply_6.items.fuse=1
	find_approach("supply_6"); game.guidance.refresh(); game.guidance.selected="supply_6"; game.guidance.update_route()
	game.hud.notice_until=0; await wait(.2); await shot("01-fuse-guidance")
	p.inventory.action_until=0; game.storage.open(p,"supply_6"); await wait(.2)
	check(game.hud.backpack.visible and game.hud.backpack.storage_view.selected==5,"fuse_box_auto_selects_actual_fuse")
	await shot("02-fuse-transfer"); game.storage.close(p); game.hud.backpack.close(false)
	game.hud.rules_visible=true; game.hud.journal_page=2; await wait(.2); await shot("04-task-journal")
	game.hud.rules_visible=false
	game.state.power_done=true
	for key in game.facilities.JOBS:
		find_approach(key); await wait(.1); await shot("facility-"+key)
	game.subway.begin()
	check(not game.subway.active() and not game.world.targets.has("metro_depart"),"standalone_shift_cannot_enter_campaign_platform")
	finish("shift-report")

func until_ack(label: String,seconds: float=9):
	var deadline=Time.get_ticks_msec()+int(seconds*1000)
	while not net_acks.has(label) and Time.get_ticks_msec()<deadline: await wait(.05)
	check(net_acks.has(label),"client_ack_"+label,net_acks)

@rpc("authority","call_remote","reliable")
func test_pose(pos: Vector3,key: String):
	var p=game.local_player
	p.set_physics_process(false)
	pose(pos,game.world.targets[key].position)

func shift_network():
	if game.boot_args.has("--shift-net-client"):
		game.display_name="联机救援员"
		game.join_game(OS.get_environment("FLOOR_PROTOCOL_TEST_ENDPOINT") if OS.has_environment("FLOOR_PROTOCOL_TEST_ENDPOINT") else "127.0.0.1")
		var deadline=Time.get_ticks_msec()+115000; var stage=""
		while not net_done and Time.get_ticks_msec()<deadline:
			await wait(.05)
			if not is_instance_valid(game.local_player): continue
			var p=game.local_player; var next=game.state.get("shift_test","")
			p.set_physics_process(false)
			if next=="rescue_host":
				Input.action_press("interact")
				if not game.players[1].captured and stage!=next:
					Input.action_release("interact"); stage=next
					check(true,"client_actual_e_rescues_host"); acknowledge.rpc_id(1,next)
			elif next=="spectate" and p.captured and game.spectator.active and stage!=next:
				Input.action_release("interact"); stage=next
				check(game.spectator.target_id==1 and game.spectator.camera.current,"client_spectates_host_after_capture")
				check(not p.inventory.bag_open,"captured_client_bag_cleared_by_server")
				acknowledge.rpc_id(1,next)
			elif next=="released" and not p.captured and not game.spectator.active and stage!=next:
				stage=next
				check(p.camera.current and not p.inventory.bag_open,"client_rescue_restores_camera_and_bag_state")
				acknowledge.rpc_id(1,next)
			elif next in ["supply_6","supply_9"] and stage!=next:
				if p.storage_key!=next: Input.action_press("interact")
				elif game.hud.backpack.visible and game.hud.backpack.container==next:
					Input.action_release("interact")
					check(game.hud.backpack.storage_view.selected==5,"remote_fuse_autoselected_"+next)
					var key=InputEventKey.new(); key.physical_keycode=KEY_E; key.pressed=true
					game.hud.backpack.input(key)
					await wait(.45)
					check(game.storage.intent(p,next).get("item","")=="fuse" and game.state.containers[next].items.fuse==1,"remote selection shows pending physical piece "+next)
					key.keycode=KEY_E; Input.parse_input_event(key)
					await wait(.1)
					var release=InputEventKey.new(); release.physical_keycode=KEY_E; release.keycode=KEY_E; Input.parse_input_event(release)
					await wait(.5)
					check(game.state.containers[next].items.get("fuse",0)==0,"remote_gui_takes_fuse_"+next)
					game.hud.backpack.close(false); stage=next; acknowledge.rpc_id(1,next)
			elif next.begins_with("facility_") and stage!=next:
				Input.action_press("interact")
				if game.state.facility_done.get(next,false):
					Input.action_release("interact"); stage=next
					game.guidance.refresh()
					check(not game.guidance.entries.any(func(job): return job.key==next),"remote_completed_facility_leaves_guidance_"+next)
					acknowledge.rpc_id(1,next)
		check(net_done,"remote_test_completed")
		Input.action_release("interact"); finish("shift-client"); return
	game.host_game(); var deadline=Time.get_ticks_msec()+20000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_real_network_peers")
	if game.roster.size()!=2: finish("shift-host"); return
	game.start_round(7707); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	await wait(.7)
	for key in game.world.doors: game.world.doors[key].opened=true; game.state.doors[key]=true
	await wait(.7); game._build_navigation()
	var id=game.players.keys().filter(func(peer): return peer!=1)[0]; var ally=game.players[id]
	find_approach("rescue")
	var at=p.position
	ally.position=at; ally.target_pos=at; ally.last_safe=at
	test_pose.rpc_id(id,at,"rescue"); await wait(.3)
	p.inventory.bag_open=true; game.capture_player(p); game.state.shift_test="rescue_host"
	await until_ack("rescue_host")
	check(not p.captured and not p.inventory.bag_open,"host_released_by_remote_hold")
	ally.inventory.bag_open=true; game.capture_player(ally); game.state.shift_test="spectate"
	await until_ack("spectate")
	find_approach("rescue"); Input.action_press("interact"); await wait(4.7); Input.action_release("interact")
	check(not ally.captured,"host_actual_e_rescues_remote_teammate")
	game.state.shift_test="released"; await until_ack("released")
	for key in ["supply_6","supply_9"]:
		find_approach(key); at=p.position
		ally.position=at; ally.target_pos=at; ally.last_safe=at
		test_pose.rpc_id(id,at,key); await wait(.2); game.state.shift_test=key
		await until_ack(key)
	check(game.state.team_fuses==2,"network_shared_fuses_exactly_two")
	game.state.power_done=true
	for key in ["facility_office","facility_cold","facility_inlet","facility_outlet"]:
		find_approach(key); at=p.position
		ally.position=at; ally.target_pos=at; ally.last_safe=at
		test_pose.rpc_id(id,at,key); await wait(.3); game.state.shift_test=key
		await until_ack(key)
	check(game.facilities.ready_for("relay_pump") and game.facilities.ready_for("relay_office") and game.facilities.ready_for("relay_ward"),"remote_facility_chain_unlocks_all_relays")
	stop_client.rpc_id(id); await wait(.5); finish("shift-host")
