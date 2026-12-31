extends SceneTree
## --headless --fixed-fps 60 --script res://dev/qa_rain_rules.gd
## The same body, friction, step and sight queries as the host, in a small
## collision fixture. No user://, campaign save, rendering or network.
const Walk=preload("res://scripts/campaign/rain_walk.gd")
const Rules=Walk.Rules
const Score=Walk.Director.Score
const Campaign=preload("res://scripts/campaign/campaign_state.gd")
const Story=preload("res://scripts/campaign/five_day_rules.gd")
const DT=1./60.
var failures=[]
var assertions=0
var site: Block
var walk: Walk
var runner: Runner

class Yard extends "res://scripts/campaign/residential_space.gd":
	func bounds(_chapter) -> AABB: return AABB(Vector3(-21,-2,-20),Vector3(42,7,170))
	func inside_home(_chapter,_pos: Vector3) -> bool: return false

class Runner extends Node3D:
	var hidden=false
	var captured=false
	var downed=false
	var traversing=false
	var lift_riding=false
	var dev_flying=false
	var dev_noclip=false
	var monitor=false
	var focus_blocked=false
	var yaw=PI
	var pitch=0.
	var crouching=false
	var peer_id=17
	var health=100.
	var velocity=Vector3.ZERO
	var camera=Camera3D.new()
	var shoulder={"applied":false}
	var lamp: SpotLight3D
	var torch=false
	var inventory
	func _ready(): inventory=self
	func restrained() -> bool: return false
	func amount(item: String,_player) -> int: return int(torch and item=="flashlight")
	func effective_flashlight() -> bool: return torch and lamp.visible

class Block extends Node3D:
	var ORIGIN=Vector3.ZERO
	var map_kind=""
	var authority=false
	var paused=false
	var rain
	var air=preload("res://scripts/campaign/borrowed_air.gd").new()
	var fence_vault={"sessions":{}}
	var chase_lanes={}
	var players={}
	var member_tokens={}
	var ready_peers={}
	var ui_block=false
	var rides={"riders":{}}
	var compound_gates={"gates":{}}
	var residential_space=Yard.new()
	var local_player
	var model={"data":{}}
	var game
	var vitals
	var five_day
	var root
	var c
	var sound
	var cues=[]
	var hits=0
	var eyes=[]
	func send_pose(p): eyes.append(Vector2(p.yaw,p.pitch))
	func _ready():
		root=self; c=self; game=self; five_day=self; vitals=self; sound=self
	func spatial(key: String,point: Vector3,_volume: float,source: Node3D=null):
		cues.append([key,point,source])
	func hold_breath(_weight: float): pass
	func approach(id: String) -> Vector3:
		return Vector3(0,0,94) if id=="home_door" else Vector3.ZERO
	func clear_line(a: Vector3,b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,9)).is_empty()
	func damage(p,amount: float,_who="",hit={}):
		assert(hit.kind in ["umbrella","bell_keeper"])
		hits+=1
		p.health-=amount
	func box(at: Vector3,size: Vector3) -> StaticBody3D:
		var obj=StaticBody3D.new()
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new(); shape.shape.size=size
		obj.add_child(shape); add_child(obj); obj.position=at
		return obj

func expect(value: bool,detail: String):
	assertions+=1
	if not value: failures.append(detail); print("FAIL ",detail)

func _initialize():
	exercise.call_deferred()

func cards():
	for indoor in [false,true]:
		var first={}
		var plans={}
		var deck=Score.HOUSE if indoor else Score.STREET
		var orders=1
		for n in deck.size(): orders*=n+1
		for seed_value in 256:
			var choices=Score.hand(seed_value,5,indoor)
			first[choices.front()]=true
			plans[str(choices)]=true
			expect(choices==Score.hand(seed_value,5,indoor),"a reload preserves the hand")
			for n in deck.size():
				var slot=5*deck.size()+n
				var window=Score.window(seed_value,slot)
				expect(window.x>5. and window.y<Score.PERIOD and window.y>window.x+18.,"rest on both sides of the active window")
				var lead=Score.options(seed_value,slot,indoor,"")
				expect(lead[0]==choices[n] and Score.options(seed_value,slot,indoor,lead[0])[0]!=lead[0],"rotating lead; no immediate repeat")
		expect(first.size()==deck.size() and plans.size()==orders,"every encounter and every order can lead")
	for tag in ["D1-01","D1-03","D2-03","D2-04","D4-04","D5-06","E-01"]:
		expect(not Score.eligible({"event":tag,"done":{}}),"do not compete with "+tag)
	expect(not Score.eligible({"event":"D1-05","done":{"flashlight":true}}),"quiet at the counter and on the chase")
	expect(not Score.eligible({"event":"D1-02","done":{"parcel":true}}),"no ambient scare during the original parcel pursuit")

func saves():
	var model=Campaign.new()
	model.begin_five_day(26141001)
	var f=model.data.five_day
	f.world={"actors":{}}
	expect(Story.valid(f),"an earlier save needs no walk or weather key")
	Story.enter(model,Rules.INK)
	f.done.paper_map=true
	var s=Rules.route(Rules.INK,133)
	expect(Rules.valid(s),"unstarted route")
	s.first=[0.,0.,NAN]
	expect(not Rules.valid(s),"non-finite first footprint")
	s.first=[.3,.1,-21.]
	s.at=[6,4]
	expect(not Rules.valid(s),"no premade runner on an unstarted leg")
	s.mode="wake"; s.yaw=0.; s.echo=[1.,2.,3.]
	expect(not Rules.valid(s),"incomplete placement")
	s.at=[0,0,0]
	expect(Rules.valid(s),"ordinary placed runner")
	s.mode="listen"
	expect(not Rules.valid(s),"red cannot enter the bell sequence")
	s.mode="rush"
	expect(not Rules.valid(s),"no strike without locked direction")
	s.lock=[3.,0.,7.]
	expect(Rules.valid(JSON.parse_string(JSON.stringify(s))),"primitive network coordinates")
	s.peer=23; s.token="x"
	expect(not Rules.valid(s),"a malformed runner cannot own the trail")
	s.token="a".repeat(64)
	s.stares={"short":1.}
	expect(not Rules.valid(s),"a malformed witness cannot own the sighting")
	s.stares={s.token:1.1}
	expect(not Rules.valid(s),"personal gaze has the same upper bound as the shared stop")
	s.stares={s.token:1.}
	f.world.rain=s
	model.connected_members[42]=s.token
	var copy=model.public_view().five_day
	expect(Rules.valid(s) and s.has("token") and not copy.world.rain.has("token"),"only the host knows the returning runner")
	expect(copy.world.rain.runner_peer==42 and copy.world.rain.witnesses==[42] and not copy.world.rain.has("stares") and s.stares.has(s.token),"only current peer numbers leave the host")
	expect(Story.valid(JSON.parse_string(JSON.stringify(copy))) and copy.world.rain.mode=="rush","a peer sees the same windup")
	copy.world.rain.lock[0]=97.
	expect(s.lock[0]==3.,"a client presentation cannot steer the authoritative strike")
	s.at=[0.,0.,INF]
	expect(not Rules.valid(s) and not Story.valid(f),"non-finite placement")
	s=Rules.route(Rules.ASH,71)
	s.at=[0.,0.,0.]; s.echo=[0.,0.,1.65]; s.yaw=0.; s.mode="listen"; s.quiet=1
	s.bell=12.6
	expect(Rules.valid(s),"older street saves still accept the distant warning")
	s.veer=1
	expect(not Rules.valid(s),"no shoulder pass before both replies")
	s.quiet=2; Rules.finish(s,"silence")
	expect(Rules.valid(JSON.parse_string(JSON.stringify(s))),"a peer can see the same harmless exit")
	s.veer=2
	expect(not Rules.valid(s),"invalid direction of the head turn")

func timers():
	var profiles={}
	for day in [Rules.INK,Rules.ASH]:
		for seed_value in 256:
			var s=Rules.route(day,seed_value)
			expect(s==Rules.route(day,seed_value),"seed replay")
			profiles[[s.exit,s.lead,s.pace]]=true
			# The worst roll must still admit an ordinary running escape
			# across 66 m of open road, without looking back or attacking.
			Rules.change(s,"wake")
			var gap=float(s.lead)
			var closest=gap
			var saw=false
			for i in 264:
				var before=s.mode
				var pace=Rules.step(s,.05,gap,true,false,true)
				if before!="snatch" and s.mode=="snatch":
					s.rush=Rules.bell_runout(gap)/Rules.BELL_RUSH if day==Rules.ASH else 8.74/9.6
				if s.mode=="rush": saw=true
				gap+=.05*(5.-pace)
				closest=minf(closest,gap)
				if s.mode=="gone": break
			expect(closest>Rules.REACH,"escape margin seed %s / %d"%[day,seed_value])
			if day==Rules.ASH: expect(saw and closest<3.1,"a full sprint is a near miss, not a distant charge: %d"%seed_value)
	expect(profiles.size()==512,"different thresholds on both streets")
	var s=Rules.route(Rules.INK,174)
	s.peer=17
	Rules.change(s,"snatch")
	s.time=.64
	expect(Rules.step(s,DT,2.,true,true,true)==0. and s.mode=="held","a late look cancels a raised arm")
	s.time=33.
	expect(Rules.hint(s,31).is_empty(),"no command on a bystander's HUD")
	s=Rules.route(Rules.ASH,48)
	Rules.change(s,"listen")
	for i in 65: Rules.step(s,DT,4.,false,false,true)
	expect(s.mode=="listen" and s.noted==0.,"could not mark through a wall")

func guest_turn():
	walk=Walk.new(); walk.install(site)
	var s={"at":[0.,0.,-10.]}
	runner.yaw=PI
	runner.shoulder.applied=true
	walk.share_turn(s)
	expect(site.eyes.is_empty(),"pressing Alt alone cannot invent a view")
	runner.yaw=.12; runner.pitch=-.03
	var wall=site.box(Vector3(0,1.4,-3.),Vector3(3.,3.,.2))
	await physics_frame
	walk.share_turn(s)
	expect(site.eyes.is_empty(),"a closed wall hides the visitor")
	wall.queue_free()
	await physics_frame
	site.ui_block=true
	walk.share_turn(s)
	expect(site.eyes.is_empty(),"menu focus is not eye contact")
	site.ui_block=false
	for i in 18: walk.share_turn(s)
	expect(site.eyes==[Vector2(.12,-.03)],"one early pose per turn with the real eye direction")
	runner.shoulder.applied=false
	walk.share_turn(s)
	runner.shoulder.applied=true
	walk.share_turn(s)
	expect(site.eyes.size()==2,"releasing the key permits the next glance")
	runner.shoulder.applied=false
	runner.pitch=0.; runner.yaw=PI
	walk.free()

func guest_footing():
	# A slow turn can deliver a stop as the first snapshot after a gap.
	# The observer hasn't seen all the steps between here and the stop.
	var stage=Walk.Stage.new()
	var s=Rules.route(Rules.INK,133)
	s.peer=runner.peer_id; s.at=[0.,0.,-10.]; s.yaw=0.; s.mode="closing"
	stage.start(site,s)
	stage.present(s,DT)
	s.at[2]=-9.74
	stage.present(s,DT)
	var stride=stage.coat.phase
	s.at=[.08,0.,-9.31]; s.yaw=.24; s.mode="held"; s.time=.96
	stage.present(s,DT)
	var mark=Walk.Ground.read(s.at)
	var boot=stage.coat.limbs[0].boot.global_position
	expect(stage.coat.position.is_equal_approx(mark),"a late held packet plants the first visible frame on the host's mark")
	expect(stage.coat.phase==stride and is_zero_approx(angle_difference(stage.coat.rotation.y,s.yaw)),"the planted stride and heading are final")
	for i in 8: stage.present(s,DT)
	expect(boot.distance_to(stage.coat.limbs[0].boot.global_position)<.001,"no foot slides between held snapshots")
	s.at[2]+=.38; s.mode="closing"; s.time=.1
	stage.present(s,DT)
	expect(stage.coat.position.z>mark.z and stage.coat.position.z<s.at[2] and stage.coat.phase!=stride,"ordinary interpolated strides resume on release")
	stage.free()

func guest_bell():
	var stage=Walk.Stage.new()
	var s=Rules.route(Rules.ASH,133)
	s.peer=runner.peer_id; s.at=[0.,0.,-1.65]; s.echo=[0.,0.,0.]; s.yaw=0.
	s.mode="listen"; s.quiet=1
	stage.start(site,s)
	for i in 45:
		s.time+=DT
		stage.present(s,DT)
	expect(stage.coat.head.rotation.z<-.82 and stage.shadow.slick.get_shader_parameter("tilt")>.9,"the hood and the road bend together")
	expect("还在听" in Rules.hint(s,runner.peer_id) and Rules.hint(s,23).is_empty(),"silence still matters after the clapper stops")
	s.quiet=2; Rules.finish(s,"silence")
	s.veer=-1; s.at=[0.,0.,5.4]; s.time=1.21
	stage.present(s,DT)
	var back=stage.coat.head.global_basis.z.normalized().dot(stage.coat.global_basis.z.normalized())
	expect(back<-.85 and stage.coat.visible and Rules.hint(s,runner.peer_id).is_empty(),"a late snapshot faces backward without another attack prompt")
	stage.free()

func guest_cues():
	for age in [.74,.05]:
		var recent=age<.1
		var stage=Walk.Stage.new()
		var s=Rules.route(Rules.INK,133)
		s.peer=runner.peer_id; s.at=[0.,0.,-1.]; s.yaw=0.; s.echo=[0.,0.,0.]
		s.mode="hit"; s.time=age; s.outcome="caught"
		site.cues.clear()
		stage.start(site,s)
		for i in 2: stage.present(s,DT)
		expect(site.cues.filter(func(v):return v[0]=="attack_grab").size()==int(recent),"a late arrival never replays a keeper hit")
		stage.free()
		var trail=Walk.Director.Street.new()
		site.add_child(trail)
		var row={"slot":1,"t":2.+age,"since":2.,"phase":"draw","origin":Vector3.FORWARD*12.,
			"way":Vector3.BACK,"count":1,"steps":[[1,1.,Vector3.FORWARD*3.,Vector3.UP,Vector3.BACK]]}
		site.cues.clear()
		trail.arrival(site,row)
		for i in 2: trail.follow_trail(row,runner,DT)
		expect(trail.steps.size()==1 and site.cues.filter(func(v):return v[0]=="enemy_umbrella_draw").size()==int(recent),"old soles remain visible without replaying the draw")
		trail.free()
	for age in [.44,.83]:
		var stage=Walk.Stage.new()
		var s=Rules.route(Rules.ASH,133)
		s.at=[0.,0.,-2.]; s.yaw=0.; s.mode="call"; s.time=age
		stage.start(site,s)
		expect(stage.double_toll==(age<.65),"only a future second toll survives arrival")
		stage.free()

func rejoin(day: String):
	var owner="a".repeat(64)
	var f={"event":day,"done":{"paper_map":true,"power":true},"world":{}}
	site.model.data={"five_day":f,"seed":26141001}
	walk=Walk.new(); walk.install(site)
	site.member_tokens[runner.peer_id]=owner
	walk.collect(day,runner.peer_id)
	var s=JSON.parse_string(JSON.stringify(f.world.rain))
	f.world.rain=s
	expect(Rules.valid(s) and s.get("token")==owner,"the saved walk remembers who took the kit: "+day)
	# Another player now has the old number. Neither they nor the original
	# runner's restored pose behind the loading curtain leave a trail.
	runner.position=Vector3(0.,0.,17.)
	site.member_tokens[runner.peer_id]="b".repeat(64)
	walk.tick(DT)
	expect(s.mode=="track" and not s.has("first"),"a recycled ID cannot start the walk")
	var returning=Runner.new(); returning.peer_id=23
	site.add_child(returning); returning.add_child(returning.camera)
	returning.position=Vector3(0.,0.,20.)
	site.players[returning.peer_id]=returning
	site.member_tokens[returning.peer_id]=owner
	walk.tick(DT)
	expect(not s.has("first") and s.mode=="track","no footprints before arrival")
	site.ready_peers[returning.peer_id]=true
	walk.tick(DT)
	expect(s.peer==returning.peer_id and s.get("first")==[0.,0.,20.],"the same runner resumes on a new connection")
	site.member_tokens.clear(); site.ready_peers.clear()
	site.players.erase(returning.peer_id)
	returning.free(); walk.free()

func run(day: String,control: String):
	site.hits=0
	runner.position=Vector3.ZERO; runner.yaw=PI; runner.health=100.; runner.crouching=false
	site.rides.riders.clear()
	var f={"event":day,"done":{"paper_map":true,"power":true},"world":{}}
	site.model.data={"five_day":f,"seed":26141001}
	walk=Walk.new(); walk.install(site)
	walk.collect(day,runner.peer_id)
	var s=f.world.rain
	var states=[]
	var sidestep=0.
	var wall: StaticBody3D
	var touched_wall=false
	var resumed=false
	var buddy: Runner
	if control=="buddy":
		buddy=Runner.new()
		buddy.peer_id=23
		site.add_child(buddy); buddy.add_child(buddy.camera)
		site.players[buddy.peer_id]=buddy
		site.ready_peers[buddy.peer_id]=true
		runner.hidden=true
		walk.tick(DT)
		expect(s.peer==runner.peer_id and s.mode=="track","cover never transfers the pickup to a bystander")
		runner.hidden=false
	var closest=INF
	var passed=false
	var stops=[]
	var lock=[]
	var started=0.
	var last_noise=Vector3.INF
	var fixed_yaw=INF
	var checked=false
	for i in 2800:
		var velocity=Vector3.BACK*2.85
		if control in ["sprint","resume_road"]: velocity.z=5.
		if control=="buddy":
			buddy.position=runner.position+Vector3.RIGHT*1.77
			buddy.yaw=PI if s.mode=="track" and runner.position.z>32. else 0.
		if control=="resume_road" and runner.position.z>s.exit+7. and not resumed:
			s=JSON.parse_string(JSON.stringify(s))
			expect(Rules.valid(s) and s.has("first") and s.mode=="track","remember leaving the shop before a keeper appears")
			f.world.rain=s
			walk.free(); walk=Walk.new(); walk.install(site)
			resumed=true
		if s.mode!="track" and started==0.: started=runner.position.z
		if control=="glance":
			runner.yaw=0. if s.mode=="snatch" or s.mode=="held" and s.time<.58 else PI
		if control=="quiet":
			runner.crouching=s.mode in ["listen","call"]
			if runner.crouching: velocity.z=1.45
			if runner.crouching and not walk.prints.is_empty() and not last_noise.is_finite():
				last_noise=walk.prints[-1]
		if control=="buddy" and s.mode=="held" and not is_finite(fixed_yaw):
			fixed_yaw=s.yaw
		if control=="buddy" and s.mode=="held" and s.time<.65: velocity.x=1.12
		if control in ["still","barricade"] and "call" in states: velocity.z=0.
		if control=="barricade" and s.mode=="listen" and s.quiet==1 and not is_instance_valid(wall):
			wall=site.box(runner.position+Vector3(0,1.37,2.3),Vector3(11.,2.8,.24))
			await physics_frame
		if control=="ride" and s.mode=="closing": site.rides.riders[runner.peer_id]={}
		if control=="dodge" and s.mode=="snatch" and s.time<.05:
			sidestep=1.26
		if sidestep>0.:
			sidestep-=DT
			velocity=Vector3.RIGHT*4.97*(1. if s.attempt<1 or runner.position.x<1. else -1.) if s.mode=="snatch" else Vector3.BACK*4.9
		if control=="wall" and s.mode=="snatch" and not is_instance_valid(wall):
			wall=site.box(walk.body.position+Vector3(0,1.37,1.97),Vector3(11.,2.8,.24))
			await physics_frame
		if control=="resume" and s.mode=="rush" and not resumed:
			var pos=walk.body.position
			s=JSON.parse_string(JSON.stringify(s))
			f.world.rain=s
			walk.free(); walk=Walk.new(); walk.install(site)
			walk.tick(DT)
			resumed=true
			expect(s.mode=="miss" and walk.body.position.distance_to(pos)<.01,"restore the street position but no pending strike")
			runner.yaw=0.
		runner.velocity=velocity
		runner.position+=velocity*DT
		walk.tick(DT)
		if control=="quiet" and not checked and last_noise.is_finite() and s.mode=="listen" and s.time>1.:
			expect(walk.prints.is_empty() or last_noise.distance_to(walk.prints[-1])<.01,"silent steps never enter the detour planner")
			checked=true
		if control=="buddy" and not checked and is_finite(fixed_yaw) and s.mode=="held" and s.time>1.:
			expect(absf(angle_difference(fixed_yaw,s.yaw))<.00001,"turn the head, not the feet")
			checked=true
		if is_instance_valid(walk.body):
			closest=minf(closest,walk.body.position.distance_to(runner.position))
			if walk.body.position.z>runner.position.z: passed=true
			if wall and walk.body.position.z>=wall.position.z-.45: touched_wall=true
		if control=="dodge" and s.mode=="rush":
			expect(lock==[s.echo,s.lock],"a sidestep leaves the wet strike lane behind")
		if states.is_empty() or states[-1]!=s.mode:
			states.append(s.mode)
			if s.mode=="snatch": lock=[s.echo.duplicate(),s.lock.duplicate()]
			if s.mode=="listen": stops.append(Walk.Ground.flat(walk.body.position-Walk.Ground.read(s.echo)).length())
			expect(Rules.valid(JSON.parse_string(JSON.stringify(s))),"save state "+day+"/"+s.mode)
		if s.mode=="gone" or wall and s.mode=="miss": break
		if i%48==0: await physics_frame
	print("RAIN ",control," ",day," ",states," outcome=",s.outcome," hits=",site.hits," min=",snappedf(closest,.01)," start=",snappedf(started,.01))
	expect(states.has("wake") and started>s.exit,"appears on existing street only: "+control)
	if control=="walk":
		expect(s.outcome=="caught" and site.hits==1 and runner.health>=88.,"ignoring the threat risks one limited hit: "+day)
	else: expect(site.hits==0,"unfair contact: "+control)
	if control=="wall": expect(touched_wall and states.has("miss"),"closed barrier consumes a charge")
	if control=="glance": expect(states.has("held") and s.outcome=="gate","hold gaze to reach the gate")
	if control in ["quiet","still","barricade"]:
		expect(s.outcome=="silence" and s.quiet==2,"two silent replies lose the listener")
		expect(stops.size()==2 and absf(stops[0]-4.4)<.15 and absf(stops[1]-1.65)<.15,"close on the last sound twice: "+str(stops))
	if control=="still": expect(s.has("veer") and passed and closest>.95,"a clean escape passes the shoulder without crossing the player")
	if control=="barricade": expect(not passed and not s.has("veer"),"no exit run through a wall")
	if control=="dodge": expect("rush" in states and passed,"a sidestep lets the blind rush pass")
	if control=="ride": expect(s.outcome=="ride","a ride breaks pursuit")
	if control=="resume": expect(resumed,"tested interrupted charge")
	if control=="resume_road": expect(resumed and started<s.lead+s.exit+1.3,"restoring the trail keeps the same approach distance")
	if control=="buddy":
		expect(started>32. and "held" in states and s.outcome=="distance","a teammate can cover the runner and never sees a spawn")
		site.ready_peers.erase(buddy.peer_id)
		site.players.erase(buddy.peer_id); buddy.queue_free()
	if control=="sprint": expect(s.outcome in ["gate","distance","sidestep"],"sprint escaped")
	if control in ["quiet","buddy"]: expect(checked,"exercised observation while moving: "+control)
	if is_instance_valid(wall): wall.queue_free()
	walk.queue_free()
	await physics_frame

func kerb():
	# Reproduce the recessed planting strip at the D2 fuel stop. The
	# shadow has to cross the kerb onto the pavement, not cross the wall.
	var shadow=Walk.Stage.Ink.new()
	site.add_child(shadow)
	var pavement=site.box(Vector3(14.,.102,4.),Vector3(4.,.204,3.))
	var wall=site.box(Vector3(14.,1.25,7.53),Vector3(4.,2.5,.26))
	await physics_frame
	shadow.project(site,Vector3(14.,0,0),Vector3.BACK,true,1.,7.6,1.,1.,.65)
	expect(shadow.visible and shadow.depth==7,"bell shadow crosses a 20 cm kerb and stops at a wall")
	expect(shadow.grade[3]>.20 and shadow.grade[6]<.01,"the projection samples both street levels")
	pavement.queue_free(); wall.queue_free(); shadow.queue_free()
	await physics_frame

func wick_lane():
	var event=Walk.Director.Wick.new()
	site.add_child(event)
	runner.position=Vector3(0,0,32)
	runner.camera.position.y=1.64
	runner.lamp=SpotLight3D.new()
	runner.camera.add_child(runner.lamp)
	runner.lamp.spot_range=19.; runner.lamp.spot_angle=38.
	var roll=Rules.random_stream(733,5)
	expect(not event.offer(site,runner,"wick",roll,false),"the lane waits for an obtainable light")
	runner.torch=true
	var lens=runner.lamp.global_position
	var near=lens+Vector3(.327,0.,-.74)
	var focus=Walk.Director.Wick.Guest
	var wet=Walk.Director.Sill.WET_RADIUS
	expect(not focus.lit(site,runner,near) and focus.lit(site,runner,near,wet),"at arm's length the edge of the core catches a damp face, not a distant point")
	expect(not focus.lit(site,runner,near+Vector3.RIGHT*.3,wet),"the light must actually touch the pane at the face")
	var shutter=site.box(Vector3(0,1.2,29),Vector3(8,2.4,.16))
	await physics_frame
	expect(not event.offer(site,runner,"wick",roll,false),"a shutter across all three routes bars a spawn")
	shutter.queue_free()
	await physics_frame
	if event.offer(site,runner,"wick",roll,false):
		var person=event.guest
		runner.camera.look_at(event.origin+Vector3.UP*1.39)
		for i in ceili((event.run_at+1.96)/DT): event.advance(runner,DT)
		expect(event.racing and event.speed>4.9 and not site.cues.is_empty(),"an actual cone starts the run and its footfalls")
		expect(site.cues.filter(func(cue): return cue[0]=="enemy_wick_draw" and cue[2]==person).size()==1,"one intake from the figure, not the lamp")
		var point=person.position
		var along=event.bearing
		runner.lamp.rotation.y=PI*.34
		for i in 35: event.advance(runner,DT)
		var final=person.position-point
		expect(event.speed==0. and final.length()<.93 and final.dot(along)>.39 and final.cross(along).length()<.001,"a diverted beam leaves exactly one straight braking step")
		var fabric=person.get_children().filter(func(node): return node is AudioStreamPlayer3D and node!=person.shower)
		expect(fabric.size()==2 and fabric[0].stream==event.TAUT and fabric[1].stream==event.LOOSE and fabric[1].global_position.distance_to(point)<1.29,"both cloth cues travel with the visitor")
		var rainfall=person.shower
		expect(rainfall.get_parent()==person and rainfall.global_position.distance_to(person.global_position)<.14 and rainfall.volume_db>-21.,"rain hangs over the moving puddle")
		runner.lamp.rotation.y=0.
		for i in 67: event.advance(runner,DT)
		expect(event.speed>4.9 and event.hold<0.,"the same light can call again")
		point=person.position+event.bearing*.77
		shutter=site.box(point+Vector3.UP*1.2,Vector3(8,2.4,.16))
		await physics_frame
		for i in 36: event.advance(runner,DT)
		var clearance=absf(point.z-person.position.z)-.08
		print("RAIN behind shutter beam=",event.beam," hold=",event.hold," clearance=",clearance)
		expect(event.beam==0.,"the closing shutter conceals the beam")
		expect(event.hold>0. and clearance>.24 and (point-person.position).dot(along)>0.,"the last stride stops before the shutter")
		var soles=[]
		for cue in site.cues:
			if cue[0].begins_with("step_water_") and not soles.has(cue[0]): soles.append(cue[0])
		expect(soles.size()>=3 and rainfall==person.shower,"the stride changes shoes without restacking rain loops")
		for i in 220:
			if event.advance(runner,DT): break
		expect(rainfall.volume_db< -60.,"rain drains away with the shadow")
		shutter.queue_free()
	else: expect(false,"reopening the lane admits a distant visitor")
	event.queue_free()
	runner.lamp.queue_free()
	runner.torch=false
	runner.camera.transform=Transform3D.IDENTITY
	await physics_frame

func linked_trial(control: String,seed_value: int,index: int):
	var hunt=site.air.stalker
	hunt.reset()
	runner.position=Vector3(0,0,25)
	runner.yaw=PI
	runner.health=4. if control=="weak" else 100.
	var hp=runner.health
	site.hits=0
	site.rides.riders.clear()
	var f={"event":"D1-02","world":{"actors":{}},"done":{},"event_seconds":9.,"elapsed":index*Score.PERIOD}
	site.model.data={"five_day":f,"seed":seed_value}
	hunt.tick(site,DT)
	f.elapsed+=Score.window(seed_value,index).x+.1
	hunt.tick(site,DT)
	if not Score.linked(seed_value,index) or hunt.row.is_empty():
		expect(false,"shared opening on the real clock: "+control)
		return
	var row=hunt.row
	var wake=row.origin
	var wall: StaticBody3D
	var moved=false
	var first=false
	var draw=false
	var struck=false
	var delay=0.
	var original=runner.position
	var phases=[]
	for i in 1150:
		if hunt.row.is_empty(): break
		f.elapsed+=DT
		if row.phase not in phases: phases.append(row.phase)
		if row.phase=="watch" and control=="stare":
			var dir=wake-runner.position
			runner.yaw=atan2(-dir.x,-dir.z)
		if row.phase=="fade": delay=hunt.next-row.since
		if row.phase=="steps" and not first:
			first=true
			expect(row.steps[0][2].distance_to(wake)<.12,"first print under umbrella")
			if control=="follow": runner.position.x+=3.4
		if row.phase=="draw" and not draw:
			draw=true
			struck=hunt.danger
			expect(hunt.lock.distance_to(runner.position)<.06,"follow until the last pair")
			expect(site.air.guide(site).size()==3 and not site.air.snapshot().trail.has("danger"),"same tell without a verdict")
			expect(row.steps[-1][2].distance_to(row.steps[-2][2])<.23,"paired soles")
			site.paused=true
			var then=row.t
			hunt.tick(site,.1)
			site.paused=false
			expect(row.t==then,"the tell waits through pause")
			match control:
				"story": f.world.rain={"mode":"wake"}
				"ride": site.rides.riders[runner.peer_id]={}
				"hidden": runner.hidden=true
				"wall":
					var midpoint=hunt.foot.lerp(hunt.lock,.5)
					wall=site.box(midpoint+Vector3.UP,Vector3(10,2.2,.12))
					await physics_frame
				"reload": hunt.reset()
		if row.phase=="draw" and row.t-row.since>.57 and control=="dodge" and not moved:
			runner.position.x+=1.85
			moved=true
		hunt.tick(site,DT)
	expect(first and draw,"both outcomes reach the same telegraph: "+control)
	expect(hunt.row.is_empty() and not site.air.snapshot().has("trail"),"no replay after resolution")
	expect(struck==(control!="fake" and control!="stare"),"seeded verdict: "+control)
	if control in ["real","follow","weak"]:
		expect(site.hits==1 and runner.health==maxf(hp-9.,1.),"one nonlethal contact: "+control)
	else: expect(site.hits==0 and runner.health==hp,"no damage: "+control)
	if control=="dodge": expect(moved and original.distance_to(hunt.lock)<.06,"no last-moment retarget")
	if control=="stare": expect(delay>1.8 and hunt.ignored[runner.peer_id]==0,"watching buys time and clears neglect")
	if control=="real": expect(delay<1.1 and hunt.ignored[runner.peer_id]==1,"a missed look builds pressure")
	if is_instance_valid(wall): wall.queue_free()
	print("TRAIL ",control," ",phases," hits=",site.hits)
	runner.hidden=false
	site.rides.riders.clear()
	await physics_frame

func linked():
	site.authority=true
	var trials={}
	for seed_value in 256:
		if not Score.linked(seed_value,1): continue
		var roll=Rules.random_stream(seed_value,11197+17).randf()
		if roll>.20 and roll<.44: trials.real=seed_value
		if roll>.76: trials.fake=seed_value
		if roll>.60 and roll<.76: trials.risk=seed_value
	for control in ["real","fake","stare","dodge","follow","weak","wall","ride","hidden","story","reload"]:
		await linked_trial(control,trials.fake if control=="fake" else trials.real,1)
	var hunt=site.air.stalker
	site.model.data.seed=trials.risk
	hunt.slot=1
	hunt.ignored.clear()
	var odds=[]
	for n in 3:
		hunt.row={"gaze":0.,"peer":runner.peer_id,"t":3.}
		hunt.vanish(site)
		odds.append(hunt.danger)
	expect(odds==[false,false,true],"the same marginal roll turns dangerous only after repeated neglect")
	hunt.reset()
	site.authority=false

func exercise():
	cards(); saves(); timers()
	site=Block.new()
	root.add_child(site)
	site.box(Vector3(0,-.1,55),Vector3(60,.2,154))
	runner=Runner.new()
	site.add_child(runner); runner.add_child(runner.camera); runner.camera.current=true
	site.players[runner.peer_id]=runner; site.local_player=runner
	await physics_frame
	await guest_turn()
	guest_footing()
	guest_bell()
	guest_cues()
	await kerb()
	await wick_lane()
	await linked()
	for day in [Rules.INK,Rules.ASH]: rejoin(day)
	for trial in ["walk","sprint","glance","wall","ride","resume","resume_road","buddy"]: await run(Rules.INK,trial)
	for trial in ["walk","sprint","still","barricade","quiet","dodge","wall","ride"]: await run(Rules.ASH,trial)
	site.queue_free()
	await process_frame
	print("RAIN fixture checks=",assertions," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
