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
	await check_party(w,a,p,b)
	peek.request(remote,"open","visitor")
	w.Hunt.begin(w,"home_door",["fake_courier"])
	w.Hunt.begin(w,"home_door",["fake_courier"])
	var hunt=w.Hunt.for_player(host.model.data,remote)
	check(w.Hunt.valid(f.world),"valid ongoing encounter")
	var corrupt=f.world.duplicate(true)
	corrupt.door_hunts.home_door.tracks.fake_courier.seconds=-1.
	check(not w.Hunt.valid(corrupt),"invalid cover is rejected on load")
	corrupt=f.world.duplicate(true)
	corrupt.door_hunts.home_door.keys.append("missing")
	check(not w.Hunt.valid(corrupt),"a missing actor cannot silently clear cover")
	address.print_label(w,actor,state,.1)
	await sync(true)
	check(guest.public.inbreath.receipt.id==remote and guest.public.inbreath.receipt.paid>0.,"the paper and the eye have the same owner")
	check(not w.Hunt.for_player(guest.public,remote).has("token") and hunt.token==host.member_tokens[remote],"public state never contains the private binding")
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
	check(b.impact.kind.is_empty() and w.Hunt.for_player(guest.public,remote).seconds>9.98 and not guest.public.inbreath.has("receipt"),"no replay on an ordinary snapshot")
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

# Use the same two live peers and the real lens lease. No client gets to
# select a pursuer, restart somebody else's clock or replay the opening.
func check_party(w,a,p,b):
	var f=host.model.data.five_day; var original=f.world
	f.world=original.duplicate(true); f.event="D4-01"; f.done.open=true
	var keys=["group_0","group_1","group_2"]; var rows=f.world.actors
	for i in keys.size():
		w.spawn_actor(keys[i],i,Vector3.ZERO,"waiting")
		var actor=Courier.new(); host.game.add_child(actor); w.actors[keys[i]]=actor
	w.group_visit.c=host; w.group_visit.w=w
	w.group_visit.effect("D4-01","open",{"id":1})
	w.group_visit.effect("D4-01","open",{"id":1})
	await sync(true)
	var hunt=f.world.door_hunts.home_door
	check(w.Hunt.valid(f.world) and hunt.tracks.size()==2 and rows.group_0.target==remote and rows.group_2.target==1,"the eye and opener each get a different attacker")
	check(a.health==75 and p.health==75 and b.health==75 and a.restrained() and b.restrained(),"both local screens get exactly one contact")
	check(not rows.group_1.chasing and rows.group_1.target==0 and rows.group_1.has("entry_slot") and not rows.group_1.has("tell"),"the spare visitor walks in without a victim or a strike")
	var sent=guest.public.five_day.world.door_hunts.home_door
	check(sent.tracks.size()==2 and sent.tracks.values().all(func(t):return not t.has("token")) and hunt.tracks.group_0.token==host.member_tokens[remote],"neither private binding travels over ENet")
	var invalid=f.world.duplicate(true)
	invalid.door_hunts.home_door.tracks.group_2.target=remote
	invalid.actors.group_2.target=remote
	check(not w.Hunt.valid(invalid),"even a matching actor and clock cannot double-book a resident")
	for resident in [p,a,b]: resident.impact.release()
	for c in [host,guest]:
		c.survival.hunt_warning.present(c,c.game.local_player,true)
		check(c.survival.hunt_warning.visible,"every marked local player gets the hide warning")
	# One pursuer is around a corner. Both the other pursuer and the
	# unassigned entrant are in plain view next to the cabinet.
	w.actors.group_0.position.z=-30.
	w.Hunt.tick(w,3.)
	check(w.Hunt.witness(w,p).is_empty() and w.Hunt.witness(w,a)=="group_2","only your own pursuer can witness your entry")
	a.hidden=true; a.hide_key="home_wardrobe"; a.hide_cabinet={"phase":"inside"}
	w.Hunt.tick(w,6.99)
	await sync()
	var corner=w.Hunt.for_player(guest.public,remote); var cabinet=w.Hunt.for_player(host.public,1)
	check(corner.mode=="corner" and corner.seconds>9.98 and cabinet.mode=="cabinet" and absf(cabinet.seconds-6.99)<.01,"owner-specific cover and independent times survive an ordinary snapshot")
	w.Hunt.reset_cover(host,1)
	w.Hunt.tick(w,.02)
	w.Hunt.begin(w,"home_door",keys)
	await sync()
	check(not rows.group_0.chasing and rows.group_0.target==0 and rows.group_2.chasing and rows.group_2.target==1 and hunt.tracks.size()==1,"one escape neither ends the group nor reallocates a target")
	check(not f.done.has("escape") and w.Hunt.valid(f.world) and w.Hunt.for_player(guest.public,remote).is_empty() and w.Hunt.for_player(host.public,1).seconds<.03,"the cleared resident stays safe; the remaining clock is theirs alone")
	guest.survival.hunt_warning.present(guest,b,true)
	check(not guest.survival.hunt_warning.visible and a.health==75 and b.health==75,"the cleared guest loses the cue and cannot be attacked again on re-open")
	a.hidden=false; a.hide_key=""; a.hide_cabinet={}
	check_full_roster(w,hunt.keys,a,p)
	# Drain the second group's reliable impacts before releasing the screens.
	await sync(true)
	for key in keys:
		w.actors[key].queue_free(); w.actors.erase(key)
	f.world=original; f.event="D2-01"; f.done.erase("open")
	for resident in [p,a,b]:
		resident.impact.release(); resident.health=100.; resident.hurt_until=0.
	for resident in [p,a]: host.vitals.remember(resident)
	await sync(true)

func check_full_roster(w,keys,a,p):
	var world=host.model.data.five_day.world; var rows=world.actors
	# Two more host-side roster entries: a third target and a farther bystander.
	var extra=[]
	for i in 2:
		var resident=preload("res://scripts/player.gd").new()
		resident.game=host.game; resident.peer_id=2+i if remote>3 else 4+i; resident.health=100.
		host.game.add_child(resident); resident.position=Vector3(0,0,1.1+i*3.)
		host.game.players[resident.peer_id]=resident; extra.append(resident)
	world.door_hunts.clear()
	for k in keys: w.spawn_actor(k,0,Vector3.ZERO,"waiting")
	w.visitors.peek.request(remote,"open","visitor")
	w.Hunt.begin(w,"home_door",keys)
	check(keys.map(func(k):return rows[k].target)==[remote,1,extra[0].peer_id] and w.Hunt.valid(world),"eye first, then increasing door distance, including the third independent target")
	check(p.health==50 and a.health==50 and extra[0].health==75 and extra[1].health==100 and w.Hunt.for_player(host.model.data,extra[1].peer_id).is_empty(),"only three of four residents are hit and marked")
	extra[0].downed=true; w.Hunt.tick(w,0.)
	check(not rows[keys[2]].chasing and rows[keys[2]].target==0 and rows[keys[0]].chasing and rows[keys[1]].chasing and extra[1].health==100,"a downed target ends just that pursuit, without hand-off to a bystander")
	for resident in extra:
		host.game.players.erase(resident.peer_id); resident.queue_free()
	# A save made before one-to-one assignment has one clock for all three.
	world.door_hunts.home_door={"keys":keys,"task":"escape","target":remote,"token":host.member_tokens[remote],"mode":"corner","seconds":4.}
	for k in keys: rows[k].chasing=true; rows[k].target=remote
	check(w.Hunt.valid(world),"a pre-split group save still loads")
	w.Hunt.restore(w)
	check(w.Hunt.valid(world) and w.Hunt.for_player(host.model.data,remote).seconds==4. and not rows.group_1.chasing and not rows.group_2.chasing and p.health==50 and a.health==50,"legacy cover is retained, with no new impact or extra pursuer")

func check_pull(actor,p,b):
	# Exercise the production host session and network pose, leaving only
	# cabinet geometry to the physical-map test. Miss one live drag frame.
	host.elevator.c=host # Downing stores the real exit in the member record.
	host.five_day.underground.c=host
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
