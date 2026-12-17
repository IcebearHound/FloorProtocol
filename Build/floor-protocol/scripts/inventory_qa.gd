extends Node

var game
var checks=[]
var failed=0
var output_dir="res://qa/release-v073/inventory-source"
var acks={}
var done=false

func check(ok: bool,name: String,detail: Variant=""):
	checks.append({"name":name,"passed":ok,"detail":str(detail)})
	if not ok: failed+=1
	print("INV_","PASS " if ok else "FAIL ",name," ",detail)

func wait(t: float=.06): await get_tree().create_timer(t).timeout

func shot(name: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(name+".png"))

func finish(name: String="inventory-report"):
	var data={"release":"0.7.3","renderer":RenderingServer.get_current_rendering_method(),"headless":DisplayServer.get_name()=="headless","checks":checks,"failed":failed}
	FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE).store_string(JSON.stringify(data,"  "))
	print("INV_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--inventory-net-host") or game.boot_args.has("--inventory-net-client"): await network(); return
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.director.set_physics_process(false); game.monsters.automatic=false
	var p=game.local_player; var s=game.state; var bag=p.inventory
	p.set_physics_process(false); p.position=Vector3(0,0,16); p.last_safe=p.position
	p.yaw=0; p.pitch=0; p.rotation=Vector3.ZERO; p.camera.rotation=Vector3.ZERO
	s.rules=[]; s.elapsed=20; s.mimic_active=false
	await wait(.5)
	check(bag.amount("flashlight",p)==1 and bag.amount("terminal",p)==1 and bag.amount("badge",p)==1,"issued_equipment_in_backpack")
	check(bag.amount("battery",p)==0 and not bag.available("detector",p),"empty_consumables_and_uncollected_detector")
	s.containers.supply_0.items={"battery":1}; p.supplies.battery=3
	p.position=Vector3(-15,0,11.5); p.last_safe=p.position
	game.expedition.on_hold(p,"supply_0",2.1)
	game.storage.action(p,"container_transfer","take:supply_0:battery:1")
	check(s.containers.supply_0.items.battery==1 and p.supplies.battery==3,"full_stack_leaves_world_supply_available")
	p.supplies.battery=2
	game.storage.action(p,"container_transfer","take:supply_0:battery:1")
	game.storage.action(p,"container_transfer","take:supply_0:battery:1")
	check(p.supplies.battery==3 and s.searched.has("supply_0"),"pickup_enters_inventory_exactly_once")
	game.storage.close(p); game.hud.backpack.close(false)
	p.position=Vector3(0,0,16); p.last_safe=p.position
	s.elapsed+=2
	game.request_action("inventory_equip","detector")
	check(bag.equipped=="flashlight","cannot_equip_unowned_item")
	p.supplies.battery=2; p.battery=40
	game.request_action("use_supply","battery")
	check(p.battery==85 and bag.amount("battery",p)==1 and bag.action=="battery","battery_consumes_authoritative_inventory")
	var serial=bag.serial
	game.request_action("inventory_bag","open"); game.request_action("use_supply","battery")
	check(bag.serial==serial and p.supplies.battery==1,"opening_bag_cannot_cancel_use_cooldown")
	game.request_action("inventory_bag","close")
	s.elapsed+=.4; p.arm_motion.update(.1); await shot("use-battery")
	s.elapsed+=2; p.battery=100
	game.request_action("use_supply","battery")
	check(p.supplies.battery==1,"full_battery_does_not_waste_item")
	p.supplies.aid=2; p.exposure=75
	game.request_action("use_supply","aid")
	check(p.exposure==35 and p.supplies.aid==1 and bag.action=="aid","aid_effect_and_action")
	s.elapsed+=.5; p.arm_motion.update(.1); await shot("use-aid")
	s.elapsed+=2; p.exposure=0; game.request_action("use_supply","aid")
	check(p.supplies.aid==1,"healthy_employee_keeps_aid")
	p.supplies.lure=2
	game.request_action("use_supply","lure")
	check(s.noise_at==s.elapsed+3 and p.supplies.lure==1 and bag.action=="lure","lure_arms_with_three_second_delay")
	s.elapsed+=.32; p.arm_motion.update(.1); await shot("use-lure")
	s.elapsed+=2; game.request_action("use_supply","lure")
	check(p.supplies.lure==1,"active_lure_does_not_consume_another")
	game.request_action("scan")
	check(p.emf_until==0,"unowned_scanner_cannot_be_used")
	p.detector=true; p.battery=50; game.request_action("scan")
	check(p.battery==45 and p.emf_until==6 and bag.action=="scan","scanner_owned_charge_and_action")
	await wait(.35)
	check(p.held_detector.basis.y.normalized().dot((-p.held_detector.position).normalized())>.6,"scanner_display_still_faces_player")
	p.emf_until=0; s.elapsed+=2
	game.request_action("inventory_equip","aid")
	check(bag.equipped=="aid" and bag.action=="equip","equipment_switch_authoritative")
	s.elapsed+=.3; p.arm_motion.update(.1); await shot("equip-aid")
	s.elapsed+=2
	s.team_fuses=2; s.tapes=["tape_0","tape_3"]; s.case_carrier=p.peer_id
	check(bag.amount("fuse",p)==2 and bag.amount("tapes",p)==2 and bag.amount("case",p)==1,"quest_inventory_uses_live_team_and_carrier_state")
	game.request_action("drop_case")
	check(bag.amount("case",p)==0 and s.case_ground,"unique_case_dropped_from_inventory")
	game.director.on_hold(p,"dossier",1)
	check(bag.amount("case",p)==1 and not s.case_ground,"dropped_case_can_be_recovered")
	var other=load("res://scripts/player.gd").new()
	other.game=game; other.peer_id=999; other.local=false
	game.add_child(other); other.build(); other.position=p.position+Vector3(.8,0,0); other.target_pos=other.position
	game.players[999]=other
	p.supplies.aid=2; game.request_action("inventory_give","aid")
	check(p.supplies.aid==1 and other.supplies.aid==1,"nearby_handoff_conserves_item_count")
	s.elapsed+=2; other.supplies.aid=3; game.request_action("inventory_give","aid")
	check(p.supplies.aid==1 and other.supplies.aid==3,"cannot_overfill_teammate")
	other.supplies.aid=0; other.position+=Vector3(10,0,0); other.target_pos=other.position
	game.request_action("inventory_give","aid")
	check(p.supplies.aid==1 and other.supplies.aid==0,"distant_handoff_rejected")
	game.players.erase(999); other.queue_free()
	s.elapsed+=2
	p.inventory.equipped="flashlight"; p.emf_until=0
	game.hud.backpack.open(); await wait(.15)
	check(game.hud.backpack.visible and game.ui_block and p.inventory.bag_open,"backpack_opens_without_pausing_round")
	game.hud.notice_until=0; await shot("backpack")
	var snapshot=game._player_snapshots()[p.peer_id]
	check(snapshot.has("inventory") and not snapshot.has("supplies") and snapshot.inventory.counts.aid==1,"single_inventory_snapshot_has_no_duplicate_store")
	var copy=load("res://scripts/inventory.gd").new(); copy.apply(snapshot.inventory)
	check(copy.snapshot()==bag.snapshot(),"inventory_snapshot_roundtrip")
	game.hud.backpack.close(); s.elapsed+=2
	check(not game.ui_block and not bag.bag_open,"backpack_closes_and_releases_controls")
	var key_event=InputEventKey.new(); key_event.physical_keycode=KEY_I; key_event.pressed=true
	Input.parse_input_event(key_event); await wait(.05)
	check(game.hud.backpack.visible,"I_input_opens_backpack")
	key_event=InputEventKey.new(); key_event.physical_keycode=KEY_ESCAPE; key_event.pressed=true
	Input.parse_input_event(key_event); await wait(.05)
	check(not game.hud.backpack.visible and game.hud.modal=="","escape_closes_bag_without_opening_pause")
	for action in ["bag","equip","battery","aid","lure","scan","tool","interact","walk","run"]:
		var clip=p.avatar.animation.get_animation("motion/"+action)
		var changes=false
		for track in range(clip.get_track_count()):
			if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D: continue
			var first=clip.track_get_key_value(track,0)
			for index in [5,11,19]:
				if first.angle_to(clip.rotation_track_interpolate(track,clip.length*index/32.))>.03: changes=true
		check(changes,"real_skeletal_movement_"+action)
	for action in ["bag","equip","battery","aid","lure","scan","interact"]:
		bag.begin(p,action); var start=s.elapsed; var wrists=[]
		for fraction in [.02,.45,.90]:
			s.elapsed=start+bag.ACTION_LENGTHS.get(action,.6)*fraction
			p.arm_motion.update(.06)
			wrists.append(p.arm_motion.item_models.get(action,p.held_light).position)
		check(wrists[0].distance_to(wrists[1])>.004,"first_person_action_moves_equipment_"+action)
		var arm=p.arm_motion
		check(not p.held_arms.visible and p.held_arms.get_child_count()==0,"action_keeps_first_person_arms_removed_"+action)
		s.elapsed+=2
	var audio=game.sound
	check(not audio.moved("test",Vector3.ZERO,.6) and not audio.moved("test",Vector3.ZERO,.6),"stationary_actor_has_no_steps")
	check(not audio.moved("test",Vector3(.3,0,0),.6) and audio.moved("test",Vector3(.7,0,0),.6),"steps_follow_distance_travelled")
	check(not audio.moved("test",Vector3(50,0,0),.6),"teleport_does_not_trigger_step")
	if DisplayServer.get_name()!="headless":
		for key in ["bag_open","bag_close","cloth","switch","battery_insert","bandage","recorder_arm","scanner","pickup","work","step_metal","step_heavy","step_scrape","attack_grab","attack_hit","attack_fall","attack_breath"]:
			check(audio.samples.has(key) and audio.samples[key].get_length()>.05,"audio_loaded_"+key)
	game.hud.backpack.open()
	var m=s.monsters[0]; p.safe_until=0
	game.monsters.begin_execution(p,p.position+Vector3(0,0,-1),m); p.execution.update(.016)
	check(not game.hud.backpack.visible and not game.ui_block and not bag.bag_open,"execution_forcibly_closes_backpack")
	s.elapsed+=.4; p.execution.update(.016)
	check(p.arm_motion.view_camera.fov<45 and p.camera.fov<55,"execution_still_forces_zoom_after_inventory")
	game.start_solo(); await wait(.1)
	check(game.local_player.supplies.aid==0 and game.local_player.inventory.equipped=="flashlight" and not game.hud.backpack.visible,"restart_resets_backpack_and_actions")
	finish()

@rpc("any_peer","call_remote","reliable")
func acknowledge(stage: String):
	if game.authority: acks[stage]=true

@rpc("authority","call_remote","reliable")
func stop_client(): done=true

func network():
	if game.boot_args.has("--inventory-net-client"):
		game.join_game("127.0.0.1"); var deadline=Time.get_ticks_msec()+45000; var stage=0
		while not done and Time.get_ticks_msec()<deadline:
			await wait(.04)
			if not is_instance_valid(game.local_player) or game.state.is_empty(): continue
			var p=game.local_player
			if stage==0 and game.state.get("inventory_test",false) and p.supplies.aid==2:
				game.request_action("inventory_equip","aid"); stage=1
			elif stage==1 and p.inventory.equipped=="aid" and p.inventory.action=="equip":
				check(p.inventory.busy(p),"remote_equipment_action_replication"); acknowledge.rpc_id(1,"equip"); stage=2
			elif stage==2 and not p.inventory.busy(p):
				game.request_action("use_supply","aid"); stage=3
			elif stage==3 and p.supplies.aid==1:
				check(p.exposure<=35 and p.inventory.action=="aid","remote_use_effect_count_and_animation")
				acknowledge.rpc_id(1,"used"); stage=4
			elif stage==4 and not p.inventory.busy(p):
				game.request_action("inventory_give","aid"); stage=5
			elif stage==5 and p.supplies.aid==0:
				check(p.inventory.action=="interact","remote_handoff_replicates_action")
				acknowledge.rpc_id(1,"give"); stage=6
		if not done: check(false,"network_timeout")
		finish("inventory-client-report"); return
	game.host_game(); var deadline=Time.get_ticks_msec()+30000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_inventory_peers_connected")
	if game.roster.size()!=2: finish("inventory-host-report"); return
	game.start_round(7272); game.director.automatic=false; game.director.set_physics_process(false); game.monsters.automatic=false; game.state.rules=[]
	await wait(1)
	var p
	for id in game.players:
		if id!=1: p=game.players[id]
	game.local_player.position=p.position+Vector3(.8,0,0); game.local_player.last_safe=game.local_player.position
	p.supplies.aid=2; p.exposure=75; game.state.inventory_test=true
	deadline=Time.get_ticks_msec()+12000
	while not acks.has("give") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(acks.has("equip") and acks.has("used"),"host_accepts_remote_equip_and_use")
	check(acks.has("give") and game.local_player.supplies.aid==1 and p.supplies.aid==0,"network_transfer_conserves_remaining_item")
	stop_client.rpc_id(p.peer_id); await wait(.3); finish("inventory-host-report")
