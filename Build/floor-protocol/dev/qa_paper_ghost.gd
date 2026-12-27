extends SceneTree
## --headless --script res://dev/qa_paper_ghost.gd
## Real player capsules and first-hit physics, controlled campaign clock.
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Player=preload("res://scripts/player.gd")
var c=Chapter.new()
var ghost=c.paper_ghost
var checks=0
var failures=0

class Room extends Node3D:
	var authority=true
	var practice=false
	var phase="playing"
	var paper_pranks=false
	var players={}
	var local_player
	var state={"elapsed":5.}
	var campaign_loading={"busy":false}
	var campaign
	func clear_line(a: Vector3,b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,9)).is_empty()

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1

func add_player(id: int,pos: Vector3):
	var p=Player.new(); p.game=c.game; p.peer_id=id
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.27; shape.shape.height=1.72; shape.position.y=.88
	p.collision_layer=2; p.add_child(shape); p.position=pos
	c.game.add_child(p)
	p.set_physics_process(false); p.set_process(false)
	c.game.players[id]=p; c.ready_peers[id]=true
	c.member_tokens[id]="resident-"+str(id)
	ghost.set_ready(id,true)
	return p

func sample():
	for p in c.game.players.values(): p.trail_accepted_at=Time.get_ticks_usec()*.000001

func advance(seconds: float):
	for frame in roundi(seconds*60):
		sample()
		c.game.state.elapsed+=1./60.
		ghost.tick(c,1./60.)

func acknowledge(id: int):
	ghost.receive(c,id,"seen",str(roundi(ghost.play.start*1000.)),c.game.players[id].trail_revision,Vector2.ZERO)

func try_mask(p,to=3,seen=true) -> bool:
	sample()
	if not ghost.begin_prank(c,p,to,Vector2(p.yaw,p.pitch)): return false
	if seen: acknowledge(to)
	return true

func swing(a,seen=true) -> bool:
	sample()
	if not ghost.begin_prank(c,a,3,Vector2(a.yaw,a.pitch),true): return false
	if seen: acknowledge(3)
	return true

func palms(room,a,b,other,door):
	room.state.elapsed=404.
	a.position=Vector3(0,0,.69)
	a.yaw=0.; a.pitch=-.08; b.yaw=PI
	other.position=Vector3(1.1,0,1.2)
	await physics_frame; await physics_frame
	var safe=[a.health,b.health,b.stamina,b.battery,b.inventory.snapshot(),b.position,b.velocity,c.model.data.duplicate(true)]
	a.stamina=29.
	check(not swing(a) and a.stamina==29.,"insufficient stamina")
	a.stamina=140.
	a.shoulder.applied=true
	check(not swing(a),"looking over a shoulder cannot swing through the body")
	a.shoulder.applied=false
	b.yaw=0.
	check(not swing(a),"no slap from behind")
	b.yaw=PI; a.position.z=.81
	check(not swing(a),"shorter reach than mask")
	a.position.z=.69; a.crouching=true
	check(not swing(a),"cannot swing from crouch")
	a.crouching=false; b.crouching=true
	check(not swing(a),"no low blow")
	b.crouching=false; a.pitch=-.82
	check(not swing(a),"must aim near the face")
	a.pitch=-.08; ghost.set_ready(3,false)
	check(not swing(a),"opting out blocks the slap too")
	ghost.set_ready(3,true)
	door.position=Vector3(0,1,.34)
	await physics_frame; await physics_frame
	check(not swing(a) and a.stamina==140. and ghost.spent.is_empty(),"blocked attempts never cost stamina")
	door.position.x=5.
	await physics_frame; await physics_frame
	check(swing(a,false) and a.stamina==110.,"only the accepted swing costs 30")
	check(ghost.snapshot(c).spent.keys()==[2],"one personal stamina receipt")
	var owner=Player.new(); owner.peer_id=2; owner.stamina=140.
	var replica=ghost.get_script().new()
	for frame in 6: replica.collect_cost(owner,ghost.snapshot(c).spent)
	check(owner.stamina==110.,"repeated snapshots charge a guest exactly once")
	owner.free()
	advance(.81)
	check(ghost.play.pending and ghost.play.result=="","do not spend a remote player's dodge time in transit")
	acknowledge(3)
	advance(.4)
	check(ghost.play.result.is_empty() and not swing(a) and a.stamina==110.,"windup cannot be spammed")
	advance(.25)
	check(ghost.play.result=="slapped","unblocked swing lands")
	advance(1.3)
	check(ghost.play.is_empty() and not swing(a),"slap retired and rate limited")
	check(safe==[a.health,b.health,b.stamina,b.battery,b.inventory.snapshot(),b.position,b.velocity,c.model.data],"no damage, displacement, stolen stamina or dropped item")
	b.yaw=0.; a.position.x=-1.2; other.position=Vector3(.4,0,1.32); other.yaw=atan2(.4,1.32)
	await physics_frame; await physics_frame
	check(ghost.aimed(other,Vector2(other.yaw,other.pitch))==b and not try_mask(other),"a slap shields against other players' masks")
	b.yaw=PI; a.position.x=0.
	room.state.elapsed=435.
	check(swing(a),"can retaliate after protection")
	advance(.35); b.crouching=true; advance(.3)
	check(ghost.play.result=="miss" and a.stamina==80.,"ducking wins; no refund on a miss")
	b.crouching=false; advance(1.3)
	room.state.elapsed=466.
	check(swing(a),"start before wall")
	door.position.x=0.
	await physics_frame; await physics_frame
	advance(.65)
	check(ghost.play.result=="miss","door closes during swing")
	door.position.x=5.; advance(1.3)
	await physics_frame; await physics_frame
	room.state.elapsed=497.
	a.stamina=30.
	check(swing(a) and a.stamina==0. and a.sprint_exhausted,"exact cost triggers normal exhaustion")
	b.position.z=-.48; advance(.65)
	check(ghost.play.result=="miss","step out of reach")
	b.position.z=0.; advance(1.3)
	await physics_frame; await physics_frame
	room.state.elapsed=528.; a.stamina=140.
	check(swing(a),"start before a rescue")
	other.downed=true; advance(.05); other.downed=false
	check(ghost.play.is_empty(),"rescue supersedes a slap")

func run():
	var room=Room.new(); root.add_child(room)
	room.campaign=c; c.game=room; c.survival.c=c; c.furniture.c=c
	c.model.begin_five_day(7)
	c.model.data.five_day.world={"actors":{}}
	c.public=c.model.public_view()
	c.enabled=true; c.active=true
	var a=add_player(2,Vector3(0,0,1.7))
	var b=add_player(3,Vector3.ZERO)
	var other=add_player(4,Vector3(1.,0,1.2))
	other.yaw=atan2(1.,1.2)
	var door=StaticBody3D.new()
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(3.,2.,.08)
	door.add_child(shape); door.position=Vector3(0.,1.,.8); room.add_child(door)
	await physics_frame; await physics_frame
	check(not try_mask(a),"closed door blocks the tap")
	door.position.x=5.
	await physics_frame; await physics_frame
	check(not try_mask(a,2) and not try_mask(a,4),"no self or substituted victim")
	a.pitch=-1.1
	check(not try_mask(a),"must hit the person")
	a.pitch=0.; b.yaw=PI
	check(not try_mask(a),"cannot start in plain sight")
	b.yaw=0.; a.position.z=2.51
	check(not try_mask(a),"strict centre distance even if the ray touches a sleeve")
	a.position.z=1.7
	room.practice=true
	check(not try_mask(a),"no solo action")
	room.practice=false
	c.ready_peers.erase(3)
	check(not try_mask(a),"loading peer is safe")
	c.ready_peers[3]=true
	ghost.set_ready(3,false)
	check(not try_mask(a),"optional or busy guest cannot be targeted")
	ghost.set_ready(3,true)
	other.downed=true
	check(not try_mask(a),"no distraction while the team has a downed player")
	other.downed=false
	sample(); b.trail_accepted_at-=1.
	check(not ghost.begin_prank(c,a,3,Vector2.ZERO),"stalled peer is not a target")
	for prop in ["captured","hidden","downed","traversing","lift_riding","monitor"]:
		b.set(prop,true)
		check(not try_mask(a),"protected: "+prop)
		b.set(prop,false)
	c.rides.riders[2]={}
	check(not try_mask(a),"no prank from a vehicle")
	c.rides.riders.clear()
	b.revive_target=4
	check(not try_mask(a),"rescuer keeps control")
	b.revive_target=0
	var f=c.model.data.five_day
	f.holds["qa"]={"actor":3}
	check(not try_mask(a),"no interruption of held tasks")
	f.holds.erase("qa")
	f.world.actors["qa"]={"chasing":true}
	check(not try_mask(a),"active chase suppresses the mask")
	f.world.actors.qa={"tell":{"phase":"windup"}}
	check(not try_mask(a),"an attack wind-up takes priority")
	f.world.actors.erase("qa")
	f.event="D1-02"; f.world.invitation={"pending":3}
	check(not try_mask(a),"approaching for a grab")
	f.world.invitation={"grabbed":3}
	check(not try_mask(a),"no prank while grabbed")
	f.world.erase("invitation")
	f.done["accuse"]=true
	check(not try_mask(a),"story danger before a chase starts")
	f.done.erase("accuse")
	f.event="D1-01"
	f.world.rain={"mode":"wake"}
	check(not try_mask(a),"rain pursuer takes priority")
	f.world.erase("rain")
	var rain=c.five_day.RainWalk.new()
	rain.weather=rain.Director.new()
	rain.weather.upstairs=preload("res://scripts/campaign/ceiling_listener.gd").new()
	rain.weather.active=Node3D.new()
	check(ghost.local_scare(rain),"a private window visitor takes priority over both pranks")
	rain.weather.active.free()
	rain.weather.upstairs.shot=rain.weather.upstairs.SLIT
	check(ghost.local_scare(rain),"the upstairs encounter takes priority")
	rain.weather.upstairs.shot=rain.weather.upstairs.QUIET
	check(not ghost.local_scare(rain),"the quiet resident can play again")
	rain.weather.upstairs.free(); rain.weather.free(); rain.free()
	for event in ["D2-03","D2-04","D3-04","D4-04","D5-06","D5-07","E-01"]:
		f.event=event
		check(not try_mask(a),"blocked in "+event)
	f.event="D1-01"
	ghost.receive(c,2,"wear","3",99,Vector2.ZERO)
	ghost.receive(c,2,"wear","3",0,Vector2(NAN,0))
	ghost.receive(c,2,"wear","3",0,Vector2(INF,0))
	ghost.receive(c,2,"wear","not a peer",0,Vector2.ZERO)
	check(ghost.play.is_empty() and ghost.limits.is_empty(),"rejections never spend a cooldown")
	var before=[a.health,b.health,b.stamina,b.battery,b.inventory.snapshot(),b.position,b.velocity,c.model.data.duplicate(true)]
	check(try_mask(a,3,false),"valid tap from the rear")
	acknowledge(4)
	ghost.receive(c,3,"seen","111",0,Vector2.ZERO)
	advance(.6)
	check(ghost.play.pending and ghost.play.gaze==0.,"neither a bystander nor an old receipt starts a guest's clock")
	acknowledge(3)
	check(not ghost.play.pending and is_equal_approx(ghost.play.until-room.state.elapsed,ghost.WINDOW),"reaction window starts at presentation")
	var deadline=ghost.play.until
	advance(.1); acknowledge(3)
	check(ghost.play.until==deadline,"duplicate receipt cannot extend a round")
	ghost.reported=true; room.local_player=other
	ghost.present(c)
	check(not is_instance_valid(ghost.cue),"no HUD or sound on a bystander")
	room.local_player=null; ghost.reported=false
	check(not try_mask(other),"no pile-on")
	advance(.5); b.yaw=PI; advance(.20); b.yaw=0.; advance(.15)
	check(ghost.play.gaze==0. and ghost.play.result=="","a passing glance does not count")
	b.yaw=PI; advance(.05)
	for i in 26:
		room.state.elapsed+=1./60.
		ghost.tick(c,1./60.)
	check(ghost.play.gaze<.06 and ghost.play.result=="","a frozen pose cannot earn a reversal")
	advance(.45)
	check(ghost.play.result=="caught","sustained eye contact reverses the scare")
	b.yaw=0.; advance(1.8)
	check(ghost.play.is_empty() and not try_mask(other),"all attackers share target immunity")
	check(before==[a.health,b.health,b.stamina,b.battery,b.inventory.snapshot(),b.position,b.velocity,c.model.data],"no damage, cost, displacement, item or story changes")
	var wire=c.network_view(c.public)
	check(wire.has("paper_ghost") and not str(wire.paper_ghost).contains("resident-") and not c.public.has("paper_ghost"),"no identity key on wire or duel in saves")
	var token=c.member_tokens[2]
	c.member_tokens[4]=token
	check(ghost.deadlines(c,4).x==50.,"a changed ENet number keeps the original cooldown")
	c.member_tokens[4]="resident-4"
	room.state.elapsed=35.
	check(not try_mask(a) and try_mask(other),"shield expires at 30s, wearer still resting")
	advance(2.7)
	check(ghost.play.result=="boo","no response resolves once")
	advance(1.8)
	room.state.elapsed=66.
	check(try_mask(a),"second round after cooldown")
	door.position.x=0.
	await physics_frame; await physics_frame
	advance(.05)
	check(ghost.play.result=="away","shutting the door is a clean escape")
	door.position.x=5.
	await physics_frame; await physics_frame
	advance(2.)
	room.state.elapsed=112.
	check(try_mask(a),"new round after breakaway")
	b.position.z=-2.5; advance(.05)
	check(ghost.play.result=="away","leaving four metres ends it without a scare")
	b.position.z=0.; advance(2.)
	room.state.elapsed=158.
	check(try_mask(a),"armed before disconnect")
	ghost.set_ready(3,false)
	check(ghost.play.is_empty() and ghost.deadlines(c,3).y>158.,"disconnect cancels the mask, not the shield")
	ghost.set_ready(3,true)
	room.state.elapsed=205.
	check(try_mask(a),"armed before danger")
	f.world.actors["qa"]={"phase":"pursuit"}
	advance(.05)
	check(ghost.play.is_empty(),"live danger cancels before any reveal")
	f.world.actors.clear()
	room.state.elapsed=252.
	check(try_mask(a),"armed before equipment change")
	b.inventory.bag_open=true; advance(.05)
	check(ghost.play.is_empty(),"opening a bag cancels a live challenge")
	b.inventory.bag_open=false
	room.state.elapsed=300.
	check(try_mask(a,3,false),"armed before missed delivery")
	advance(ghost.DELIVERY+.1)
	check(ghost.play.is_empty(),"no unseen challenge can turn into a scare")
	room.state.elapsed=346.
	check(try_mask(a),"armed before a lost connection")
	room.state.elapsed=ghost.play.until+.01
	sample(); b.trail_accepted_at-=.5
	ghost.tick(c,1./60.)
	check(ghost.play.is_empty(),"no timeout scare from a stalled defender")
	await palms(room,a,b,other,door)
	ghost.reset()
	check(ghost.snapshot(c)=={"peers":{},"play":{}} and ghost.limits.is_empty(),"no state leaks into another room")
	room.free(); c.free()
	print("PAPER_GHOST ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
