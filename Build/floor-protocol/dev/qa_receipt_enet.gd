extends "res://dev/qa_close_call_enet.gd"
## Real ENet delivery of admission, ordinary updates and a lost frame.
## The glass, players and blocking wall are real 3D nodes on the host.
class Courier extends CharacterBody3D:
	var moving=false
	var hopping=false
	var avatar={"animation":null,"locomotion":"idle"}
	var pursuit=Pursuit.new()
	func near(at: Vector3,radius: float) -> bool: return global_position.distance_to(at)<radius

func marker(parent,label: String,at: Vector3=Vector3.ZERO):
	var node=Node3D.new(); parent.add_child(node); node.name=label; node.position=at
	return node

func run():
	if not await connect_pair(): finish(); return
	var w=host.five_day
	var address=w.air.delivery
	w.Rules.enter(host.model,"D2-01")
	var f=host.model.data.five_day
	f.done.ask=true; f.done.label=true
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=40.
	var state={"phase":"waiting","chasing":false,"target":0,"hit_at":-100.,"until":0.,"skin":host.RESIDENT_SKINS[1]}
	f.world.actors.fake_courier=state
	var actor=Courier.new(); host.game.add_child(actor); w.actors.fake_courier=actor
	var p=host.game.players[remote]; var a=host.game.local_player; var b=guest.game.local_player
	host.member_tokens[1]="a".repeat(64); host.member_tokens[remote]="b".repeat(64)
	marker(marker(host.map,"Buildings"),"HouseA")
	host.targets.home_door=marker(host.map,"Door",Vector3(0,1,.5))
	host.targets.visitor=marker(host.map,"Visitor",Vector3(.2,1.5,.65))
	a.position=Vector3(0,0,.82); p.position=Vector3(.2,0,1.88); b.position=p.position
	w.visitors.w=w; w.visitors.c=host
	var peek=w.visitors.peek; peek.setup(w.visitors)
	for c in [host,guest]:
		var screen=Control.new(); c.game.add_child(screen)
		c.survival.hunt_warning=preload("res://scripts/campaign/hunt_warning.gd").new()
		c.survival.hunt_warning.setup(c,screen)
	check(w.Hunt.victim(w,"home_door")==a,"without a lens the closest resident wins")
	a.hidden=true
	check(w.Hunt.victim(w,"home_door")==p,"hidden bystander cannot be selected")
	a.hidden=false
	peek.request(remote,"open","visitor")
	check(peek.watching(remote) and not peek.allowed(remote),"actual remote lens still works after checking the waybill")
	peek.request(remote,"stop","visitor")
	check(w.Hunt.victim(w,"home_door")==a,"released lens loses priority immediately")
	peek.request(remote,"open","visitor")
	peek.sessions[remote].expires=-1.
	check(w.Hunt.victim(w,"home_door")==a,"expired lens cannot steal the hit")
	peek.request(remote,"open","visitor")
	host.member_tokens[remote]="c".repeat(64)
	check(w.Hunt.victim(w,"home_door")==a,"a replacement peer never inherits a lease")
	peek.request(remote,"open","visitor")
	check(w.Hunt.victim(w,"home_door")==p,"farther active eye beats the opener")
	host.model.data.flags.home_door_open=true
	w.Hunt.begin(w,"home_door",["fake_courier"])
	w.Hunt.begin(w,"home_door",["fake_courier"])
	var hunt=f.world.door_hunts.home_door
	check(w.Hunt.valid(f.world),"valid ongoing encounter")
	var corrupt=f.world.duplicate(true)
	corrupt.door_hunts.home_door.seconds=-1.
	check(not w.Hunt.valid(corrupt),"invalid cover is rejected on load")
	corrupt=f.world.duplicate(true)
	corrupt.door_hunts.home_door.keys.append("missing")
	check(not w.Hunt.valid(corrupt),"a missing actor cannot silently clear cover")
	address.print_label(w,actor,state,.1)
	await sync(true)
	check(guest.public.inbreath.receipt.id==remote and guest.public.inbreath.receipt.paid>0.,"the paper and the eye have the same owner")
	check(not guest.public.five_day.world.door_hunts.home_door.has("token") and hunt.token==host.member_tokens[remote],"public state never contains the private binding")
	check(b.impact.kind=="receipt" and p.health==78 and b.health==78 and a.health==100 and not a.restrained(),"one forced face on the guest, no spillover")
	for body in [p,b]: body.impact.tick(body,1.2)
	host.model.data.total_time+=1.61
	address.print_label(w,actor,state,.1)
	for c in [host,guest]: c.survival.hunt_warning.present(c,c.game.local_player,true)
	check(guest.survival.hunt_warning.visible and not host.survival.hunt_warning.visible,"hide cue only for the marked guest")
	var door=StaticBody3D.new(); door.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(door); door.position.z=1.06
	var leaf=CollisionShape3D.new(); leaf.shape=BoxShape3D.new()
	leaf.shape.size=Vector3(5,5,.18); door.add_child(leaf)
	await physics_frame; await physics_frame
	host.model.data.flags.home_door_open=false
	w.Hunt.tick(w,9.99)
	check(state.chasing and hunt.mode=="corner" and hunt.seconds>9.98,"9.99 seconds behind a real wall is insufficient")
	state.until=host.model.data.total_time+.3
	actor.pursuit.follow(w,actor,state,.01)
	check(state.target==remote and actor.pursuit.offer.is_empty(),"closer visible host cannot steal the chase or take a swing")
	await sync()
	check(b.impact.kind.is_empty() and guest.public.five_day.world.door_hunts.home_door.seconds>9.98 and not guest.public.inbreath.has("receipt"),"no replay on an ordinary snapshot")
	door.collision_layer=0
	await physics_frame; await physics_frame
	w.Hunt.tick(w,.01)
	check(hunt.mode=="" and hunt.seconds==0.,"reacquiring a glimpse cancels all progress")
	p.hidden=true; p.hide_key="home_wardrobe"; p.hide_cabinet={"phase":"enter"}
	check(w.Hunt.witness(w,p)=="fake_courier","the body walking in is visible despite the cabinet reservation")
	door.collision_layer=1; await physics_frame; await physics_frame
	check(w.Hunt.witness(w,p).is_empty(),"the same reservation behind a wall is not witnessed")
	w.Hunt.tick(w,4.)
	check(hunt.seconds==0.,"stepping inside is not yet hiding")
	p.hide_cabinet.phase="inside"
	w.Hunt.tick(w,9.9)
	check(hunt.mode=="cabinet" and state.chasing,"almost ten seconds inside still leaves the hunt active")
	p.hide_cabinet.phase="exit_open"; w.Hunt.tick(w,.02)
	check(hunt.seconds==0.,"an early exit loses all cabinet credit")
	p.hidden=false; p.hide_key=""; p.hide_cabinet={}
	p.hurt_until=0; host.model.data.total_time+=2.
	check(host.vitals.damage(p,25,"fake_courier"),"normal melee can still hurt the target")
	await sync(true)
	check(b.health==53 and not b.restrained() and a.health==100,"later contact does not force another portrait")
	await check_pull(actor,p,b)
	print("RECEIPT_ENET ",checks," failures=",failed)
	finish()

func check_pull(actor,p,b):
	# Exercise the production host session and network pose, leaving only
	# cabinet geometry to the physical-map test. Miss one live drag frame.
	host.elevator.c=host # Downing stores the real exit in the member record.
	var cabinet=host.wardrobe.cabinets
	p.hidden=true; p.hide_key="home_wardrobe"; p.hide_yaw=PI
	p.hide_return=p.position+Vector3.FORWARD; p.collision_mask=0
	var start=p.position
	cabinet.catch_wardrobe(p,"wardrobe","fake_courier")
	actor.position=cabinet.Pull.stance(p,null,"caught",0.)
	await sync(true)
	check(b.restrained() and b.hide_cabinet.hunter=="fake_courier" and b.hide_return.is_equal_approx(p.hide_return),"the guest receives the same witness, exit and input lock")
	cabinet.transact(remote,"leave","wardrobe")
	for beat in [["rattle",.32],["pry",.38],["reach",.54],["drag",.39]]:
		host.model.data.total_time+=beat[1]; cabinet.tick(beat[1])
		await sync(true)
		if not check(b.hide_cabinet.get("phase","")==beat[0] and b.restrained(),"client follows "+beat[0]+" and cannot leave"): return
	guest.drop_next=true
	host.model.data.total_time+=.14; cabinet.tick(.14)
	host.sync_state(false)
	for i in 8: await process_frame
	host.model.data.total_time+=.23; cabinet.tick(.23)
	await sync()
	check(b.position.is_equal_approx(p.position) and b.position.distance_to(start)>.2 and b.position.distance_to(p.hide_return)>.2,"a lost pose is recovered mid-pull, not at the exit")
	check(absf(cabinet.Pull.age(guest,b)-.37)<.01 and b.hide_cabinet.phase=="drag","no replay of the guest animation clock")
	host.model.data.total_time+=.32; cabinet.tick(.32)
	await sync(true)
	check(b.hide_cabinet.get("phase","")=="blow" and b.position.is_equal_approx(p.hide_return) and b.health==53,"guest reaches the outside before the fatal blow")
	host.model.data.total_time+=.67; cabinet.tick(.67)
	await sync(true)
	check(b.downed and b.health==0 and not b.hidden and b.hide_cabinet.is_empty() and b.collision_mask==9 and not b.restrained(),"only the executed guest is unclipped and downed")
	var saved=host.model.data.members[host.member_tokens[remote]].position
	check(Vector3(saved[0],saved[1],saved[2]).is_equal_approx(p.hide_return),"resuming points outside the cabinet")
	check(host.game.local_player.health==100 and not host.vitals.team_downed() and not cabinet.sessions.has(remote),"the other resident can rescue the guest; the cabinet is vacant")
