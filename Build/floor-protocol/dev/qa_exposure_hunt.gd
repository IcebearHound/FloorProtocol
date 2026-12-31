extends "res://dev/qa_maintenance.gd"
## Isolated facility entrance save. Leave the real director, combat and nav on.
const Hunt=preload("res://scripts/exposure_hunt.gd")

func guest(id: int,token: String):
	game.roster[id]=game.roster[1].duplicate(true)
	game.connection_tokens[id]=token
	game._spawn_player(id)
	c.attach_member(id,token)
	return game.players[id]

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
	var marked="parked-guest-under-pursuit".repeat(2)
	var pending="parked-guest-on-full-meter".repeat(2)
	var ally=guest(2,marked)
	ally.health=49.; ally.supplies.aid=1; ally.safe_until=0.
	game.violate(ally,100.,"QA",false)
	Hunt.tick(game)
	if not check(Hunt.seconds(s,2)==20,"a guest has a real chase before leaving"): return
	var deadline=Hunt.find(s,2).pursuit_end
	game._peer_disconnected(2)
	Hunt.tick(game)
	ally=guest(3,marked)
	if not check(ally.exposure_resume_until==deadline and Hunt.find(s,2).is_empty(),"ordinary reconnect carries the remaining time to the same identity"): return
	game._peer_disconnected(3)
	var queued=guest(4,pending)
	game.violate(queued,100.,"QA",false)
	game._peer_disconnected(4)
	c.facility_story.retry_at_refuge()
	s.elapsed=s.refuge_until+.05
	game.monsters.tick(.016)
	check(s.monsters.size()==patrols and p.exposure_spent,"safe retry ends the chase without a delayed repeat")
	p.exposure=80.
	game.violate(p,20.,"QA",false)
	Hunt.tick(game)
	if not check(s.elapsed<deadline and Hunt.seconds(s,1)==20,"an unrelated hunt starts before the old deadline"): return
	ally=guest(5,marked)
	queued=guest(6,pending)
	check(ally.health==49. and ally.supplies.aid==1 and ally.exposure==100. and ally.exposure_resume_until==0.,"muster cancels only the absent guest's pursuit")
	check(queued.exposure==100. and queued.exposure_spent,"muster spends a parked alarm not yet dispatched")
	Hunt.tick(game)
	check(Hunt.seconds(s,1)==20 and s.monsters.size()==patrols+1,"late arrivals do not restart the failed shift's alarms")
	ally.exposure=90.
	game.violate(ally,10.,"QA",false)
	Hunt.tick(game)
	check(Hunt.seconds(s,5)==20 and Hunt.find(s,6).is_empty(),"a new crossing still alerts the returning owner")
