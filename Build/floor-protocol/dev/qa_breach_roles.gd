extends "res://dev/qa_five_day_world.gd"
## Host-only role fixtures. qa_last_room uses the actual approach, controller
## and rendered camera. This case isolates simultaneous membership changes.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
var b

func prepare_room():
	var w=c.five_day
	var f=c.model.data.five_day
	f.world.actors={}
	c.State.FiveDay.enter(c.model,"D5-04")
	w.initialize_event()
	for id in range(2,9):
		game.roster[id]=game.roster[1].duplicate(true)
		game._spawn_player(id)
		game.players[id].set_physics_process(false)
		c.member_tokens[id]=str(id).repeat(64)
		c.ready_peers[id]=true
	c.Layout.assign(c)
	var stock=w.preparation.reserve.state()
	stock.goods={"bread":16,"water":16,"parts":2,"battery":1}
	stock.radio_cell=true
	c.Domestic.flags(c.model.data,"HouseA").radio_location="bathroom"
	for key in w.preparation.reserve.GEAR.keys()+w.preparation.reserve.EVAC_GEAR.keys():
		f.items[key]=true; stock.gear[key]=true
	f.world.well_tools={"progress":1.,"mode":"stored","holder":0,"token":"","blocked":false}
	c.model.data.supplies.flashlight=1
	f.done={"delay":true,"cache":true}
	c.model.data.flags.bath_door_open=false
	c.model.data.flags.home_door_open=false
	c.door_pivot("home_door").rotation.y=0.
	c.door_pivot("bath_door").rotation.y=0.
	w.spawn_actor("siege_0",0,c.Layout.home_point(c,"Visitor")-c.ORIGIN,"siege_wait")
	f.world.actors.siege_0.home=f.world.actors.siege_0.position.duplicate()
	for id in game.players: game.players[id].global_position=c.Layout.bathroom_spawn(c,id)
	b=w.refuge.breach
	c.public=c.model.public_view()

func advance(until: float):
	for frame in 720:
		if b.live.is_empty() or b.live.time>=until: return
		c.model.data.total_time+=.025
		b.tick(.025)
		c.update_doors(.025)
		for p in game.players.values(): b.pose(p)

func send(id: int,action: String):
	c.five_day.transact(id,b.ACTION,action,Beat.stamp(b.live,action))

func last_escape(s: Dictionary):
	# Nobody braces. Arrive just inside the final escape window. Eight
	# staggered mounts alone take longer than the entire countdown.
	advance(Beat.STRIKES[2]+Beat.GRACE+.12)
	check(s.phase=="last" and s.integrity==0.,"three uncovered impacts snap the latch")
	if s.phase!="last": return
	var deadline=s.changed+Beat.LAST_CHANCE
	advance(deadline-.29)
	for id in game.players:
		game.players[id].global_position=b.crew.center
		send(id,"run")
	check(s.runners.size()==8 and b.crew.last_start(s)>deadline,"eight timely E presses reserve eight ladder positions")
	if s.runners.size()!=8: return
	advance(deadline+.18)
	check(s.phase=="last" and not b.crew.below(s),"the host cannot fail players for the scripted queue")
	advance(b.crew.last_start(s)+b.crew.LIP+1.18)
	check(s.phase=="quiet" and b.crew.below(s),"only the last head crossing the rim starts the retreat")
	advance(s.changed+9.)
	check(b.live.is_empty() and b.state().get("breach")=="escaped" and not c.failure,"everyone makes it back without damage from the queue")
	check(game.players.values().all(func(p): return c.Layout.in_bathroom(c,p.global_position)),"the last-second escape brings the whole team back upstairs")
	c.five_day.interaction.tick(.15)
	check(c.model.data.five_day.event=="D5-05","a full escape still requires the broadcast")

func scenario():
	var last=game.players[8]
	last.global_position=c.Layout.home_point(c,"BathroomOutside")
	b.tick(.02)
	check(b.live.is_empty(),"a player still in the hall holds the cut")
	last.global_position=c.Layout.bathroom_spawn(c,8)
	c.ready_peers.erase(8)
	b.tick(.02)
	check(b.live.is_empty(),"do not roll during guest map loading")
	c.ready_peers[8]=true
	b.tick(.02)
	check(b.live.get("phase","")=="film","the last ready occupant starts one shared film")
	if b.live.is_empty(): return
	var take=b.live.take
	send(1,"brace")
	check(b.live.held.is_empty(),"a key in the film cannot choose a role")
	advance(.05)
	var s=b.live
	check(s.phase=="brace" and b.state().breach=="threshold" and s.take==take,"one shared cut and threshold")
	check(c.network_view(c.public).bath_assault.take==take and not s.has("operators"),"late-join view has the live take without controller identities")
	if OS.get_environment("FLOOR_PROTOCOL_BREACH")=="escape":
		last_escape(s)
		return
	for id in game.players:
		game.players[id].global_position=b.crew.door+Vector3(.21 if id%2 else -.21,0,-.69)
		send(id,"brace")
	if s.held.size()!=8:
		check(false,"eight live holders accepted")
		return
	var occupied={}
	for hand in s.held.values(): occupied[hand.slot]=true
	check(occupied.size()==8,"eight simultaneous bodies receive separate shoulder positions")
	advance(.61)
	for id in [7,8]:
		send(id,"release")
		b.pose(game.players[id])
		game.players[id].global_position=b.crew.center
		send(id,"run")
	if s.runners.size()!=2:
		check(false,"two players can switch to the ladder")
		return
	check(s.held.size()==6 and s.runners[8].at>=s.runners[7].at+b.crew.GAP,"two queued escapes while six keep the door")
	advance(3.5)
	var rider=game.players[7]
	check(rider.global_position.y<game.players[8].global_position.y-.95 and c.Layout.in_bathroom(c,b.crew.saved_position(7,rider.global_position)),"separate ladder levels, saved positions remain above")
	var old_stamp=Beat.stamp(s,"A")
	advance(Beat.STRIKES[0]-.13)
	for id in range(1,7):
		var pick=Beat.direction(s,id)
		if id==1: send(id,Beat.KEYS[(pick+1)%3])
		send(id,Beat.KEYS[pick])
	check(s.picks.get(1)=="wrong" and s.picks.get(2)=="hit","mashing does not correct a spent key or affect another player")
	c.member_tokens[4]="f".repeat(64)
	advance(Beat.STRIKES[0]+.1)
	check(not s.held.has(4) and not s.picks.has(4),"a replacement identity cannot inherit force or grip")
	advance(Beat.STRIKES[0]+.32)
	check(s.exposed==6 and s.covered==4 and is_equal_approx(s.integrity,89.),"partial coverage charges only two of six exposed people")
	game.players[4].global_position=b.crew.door+Vector3.FORWARD*.65
	send(4,"brace")
	for i in range(1,Beat.STRIKES.size()):
		advance(Beat.STRIKES[i]-.12)
		if s.wave!=i or s.phase!="brace":
			check(false,"door active at wave "+str(i))
			return
		if i==1:
			b.request(1,"A",old_stamp)
			check(s.picks.is_empty(),"a previous beat cannot consume the new one")
		for id in range(1,7): send(id,Beat.KEYS[Beat.direction(s,id)])
		check(s.picks.size()==6,"six independent receipts at impact "+str(i+1))
	advance(15.1)
	check(s.phase=="quiet" and s.wave==8,"mixed strategy survives the last strike")
	advance(23.)
	check(b.resolved() and b.state().breach=="split" and b.live.is_empty() and b.operators.is_empty(),"mixed outcome retires live authority")
	check(game.players.values().all(func(p): return c.Layout.in_bathroom(c,p.global_position)),"all players back in the room before the broadcast gate")
	c.five_day.interaction.tick(.15)
	check(c.model.data.five_day.event=="D5-05","the original all-here gate starts the broadcast exactly once")

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-breach-roles.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	game.local_player.set_physics_process(false)
	c.model.begin_five_day(301); c.public=c.model.public_view(); c.Layout.assign(c); c.update_stage()
	c.five_day.initialize_structure(); await frames()
	prepare_room()
	scenario()
	print("BREACH_ROLES ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames()
	quit(0 if failures.is_empty() else 1)
