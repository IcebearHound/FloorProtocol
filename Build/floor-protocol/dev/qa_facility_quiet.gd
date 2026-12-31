extends "res://dev/qa_maintenance.gd"
## Facility entrance fixture. Drive the same two host ticks as a live shift
## with controlled movement samples, independently of patrol placement.
const Signals=preload("res://scripts/facility_signals.gd")
const Hunt=preload("res://scripts/exposure_hunt.gd")

func advance_floor(frames: int):
	for i in frames:
		game.state.elapsed+=.05
		game.expedition.tick(.05)
		game._tick_players(.05)

func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	await floor_test.wait(.6)
	if not check(game.authority and game.nav_ready and game.players.size()==1,"isolated host with patrol grid"): return
	game.set_physics_process(false); p.set_physics_process(false)
	floor_test.pose(game.world.layout.SPAWN,Vector3(0,1,8))
	var s=game.state
	s.elapsed=53.; s.rules=[]; s.monsters=[]; s.night_phase="calm"; s.phase_until=180.
	p.safe_until=0.; p.exposure=0.; p.grounded=true; p.crouching=false; p.velocity=Vector3.RIGHT*5.
	var before=s.violations
	advance_floor(8)
	check(p.exposure==0. and before==s.violations,"no unposted rule")
	s.rules=["quiet"]; s.elapsed=51.
	advance_floor(10)
	check(p.exposure==0. and Signals.signals(game,p).is_empty(),"no early foot penalty")
	s.elapsed=52.; p.crouching=true
	advance_floor(20)
	check(p.exposure==0. and Signals.signals(game,p)[0][1]=="避免噪音","crouching is quiet even when braking from a run")
	p.crouching=false; p.velocity=Vector3.RIGHT*2.85
	advance_floor(20)
	check(is_equal_approx(p.exposure,6.) and s.violations==before+1,"one walking bout, no passive decay")
	p.velocity=Vector3.RIGHT*5.
	advance_floor(20)
	var warning=Signals.signals(game,p)[0]
	check(is_equal_approx(p.exposure,22.) and s.violations==before+1 and warning[2]==Signals.STOP and warning[1].begins_with("脚步"),"running raises the same red warning faster")
	await floor_test.shot("quiet-steps")
	p.velocity=Vector3.ZERO
	advance_floor(10)
	check(p.exposure<22. and p.quiet_rule.cue.is_empty(),"stopping clears the warning and resumes decay")
	p.grounded=false; p.position.y+=1.
	advance_floor(3)
	var prior=p.exposure
	p.position.y-=1.; p.grounded=true
	advance_floor(1)
	check(is_equal_approx(p.exposure,prior+20.) and s.violations==before+2 and p.quiet_rule.cue=="落地","one real landing")
	p.grounded=false; p.position.y+=1.
	advance_floor(1)
	p.position.y-=1.; p.grounded=true; p.position_revision+=1
	advance_floor(1)
	check(s.violations==before+2,"authoritative relocation is not a landing")
	prior=p.exposure
	p.quiet_rule.toggle_door(game,p,"door_power_south")
	check(p.exposure==prior,"one manual opening is safe")
	s.elapsed+=.8
	p.quiet_rule.toggle_door(game,p,"door_power_south")
	check(p.exposure==prior+12. and p.quiet_rule.cue=="摔门","rapid reversal of the same door")
	s.elapsed=72.; p.velocity=Vector3.RIGHT*5.
	advance_floor(1)
	check(s.violations==before+3 and Signals.signals(game,p).is_empty(),"timer ends the restriction")

	s.elapsed=120.; p.velocity=Vector3.ZERO; p.exposure=0.
	before=s.violations
	game.expedition.noise(p,p.position)
	advance_floor(75)
	check(s.noise_active and p.exposure==0.,"device started before quiet hours")
	advance_floor(30)
	check(s.violations==before+1 and p.exposure>=4.9 and p.quiet_rule.cue=="设备","ongoing playback crosses into quiet hours just once")
	var end=s.noise_until
	prior=p.exposure
	game.request_action("say_quick","0"); game.request_action("say_quick","1")
	check(s.noise_active and s.noise_until==end and s.noise_at==0. and p.exposure==prior+20. and p.quiet_rule.cue=="喊话","one accepted shout, no radio restart")
	var listener={"kind":"listener","pos":p.position+Vector3.RIGHT*6.}
	check(game.monsters.select_target(listener)==p,"a stationary caller is heard immediately")
	advance_floor(40)
	check(game.monsters.select_target(listener)==null and s.violations==before+2,"the voice fades without turning into another lure")
	s.elapsed=end; advance_floor(1)
	check(not s.noise_active and not s.has("noise_owner"),"playback ends with its owner cleared")
	p.velocity=Vector3.RIGHT*5.; p.exposure=0.
	advance_floor(130)
	Hunt.tick(game)
	check(p.exposure==100. and Hunt.seconds(s,p.peer_id)==20 and s.violations==before+3,"sustained running alone triggers the real pursuit")
	await floor_test.shot("quiet-hunt")
