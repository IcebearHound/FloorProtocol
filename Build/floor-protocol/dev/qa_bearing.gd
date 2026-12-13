extends "res://dev/qa_maintenance.gd"
## Mark two sides of the same supply room door. No edits to aim response,
## contact, gaze, day clock or attack timers after the encounter starts.
const Cue=preload("res://scripts/pursuit_cue.gd")
const Pair=preload("res://scripts/campaign/double_entry.gd")
var s

func drill():
	p=game.local_player; s=game.state
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	await floor_test.wait(.5)
	if not check(Pair.active(s),"fresh inbound save uses a paired signature"): return
	check_pair()
	floor_test.pose(Vector3(20.3,0,6.6),game.world.targets.hide_supply.position)
	await floor_test.wait(.3)
	await tap(KEY_R); var yaw=p.yaw
	await tap(KEY_C); await floor_test.wait(.26)
	check(game.ui_block and is_equal_approx(p.yaw,yaw),"map owns input")
	await tap(KEY_R); await floor_test.wait(.3)
	if not check(game.director.spawn_mimic(),"a real gaze actor spawned"): return
	s.mimic=Vector3(20.3,0,11.6)
	await floor_test.wait(.2)
	check(Cue.mark(game,p).is_empty() and not game.director.can_pursue(p),"wall occludes its bearing")
	s.mimic=Vector3(20.3,0,5.05)
	await floor_test.wait(.42)
	var mark=Cue.mark(game,p)
	await floor_test.shot("behind")
	if not check(mark.get("text")=="C   回头" and mark.dir.y>.95 and mark.grip>.2 and p.health==100,"grip is readable before it can harm"): return
	await tap(KEY_C)
	await floor_test.wait(.35)
	await floor_test.shot("facing")
	check(absf(angle_difference(yaw,p.yaw))>3.11 and absf(p.pitch)<.02,"C turns 180 and levels the head")
	check(s.mimic_watched and not s.grip.has(p.peer_id) and s.stare>0 and p.health==100,"direct look breaks contact")
	await floor_test.wait(.77)
	await floor_test.shot("held")
	check(s.get("recoil_until",0)>s.elapsed and Cue.mark(game,p).get("text")=="趁现在走","stare creates a real crossing window")
	await tap(KEY_C); await floor_test.wait(.45)
	check(is_equal_approx(absf(angle_difference(yaw,p.yaw)),0.) and not s.mimic_watched and not s.grip.has(p.peer_id),"turn away while flinching")
	var until=s.elapsed+6.
	while not p.downed and s.elapsed<until: await physics_frame
	check(p.downed and p.health==0 and Cue.mark(game,p).is_empty(),"ignoring the returning pursuer has consequences")

func check_pair():
	# Exercise both tails and both forgery types with isolated dictionaries.
	for number in [241,242]:
		for start in [404,405]:
			for expected in [0,1]:
				var test=s.duplicate(true); test.erase("double_entry"); test.elapsed=0.
				test.parity=number%2; test.visitor_expected=expected; test.visitor_number=start
				Pair.begin(test,number)
				var face=test.visitor_skin
				var accepted=(test.visitor_number%2==test.parity and test.visitor_claim==test.visitor_expected)
				check(not test.orders[5].seen and not Pair.sealed(test),"no unsigned orders")
				test.visitor_index+=1
				Pair.advance(test,accepted,true)
				var valid=(test.visitor_number%2==test.parity and test.visitor_claim==test.visitor_expected)
				check(accepted!=valid and test.visitor_skin==face and not test.visitor_checked and not test.visitor_crosschecked,"same employee, exactly one valid certificate")
	var old=s.duplicate(true); old.erase("double_entry"); old.orders_required=4
	Pair.begin(old,301)
	check(not Pair.active(old) and old.orders_required==4,"ongoing legacy shift unchanged")
