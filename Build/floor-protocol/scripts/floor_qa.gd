extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

const SurveyProbe=preload("res://scripts/section_probe.gd")
const SurveyAir=preload("res://scripts/campaign/safe07_airlock.gd")
const SurveyLeaf=preload("res://scripts/sliding_door.gd")

# Rendered controller probes must receive the same simulated motion as
# headless runs, without capturing a desktop cursor in an unfocused window.
class SurveyPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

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
	SurveyProbe.face(game.local_player,pos,look)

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
	SurveyProbe.offer_contacts(game)
	await wait(.95)
	game._build_navigation()
	var plan=game.world.layout
	check(plan.floors.size()==4 and plan.directory.size()==plan.zones.size(),"four_indexed_floors_without_duplicate_ids")
	for i in 4:
		var count=plan.zones.filter(func(room):return room.level==i+1).size()
		check(count==[47,59,41,17][i],"B%d_indexed_rooms"%(i+1),count)
	check(game.world.doors.size()==149 and plan.portals.size()==149,"all_area_thresholds_have_doors",game.world.doors.size())
	for key in game.world.targets:
		var spot=SurveyProbe.find(game,key)
		var title="reachable_and_aimable_" if SurveyProbe.aisle(key) in ["public","cabin"] else "private_standing_and_aimable_"
		check(not spot.is_empty(),title+key,game.world.targets[key].position)
		if not spot.is_empty(): approaches[key]=spot.pos
	game.state.case_ground=false
	game.director.update_case_target()
	pose(plan.SPAWN,Vector3(-4.,1.64,11.))
	for d in game.world.layout.portals:
		var normal=Vector3(d.normal.x,0,d.normal.y)
		var at=d.pos+Vector3(0,1.25,0)
		check(game.clear_line(at+normal*.65,at-normal*.65),"open_door_clear_"+d.key)
		game.world.doors[d.key].opened=false
		game.state.doors[d.key]=false
	await wait(.95)
	for d in plan.portals:
		var normal=Vector3(d.normal.x,0,d.normal.y)
		var at=d.pos+Vector3.UP*1.25
		check(not game.clear_line(at+normal*.65,at-normal*.65),"closed_door_blocks_sight_"+d.key)
		game.world.doors[d.key].opened=true
		game.state.doors[d.key]=true
	await wait(.95)
	# Follow the inbound lane, not the blank wall between the two pressure locks.
	var outer=game.world.doors[SurveyAir.A]
	var origin=outer.root.global_position
	game.pointer=SurveyPointer.new(); game.pointer.game=game; game.pointer.focused=true
	pose(origin+Vector3.BACK*4.4,origin+Vector3.UP*1.64)
	p.set_physics_process(true)
	Input.action_press("forward"); await wait(.75); Input.action_release("forward")
	check(p.position.z<origin.z+3. and absf(p.position.y)<.1,"real_controller_moves_and_stays_on_floor",p.position)
	p.set_physics_process(false)
	outer.opened=false; game.state.doors[SurveyAir.A]=false
	await wait(.8)
	pose(origin+Vector3.BACK*1.3,origin+Vector3.UP*1.64)
	p.set_physics_process(true)
	Input.action_press("forward"); await wait(.7); Input.action_release("forward")
	var contact=outer.slab.get_node("Contact")
	var contact_z=contact.global_position.z+contact.shape.size.z*.5+.27
	check(absf(p.position.z-contact_z)<.065,"closed_door_blocks_actual_player",p.position)
	p.set_physics_process(false)
	pose(plan.SPAWN,Vector3(-4.,1.64,11.))
	for d in plan.portals:
		var gate=game.world.doors[d.key]
		for side in [-1.,1.]:
			if d.key in SurveyAir.RAIL:
				var channel=SurveyAir.RAIL[d.key]
				game.state.erase(channel)
				for id in SurveyAir.PAIRS[channel]:
					var leaf=game.world.doors[id]
					SurveyLeaf.command(leaf,game.state,false)
					SurveyLeaf.tick(leaf,leaf.duration)
			else:
				SurveyLeaf.command(gate,game.state,false)
				SurveyLeaf.tick(gate,gate.duration)
			game.state.elapsed+=4.
			var step=Vector3(d.normal.x,0,d.normal.y)*side
			game.try_ai_door(d.pos-step,d.pos+step)
			var barred=d.key in SurveyLeaf.SEALED
			check(gate.locked==barred and gate.opened!=barred,("ai_respects_seal_" if barred else "ai_can_open_")+d.key+"_"+str(side))
	for channel in SurveyAir.PAIRS: game.state.erase(channel)
	for gate in game.world.doors.values():
		gate.opened=true; game.state.doors[gate.key]=true
	await wait(.95)
	await radar_test()
	await locker_test()
	await locker_rescue()
	await locker_dossier()
	patrol_identity()
	await visual_review()
	await objectives()
	finish()

func radar_test():
	var s=game.state; var p=game.local_player; var m=game.monitoring
	p.battery=100; p.monitor=true; p.stationary_monitor=false
	pose(Vector3(-4.,0.,14.),game.world.targets.reception.position)
	s.elapsed=100; s.mimic_started=95; s.mimic_active=true; s.mimic=Vector3(0,0,14)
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
	check(approach("security"),"move_to_hardwired_security_desk")
	p.stationary_monitor=true; p.battery=60; s.elapsed+=20
	game.request_action("monitor_scan","1")
	check(p.battery==60,"fixed_terminal_scan_free")
	s.elapsed+=2.6; m.tick(2.6)
	s.mimic=Vector3(-21,-4.2,-10); s.mimic_reveal_until=0
	game.request_action("monitor_reveal","1")
	check(s.mimic_reveal_until==0,"pulse_does_not_hit_entity_that_moved_away")
	var saved=s.radar_next.duplicate(); p.hidden=true
	game.request_action("monitor_scan","2")
	check(saved==s.radar_next,"hidden_player_cannot_operate_scanner")
	p.hidden=false; p.monitor=false; p.stationary_monitor=false; s.mimic_active=false
	s.power_done=false; game.hud.monitor_panel.radar_mode=false

func cabinet_motion(p,inside: bool):
	# Game physics is paused in this fixture; the visible door still moves
	# each render frame. Complete its real enter/exit stroke before checking.
	var deadline=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline:
		if p.hidden==inside and (not inside or p.hide_cabinet.get("phase")=="inside"): break
		await get_tree().physics_frame
		game.expedition.cabinets.tick(1./Engine.physics_ticks_per_second)
	var rig=game.world.dressing.lockers.hide_supply
	var expected=rig.inside_position() if inside else p.hide_return
	check(p.hidden==inside and p.position.distance_to(expected)<.02 and (not inside or p.hide_cabinet.get("phase")=="inside"),"B3_locker_motion_"+("in" if inside else "out"))

func locker_test():
	var s=game.state; var p=game.local_player; var l=game.lockers
	approach("hide_supply")
	game.request_action("extra","hide_supply")
	check(p.hidden,"locker_entry_still_works")
	await cabinet_motion(p,true)
	l.tick(20); check(p.hide_pressure==20,"hiding_time_accumulates_on_host")
	check(l.probability(19)==0 and l.probability(20)<l.probability(60) and l.probability(60)<l.probability(120),"pass_probability_increases_with_stay")
	check(is_equal_approx(l.probability(200),.7),"probability_has_seventy_percent_cap")
	p.hide_pressure=120; p.hide_check_after=0
	var door=Levels.seated(game.world.targets.hide_supply.position)
	var front=door+l.exterior("hide_supply")*1.05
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
	s.monsters[0].pos=front; s.monsters[0].yaw=atan2(door.x-front.x,door.z-front.z); s.monsters[0].mode="inspect"
	var before=p.position; p.set_physics_process(true)
	Input.action_press("forward"); await wait(.25); Input.action_release("forward")
	check(p.position.distance_to(before)<.01 and is_zero_approx(p.camera.rotation.x),"locker_view_and_position_stay_fixed")
	game.hud.notice_until=0; await wait(.35); await shot("16-locker-inspection")
	s.monsters[0]=visual_monster
	p.set_physics_process(false)
	game.request_action("extra","hide_supply")
	await cabinet_motion(p,false)
	check(not p.hidden and s.locker_checks.is_empty(),"escaping_cancels_inspection")
	l.tick(2); check(p.hide_pressure>115,"brief_exit_does_not_reset_hiding_risk")
	approach("hide_supply")
	game.request_action("extra","hide_supply")
	p.hide_pressure=120
	s.locker_checks["probe"]={"peer":p.peer_id,"key":"hide_supply","stage":"opening","until":s.elapsed+2.8,"door":door,"front":front}
	check(p.death_until==0,"opening_warning_does_not_kill_immediately")
	s.elapsed+=3; l.review("probe",front,.1)
	check(not p.hidden and p.death_until>s.elapsed,"ignoring_door_warning_starts_execution")
	s.elapsed= p.death_until+.05; game.monsters.tick(.1)
	check(p.downed and p.rescue_left==120. and s.hide_spots.is_empty(),"execution_cleans_locker_and_starts_rescue")
	p.health=40; p.downed=false; p.safe_until=0; p.hide_pressure=0; p.death_until=0
	# An intervening wall must prevent a pass detection.
	approach("hide_supply"); game.request_action("extra","hide_supply")
	p.hide_pressure=120; p.hide_check_after=0; l.passes.clear()
	var opposite=Vector3(-31.,-8.4,-13.75)
	check(opposite.distance_to(door)<4.4 and not l.sight(opposite,door,"hide_supply"),"inspection_within_range_but_behind_equipment_wall")
	var blocked=l.review("wall_test",opposite,.1)
	check(blocked.is_empty(),"monster_cannot_inspect_through_wall")
	game.expedition.exit_hiding(p)

func locker_rescue():
	var p=game.local_player
	var rig=game.world.dressing.lockers.hide_supply
	var aisle=rig.exit_position()
	game.roster[2]=game.roster[1].duplicate()
	game._spawn_player(2)
	var other=game.players[2]
	other.set_physics_process(false)
	for move_away in [true,false]:
		other.downed=false; other.position=game.world.layout.SPAWN
		pose(aisle,game.world.targets.hide_supply.position)
		game.request_action("extra","hide_supply")
		await cabinet_motion(p,true)
		other.position=aisle
		await get_tree().physics_frame
		game.request_action("extra","hide_supply")
		check(p.hide_cabinet.get("phase")=="inside" and p.hide_cabinet.has("blocked"),"B3_standing_teammate_still_blocks_locker")
		other.downed=true
		game.request_action("extra","hide_supply")
		check(p.hide_cabinet.get("phase")=="exit_open","B3_downed_player_cannot_trap_the_rescuer")
		if move_away: other.position=game.world.layout.SPAWN
		await cabinet_motion(p,false)
		if move_away:
			check(p.position.distance_to(aisle)<.02,"B3_original_exit_rechecked_after_door_swing")
		else:
			var gap=p.position.distance_to(aisle)
			pose(p.position,other.position+Vector3.UP*.35)
			check(gap>.54 and gap<1.1 and SurveyProbe.standing(game,p.position) and game.campaign.vitals.can_reach(p,other),"B3_exit_next_to_patient_with_a_clear_rescue_line",p.position)
			check(other.position==aisle and other.downed and game.state.hide_spots.is_empty() and game.expedition.cabinets.sessions.is_empty(),"B3_only_rescuer_moves_and_occupancy_clears")
	game.players.erase(2); game.roster.erase(2); other.free()

func locker_dossier():
	var original=game.state
	var s=original.duplicate(true)
	game.state=s
	var rig=game.world.dressing.lockers.hide_supply
	var aisle=rig.exit_position()+rig.global_basis.z.normalized()*.15
	var p=game.local_player
	pose(game.world.layout.SPAWN,game.world.targets.reception.position)
	game.roster[3]=game.roster[1].duplicate()
	game._spawn_player(3)
	var guest=game.players[3]
	guest.set_physics_process(false)
	SurveyProbe.face(guest,aisle,game.world.targets.hide_supply.position)
	s.case_carrier=3; s.case_last_owner=3; s.archive_done=true
	guest.inventory.equipped="case"
	game._action(3,"extra","hide_supply")
	await cabinet_motion(guest,true)
	var story=load("res://scripts/campaign/facility_story.gd").new()
	story.game=game
	var record=story.player_record(guest)
	story.chapter={"model":{"data":{"facility_peers":{"3":"guest"},"facility_players":{"guest":record}}}}
	var saved={"case_carrier":3,"case_ground":false,"case_pos":guest.position}
	var missing=saved.duplicate()
	story.remap_peers(missing,{1:1})
	check(missing.case_carrier==0 and missing.case_ground and missing.case_pos.is_equal_approx(aisle),"B3_missing_carrier_keeps_exact_cabinet_approach")
	record.erase("section_revision")
	story.remap_peers(saved,{1:1})
	check(saved.case_pos.is_equal_approx(rig.exit_position()),"old_floor_returns_missing_carrier_to_current_aisle")
	var trapped={"case_carrier":0,"case_ground":true,"case_pos":rig.inside_position()}
	story.remap_peers(trapped,{1:1})
	check(trapped.case_pos.is_equal_approx(rig.exit_position()),"previously_dropped_binder_is_not_sealed_inside_locker")
	story.free()
	game._peer_disconnected(3)
	await wait(.95)
	check(s.case_ground and not s.case_carrier and s.case_pos.is_equal_approx(aisle) and s.hide_spots.is_empty(),"disconnect_returns_binder_before_door_closes")
	var spot=SurveyProbe.find(game,"dossier",false)
	check(not spot.is_empty(),"B3_closed_cabinet_binder_has_reachable_aimed_pickup")
	if not spot.is_empty():
		p.hold_progress=0.
		game.director.on_hold(p,"dossier",.81)
		check(s.case_carrier==p.peer_id and not s.case_ground and s.case_handoffs==1,"surviving_teammate_takes_the_only_copy")
	p.hold_progress=0.
	game.state=original
	game.director.update_case_target()

func patrol_identity():
	var s=game.state
	var patrol=game.monsters
	var live=s.monsters
	var seen=s.monster_seen.duplicate()
	var deck_cursor=patrol.cursor
	var passes=game.lockers.passes
	var checks_before=s.locker_checks
	# Restored after slot 2 rotated. The next deck draw used to reuse 4.
	s.monsters=live.duplicate(true)
	s.monsters[2].serial=4
	patrol.cursor=3
	game.lockers.passes={"monster_1":{},"monster_4":{}}
	s.locker_checks={"monster_1":{"peer":2},"monster_4":{"peer":1}}
	patrol.spawn_slot(0)
	check(s.monsters[0].serial==5 and s.monsters[2].serial==4 and s.monsters[3].serial==100000,"restored_patrol_rotation_cannot_alias_an_inspector")
	check(not s.locker_checks.has("monster_1") and not game.lockers.passes.has("monster_1") and s.locker_checks.has("monster_4"),"rotation_only_retires_its_own_inspection")
	# A save written by an older build may already contain the collision.
	s.monsters=s.monsters.duplicate(true)
	s.monsters[1].serial=4
	patrol.tick(0.)
	check(s.monsters[1].serial==4 and s.monsters[2].serial==6 and not s.locker_checks.has("monster_4") and not game.lockers.passes.has("monster_4"),"ambiguous_inspection_is_cancelled_instead_of_transferred")
	s.monsters=live; s.monster_seen=seen; patrol.cursor=deck_cursor
	game.lockers.passes=passes; s.locker_checks=checks_before
	patrol.tick(0.)

func visual_review():
	game.state.mimic_active=false; game.hud.notice_until=0
	var views=[
		["01-arrival","elevator",Vector3(0,0,16),Vector3(-4,1.6,11)],
		["02-reception","elevator",Vector3(-8.5,0,14),game.world.targets.reception.position],
		["03-security","security",Vector3(-6,0,-21),game.world.targets.security.position],
		["04-lounge","lounge",Vector3(22,0,-3),game.world.targets.coffee.position],
		["05-supply","supply",Vector3(-35.5,-8.4,-13),game.world.targets.supply_6.position],
		["06-observation-hall","hub",Vector3(1,0,.5),Vector3(0,1.75,-4.359)],
		["07-archive","archive",Vector3(-27,0,-11),game.world.targets.order_console_5.position],
		["08-custody","holding",game.world.layout.CUSTODY,game.world.layout.RELEASE+Vector3.UP*1.4],
		["09-power","power",Vector3(-23,-8.4,-6),game.world.targets.power.position],
		["10-medical","medical",Vector3(-21,-4.2,-10),game.world.targets.facility_cold.position],
		["11-office","office",Vector3(36,0,-10),Vector3(39,1.4,-15)],
		["12-ward","ward",Vector3(28.5,-4.2,-11),game.world.layout.mount("ward_1_view")],
		["13-dense-records","dense",Vector3(-36,0,-11),game.world.targets.facility_dense.position],
		["14-pump","pump",Vector3(26,-8.4,-11),game.world.targets.facility_inlet.position]]
	for item in views:
		pose(item[2],item[3])
		check(game.world.layout.at(item[2]).id==item[1],"view_in_"+item[0],item[2])
		await wait(.22); await shot(item[0])
	approach("security")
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
			game.storage.action(p,"container_collect",key)
			game.hud.backpack.close(false); s.elapsed+=1.
	check(s.team_fuses==2,"new_map_both_fuses_collectible")
	if approach("power"):
		game.request_action("inventory_equip","fuse")
		for i in 2:
			s.elapsed+=1.; game.request_action("install_fuse")
		check(s.fuses_installed and s.team_fuses==0 and p.inventory.amount("fuse",p)==0,"both_fuses_installed_at_panel")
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
		s.elapsed+=1.
		var ch=game.monitoring.region(game.world.targets.exit.position)
		check(game.monitoring.tasks(ch).any(func(job):return job.key=="exit" and "交档" in job.detail),"standalone_dispatch_starts_with_the_actual_carrier")
		s.case_ground=true; s.case_carrier=0
		check(not game.monitoring.tasks(ch).any(func(job):return job.key=="exit"),"lost_case_withdraws_dispatch_to_reader")
		s.case_ground=false; s.case_carrier=p.peer_id
		game.director.on_hold(p,"exit",1.9)
		check(game.director.lift_step(p)=="equip" and p.hold_progress==0.,"stowed_binder_cannot_precharge_the_reader")
		var press=InputEventAction.new(); press.action="interact"; press.pressed=true
		game._unhandled_input(press)
		check(p.inventory.equipped=="case" and not s.case_delivered,"E_draws_the_carriers_case_at_the_standalone_reader")
		s.elapsed+=1.
		game.director.on_hold(p,"exit",1.1)
		check(p.hold_progress>1. and not s.elevator_called,"partial_handoff_still_in_hand")
		p.yaw+=PI
		game.director.on_hold(p,"exit",1.1)
		check(p.hold_progress==0. and s.case_carrier==p.peer_id and not s.elevator_called,"stale_target_does_not_feed_the_binder_after_turning")
		approach("exit")
		game.director.on_hold(p,"exit",2.1); check(s.case_delivered and s.elevator_called,"case_handed_to_real_lift_reader")
		check(game.monitoring.tasks(ch).any(func(job):return job.key=="exit" and "核验" in job.detail),"filed_binder_changes_dispatch_to_assembly")
		s.elapsed=s.elevator_ready_at-.1
		game.director.on_hold(p,"exit",1.95)
		s.elapsed=s.elevator_ready_at+.1
		game.director.on_hold(p,"exit",.1)
		check(game.phase=="playing" and is_equal_approx(p.hold_progress,.1),"arrival_requires_fresh_verification")
		game.roster[975]=game.roster[1].duplicate()
		game.connection_tokens[975]="pending-arrival"
		game._spawn_player(975)
		var arrival=game.players[975]
		game.director.on_hold(p,"exit",.4)
		check(game.world.layout.at(arrival.position).id=="elevator" and game.director.lift_step(p)=="gather" and p.hold_progress==0.,"pending_spawn_in_lobby_interrupts_verification")
		arrival.last_packet=.001
		check(game.director.lift_step(p)=="depart","admitted_idle_employee_still_counts")
		arrival.death_until=s.elapsed+game.monsters.Timeline.DURATION
		game.director.on_hold(p,"exit",1.9)
		check(p.hold_progress==0. and game.director.outside_lift()==1,"execution_inside_lobby_blocks_departure_before_downed_tick")
		arrival.death_until=0.; arrival.downed=true; arrival.rescue_left=0.
		check(game.director.lift_step(p)=="gather","fallen_observer_still_needs_rescue")
		game._peer_disconnected(975)
		check(game.director.lift_step(p)=="depart","departure_recounts_after_disconnect")
		game.director.on_hold(p,"exit",2.)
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
			if stage==0 and p.hidden and p.hide_pressure>=85 and p.hide_cabinet.get("phase")=="inside":
				check(p.hide_key=="hide_supply" and Levels.number(p.position)==3,"remote_locker_occupancy_and_pressure_synced")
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
	var cabinet=game.world.dressing.lockers.hide_supply
	SurveyProbe.face(other,cabinet.exit_position(),game.world.targets.hide_supply.position)
	other.position_revision+=1
	game.expedition.action(other,"extra","hide_supply"); other.hide_pressure=85
	game.state.power_done=true; game.state.mimic_active=true; game.state.mimic=Vector3(0,0,14)
	game.state.mimic_started=game.state.elapsed-5; game.state.mimic_target=0
	# Keep the real snapshot/action loops running; freeze only AI locomotion.
	game.director.set_physics_process(false)
	deadline=Time.get_ticks_msec()+16000
	while not net_acks.has("reveal") and Time.get_ticks_msec()<deadline:
		game.state.mimic=Vector3(0,0,14); await wait(.1)
	for stage in ["hidden","radar","reveal"]: check(net_acks.has(stage),"client_ack_"+stage)
	check(other.battery<80 and not other.hidden,"host_applied_remote_scan_reveal_and_exit")
	stop_client.rpc_id(other.peer_id); await wait(.3)
	finish("network-host-report")

