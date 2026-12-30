extends "res://dev/qa_maintenance.gd"
## Isolated facility entrance save. Leave the real director, combat and nav on.
const Hunt=preload("res://scripts/exposure_hunt.gd")

func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	await floor_test.wait(.6)
	if not check(game.nav_ready and game.authority and game.players.size()==1,"one authority on the floor"): return
	floor_test.pose(game.world.layout.SPAWN,Vector3(0,1,8))
	var s=game.state
	s.elapsed=53.; s.rules=["quiet"]; s.night_phase="calm"; s.phase_until=135.; s.mimic_active=false
	game.director.automatic=true; game.monsters.automatic=true
	var patrols=s.monsters.size()
	for m in s.monsters:
		m.mode="stun"; m.until=s.elapsed+120.
	p.hurt_until=s.elapsed+120.; p.safe_until=0.; p.exposure=99.9
	await floor_test.wait(.15)
	check(Hunt.find(s,p.peer_id).is_empty() and s.night_phase=="calm","99.9 is below the cap")
	p.safe_until=s.elapsed+1.
	game.expedition.noise(p,p.position)
	game.monsters.tick(.016)
	check(p.exposure==100. and not p.exposure_spent and s.monsters.size()==patrols,"noise capped, grace respected")
	p.safe_until=0.
	await physics_frame; await physics_frame
	var chase=Hunt.find(s,p.peer_id)
	if not check(not chase.is_empty() and chase.target==p.peer_id and chase.mode=="run" and s.night_phase=="hunt","automatic pursuit of the exposed player"): return
	var first=chase.pos
	var end=chase.pursuit_end
	check(first.distance_to(p.position)>6. and is_equal_approx(end-chase.spawned,20.),"real approach and twenty seconds")
	await floor_test.wait(.6)
	check(first.distance_to(chase.pos)>.2 and not s.mimic_active,"pursuer moves without a bonus watcher")
	check(chase.pursuit_end==end and s.monsters.size()==patrols+1,"holding at 100 never stacks or renews")
	await floor_test.shot("pursuit")
	if not check(c.facility_story.checkpoint() and c.facility_story.restore(),"save and continue in pursuit"): return
	s=game.state
	chase=Hunt.find(s,p.peer_id)
	if not check(p.exposure_spent and not chase.is_empty() and chase.pursuit_end==end,"restore keeps the original deadline"): return
	p.supplies.aid=1
	preload("res://scripts/campaign/facility_care.gd").use_pack(game,p)
	check(p.exposure==60. and not p.exposure_spent and Hunt.seconds(s,p.peer_id)>0,"aid re-arms but does not cancel")
	game.violate(p,40.,"QA",false)
	game.monsters.tick(.016)
	check(chase.pursuit_end>end and s.monsters.size()==patrols+1,"second crossing extends the same pursuer")
	s.elapsed=chase.pursuit_end+.05
	game.director.tick(.016); game.monsters.tick(.016); game.monsters.tick(.016)
	check(s.monsters.size()==patrols and Hunt.seconds(s,p.peer_id)==0 and s.night_phase=="recovery","expiry at 100 is final")
	p.exposure=80.
	game.violate(p,20.,"QA",false)
	game.monsters.tick(.016)
	check(Hunt.seconds(s,p.peer_id)==20,"a fresh alarm interrupts recovery")
	c.facility_story.retry_at_refuge()
	s.elapsed=s.refuge_until+.05
	game.monsters.tick(.016)
	check(s.monsters.size()==patrols and p.exposure_spent,"safe retry ends the chase without a delayed repeat")
