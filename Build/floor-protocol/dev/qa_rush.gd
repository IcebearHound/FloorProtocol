extends "res://dev/qa_maintenance.gd"
## Put the same attacker on the center line of the gate corridor each time.
## No tampering with its windup, hit, heading, contact, or recovery time.
const Cue=preload("res://scripts/pursuit_cue.gd")
const Rush=preload("res://scripts/campaign/rush_line.gd")
var s
var runner

func drill():
	s=game.state; p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.director.automatic=false; game.monsters.automatic=false
	for m in s.monsters:
		if m.kind=="brute" and runner==null: runner=m
		else:
			m.mode="stun"; m.until=s.elapsed+30.
	if not check(runner!=null,"saved shift includes a charging actor"): return
	for direction in [-1,1,0]:
		runner.pos=Vector3(0,0,-19.5); runner.mode="idle"; runner.target=0
		floor_test.pose(Vector3(0,.01,-14.25),Vector3(0,1.42,-19.5))
		await floor_test.wait(.46)
		game.monsters.automatic=true
		await floor_test.wait(.32)
		var cue=Cue.mark(game,p)
		print("LINE ",cue," runner ",runner.mode," at ",p.position," hp ",p.health)
		await floor_test.shot("line-"+str(direction))
		if not check(runner.mode=="windup" and cue.get("options",[])==[-1,1],"both sides open"): return
		var fixed=runner.heading
		if direction!=0:
			var code=KEY_A if direction<0 else KEY_D
			await tap(code)
			if not check(p.sidestep.active(p) and p.sidestep.side==direction,"turn a tap into a step"): return
			await floor_test.wait(.33)
			print("DODGE ",p.position," mark ",Cue.mark(game,p))
			await floor_test.shot("dodge-"+str(direction))
			check(direction*p.position.x>Rush.WIDTH and absf(p.position.x)<1.6 and runner.heading==fixed,"actual movement inside the corridor, no homing")
			check(not Rush.exposed(Rush.alignment(runner,p.position)) and Cue.mark(game,p).get("options",[]).is_empty(),"no second prompt when clear")
		var end=s.elapsed+3.
		while runner.mode!="recover" and s.elapsed<end: await physics_frame
		game.monsters.automatic=false
		print("CONTACT ",s.elapsed," ",runner.mode," hp ",p.health," pos ",runner.pos)
		await floor_test.shot("end-"+str(direction))
		if not check(runner.mode=="recover" and p.health==(100 if direction!=0 else 55),"a dodge clears the body; standing still takes the full hit"): return
		if direction!=0: await floor_test.wait(.8)
	var first=runner.until-s.elapsed
	check(first>2.4,"time to clear the low gate after a hit")
	check(not Rush.touches(runner,runner.pos-runner.heading*.65),"no backward hit")
	# A menu key cannot initiate a dash or change the camera's orientation.
	await tap(KEY_R); await tap(KEY_D)
	check(not p.sidestep.active(p) and game.ui_block,"map owns its keys")
	await tap(KEY_R)
	await floor_test.wait(.3)
	await shove()

func shove():
	var attacker=s.monsters.filter(func(m):return m.kind=="watcher")[0]
	runner.mode="recover"; runner.until=s.elapsed+15.; runner.pos=Vector3(0,0,-20)
	floor_test.pose(Vector3(0,0,-14.25),Vector3(0,1.47,-15.66))
	attacker.pos=Vector3(0,0,-15.66)
	attacker.mode="idle"; attacker.target=0
	await floor_test.wait(1.2)
	game.monsters.automatic=true
	await floor_test.wait(.16)
	var cue=Cue.mark(game,p)
	if not check(cue.get("text","")=="推开","facing the next attacker enables a timed push"): return
	await floor_test.shot("brace")
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	for down in [true,false]:
		event.pressed=down
		Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
		await physics_frame
	var until=attacker.until
	var contact=attacker.pos
	check(attacker.mode=="stun" and until>s.elapsed+2.45 and attacker.poise==42,"actual timed counter and original poise damage")
	await floor_test.wait(.35)
	await floor_test.shot("breathing")
	check(attacker.pos.distance_to(contact)>.7 and attacker.pos.distance_to(p.position)>2.1,"attacker physically reels out of reach")
	floor_test.pose(attacker.pos+Vector3(0,.01,1.25),attacker.pos+Vector3.UP*1.5)
	check(Cue.mark(game,p).get("kind")=="break" and p.health==55,"successful shove carries through attack time")
	await floor_test.wait(.62)
	check(c.survival.melee(p) and attacker.poise==24 and attacker.until==until,"follow-up hit cannot shorten the interruption")
	await floor_test.wait(1.02)
	check(c.survival.melee(p) and attacker.poise==6 and attacker.until==until,"no fresh opening from mashing")
	await floor_test.wait(1.)
	check(c.survival.melee(p) and attacker.poise==60 and attacker.until>s.elapsed+3.9,"poise break still earns four seconds")
