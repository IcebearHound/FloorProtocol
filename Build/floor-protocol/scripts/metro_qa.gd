extends "res://scripts/floor_qa.gd"

# Only the movement drill injects focus. Never give an off-screen QA
# process desktop capture; the real chat/focus tests still run unchanged.
class OffscreenInput extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

func press_local(key: int):
	game.pointer.focused=true
	var event=InputEventKey.new(); event.physical_keycode=key; event.keycode=key; event.pressed=true; Input.parse_input_event(event)
	await get_tree().process_frame
	event=InputEventKey.new(); event.physical_keycode=key; event.keycode=key; Input.parse_input_event(event)
	await get_tree().process_frame

func finish(name: String="metro-report"):
	FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE).store_string(JSON.stringify({"release":game.VERSION,"renderer":RenderingServer.get_current_rendering_method(),"checks":checks,"failed":failed},"  "))
	print("METRO_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func ready_docked():
	game.state.elapsed+=8; game.subway.tick(8); await wait(.8)

func hold_at(key: String,pos: Vector3):
	pose(pos,game.world.targets[key].position)
	game.local_player.inventory.action_until=0
	check(game.local_player.aim_target()==key,"aim_"+key,game.local_player.aim_target())
	game.subway.hold(game.local_player,key,2.1)

func verify_all():
	var p=game.local_player
	await hold_at("metro_register",Vector3(-5.9,0,60.5))
	for actor in game.state.metro.actors:
		await hold_at("person_n"+str(actor.id),actor.pos+Vector3(1.5,0,0))
	await wait(.1)

func inspect_all():
	for item in [["metro_lights",45.0],["metro_destination",52.0],["metro_window",49.0]]:
		await hold_at(item[0],Vector3(-.55,0,item[1]))

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--metro-net-host") or game.boot_args.has("--metro-net-client"):
		await network(); return
	check(game.world.has_node("MetroPlatform/Train/MetroPSXCar"),"real_library_train_in_editable_scene")
	check(not game.subway.enabled and not game.world.targets.has("metro_depart"),"station_inactive_during_floor_chapter")
	await shot("00-main-menu")
	game.start_metro_demo(); game.set_physics_process(false)
	game.local_player.set_physics_process(false); game.hud.notice_until=0
	var metro=game.subway; var p=game.local_player
	check(metro.active() and game.state.metro.stage=="arriving","demo_enters_subway_chapter")
	check(p.position.z>60 and p.position.x<0,"lift_transports_player_to_platform",p.position)
	check(metro.refs.leaves.size()==6,"all_three_train_entries_have_sliding_leaf_pairs")
	var glass_count=0
	for mesh in metro.refs.train.get_node("MetroPSXCar").get_children():
		if not mesh is MeshInstance3D: continue
		for i in range(mesh.mesh.get_surface_count()):
			var material=mesh.get_active_material(i)
			if material is StandardMaterial3D and material.resource_name=="MetroWindowGlass" and material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA: glass_count+=1
	check(glass_count>=20,"windows_and_door_panes_use_visible_alpha_glass",glass_count)
	pose(Vector3(-3.5,0,61),Vector3(3.4,1.8,52)); await wait(.3); await shot("01-train-arriving")
	await ready_docked()
	check(game.state.metro.stage=="docked" and metro.doors_amount==1,"train_arrives_then_opens_doors")
	for z in [45,52,59]: check(game.clear_line(Vector3(.65,1.3,z),Vector3(3.1,1.3,z)),"physical_train_door_clear_"+str(z))
	check(metro.unsafe_train(),"first_train_contains_observable_anomaly")
	pose(Vector3(-4.3,0,58.2),Vector3(2,1.45,50)); await wait(.25); await shot("02-platform-and-train")
	# Early departure and remote spoofed interaction must not change the chapter.
	metro.hold(p,"metro_depart",3)
	check(game.state.metro.stage=="docked","remote_departure_rejected")
	await inspect_all()
	check(game.state.metro.inspected.size()==3,"three_physical_inspections_recorded")
	for variant in range(3):
		game.state.metro.facts={"destination":"回收站" if variant==0 else "南出口","red_lights":variant==1,"window_shadow":variant==2}
		game.hud.notice_until=0
		pose(Vector3(-.5,0,[52,45,49][variant]),Vector3(2.2,1.5,[52,45,49][variant])); await wait(.3)
		check(metro.unsafe_train(),"anomaly_blocks_safe_outcome_"+str(variant))
		if variant==1: check(metro.refs.indicators[1].material_override==game.world.mats.red_emit,"red_light_fault_has_visible_panel_indicator")
		if variant==2:
			check(metro.refs.silhouette.visible and is_instance_valid(metro.reflection) and metro.reflection.animated_bones>=10,"window_anomaly_has_actual_visible_geometry")
			check(not metro.reflection.is_in_group("dialogue_actors") and metro.reflection.find_children("*","CollisionObject3D",true,false).is_empty(),"reflection_is_not_a_boarding_target")
		await shot("03-anomaly-"+str(variant))
	await hold_at("metro_skip",Vector3(-4.45,0,52.8))
	check(game.state.metro.cycle==2 and game.state.metro.inspected.is_empty(),"reject_train_resets_car_inspections")
	await ready_docked()
	await hold_at("metro_skip",Vector3(-4.45,0,52.8)); await ready_docked()
	check(game.state.metro.cycle==3 and not metro.unsafe_train(),"safe_train_available_by_third_service")
	await inspect_all()
	var fake=game.state.metro.actors[0]
	check(fake.skin==game.players[fake.claim].skin and fake.name==game.players[fake.claim].name_tag,"impostor_copies_actual_teammate_skin_and_name")
	pose(Vector3(-1.2,0,49),fake.pos+Vector3(0,1.5,0))
	game.state.elapsed+=2
	game.request_action("say","我先去检查车头，等一下再上车。")
	check(game.state.speech.has("p1"),"player_text_emits_authoritative_bubble")
	var count=game.speech.pending.size()
	game.request_action("say","spam")
	check(game.state.speech.p1.text!="spam" and game.speech.pending.size()==count,"speech_rate_limit_rejects_spam")
	game.state.elapsed+=5; game.speech.tick(5); await wait(.25)
	check(game.state.speech.values().any(func(v): return v.text=="我先去检查车头，等一下再上车。" and v.name!=game.local_player.name_tag) or game.state.speech.size()>1,"nearby_npc_repeats_human_dialogue")
	game.speech.emit_line("n0",fake.name,"我和你一起上车。别再查了。")
	await wait(.2); await shot("04-impostor-speech")
	check(game.speech.bubbles.has("n0") and game.speech.bubbles.n0.visible,"world_space_npc_bubble_visible")
	var saved=fake.pos; fake.pos=Vector3(-9,0,49); await wait(.15)
	check(not game.speech.bubbles.n0.visible,"dialogue_does_not_show_through_wall")
	fake.pos=saved
	game.speech.open(); await wait(.15); await shot("05-player-dialogue-input")
	check(game.ui_block and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"chat_input_releases_cursor_and_blocks_movement")
	check(game.speech.quotes.get_child(2).caption==game.speech.QUICK[2],"nearby_speech_uses_boarding_phrases")
	game.speech.close(); check(not game.ui_block and not game.pointer.engaged,"closing_chat_does_not_steal_mouse")
	await verify_all()
	check(game.state.metro.actors[0].verified=="invalid" and game.state.metro.actors[0].mode=="flee","live_check_rejects_forged_identity")
	check(game.state.metro.actors[-1].verified=="valid","legitimate_npc_has_valid_transfer_signature")
	check(metro.actors.values().all(func(v): return v.animated_bones>=10 and v.animation.has_animation("motion/walk") and v.animation.has_animation("motion/bag_hold")),"all_new_npcs_have_skeletal_movement_and_item_poses")
	check(game.state.metro.verified.get("p1",false),"real_player_self_registration")
	p.inventory.action_until=0
	var original_pointer=game.pointer
	game.pointer=OffscreenInput.new(); game.pointer.game=game
	pose(Vector3(-.4,0,52),Vector3(5,1.64,52)); game.pointer.engaged=true; game.pointer.focused=true; p.set_physics_process(true)
	Input.action_press("forward")
	for frame in roundi(1.45*Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if frame in [2,30,75]:
			print("METRO_WALK ",p.position," current=",p.velocity," input=",Input.is_action_pressed("forward")," gameplay=",game.pointer.gameplay()," block=",game.ui_block," bag=",p.inventory.bag_open," unfocusable=",game.get_window().unfocusable)
	Input.action_release("forward"); p.set_physics_process(false); game.pointer.release()
	game.pointer=original_pointer
	check(metro.onboard(p.position) and p.position.x>3.0 and absf(p.position.y)<.12,"actual_player_walks_into_train_without_step_or_wall",p.position)
	for i in range(180): game.state.elapsed+=.1; metro.tick(.1)
	await wait(.3)
	check(game.state.metro.actors[0].mode=="gone" and game.state.metro.actors[-1].mode=="boarded","rejected_impostor_stays_behind_legitimate_npc_boards")
	pose(Vector3(3.45,0,50.5),Vector3(3.3,1.5,57)); await wait(.3); await shot("06-train-interior")
	await hold_at("metro_depart",Vector3(3.0,0,53.1))
	check(game.state.metro.stage=="departing","safe_verified_party_can_depart")
	for i in range(46): game.state.elapsed+=.1; metro.tick(.1)
	check(game.phase=="result" and game.state.result=="success","safe_metro_evacuation_completes_round")
	# Separate unsafe boarding run: copying appearance / speech is never identity proof.
	game.start_metro_demo(); game.set_physics_process(false); p=game.local_player; p.set_physics_process(false)
	await ready_docked(); game.state.metro.facts={"destination":"南出口","red_lights":false,"window_shadow":false}
	await inspect_all(); await hold_at("metro_register",Vector3(-5.9,0,60.5))
	pose(Vector3(3.0,0,53.1),metro.refs.targets.metro_depart.position)
	for i in range(180): game.state.elapsed+=.1; metro.tick(.1)
	check(game.state.metro.actors[0].mode=="boarded","unchecked_impostor_follows_human_aboard")
	await hold_at("metro_depart",Vector3(3.0,0,53.1))
	check(game.state.metro.stage=="ambush" and p.death_until>game.state.elapsed,"departing_with_impostor_starts_first_person_execution")
	game.state.elapsed+=.55; await wait(.3); await shot("07-impostor-ambush")
	game.state.elapsed+=1.5; metro.tick(1.5)
	check(game.phase=="result" and game.state.result=="failed","unsafe_identity_fails_evacuation")
	game.start_solo(); game.set_physics_process(false); game.local_player.set_physics_process(false); await wait(.2)
	check(not metro.active() and not metro.enabled and metro.actors.is_empty() and not game.world.targets.has("metro_depart"),"new_round_clears_station_and_actor_state")
	finish()

func network():
	var expected=8 if game.boot_args.has("--metro-eight") else 2
	var late=game.boot_args.has("--metro-late")
	if game.boot_args.has("--metro-net-client"):
		game.display_name="同事"+str(OS.get_process_id())
		game.join_game(OS.get_environment("FLOOR_PROTOCOL_TEST_ENDPOINT") if OS.has_environment("FLOOR_PROTOCOL_TEST_ENDPOINT") else "127.0.0.1")
		var deadline=Time.get_ticks_msec()+60000; var stage=0
		while not net_done and Time.get_ticks_msec()<deadline:
			await wait(.05)
			if not is_instance_valid(game.local_player) or not game.subway.active() or game.state.metro.stage!="docked": continue
			var p=game.local_player; p.set_physics_process(false)
			if stage==0:
				if late: check(p.position.x<0 and p.position.z>60,"late_join_spawns_on_platform")
				pose(Vector3(-5.9,0,60.5),game.subway.refs.targets.metro_register.position)
				Input.action_press("interact"); stage=1
			elif stage==1 and game.state.metro.verified.get("p"+str(p.peer_id),false):
				Input.action_release("interact")
				check(true,"remote_hold_registers_actual_identity")
				await press_local(KEY_ENTER)
				await wait(.15)
				check(game.speech.is_open() and game.ui_block,"remote Enter opens local phone app")
				game.speech.entry.text="我是联机员工"+str(p.peer_id)
				check(game.speech.entry.has_focus() and game.speech.entry.is_visible_in_tree(),"remote phone field owns keyboard focus",str([game.speech.entry.is_visible_in_tree(),game.speech.entry.size]))
				await press_local(KEY_ENTER)
				check(game.speech.entry.text.is_empty(),"remote Enter submits actual field",str([game.pointer.focused,game.state.elapsed,game.speech.entry.text,game.speech.send_after]))
				await press_local(KEY_TAB)
				check(not game.speech.is_open() and not game.ui_block,"remote phone sending and close releases control")
				stage=2
			elif stage==2 and game.state.speech.get("p"+str(p.peer_id),{}).get("text","")=="我是联机员工"+str(p.peer_id):
				check(true,"remote_text_bubble_replicates")
				check(game.state.metro.actors[0].skin==game.players[game.state.metro.actors[0].claim].skin,"remote_impostor_copies_real_roster")
				acknowledge.rpc_id(1,"ready_"+str(p.peer_id)); stage=3
			elif stage==3 and game.state.metro.get("qa_board",false):
				pose(Vector3(3.4,0,51.0+game.roster.keys().find(p.peer_id)*.5),Vector3(3.4,1.5,57))
				await wait(.4); acknowledge.rpc_id(1,"board_"+str(p.peer_id)); stage=4
			elif stage==4 and game.state.metro.stage=="docked": pass
		check(net_done and stage==4,"client_received_full_metro_flow",stage)
		check(game.state.result=="success","remote_safe_departure_result")
		finish("metro-client-"+str(game.local_player.peer_id)); return
	game.host_game(); var deadline=Time.get_ticks_msec()+40000
	var initial_count=1 if late else expected
	while game.roster.size()<initial_count and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==initial_count,"metro_peer_count",game.roster.size())
	if game.roster.size()!=initial_count: finish("metro-host-report"); return
	game.start_round(7507); await wait(.7); game.subway.begin(true)
	game.local_player.set_physics_process(false)
	if late:
		while game.state.metro.stage!="docked" and Time.get_ticks_msec()<deadline: await wait(.1)
		FileAccess.open(output_dir.path_join("late-ready.json"),FileAccess.WRITE).store_string("{}")
		while game.roster.size()<expected and Time.get_ticks_msec()<deadline: await wait(.1)
		check(game.roster.size()==expected,"late_join_registered_by_host")
	# Place authoritative last_safe together with the fixture used by each client.
	for p in game.players.values():
		if not p.local:
			p.position=Vector3(-5.9,0,60.5); p.last_safe=p.position; p.target_pos=p.position
	while game.state.metro.stage!="docked" and Time.get_ticks_msec()<deadline: await wait(.1)
	await wait(.5); game.state.metro.facts={"destination":"南出口","red_lights":false,"window_shadow":false}
	await inspect_all(); await verify_all()
	deadline=Time.get_ticks_msec()+30000
	while net_acks.keys().filter(func(k): return str(k).begins_with("ready_")).size()<expected-1 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(net_acks.size()>=expected-1,"all_remote_chat_and_identity_acks",net_acks)
	for p in game.players.values():
		var pos=Vector3(3.4,0,51.0+game.roster.keys().find(p.peer_id)*.5)
		p.position=pos; p.last_safe=pos; p.target_pos=pos
		if not p.local: game._correct_position.rpc_id(p.peer_id,pos)
	game.state.metro.qa_board=true
	while net_acks.keys().filter(func(k): return str(k).begins_with("board_")).size()<expected-1 and Time.get_ticks_msec()<deadline: await wait(.1)
	while game.state.metro.actors.any(func(a): return a.mode in ["waiting","boarding"] and a.verified=="valid") and Time.get_ticks_msec()<deadline: await wait(.1)
	await hold_at("metro_depart",Vector3(3.0,0,53.1))
	check(game.state.metro.stage=="departing","network_party_departure_authorized")
	check(game.multiplayer.multiplayer_peer.refuse_new_connections,"closed_train_locks_boarding_roster")
	while game.phase!="result" and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.state.result=="success","host_network_metro_success")
	for id in game.players:
		if id!=1: stop_client.rpc_id(id)
	await wait(.6); finish("metro-host-report")
