extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

var game: Node
var checks: Array=[]
var failed=0
var approaches={}
var output_dir="res://qa/release-v070"
var net_acks={}
var net_done=false

func check(ok: bool,label: String,detail: Variant=""):
	checks.append({"name":label,"passed":ok,"detail":str(detail)})
	if not ok: failed+=1
	print("FLOOR_", "PASS " if ok else "FAIL ",label," ",detail)

func wait(seconds: float=.2):
	await get_tree().create_timer(seconds).timeout

func shot(label: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(label+".png"))

func pose(pos: Vector3,look: Vector3):
	var p=game.local_player
	p.position=pos; p.last_safe=pos; p.target_pos=pos; p.velocity=Vector3.ZERO
	var d=look-(pos+Vector3(0,1.64,0))
	p.yaw=atan2(-d.x,-d.z); p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0); p.camera.position=Vector3(0,1.64,0)

func finish(name: String="floor-report"):
	FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE).store_string(JSON.stringify({"release":game.VERSION,"headless":DisplayServer.get_name()=="headless","renderer":RenderingServer.get_current_rendering_method(),"checks":checks,"failed":failed,"approaches":approaches},"  "))
	print("FLOOR_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--floor-net-host") or game.boot_args.has("--floor-net-client"):
		await network(); return
	game.selected_difficulty=2
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false)
	game.hud.notice_until=0
	await wait(.3)
	for key in game.world.doors:
		game.world.doors[key].opened=true; game.state.doors[key]=true
	await wait(.7)
	game._build_navigation()
	check(game.world.layout.zones.size()==14,"fourteen_distinct_areas")
	check(game.world.doors.size()>=30,"all_area_thresholds_have_doors",game.world.doors.size())
	var origin=game.reachable_cell(game.world.layout.SPAWN)
	for key in game.world.targets:
		# The unlisted walk is deliberately excluded from public A*.
		# qa_safe07_section walks the desk and its back copies instead.
		var counterfoil=preload("res://scripts/campaign/safe07_underprint.gd")
		if key in ["dossier",counterfoil.PALM] or key in counterfoil.KEYS or key in counterfoil.October.COPIES: continue
		var target=game.world.targets[key]; var candidates: Array=[]
		for x in range(-5,6):
			for z in range(-5,6):
				var cell=Vector2i(roundi(target.position.x*2)+x,roundi(target.position.z*2)+z)
				if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
				var pos=Levels.ground(cell.x*.5,cell.y*.5)
				if game.world.layout.at(pos).id=="holding": continue
				var distance=Vector2(pos.x-target.position.x,pos.z-target.position.z).length()
				if distance<.70 or distance>2.65: continue
				candidates.append({"pos":pos,"cell":cell,"distance":absf(distance-1.6)})
		candidates.sort_custom(func(a,b): return a.distance<b.distance)
		var found=false
		for candidate in candidates:
			if game.nav.get_id_path(origin,candidate.cell).is_empty(): continue
			pose(candidate.pos,target.position)
			if game._near(p,key,3) and p.aim_target()==key:
				found=true; approaches[key]=candidate.pos; break
		check(found,"reachable_and_aimable_"+key,target.position)
	for d in game.world.layout.portals:
		var normal=Vector3(d.normal.x,0,d.normal.y)
		var at=d.pos+Vector3(0,1.25,0)
		check(game.clear_line(at+normal*.65,at-normal*.65),"open_door_clear_"+d.key)
		game.world.doors[d.key].opened=false
	await wait(.7)
	for d in game.world.layout.portals:
		var normal=Vector3(d.normal.x,0,d.normal.y); var at=d.pos+Vector3(0,1.25,0)
		check(not game.clear_line(at+normal*.65,at-normal*.65),"closed_door_blocks_sight_"+d.key)
		game.world.doors[d.key].opened=true
	await wait(.7)
	# Exercise actual movement and ground collision, rather than only the A* graph.
	pose(Vector3(0,0,15.4),Vector3(0,1.64,9))
	p.set_physics_process(true)
	Input.action_press("forward"); await wait(.75); Input.action_release("forward")
	check(p.position.z<14 and absf(p.position.y)<.1,"real_controller_moves_and_stays_on_floor",p.position)
	p.set_physics_process(false)
	game.world.doors.door_entry.opened=false; await wait(.7)
	pose(Vector3(0,0,12.3),Vector3(0,1.64,9)); p.set_physics_process(true)
	Input.action_press("forward"); await wait(.7); Input.action_release("forward")
	var entry_leaf=game.world.doors.door_entry.slab
	var contact_z=entry_leaf.global_position.z+entry_leaf.mesh.size.x*.5+.27
	check(p.position.z>=contact_z-.03,"closed_door_blocks_actual_player",p.position)
	p.set_physics_process(false); game.world.doors.door_entry.opened=true; await wait(.7)
	for d in game.world.layout.portals:
		if d.key=="door_holding": continue
		if d.key in preload("res://scripts/campaign/safe07_airlock.gd").RAIL:
			for id in preload("res://scripts/campaign/safe07_airlock.gd").RAIL:
				var gate=game.world.doors[id]
				gate.opened=false; gate.amount=0.; game.state.doors[id]=false
				preload("res://scripts/sliding_door.gd").tick(gate,0.)
			game.state.erase("airlock")
		game.world.doors[d.key].opened=false
		game.state.elapsed+=4
		var normal=Vector3(d.normal.x,0,d.normal.y)
		game.try_ai_door(d.pos+normal,d.pos-normal)
		check(game.world.doors[d.key].opened,"ai_can_open_"+d.key)
	game.state.erase("airlock")
	for id in preload("res://scripts/campaign/safe07_airlock.gd").RAIL:
		game.world.doors[id].opened=true; game.state.doors[id]=true
	await wait(.7)
	await radar_test()
	await locker_test()
	await visual_review()
	await objectives()
	finish()

func radar_test():
	var s=game.state; var p=game.local_player; var m=game.monitoring
	p.battery=100; p.monitor=true; p.stationary_monitor=false
	pose(Vector3(9,0,4.5),Vector3(9,1.4,2.8))
	s.elapsed=100; s.mimic_started=95; s.mimic_active=true; s.mimic=Vector3(9,0,6.5)
	s.mimic_reveal_until=0; s.power_done=false
	check(m.mimic_cloaked(),"mimic_really_cloaks")
	check(not game._live_entities().any(func(e): return e.type=="mimic"),"cloaked_mimic_absent_from_optical_feed")
	game.request_action("monitor_scan","1")
	check(p.battery==90 and s.radar_scans[1].pending,"portable_scan_cost_and_delay")
	game.request_action("monitor_scan","1")
	check(p.battery==90,"scan_shared_cooldown_prevents_spam")
	s.elapsed+=2.6; m.tick(2.6)
	check(s.radar_scans[1].contacts.any(func(e): return e.label=="无影像回波"),"radar_detects_real_invisible_mimic")
	game.request_action("monitor_alert","1:radar")
	check(s.monitor_marks[p.peer_id].pos==s.mimic and s.monitor_marks[p.peer_id].until==s.radar_scans[1].expires,"radar_mark_shares_sample_and_expires_with_it")
	game.request_action("monitor_reveal","1")
	check(s.mimic_reveal_until==0 and p.battery==90,"reveal_requires_power")
	s.power_done=true
	game.request_action("monitor_reveal","1")
	check(not m.mimic_cloaked() and p.battery==78 and s.mimic_reveal_until>s.elapsed,"pulse_reveals_mimic_for_six_seconds")
	check(game._live_entities().any(func(e): return e.type=="mimic"),"revealed_mimic_returns_to_optical_feed")
	game.hud.monitor_panel.radar_mode=true; p.channel=1; game.hud.notice_until=0
	await wait(.3); await shot("15-radar-detection")
	s.elapsed+=11; m.tick(11)
	check(s.radar_scans[1].contacts.is_empty(),"stale_radar_points_removed")
	p.stationary_monitor=true; p.battery=60; s.elapsed+=20
	game.request_action("monitor_scan","1")
	check(p.battery==60,"fixed_terminal_scan_free")
	s.elapsed+=2.6; m.tick(2.6)
	s.mimic=Vector3(-17,0,-12); s.mimic_reveal_until=0
	game.request_action("monitor_reveal","1")
	check(s.mimic_reveal_until==0,"pulse_does_not_hit_entity_that_moved_away")
	var saved=s.radar_next.duplicate(); p.hidden=true
	game.request_action("monitor_scan","2")
	check(saved==s.radar_next,"hidden_player_cannot_operate_scanner")
	p.hidden=false; p.monitor=false; p.stationary_monitor=false; s.mimic_active=false
	s.power_done=false; game.hud.monitor_panel.radar_mode=false

func locker_test():
	var s=game.state; var p=game.local_player; var l=game.lockers
	pose(Vector3(20.3,0,7.1),game.world.targets.hide_supply.position)
	game.request_action("extra","hide_supply")
	check(p.hidden,"locker_entry_still_works")
	l.tick(20); check(p.hide_pressure==20,"hiding_time_accumulates_on_host")
	check(l.probability(19)==0 and l.probability(20)<l.probability(60) and l.probability(60)<l.probability(120),"pass_probability_increases_with_stay")
	check(is_equal_approx(l.probability(200),.7),"probability_has_seventy_percent_cap")
	p.hide_pressure=120; p.hide_check_after=0
	var front=game.world.targets.hide_supply.position; front.y=0; front.z-=1.05
	var attempt={}
	for i in range(30):
		l.passes.clear(); attempt=l.review("probe",front,.02)
		if not attempt.is_empty(): break
	check(not attempt.is_empty(),"nearby_monster_can_inspect_old_hiding_spot")
	l.review("probe",front,.02)
	check(s.locker_checks.get("probe",{}).get("stage","")=="look","monster_stops_and_looks_at_cabinet")
	var rng_state=game.rng.state
	for i in range(20): l.review("other",front,.02)
	check(game.rng.state==rng_state,"no_extra_rolls_while_cabinet_already_checked")
	var visual_monster=s.monsters[0].duplicate(true)
	s.monsters[0].pos=front; s.monsters[0].yaw=0; s.monsters[0].mode="inspect"
	var before=p.position; p.set_physics_process(true)
	Input.action_press("forward"); await wait(.25); Input.action_release("forward")
	check(p.position.distance_to(before)<.01 and p.pitch==0,"locker_view_and_position_stay_fixed")
	game.hud.notice_until=0; await wait(.35); await shot("16-locker-inspection")
	s.monsters[0]=visual_monster
	p.set_physics_process(false)
	game.request_action("extra","hide_supply")
	check(not p.hidden and s.locker_checks.is_empty(),"escaping_cancels_inspection")
	l.tick(2); check(p.hide_pressure>115,"brief_exit_does_not_reset_hiding_risk")
	pose(Vector3(20.3,0,7.1),game.world.targets.hide_supply.position)
	game.request_action("extra","hide_supply")
	p.hide_pressure=120
	s.locker_checks["probe"]={"peer":p.peer_id,"key":"hide_supply","stage":"opening","until":s.elapsed+2.8,"door":front+Vector3(0,0,1.05),"front":front}
	check(p.death_until==0,"opening_warning_does_not_kill_immediately")
	s.elapsed+=3; l.review("probe",front,.1)
	check(not p.hidden and p.death_until>s.elapsed,"ignoring_door_warning_starts_execution")
	s.elapsed= p.death_until+.05; game.monsters.tick(.1)
	check(p.downed and p.rescue_left==120. and s.hide_spots.is_empty(),"execution_cleans_locker_and_starts_rescue")
	p.health=40; p.downed=false; p.safe_until=0; p.hide_pressure=0; p.death_until=0
	# An intervening wall must prevent a pass detection.
	pose(Vector3(20.3,0,7.1),game.world.targets.hide_supply.position); game.request_action("extra","hide_supply")
	p.hide_pressure=120; p.hide_check_after=0; l.passes.clear()
	var blocked=l.review("wall_test",Vector3(18.1,0,8.8),.1)
	check(blocked.is_empty(),"monster_cannot_inspect_through_wall")
	game.expedition.exit_hiding(p)

func visual_review():
	game.state.mimic_active=false; game.hud.notice_until=0
	var views=[
		["01-arrival",Vector3(0,0,16),Vector3(0,1.6,9)],
		["02-reception",Vector3(0,0,9.5),Vector3(-5,1.4,6)],
		["03-security",Vector3(6,0,6),Vector3(9,1.3,2.5)],
		["04-lounge",Vector3(9,0,14),Vector3(14,1.3,18)],
		["05-supply",Vector3(20.6,0,3),Vector3(23,1.1,7)],
		["06-observation-hall",Vector3(1,0,-1.6),Vector3(-1,1.8,-7)],
		["07-archive",Vector3(-13.5,0,-6),Vector3(-19,1.2,-12)],
		["08-custody",Vector3(-29.5,0,-2),Vector3(-33,1.2,-5)],
		["09-power",Vector3(14,0,-8),Vector3(20,1.4,-18)],
		["10-medical",Vector3(9,0,-28),Vector3(8,1.1,-34)],
		["11-office",Vector3(-17,0,-28),Vector3(-13,1.4,-35)],
		["12-ward",Vector3(22,0,-33),Vector3(30,1.5,-40)],
		["13-dense-records",Vector3(-11.5,0,-46),Vector3(-21,1.4,-51)],
		["14-pump",Vector3(14,0,-50),Vector3(6,1.5,-56)]]
	for item in views:
		pose(Levels.place(item[1]),Levels.place(item[2])); await wait(.22); await shot(item[0])
	pose(Vector3(9,0,4.5),game.world.targets.security.position)
	game.local_player.monitor=true; game.local_player.channel=0
	game.hud.monitor_panel.radar_mode=true; await wait(.25); await shot("17-floor-plan")
	game.local_player.monitor=false; game.hud.monitor_panel.radar_mode=false

func approach(key: String) -> bool:
	if not approaches.has(key): return false
	pose(approaches[key],game.world.targets[key].position)
	return game._near(game.local_player,key,3)

func objectives():
	var p=game.local_player; var s=game.state
	s.mimic_active=false; p.captured=false; p.death_until=0; p.hold_progress=0
	for key in ["supply_6","supply_9"]:
		if approach(key):
			game.expedition.on_hold(p,key,3)
			game.storage.action(p,"container_transfer","take:"+key+":fuse:1")
			game.storage.close(p); game.hud.backpack.close(false)
	check(s.team_fuses==2,"new_map_both_fuses_collectible")
	if approach("power"):
		for digit in s.sequence.duplicate():
			s.elapsed+=2; game.request_action("repair_digit",str(digit))
	check(s.power_done,"power_completed_at_new_facility")
	if approach("reception"):
		for i in range(s.visitor_required):
			game.request_action("check_visit"); game.request_action("crosscheck_visit")
			game.request_action("submit_visit","admit" if game.director.visitor_valid() else "reject")
	check(s.reception_done,"reception_completed_at_new_counter")
	for i in range(s.orders.size()):
		var job=s.orders[i]
		if not job.active: continue
		if approach("order_note_"+str(i)): game.request_action("read_order",str(i))
		if not approach("order_console_"+str(i)): continue
		if i%2==0:
			for digit in job.code.duplicate():
				s.elapsed+=1; game.request_action("order_digit","%s:%s" % [i,int(digit)-1])
		else:
			for j in range(3):
				for turn in range(job.code[j]):
					s.elapsed+=1; game.request_action("order_digit","%s:%s" % [i,j])
			s.elapsed+=1; game.request_action("order_submit",str(i))
	check(s.orders_done==s.orders_required,"all_required_orders_complete_at_relocated_sites")
	for key in game.facilities.JOBS:
		p.hold_progress=0
		if approach(key): game.facilities.hold(p,key,game.facilities.JOBS[key].duration+.1)
	for key in game.world.wing.RELAY_POS:
		p.hold_progress=0
		if approach(key): game.world.wing.hold(p,key,4.1)
	check(game.world.wing.complete(),"three_remote_relays_complete")
	p.hold_progress=0
	if approach("archive"): game.director.on_hold(p,"archive",3.1)
	check(game.objectives_done(),"new_floor_all_objectives_complete")
	p.hold_progress=0
	if approach("exit"):
		game.director.on_hold(p,"exit",2.1); s.elapsed+=19
		game.director.on_hold(p,"exit",2.1)
	check(game.phase=="result" and s.result=="success" and not game.subway.active(),"standalone_shift_ends_at_elevator")

@rpc("any_peer","call_remote","reliable")
func acknowledge(stage: String):
	if game.authority: net_acks[stage]=multiplayer.get_remote_sender_id()

@rpc("authority","call_remote","reliable")
func stop_client():
	net_done=true

func network():
	if game.boot_args.has("--floor-net-client"):
		game.join_game("127.0.0.1")
		var deadline=Time.get_ticks_msec()+55000
		var stage=0
		while Time.get_ticks_msec()<deadline and not net_done:
			await wait(.1)
			if not is_instance_valid(game.local_player) or game.state.is_empty(): continue
			var p=game.local_player; var s=game.state
			if stage==0 and p.hidden and p.hide_pressure>=85:
				check(p.hide_key=="hide_supply","remote_locker_occupancy_and_pressure_synced")
				acknowledge.rpc_id(1,"hidden")
				game.request_action("extra","hide_supply"); stage=1
			elif stage==1 and not p.hidden:
				check(p.hide_pressure>80,"remote_exit_retains_risk")
				p.monitor=true; await wait(.25); game.request_action("monitor_scan","1"); stage=2
			elif stage==2 and not s.get("radar_scans",{}).get(1,{}).get("pending",true):
				var echoes=s.radar_scans[1].contacts
				check(echoes.any(func(e): return not e.registered),"remote_radar_receives_host_contacts")
				acknowledge.rpc_id(1,"radar"); game.request_action("monitor_reveal","1"); stage=3
			elif stage==3 and s.get("mimic_reveal_until",0)>s.elapsed:
				check(not game.monitoring.mimic_cloaked(),"remote_reveal_matches_host")
				acknowledge.rpc_id(1,"reveal"); stage=4
		if not net_done: check(false,"network_client_timeout")
		finish("network-client-report"); return
	game.host_game()
	var deadline=Time.get_ticks_msec()+40000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_enet_peers_connected")
	if game.roster.size()!=2: finish("network-host-report"); return
	game.start_round(7070); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	await wait(.7)
	var other=null
	for id in game.players:
		if id!=1: other=game.players[id]
	other.position=Vector3(20.3,0,7.1); other.target_pos=other.position; other.last_safe=other.position
	game.expedition.action(other,"extra","hide_supply"); other.hide_pressure=85
	game.state.power_done=true; game.state.mimic_active=true; game.state.mimic=Vector3(22,0,5)
	game.state.mimic_started=game.state.elapsed-5; game.state.mimic_target=0
	# Keep the real snapshot/action loops running; freeze only AI locomotion.
	game.director.set_physics_process(false)
	deadline=Time.get_ticks_msec()+16000
	while not net_acks.has("reveal") and Time.get_ticks_msec()<deadline:
		game.state.mimic=Vector3(22,0,5); await wait(.1)
	for stage in ["hidden","radar","reveal"]: check(net_acks.has(stage),"client_ack_"+stage)
	check(other.battery<80 and not other.hidden,"host_applied_remote_scan_reveal_and_exit")
	stop_client.rpc_id(other.peer_id); await wait(.3)
	finish("network-host-report")

