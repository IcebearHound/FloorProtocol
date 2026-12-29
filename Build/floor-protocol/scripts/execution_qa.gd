extends Node

const Timeline=preload("res://scripts/execution_timeline.gd")
var game
var checks=[]
var failed=0
var output_dir="res://qa/release-v073/source"
var net_acks={}
var done=false

func check(ok: bool,label: String,detail: Variant=""):
	checks.append({"name":label,"passed":ok,"detail":str(detail)})
	if not ok: failed+=1
	print("EXEC_","PASS " if ok else "FAIL ",label," ",detail)

func wait(t: float=.06):
	await get_tree().create_timer(t).timeout

func shot(name: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(name+".png"))

func finish(name: String="execution-report"):
	var data={"release":"0.7.3","renderer":RenderingServer.get_current_rendering_method(),"headless":DisplayServer.get_name()=="headless","checks":checks,"failed":failed}
	FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE).store_string(JSON.stringify(data,"  "))
	print("EXEC_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func reset_player():
	var p=game.local_player
	p.death_until=0; p.captured=false; p.downed=false; p.health=p.max_health(); p.safe_until=0; p.hidden=false
	p.position=Vector3(0,0,16); p.last_safe=p.position; p.target_pos=p.position
	p.yaw=0; p.pitch=0; p.rotation=Vector3.ZERO
	p.camera.position=Vector3(0,1.64,0); p.camera.rotation=Vector3.ZERO
	p.execution.stop(); p.arm_motion.update(0)
	game.state.mimic_active=false; game.state.mimic_execute_until=0
	game.hud.notice_until=0

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--execution-net-host") or game.boot_args.has("--execution-net-client"):
		await network(); return
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.director.set_physics_process(false)
	game.monsters.automatic=false
	game.local_player.set_physics_process(false)
	game.state.rules=[]
	for key in game.world.doors: game.world.doors[key].opened=true
	await wait(.7)
	reset_player()
	var p=game.local_player; var s=game.state
	var original=s.monsters.duplicate(true)
	var m=original[0].duplicate(true)
	m.pos=Vector3(0,0,14.8); m.kind="listener"; m.mode="idle"; m.target=0; m.until=0
	s.monsters=[m]; s.elapsed=20; game.monsters.automatic=true
	for i in range(30):
		s.elapsed+=.02; game.monsters.tick(.02)
		if p.death_until>s.elapsed: break
	check(p.death_until>s.elapsed and s.elapsed-20<=.38,"ordinary_contact_commits_within_380ms",s.elapsed-20)
	check(not game.monsters.begin_execution(p,m.pos,m),"same_victim_cannot_restart_execution")
	game.monsters.automatic=false
	reset_player(); s.elapsed=30
	p.position=Vector3(0,0,11.7); p.last_safe=p.position
	m.pos=Vector3(0,0,10.4); m.mode="attack"; m.until=30.31; m.hit=false; m.target=p.peer_id
	game.world.doors.door_entry.opened=false; await wait(.6)
	game.monsters.automatic=true; game.monsters.tick(.02); game.monsters.automatic=false
	check(p.death_until==0,"closed_door_still_blocks_short_attack")
	game.world.doors.door_entry.opened=true; await wait(.6)
	reset_player(); s.elapsed=35; m.pos=Vector3(0,0,14.8); m.mode="windup"; m.until=35.22; m.hit=false
	p.position.x=3.5; s.elapsed=35.4; game.monsters.automatic=true; game.monsters.tick(.02); game.monsters.automatic=false
	check(p.death_until==0,"leaving_reach_before_hit_still_evades")
	check(Timeline.BRUTE_WINDUP>Timeline.WINDUP and Timeline.BRUTE_WINDUP<.8,"brute_retains_readable_short_charge_cue")
	reset_player(); s.elapsed=50; s.monsters=[]
	s.mimic_active=true; s.mimic=p.position+Vector3(0,0,.8); s.mimic_started=46
	s.mimic_reveal_until=60; s.mimic_attack_after=0; s.mimic_target=p.peer_id
	game.director.contact.clear()
	for i in range(12):
		s.elapsed+=.02; game.director.tick_mimic(.02)
		if p.death_until>s.elapsed: break
	check(p.death_until>s.elapsed and s.elapsed-50<=.24,"mimic_contact_uses_short_grab",s.elapsed-50)
	check(p.death_serial==-1 and p.death_actor==game.world.mimic.appearance,"mimic_execution_uses_actual_appearance")
	s.monsters=original
	var catalog=game.cast.pool("threat")
	for i in range(catalog.size()):
		reset_player(); s.elapsed=100+i*4
		m=original[0].duplicate(true); m.key=catalog[i].key; m.kind=game.monsters.kind_for(m.key)
		m.pos=p.position+Vector3(0,0,-1.15); m.serial=100+i; s.monsters=[m]
		p.execution.prepare(p,m.key)
		check(game.monsters.begin_execution(p,m.pos,m),"starts_"+m.key)
		var begin=s.elapsed
		p.execution.update(.016)
		var actor=p.execution.actor
		check(actor.animation.has_animation("motion/kill_"+p.death_style) and actor.animated_bones>0,"attack_clip_has_rig_"+str(i))
		var positions=[]
		var aims=[]; var focuses=[]
		var rigs=[]; actor.Motion.find_rigs(actor.model,rigs)
		for t in [.12,.64,.78,1.29,1.43]:
			s.elapsed=begin+t; p.execution.update(.016)
			aims.append(-p.arm_motion.view_camera.basis.z); focuses.append(p.execution.focus)
			var values=[]
			for rig in rigs:
				for b in range(rig.get_bone_count()):
					if actor.Motion.tag(rig.get_bone_name(b)).ends_with("_forearm"):
						values.append(rig.global_transform*rig.get_bone_global_pose(b).origin)
			positions.append(values)
		var travel=0.0
		if positions[1].size()>0:
			for b in range(positions[1].size()): travel=maxf(travel,positions[1][b].distance_to(positions[2][b]))
		check(travel>.025,"attacker_arms_make_real_strike_"+str(i),travel)
		check(focuses[1].distance_to(focuses[2])>.001 and aims[1].distance_to(aims[2])>.001,"camera_tracks_animated_rig_"+str(i))
		s.elapsed=begin+.78; p.execution.update(.016); await wait(.035)
		check(not p.held_arms.visible and p.execution.actor.visible and not p.held_detector.visible,"victim_sees_attacker_without_first_person_arms_"+str(i))
		check(p.camera.fov<=53 and p.arm_motion.view_camera.fov<=43,"both_worlds_zoom_in_"+str(i))
		var direction=(p.execution.focus-p.arm_motion.view_camera.position).normalized()
		check((-p.arm_motion.view_camera.basis.z).dot(direction)>.99,"attacker_stays_in_forced_frame_"+str(i))
		var before=Vector2(p.yaw,p.pitch); var mouse=InputEventMouseMotion.new(); mouse.relative=Vector2(800,600)
		p._unhandled_input(mouse)
		check(before==Vector2(p.yaw,p.pitch),"victim_cannot_turn_out_of_execution_"+str(i))
		check(p.held_arms.get_child_count()==0,"execution_keeps_first_person_arms_removed_"+str(i))
		await shot("cast-%02d" % i)
		check(p.camera.global_position.distance_to(p.position+Vector3(0,1.64,0))<.001,"camera_does_not_lunge_through_walls_"+str(i))
		s.elapsed=begin+Timeline.DURATION+.01; game.monsters.tick(.02); p.execution.update(.02)
		check(p.downed and p.rescue_left==120. and not p.execution.active and not actor.visible,"down_and_proxy_cleanup_"+str(i))
	# Full continuous playback, with frames at the contact and each later attack.
	for kind in ["listener","watcher","brute"]:
		reset_player(); s.elapsed+=5
		var choices=catalog.filter(func(e): return game.monsters.kind_for(e.key)==kind)
		m=original[0].duplicate(true); m.key=choices[0].key; m.kind=kind; m.serial+=50
		m.pos=p.position+Vector3(0,0,-1.15); s.monsters=[m]
		p.execution.prepare(p,m.key); game.monsters.begin_execution(p,m.pos,m)
		var begin=s.elapsed
		for frame in range(65):
			s.elapsed=begin+frame/30.0
			p.execution.update(1.0/30)
			await wait(1.0/30)
			if frame in [4,11,19,24,38,44,49,61]: await shot(kind+"-%02d" % frame)
		check(p.execution.event_count==3,"three_timed_impact_cues_"+kind,p.execution.event_count)
		s.elapsed=begin+2.2; game.monsters.tick(.02); await wait()
		check(p.camera.fov==79 and p.camera.position==Vector3(0,1.64,0) and p.arm_motion.view_camera.fov==58 and p.arm_motion.view_camera.rotation.length()<.001,"camera_restored_after_"+kind)
	reset_player(); p.arm_motion.update(0)
	check(p.held_light.visible and not p.held_arms.visible and not p.execution.active,"ordinary_handheld_pose_restored")
	game.monsters.begin_execution(p,p.position+Vector3(0,0,-1),m)
	p.execution.update(.016)
	var old_actor=p.execution.actor
	game.start_solo(); game.set_physics_process(false); game.director.automatic=false; game.monsters.automatic=false
	await wait(.2)
	check(not is_instance_valid(old_actor) and not game.local_player.execution.active and not game.local_player.held_arms.visible,"restart_during_execution_frees_old_presentation")
	finish()

@rpc("any_peer","call_remote","reliable")
func acknowledge(stage: String):
	if game.authority: net_acks[stage]=true

@rpc("authority","call_remote","reliable")
func stop_client():
	done=true

func network():
	if game.boot_args.has("--execution-net-client"):
		game.join_game("127.0.0.1")
		var deadline=Time.get_ticks_msec()+45000
		var stage=0
		while not done and Time.get_ticks_msec()<deadline:
			await wait(.04)
			if not is_instance_valid(game.local_player) or game.state.is_empty(): continue
			var p=game.local_player; var s=game.state
			if stage==0 and p.death_until>s.elapsed and p.execution.active:
				check(p.death_actor==s.execution_test_actor and p.death_style=="slam","remote_actual_attacker_and_style")
				check(is_equal_approx(p.death_started,s.execution_test_start) and absf(p.death_until-p.death_started-Timeline.DURATION)<.001,"remote_server_timeline_matches")
				check(p.execution.actor.visible and not p.held_arms.visible and not p.monitor,"remote_cinematic_active")
				acknowledge.rpc_id(1,"attack"); stage=1
			elif stage==1 and p.downed:
				check(not p.execution.active and not p.execution.actor.visible and p.rescue_left>110.,"remote_down_cleans_up"); acknowledge.rpc_id(1,"downed"); stage=2
			elif stage==2 and not p.downed:
				check(p.camera.fov==79 and p.held_light.visible,"remote_release_restores_controls_and_hands"); acknowledge.rpc_id(1,"released"); stage=3
		if not done: check(false,"network_timeout")
		finish("execution-client-report"); return
	game.host_game()
	var deadline=Time.get_ticks_msec()+30000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_peers_connected")
	if game.roster.size()!=2: finish("execution-host-report"); return
	game.start_round(7171); game.director.automatic=false; game.director.set_physics_process(false); game.monsters.automatic=false; game.state.rules=[]
	await wait(1)
	var p
	for id in game.players:
		if id!=1: p=game.players[id]
	p.safe_until=0
	var m=game.state.monsters[0]
	m.kind="brute"; m.pos=p.position+Vector3(0,0,-1.1)
	game.state.execution_test_actor=m.key; game.state.execution_test_start=game.state.elapsed
	check(game.monsters.begin_execution(p,m.pos,m),"host_starts_remote_execution")
	deadline=Time.get_ticks_msec()+10000
	while not net_acks.has("downed") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(net_acks.has("attack") and net_acks.has("downed"),"remote_received_attack_then_down")
	p.health=40; game.campaign.vitals.recover(1,p)
	while not net_acks.has("released") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(net_acks.has("released"),"remote_release_acknowledged")
	stop_client.rpc_id(p.peer_id); await wait(.3)
	finish("execution-host-report")
