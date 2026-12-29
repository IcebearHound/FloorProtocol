extends "res://dev/qa_registry_interface.gd"
## Authority-side edge cases. This test freezes normal scheduling after
## loading a fresh residential campaign and steps only the revival clock.
var c
var p
var friend
var v

func advance(count: int,keep=true):
	for i in count:
		if keep and i%6==0: v.request(1,2,true)
		p.held_item.update(p,1./60)
		friend.held_item.update(friend,1./60)
		v.tick(1./60)

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or "--development" not in OS.get_cmdline_user_args(): quit(2); return
	root.unfocusable=true
	game=Session.new()
	root.add_child(game)
	await frames(5)
	c=game.campaign; c.model.save_path="user://qa-echo-boundaries.json"
	await game.campaign_loading.begin(false)
	check(c.active and game.practice,"fresh scene")
	game.process_mode=Node.PROCESS_MODE_DISABLED; c.map.process_mode=Node.PROCESS_MODE_ALWAYS
	p=game.local_player
	game.roster[2]=game.roster[1].duplicate(true); game.roster[2].name="邵罗"
	game._spawn_player(2); friend=game.players[2]
	v=c.vitals
	c.member_tokens[2]="b".repeat(64)
	c.Nutrition.bind(c.model.data,2,c.member_tokens[2])
	var needs=c.Nutrition.state(c.model.data,2)
	needs.hunger=0.; needs.hydration=0.
	v.bind(friend,c.member_tokens[2])
	p.position=c.ORIGIN+Vector3(0,.05,60); p.yaw=0
	friend.position=p.position+Vector3(0,0,-1.3)
	await physics_frame; await physics_frame
	c.model.data.supplies.defibrillator=0
	v.damage(friend,200)
	check(friend.downed and not c.failure and v.can_reach(p,friend),"partner down in reach")
	var ledger=c.model.data.physical_items
	ledger.bags.offline={"defibrillator":1}
	c.model.data.supplies.defibrillator=1
	v.request(1,2)
	check(not p.revive_target,"distant and offline packs are not emergency stores")
	ledger.bags.erase("offline")
	var previous=ledger.duplicate(true)
	ledger.bags.local={"defibrillator":1}; ledger.members["1"]="local"
	ledger.bags.friend={"defibrillator":1}; ledger.members["2"]="friend"
	c.model.data.supplies.defibrillator=2
	check(v.device_source(c.model.data,p,friend)==1,"prefer own unit to patient's")
	v.request(1,2,false,2)
	check(not p.revive_target,"do not swap the displayed owner at contact")
	v.request(1,2,false,1); advance(6,false)
	ledger.bags.local.defibrillator=0
	c.model.data.supplies.defibrillator=1
	advance(1,false)
	check(not p.revive_target and ledger.bags.friend.defibrillator==1,"do not switch to patient's unit mid-hold")
	c.model.data.physical_items=previous
	c.model.data.supplies.defibrillator=0
	p.health=20; v.request(1,2,true)
	check(not p.revive_target,"cannot give the last twenty points")
	p.health=21; v.request(1,2,true)
	advance(52,false)
	check(not p.revive_target and p.health==21 and friend.downed,"no heartbeat; no cost")
	advance(34)
	p.health=19; advance(1)
	check(not p.revive_target and friend.health==0 and p.health==19,"recheck after damage")
	p.health=100
	advance(38)
	p.position.x+=4; advance(1)
	check(not p.revive_target and p.health==100 and friend.downed,"distance cancels mid-hold")
	p.position.x-=4
	var wall=StaticBody3D.new(); wall.collision_layer=1
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(3,3,.12)
	wall.add_child(shape); c.map.add_child(wall); wall.global_position=(p.position+friend.position)*.5+Vector3.UP
	await physics_frame; await physics_frame
	advance(30)
	check(not p.revive_target and not v.can_reach(p,friend),"cannot share through a wall")
	wall.free(); await physics_frame; await physics_frame
	advance(36)
	var initial=p.revive_progress
	v.answer(1,1,1); v.answer(2,1,2)
	check(p.revive_echo==0 and p.revive_progress==initial,"wrong sender and future reply rejected")
	v.answer(2,1,1)
	var credited=p.revive_progress
	v.answer(2,1,1)
	check(p.revive_echo==1 and credited>initial and credited==p.revive_progress,"one credit per beat")
	v.cancel(1)
	advance(345)
	check(friend.downed and p.health==100 and p.revive_progress>.85,"no automatic discount on silence")
	check(needs.hunger==0. and needs.hydration==0.,"interrupted and unfinished rescues never refill needs")
	advance(36)
	check(not friend.downed and friend.health==40 and p.health==80,"six second fallback works without patient input")
	check(needs.hunger==30. and needs.hydration==30. and c.Nutrition.stamina_factor(c.public,2)==1.,"rescue restores both needs and releases the stamina cap")
	check(not v.damage(friend,30),"protection window on recovery")
	advance(20)
	check(p.health==80,"stale hold does not cost extra")
	c.Nutrition.tick(c.model.data,300.,game.players); v.deprivation_tick(300.)
	check(friend.health==40 and needs.hunger==20. and needs.hydration==15.,"five minutes after rescue, no starvation damage")
	friend.hurt_until=0; v.damage(friend,200)
	check(friend.rescue_left==120. and not friend.fully_dead(),"first down gets a full two minutes")
	c.paused=true; v.tick(4.); c.paused=false
	check(friend.rescue_left==120.,"paused time is not borrowed from a rescue")
	v.tick(119.75)
	var identity=c.member_tokens[2]
	v.bind(friend,identity)
	check(friend.downed and not friend.fully_dead() and is_equal_approx(friend.rescue_left,.25),"rejoin resumes the same last quarter second")
	v.request(1,2,true); v.tick(.25)
	check(friend.fully_dead() and p.revive_target==0 and v.attempts.is_empty(),"timeout interrupts a rescue without billing")
	var saved=game.campaign_loading.resume_reader(); saved.save_path=c.model.save_path
	check(saved.load_game() and saved.data.vitals_profiles[identity].rescue_left==0,"death saved by stable identity")
	v.request(1,2,true); v.request(1,2,false,v.Life.COMPRESS)
	check(not p.revive_target and friend.fully_dead(),"a corpse cannot take ordinary aid")
	var hp=p.health
	c.perform(1,"recall","2","start")
	check(p.recall_dials.size()==6 and p.revive_target==2,"manual recall starts near a corpse")
	if p.recall_dials.size()!=6: quit(1); return
	var first=p.recall_dials[5]
	c.perform(1,"recall","2",str(first)+":lock")
	check(friend.fully_dead() and p.recall_dials[4]==1 and p.revive_progress==0.,"locking an open circuit gives feedback, no progress")
	p.position.x+=4; v.tick(.02)
	check(p.recall_dials.is_empty() and not p.revive_target and friend.fully_dead(),"leaving the body interrupts recall")
	p.position.x-=4; c.perform(1,"recall","2","start")
	var before=p.recall_dials.duplicate()
	c.perform(1,"recall","2",str(first)+":-")
	check(before==p.recall_dials,"a stale command cannot turn the next operator's ring")
	for ring in 3:
		var nonce=str(p.recall_dials[5])+":"
		for n in p.recall_dials[ring]: c.perform(1,"recall","2",nonce+"-")
		c.perform(1,"recall","2",nonce+"lock")
		check(friend.fully_dead()==(ring!=2),"three aligned circuits required: "+str(ring+1))
	check(not friend.downed and friend.health==40 and p.recall_dials.is_empty() and p.health==hp,"recall restores a living identity without an inventory loan")
	friend.hurt_until=0; v.damage(friend,200)
	p.health=10
	for i in 90:
		v.request(1,2,false,v.Life.COMPRESS)
		advance(6,false)
	check(not friend.downed and p.health==10,"empty-handed rescue works even for a wounded teammate")
	friend.hurt_until=0; v.damage(friend,200)
	p.hurt_until=0; v.damage(p,200)
	advance(315,false)
	check(not c.failure and p.rescue_left>114.,"no automatic five-second wipe")
	v.line.give_up(v,1,true); advance(35,false)
	check(not p.fully_dead() and p.release_progress==0.,"interrupted surrender is cancelled")
	for i in 16:
		v.line.give_up(v,1,true)
		advance(6,false)
	check(p.fully_dead() and not friend.fully_dead() and not c.failure,"only the consenting peer is dead")
	v.tick(friend.rescue_left)
	advance(90,false)
	check(c.failure and c.modal_key=="failure","full wipe still opens retry")
	await shot("wipe")
	print("TETHER_LIMITS checks=",checks.size()," failures=",failures)
	game.process_mode=Node.PROCESS_MODE_INHERIT
	game.return_menu(); await frames(4)
	if not failures.is_empty(): quit(1); return
	game.request_quit()
