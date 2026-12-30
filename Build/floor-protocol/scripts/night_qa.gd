extends RefCounted

func run(t):
	var g=t.game
	var s=g.state
	var p=g.local_player
	var d=g.director
	s.rules=[]
	s.stun_until=s.elapsed+100
	p.safe_until=0
	p.monitor=false
	g.hud.rules_visible=false
	t.check(s.case_carrier==p.peer_id,"archive_assigns_authoritative_carrier")
	t.pose(Vector3(-3,0,14.75),Vector3(2,1.64,14.75))
	await t.wait(.2)
	var start=p.position
	Input.action_press("sprint")
	Input.action_press("forward")
	await t.wait(.6)
	Input.action_release("forward")
	Input.action_release("sprint")
	t.check(p.position.distance_to(start)<1.6,"carrying_disables_sprint")
	g.request_action("drop_case")
	t.check(s.case_ground and s.case_carrier==0,"J_drops_recoverable_dossier")
	var drop=s.case_pos
	t.pose(drop+Vector3(0,0,1.3),drop+Vector3(0,.48,0))
	await t.wait(.2)
	t.check(p.aim_target()=="dossier","dynamic_dossier_area_reachable",p.aim_target())
	t.key(KEY_E,true)
	await t.wait(1.1)
	t.key(KEY_E,false)
	t.check(s.case_carrier==p.peer_id and not s.case_ground,"actual_hold_recovers_dossier")
	# Drive scheduler boundaries without waiting minutes; movement remains real.
	t.pose(Vector3(-3,0,14.75),Vector3(2,1.55,14.75))
	s.night_phase="calm"
	s.phase_until=s.elapsed
	d.automatic=true
	d.tick(0)
	t.check(s.night_phase=="omen" and not s.mimic_active and s.phase_until>s.elapsed+6,"director_warns_before_spawning")
	s.phase_until=s.elapsed
	d.tick(0)
	t.check(s.night_phase=="hunt" and s.mimic_active,"director_starts_real_hunt")
	t.check(s.mimic.distance_to(p.position)>=6.5,"mimic_spawns_outside_contact_range")
	s.phase_until=s.elapsed
	d.tick(0)
	t.check(s.night_phase=="recovery" and not s.mimic_active and not s.blackout,"director_guarantees_recovery_window")
	d.automatic=false
	s.elapsed=96
	s.blackout=true
	s.rules=["light"]
	s.elapsed=130
	t.check(not g.is_yellow(),"blackout_suspends_yellow_light_rule")
	s.blackout=false
	t.check(g.is_yellow(),"yellow_light_rule_resumes_with_power")
	s.rules=[]
	s.stun_until=s.elapsed+100
	s.mimic_active=true
	s.mimic=Vector3(2,0,14.75)
	s.mimic_target=p.peer_id
	s.mimic_started=s.elapsed-10
	s.mimic_skin="characters/employee"
	d.path_clock=1
	d.path.clear()
	p.exposure=0
	p.gaze=0
	t.pose(Vector3(-3,0,14.75),Vector3(2,1.55,14.75))
	await t.wait(.8)
	var still=s.mimic
	await t.wait(1.0)
	t.check(s.mimic.distance_to(still)<.04 and s.mimic_watched,"direct_gaze_freezes_mimic")
	await t.wait(2.3)
	t.check(p.gaze>3 and p.exposure>5,"long_gaze_exposes_identity")
	await t.screenshot("19-mimic-eye-contact")
	p.monitor=true
	await t.wait(.65)
	t.check(s.mimic.distance_to(still)>.5,"monitor_cannot_freeze_physical_mimic")
	p.monitor=false
	p.detector=true
	p.emf_until=0
	p.battery=60
	g.request_action("scan")
	t.check(not s.mimic_active and s.mimic_repel_until>s.elapsed+11 and p.battery==55,"EMF_repels_mimic_with_real_resource_cost")
	# An opaque wall and a closed interface both invalidate claimed eye contact.
	t.pose(Vector3(-4,0,6),Vector3(4,1.55,6))
	t.check(not d.observing(p,Vector3(4,0,6)),"walls_block_gaze")
	t.pose(Vector3(-3,0,14.75),Vector3(2,1.55,14.75))
	p.focus_blocked=true
	t.check(not d.observing(p,Vector3(2,0,14.75)),"modal_ui_blocks_gaze")
	p.focus_blocked=false
	s.mimic_active=true
	s.mimic=Vector3(2,0,14.75)
	s.mimic_started=s.elapsed-10
	s.mimic_target=p.peer_id
	s.rules=["bell"]
	s.elapsed=136.1
	t.pose(Vector3(-3,0,14.75),Vector3(-6,1.6,14.75))
	var bell_pos=s.mimic
	await t.wait(.6)
	t.check(s.mimic.distance_to(bell_pos)<.04,"mandatory_bell_stop_also_stops_mimic")
	s.rules=[]
	s.stun_until=s.elapsed+100
	s.blackout=true
	t.pose(Vector3(-3,0,14.75),Vector3(2,1.55,14.75))
	s.mimic=Vector3(3,0,14.75)
	await t.wait(.25)
	await t.screenshot("20-emergency-lighting")
	s.blackout=false
	# A hidden employee is ignored even at contact distance.
	p.hidden=true
	s.mimic=p.position-Vector3.RIGHT*.3
	await t.wait(1.0)
	t.check(not p.captured,"unseen_hiding_blocks_mimic_capture")
	p.hidden=false
	p.safe_until=0
	p.gaze=0
	s.mimic=p.position-Vector3.RIGHT*.5
	d.path.clear()
	d.path_clock=1
	await t.wait(1.3)
	t.check(p.death_until>s.elapsed and not p.captured,"mimic_execution_precedes_transport")
	await t.wait(1.7)
	t.check(p.captured,"unwatched_contact_captures_player")
	t.check(s.case_ground and s.case_carrier==0,"capture_drops_dossier_before_transport")
	g.release_player(p)
	t.check(p.safe_until>s.elapsed+11,"rescue_grants_mimic_grace_period")
	s.mimic_active=false
	s.night_phase="calm"
	s.phase_until=s.elapsed+99
	s.blackout=false
	s.stun_until=0
	p.exposure=0
	p.gaze=0
	# Return the case to its owner for the subsequent regression capture checks.
	drop=s.case_pos
	t.pose(drop+Vector3(0,0,1.3),drop+Vector3(0,.48,0))
	await t.wait(.2)
	t.key(KEY_E,true)
	await t.wait(1.1)
	t.key(KEY_E,false)
	t.check(s.case_carrier==p.peer_id,"case_remains_recoverable_after_mimic_attack")
	s.rules=["bell","crouch"]
