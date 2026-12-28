extends SceneTree
## --headless --script res://dev/qa_team_slap.gd
## Real player capsules and first-hit physics, controlled campaign clock.
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Player=preload("res://scripts/player.gd")
var c=Chapter.new()
var slap=c.slap
var checks=0
var failures=0

class Room extends Node3D:
	var authority=true
	var practice=false
	var phase="playing"
	var team_slaps=false
	var players={}
	var local_player
	var field_pad
	var head_bob=true
	var roster={}
	var sound=self
	var sounds=[]
	func effect(key,_gain,_pitch): sounds.append(key)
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
	slap.set_ready(id,true)
	return p

func sample():
	for p in c.game.players.values(): p.trail_accepted_at=Time.get_ticks_usec()*.000001

func advance(seconds: float):
	for frame in roundi(seconds*60):
		sample()
		c.game.state.elapsed+=1./60.
		slap.tick(c)

func acknowledge(id: int):
	slap.receive(c,id,"seen",str(roundi(slap.play.start*1000.)),c.game.players[id].trail_revision,Vector2.ZERO)

func swing(a,seen=true) -> bool:
	sample()
	if not slap.begin(c,a,3,Vector2(a.yaw,a.pitch)): return false
	if seen: acknowledge(3)
	return true

func late_result(room,b):
	var cue=slap.Palm.new()
	root.add_child(cue)
	room.local_player=b
	for soft in [false,true]:
		room.head_bob=not soft
		room.sounds.clear()
		var result={"actor":2,"mark":3,"result":"slapped","pending":false,"start":1. if soft else 0.,"until":room.state.elapsed+1.}
		for step in 4: cue.present(c,result,.08,slap.WINDUP)
		check(cue.stunned() and cue.guard()>0. and cue.visible,"result delivered first still produces a reaction")
		check(cue.kick().is_zero_approx()==soft,"reduced motion keeps the lens still")
		for step in 12: cue.present(c,result,.08,slap.WINDUP)
		check(not cue.stunned() and cue.kick()==Vector3.ZERO and room.sounds.count("cheek_slap")==1,"repeated packets never extend control or duplicate impact")
	room.local_player=null
	cue.free()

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
	b.yaw=PI; a.position.z=1.35
	check(not swing(a),"beyond reach")
	room.local_player=a
	check(slap.reachable(a,b,Vector2.ZERO,slap.APPROACH) and slap.blocked(c,3)=="再靠近一点","show approach prompt before swing range")
	a.position.z=slap.APPROACH+.02
	check(not slap.reachable(a,b,Vector2.ZERO,slap.APPROACH),"hide approach prompt outside conversation range")
	a.position.z=1.18; a.stamina=29.
	check(slap.blocked(c,3).contains("30"),"show stamina requirement within reach")
	a.stamina=140.
	check(slap.blocked(c,3).is_empty(),"shortcut lights up within reach")
	room.local_player=null
	a.position.z=.69; a.crouching=true
	check(not swing(a),"cannot swing from crouch")
	a.crouching=false; b.crouching=true
	check(not swing(a),"no low blow")
	b.crouching=false; a.pitch=-1.25
	check(not swing(a),"must aim near the face")
	a.pitch=-.08; slap.set_ready(3,false)
	check(not swing(a),"opting out blocks the slap")
	slap.set_ready(3,true)
	door.position=Vector3(0,1,.34)
	await physics_frame; await physics_frame
	check(not swing(a) and a.stamina==140. and slap.spent.is_empty(),"blocked attempts never cost stamina")
	door.position.x=5.
	await physics_frame; await physics_frame
	a.position.z=1.23
	await physics_frame; await physics_frame
	check(slap.reachable(a,b,Vector2(.53,-.61),slap.SLAP_REACH),"chest-height off-centre aim at normal conversational distance")
	check(not slap.reachable(a,b,Vector2(1.,0.),slap.SLAP_REACH),"sideways gaze rejected")
	other.position=Vector3(0,0,.65)
	await physics_frame; await physics_frame
	check(not swing(a),"cannot reach through a bystander")
	other.position=Vector3(1.1,0,1.2)
	a.position.z=.34
	await physics_frame; await physics_frame
	check(slap.reachable(a,b,Vector2.ZERO,slap.SLAP_REACH),"very close together")
	a.position.z=.69
	await physics_frame; await physics_frame
	check(swing(a,false) and a.stamina==110.,"only the accepted swing costs 30")
	check(slap.snapshot(c).spent.keys()==[2],"one personal stamina receipt")
	var wire=c.network_view(c.public)
	check(wire.has("team_slap") and not str(wire.team_slap).contains("resident-") and not c.public.has("team_slap"),"no identity key on wire or duel in saves")
	acknowledge(4)
	slap.receive(c,3,"seen","111",0,Vector2.ZERO)
	var owner=Player.new(); owner.peer_id=2; owner.stamina=140.
	var replica=slap.get_script().new()
	for frame in 6: replica.collect_cost(owner,slap.snapshot(c).spent)
	check(owner.stamina==110.,"repeated snapshots charge a guest exactly once")
	owner.free()
	advance(.81)
	check(slap.play.pending and slap.play.result=="","do not spend a remote player's dodge time in transit")
	acknowledge(3)
	var deadline=slap.play.until
	advance(.4)
	acknowledge(3)
	check(deadline==slap.play.until and not slap.stunned(c,3),"repeated acknowledgements leave the dodge window intact")
	check(slap.play.result.is_empty() and not swing(a) and a.stamina==110.,"windup cannot be spammed")
	advance(.25)
	check(slap.play.result=="slapped","unblocked swing lands")
	advance(.21)
	check(slap.stunned(c,3) and not slap.stunned(c,2) and not slap.stunned(c,4),"only the struck peer is locked")
	advance(.68)
	check(not slap.stunned(c,3),"control restored before overlay fades")
	advance(.42)
	check(slap.play.is_empty() and not swing(a),"slap retired and rate limited")
	room.local_player=a
	check(slap.blocked(c,3).contains("冷却"),"attacker sees the active cooldown")
	room.local_player=other
	other.position=Vector3(.8,0,.3)
	check(slap.blocked(c,3).contains("受保护"),"other peers see target protection")
	other.position=Vector3(1.1,0,1.2)
	room.local_player=null
	check(safe==[a.health,b.health,b.stamina,b.battery,b.inventory.snapshot(),b.position,b.velocity,c.model.data],"no damage, displacement, stolen stamina or dropped item")
	room.state.elapsed=435.
	check(swing(a),"can retaliate after protection")
	advance(.35); b.crouching=true; advance(.3)
	check(slap.play.result=="miss" and a.stamina==80.,"ducking wins; no refund on a miss")
	advance(.22)
	check(not slap.stunned(c,3),"a miss never stuns")
	b.crouching=false; advance(1.3)
	room.state.elapsed=466.
	check(swing(a),"start before wall")
	door.position.x=0.
	await physics_frame; await physics_frame
	advance(.65)
	check(slap.play.result=="miss","door closes during swing")
	door.position.x=5.; advance(1.3)
	await physics_frame; await physics_frame
	room.state.elapsed=497.
	a.stamina=30.
	check(swing(a) and a.stamina==0. and a.sprint_exhausted,"exact cost triggers normal exhaustion")
	b.position.z=-.8; advance(.65)
	check(slap.play.result=="miss","step out of reach")
	b.position.z=0.; advance(1.3)
	await physics_frame; await physics_frame
	room.state.elapsed=528.; a.stamina=140.
	check(swing(a),"start before a rescue")
	other.downed=true; advance(.05); other.downed=false
	check(slap.play.is_empty(),"rescue supersedes a slap")
	room.state.elapsed=559.
	check(swing(a,false),"swing before missed delivery")
	advance(slap.DELIVERY+.1)
	check(slap.play.is_empty() and not slap.stunned(c,3),"no contact without delivery")
	room.state.elapsed=590.
	check(swing(a),"swing before disconnect")
	advance(.82)
	slap.set_ready(3,false)
	check(slap.play.is_empty() and not slap.stunned(c,3),"disconnect releases the struck player")

func run():
	var room=Room.new(); root.add_child(room)
	room.campaign=c; c.game=room; c.survival.c=c; c.furniture.c=c
	c.model.begin_five_day(7)
	c.model.data.five_day.world={"actors":{}}
	c.public=c.model.public_view()
	c.enabled=true; c.active=true
	var a=add_player(2,Vector3(0,0,.9))
	var b=add_player(3,Vector3.ZERO); b.yaw=PI
	var other=add_player(4,Vector3(1.,0,1.2))
	other.yaw=atan2(1.,1.2)
	var door=StaticBody3D.new()
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(3.,2.,.08)
	door.add_child(shape); door.position=Vector3(5.,1.,.8); room.add_child(door)
	await physics_frame; await physics_frame
	room.practice=true
	check(not swing(a),"no solo action")
	room.practice=false
	c.ready_peers.erase(3)
	check(not swing(a),"loading peer is safe")
	c.ready_peers[3]=true
	slap.set_ready(3,false)
	check(not swing(a),"optional or busy guest cannot be targeted")
	slap.set_ready(3,true)
	other.downed=true
	check(not swing(a),"no distraction while the team has a downed player")
	other.downed=false
	sample(); b.trail_accepted_at-=1.
	check(not slap.begin(c,a,3,Vector2(a.yaw,a.pitch)),"stalled peer is not a target")
	for prop in ["captured","hidden","downed","traversing","lift_riding","monitor"]:
		b.set(prop,true)
		check(not swing(a),"protected: "+prop)
		b.set(prop,false)
	c.rides.riders[2]={}
	check(not swing(a),"no prank from a vehicle")
	c.rides.riders.clear()
	b.revive_target=4
	check(not swing(a),"rescuer keeps control")
	b.revive_target=0
	var f=c.model.data.five_day
	f.holds["qa"]={"actor":3}
	check(not swing(a),"no interruption of held tasks")
	f.holds.erase("qa")
	f.world.actors["qa"]={"chasing":true}
	check(not swing(a),"active chase suppresses a swing")
	f.world.actors.qa={"tell":{"phase":"windup"}}
	check(not swing(a),"an attack wind-up takes priority")
	f.world.actors.erase("qa")
	f.event="D1-02"; f.world.invitation={"pending":3}
	check(not swing(a),"approaching for a grab")
	f.world.invitation={"grabbed":3}
	check(not swing(a),"no prank while grabbed")
	f.world.erase("invitation")
	f.done["accuse"]=true
	check(not swing(a),"story danger before a chase starts")
	f.done.erase("accuse")
	f.event="D1-01"
	f.world.rain={"mode":"wake"}
	check(not swing(a),"rain pursuer takes priority")
	f.world.erase("rain")
	var rain=c.five_day.RainWalk.new()
	rain.weather=rain.Director.new()
	rain.weather.upstairs=preload("res://scripts/campaign/ceiling_listener.gd").new()
	rain.weather.active=Node3D.new()
	check(slap.local_scare(rain),"a private window visitor takes priority over a swing")
	rain.weather.active.free()
	rain.weather.upstairs.shot=rain.weather.upstairs.SLIT
	check(slap.local_scare(rain),"the upstairs encounter takes priority")
	rain.weather.upstairs.shot=rain.weather.upstairs.QUIET
	check(not slap.local_scare(rain),"the quiet resident can play again")
	rain.weather.upstairs.free(); rain.weather.free(); rain.free()
	for event in ["D2-03","D2-04","D3-04","D4-04","D5-06","D5-07","E-01"]:
		f.event=event
		check(not swing(a),"blocked in "+event)
	f.event="D1-01"
	slap.receive(c,2,"swing","3",99,Vector2.ZERO)
	slap.receive(c,2,"swing","3",0,Vector2(NAN,0))
	slap.receive(c,2,"swing","3",0,Vector2(INF,0))
	slap.receive(c,2,"swing","not a peer",0,Vector2.ZERO)
	check(slap.play.is_empty() and slap.limits.is_empty(),"rejections never spend a cooldown")
	await palms(room,a,b,other,door)
	late_result(room,b)
	slap.reset()
	check(slap.snapshot(c)=={"peers":{},"play":{}} and slap.limits.is_empty(),"no state leaks into another room")
	room.free(); c.free()
	print("TEAM_SLAP ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
