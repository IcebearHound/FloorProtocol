extends Node3D
## One physical trail per return. The server owns the body, noise sampling
## and contact. Clients receive a map-space pose, never a pending strike.
const Rules=preload("res://scripts/campaign/rain_rules.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Actor=preload("res://scripts/campaign/five_day_actor.gd")
const Sight=preload("res://scripts/campaign/five_day_pursuit.gd")
const Stage=preload("res://scripts/campaign/rain_stage.gd")
const Director=preload("res://scripts/campaign/rain_director.gd")
const GAZE=.843
var c
var body: Actor
var scene: Stage
var weather: Director
var home: Vector3
var start: Vector3
var prints: Array[Vector3]=[]
var runout: Array[Vector3]=[]
var corner=Vector3.INF
var since_probe=0.
var blocked=0.
var blind=0.
var last_peer=0
var leg=""
var reported_turn=false

func install(world):
	c=world.c
	name="WalkHome"
	world.root.add_child(self)

# GLES builds the coat, wet hair and paper variants on their first draw.
# A guest joining after the front door has never seen them. Use the single
# opaque arrival frame, not the first playable turn. No actor, AI or audio.
func prepare(camera: Camera3D):
	if not is_instance_valid(camera) or RenderingServer.get_current_rendering_method()!="gl_compatibility": return
	var event=c.public.five_day.event
	if event=="D1-01": Director.Seconds.prepare(camera,c.home_lighting.memory)
	if not (event.begins_with("D1-") or event.begins_with("D2-")): return
	var sample=Stage.Keeper.new()
	sample.set_meta("optical_only",true)
	camera.add_child(sample)
	sample.dress(event.begins_with("D2-"))
	sample.scale*=.034
	sample.position=Vector3(.073,-.036,-.47)
	for part in sample.draw_parts:
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	RenderingServer.frame_post_draw.connect(sample.queue_free,CONNECT_ONE_SHOT)

func reset_trail():
	prints.clear()
	runout.clear()
	corner=Vector3.INF; since_probe=0.; blocked=0.; blind=0.
	if is_instance_valid(body):
		c.five_day.chase_lanes.erase(body.get_instance_id())
		body.queue_free(); body=null

func make_body(s: Dictionary):
	body=Actor.new()
	body.name="StreetFooting"
	body.can_jump=false; body.precise_steps=true; body.max_step=.32
	# The resident capsule takes walls, gates and kerbs, not the player's
	# input or collision layer. There is no interaction or actor target.
	body.collision_layer=0; body.collision_mask=9; body.floor_snap_length=.3
	var foot=CollisionShape3D.new()
	foot.shape=CapsuleShape3D.new()
	foot.shape.radius=.26; foot.shape.height=1.68; foot.position.y=.87
	body.add_child(foot); body.original_collider=foot
	add_child(body)
	body.position=Ground.read(s.at)
	body.rotation.y=s.yaw

func available(p) -> bool:
	return Sight.exposed(p) and not p.dev_flying and Ground.arrived(c,p)

func mark_runner(s: Dictionary,id: int):
	s.peer=id
	var token=c.member_tokens.get(id,"")
	if token.length()==64: s.token=token

# Mark the person who actually took the map / supply kit, not the host.
func collect(event: String,id: int):
	var s=Rules.route(event,int(c.model.data.seed))
	c.model.data.five_day.world["rain"]=s
	mark_runner(s,id)

func begin(s: Dictionary,p):
	if not s.has("at"):
		if prints.is_empty() or prints[0].distance_to(p.global_position)<s.lead: return
		var at=Ground.road(c,prints[0])
		if not at.is_finite() or Ground.through_gate(c,at,home):
			prints.pop_front()
			return
		# Never materialise in front of a friend watching the road.
		for other in c.game.players.values():
			if not available(other): continue
			if other.global_position.distance_to(at)<5. or Ground.watching(c,other,at+Vector3.UP*1.12,.46):
				prints.pop_front()
				return
		s.at=Ground.save(to_local(at)); s.yaw=atan2(p.global_position.x-at.x,p.global_position.z-at.z)
		s.echo=Ground.save(to_local(p.global_position))
		s.erase("first")
		Rules.change(s,"wake")
	elif s.mode in ["snatch","rush"]:
		# A resume never wakes into a committed hit. Recovery uses the
		# saved place, without putting the body back at the shop.
		Rules.miss(s)
	make_body(s)

func remember(s: Dictionary,at: Vector3):
	if prints.is_empty() or prints[-1].distance_squared_to(at)>.81:
		if not prints.is_empty() and prints[-1].distance_to(at)>4.8:
			prints.clear(); s.erase("first")
		prints.append(at)
		if prints.size()>37: prints.pop_front()

func footprint(s: Dictionary,p,delta: float):
	if s.mode!="track": return
	var at=p.global_position
	if at.distance_to(start)<s.exit: return
	# The first step outside belongs to the save too. Save just that
	# point, not a 37-position trail in every network snapshot. Recheck
	# the ground, sightlines and distance before using it on a reload.
	if prints.is_empty() and s.has("first"):
		var first=to_global(Ground.read(s.first))
		if first.distance_to(at)<=s.lead+1.5: prints.assign([first,at])
	remember(s,at)
	since_probe-=delta
	if since_probe<=0.:
		since_probe=.12
		begin(s,p)
		if s.mode=="track":
			if prints.is_empty(): s.erase("first")
			else: s.first=Ground.save(to_local(prints[0]))

func footpath(goal: Vector3,dt: float) -> Vector3:
	# Follow the last open stretch of the actual route round a barrier
	# instead of chasing the player's current bearing through a wall.
	var at=body.global_position
	since_probe-=dt
	while not prints.is_empty() and prints[0].distance_to(at)<.7:
		prints.pop_front()
	if since_probe<=0. or not corner.is_finite() or at.distance_to(corner)<.45:
		since_probe=.14
		corner=Vector3.INF
		if c.residential_space.valid_motion(c,at,goal): corner=goal
		else:
			var i=prints.size()-1
			while i>=0:
				if c.residential_space.valid_motion(c,at,prints[i]):
					corner=prints[i]
					# Keep two earlier prints around a tight turning radius.
					for j in maxi(0,i-2): prints.pop_front()
					break
				i-=1 if i<=3 else 3
		if not corner.is_finite():
			# A newly closed gate or a save without a live breadcrumb trail.
			corner=c.ORIGIN+body.navigator.waypoint(c,"pursuer",at-c.ORIGIN,goal-c.ORIGIN+Vector3.UP)
	return corner

func observed(at: Vector3,eyes: Array) -> bool:
	var seen=false
	for friend in c.game.players.values():
		if not available(friend) or c.rides.riders.has(friend.peer_id): continue
		if friend.global_position.distance_squared_to(at)>27.*27.: continue
		if friend==c.game.local_player and (not friend.camera.current or c.game.ui_block): continue
		if not Ground.watching(c,friend,at+Vector3.UP*1.47,GAZE): continue
		seen=true
		var token=c.member_tokens.get(friend.peer_id,"")
		if token.length()==64 and not friend.focus_blocked: eyes.append(token)
	return seen

func aim(s: Dictionary,p):
	var ray=Ground.flat(p.global_position-body.global_position)
	var direction=ray.normalized() if ray.length()>.03 else body.global_basis.z
	body.rotation.y=atan2(direction.x,direction.z)
	var length=Rules.bell_runout(ray.length()) if leg==Rules.ASH else 8.74
	s.lock=Ground.save(to_local(body.global_position+direction*length))
	s.rush=length/(Rules.BELL_RUSH if leg==Rules.ASH else 9.6)

# On the second silent reply it bolts past the empty footprint. Pick
# one clear shoulder, once. This is already a successful escape: no
# contact checks, no target updates and no route through a closed gate.
func pass_shoulder(s: Dictionary,echo: Vector3):
	var at=body.global_position
	var line=Ground.flat(echo-at)
	if line.length()<1.1 or line.length()>2.4: return
	var forward=line.normalized()
	var end=Ground.floor_at(c,echo+forward*5.4)
	if not end.is_finite() or Ground.through_gate(c,end,home): return
	var preferred=1 if s.bell>8.1 else -1
	for side in [preferred,-preferred]:
		var shoulder=Ground.floor_at(c,echo-forward*.3+forward.cross(Vector3.UP)*side*1.34)
		if not shoulder.is_finite() or Ground.through_gate(c,shoulder,home): continue
		if not c.residential_space.valid_motion(c,at,shoulder) or not c.residential_space.valid_motion(c,shoulder,end): continue
		runout.assign([shoulder,end])
		s.veer=side
		return

func run_past(s: Dictionary,dt: float):
	if not is_instance_valid(body):
		# Loaded during the exit: fade where the save left the coat.
		s.erase("veer")
		return
	if runout.is_empty() or s.time<.12 or s.time>1.: return
	var at=body.global_position
	var goal=runout.front()
	body.travel_speed=10.8
	body.move_direct(goal,dt)
	if Ground.flat(goal-body.global_position).length()<.06:
		runout.pop_front()
	elif Ground.flat(body.global_position-at).dot(Ground.flat(goal-at).normalized())<dt*body.travel_speed*.8:
		# A gate can close after the sweep was reserved.
		runout.clear()
		s.erase("veer")
	s.at=Ground.save(body.position)
	s.yaw=body.rotation.y

func collision(s: Dictionary,p):
	var gap=body.global_position-p.global_position
	if absf(gap.y)>.98 or Ground.flat(gap).length()>Rules.REACH: return
	var toward=Ground.flat(-gap)
	if toward.dot(body.global_basis.z)<-.19: return
	if not c.game.clear_line(body.global_position+Vector3.UP*1.12,p.global_position+Vector3.UP*.88): return
	# Resolve before vitals saves. A touch costs health at most once, can
	# never down the runner and never consumes the parcel or power kit.
	Rules.finish(s,"caught")
	var harm=minf(12. if leg==Rules.ASH else 9.,maxf(0.,p.health-1.))
	c.vitals.damage(p,harm,"",{"kind":"bell_keeper" if leg==Rules.ASH else "umbrella"})

func follow(s: Dictionary,p,dt: float):
	var at=body.global_position
	var feet=p.global_position
	var gap=Ground.flat(at-feet).length()
	var clear=c.game.clear_line(at+Vector3.UP*1.42,feet+Vector3.UP*(1.04 if p.crouching else 1.54))
	var noisy=not p.crouching and Ground.flat(p.velocity).length()>1.38
	var eyes=[]
	var watching=leg==Rules.INK and observed(at,eyes)
	var was=str(s.mode)
	if clear: blind=0.
	else: blind+=dt
	if blind>4.8 or blocked>1.72:
		Rules.finish(s,"cover")
		return
	# Don't let the detour planner follow information the pursuer hasn't
	# seen or heard. In particular, crouching round a corner is silent.
	if clear and (leg==Rules.INK or (noisy and s.mode not in ["snatch","rush"])):
		remember(s,feet)
		s.echo=Ground.save(to_local(feet))
	var trail=to_global(Ground.read(s.echo))
	var speed=Rules.step(s,dt,gap,clear,watching,noisy,Ground.flat(at-trail).length(),eyes)
	if s.mode=="snatch" and was!="snatch": aim(s,p)
	if s.outcome=="silence": pass_shoulder(s,trail)
	if s.mode in ["closing","call"] and speed>0.:
		body.travel_speed=speed
		body.move_direct(footpath(trail,dt),dt)
		blocked=blocked+dt if body.global_position.distance_to(at)<dt*speed*.21 else 0.
	elif s.mode=="rush" and speed>0.:
		var goal=to_global(Ground.read(s.lock))
		var towards=Ground.flat(goal-at).normalized()
		body.travel_speed=speed
		body.move_direct(goal,dt)
		var motion=Ground.flat(body.global_position-at)
		# The first obstruction ends a charge. No wall-slide around the
		# corner, bend towards a late sidestep, or hit through the barrier.
		if motion.dot(towards)<dt*speed*.57 or motion.length()>.004 and motion.normalized().dot(towards)<.93:
			Rules.miss(s)
		else: collision(s,p)
	elif s.mode in ["wake","call","listen"] and gap>.1 and clear and (leg==Rules.INK or noisy):
		body.rotation.y=lerp_angle(body.rotation.y,atan2(feet.x-at.x,feet.z-at.z),1.-exp(-5.53*dt))
	s.at=Ground.save(body.position)
	s.yaw=body.rotation.y

func tick(dt: float):
	var f=c.model.data.five_day
	var event=Rules.leg(f)
	if leg!=event:
		reset_trail(); leg=event
		if not leg.is_empty():
			home=c.five_day.approach("home_door")
			start=c.five_day.approach("shop" if leg==Rules.INK else "fuel_counter")
	if event.is_empty():
		f.world.erase("rain")
		return
	if f.world.get("rain",{}).get("event","")!=leg: collect(leg,0)
	var s=f.world.rain
	if s.mode=="gone":
		if is_instance_valid(body): reset_trail()
		return
	if s.mode in ["hit","retreat"]:
		Rules.step(s,dt,0.,false,false,false)
		if s.has("veer"): run_past(s,dt)
		return
	# Peer numbers can be reused. Keep a pending walk bound to the person
	# who collected the kit, not whoever inherited their old connection.
	var id=int(s.peer)
	if s.has("token") and c.member_tokens.get(id,"")!=s.token:
		var rebound=c.member_tokens.find_key(s.token)
		id=int(rebound) if rebound!=null else 0
		if id!=0: s.peer=id
	var p=c.game.players.get(id)
	if is_instance_valid(p) and not Ground.arrived(c,p): return
	if not available(p):
		if s.mode!="track":
			Rules.finish(s,"safe")
			return
		# Only a pre-walk save lacks a runner. If the named runner is
		# hiding, vaulting or reconnecting, don't hand the chase to a
		# nearby teammate who never collected the kit.
		if int(s.peer)!=0: return
		var best=INF
		p=null
		for other in c.game.players.values():
			if not available(other): continue
			var distance=other.global_position.distance_to(start)
			if distance<best: p=other; best=distance
		if not p: return
		if int(s.peer)!=p.peer_id: s.erase("first")
		mark_runner(s,p.peer_id)
	if last_peer!=int(s.peer):
		reset_trail()
		last_peer=int(s.peer)
	if Ground.through_gate(c,p.global_position,home) or c.residential_space.inside_home(c,p.global_position):
		Rules.finish(s,"gate")
		return
	if c.rides.riders.has(p.peer_id):
		if s.mode!="track" or p.global_position.distance_to(start)>18.: Rules.finish(s,"ride")
		return
	if s.mode!="track" and not is_instance_valid(body): begin(s,p)
	footprint(s,p,dt)
	if is_instance_valid(body): follow(s,p,dt)

# The periodic pose can still describe the middle of the turn when
# the first rear view goes to the renderer. Send the actual eye pose once
# on contact. The host still checks the trail, angle, distance and walls.
func share_turn(s: Dictionary):
	var p=c.game.local_player
	if not is_instance_valid(p) or not p.shoulder.applied:
		reported_turn=false
		return
	if reported_turn or not p.camera.current or c.game.ui_block: return
	if not Ground.watching(c,p,to_global(Ground.read(s.at))+Vector3.UP*1.47,GAZE): return
	reported_turn=true
	c.send_pose(p)

func present(f: Dictionary,delta: float):
	if DisplayServer.get_name()=="headless" or c.paused: return
	if not is_instance_valid(weather) and c.five_day.root.has_node("Upstairs"):
		weather=Director.new()
		weather.install(c.five_day,c.five_day.root.get_node("Upstairs"))
	var s=f.world.get("rain",{})
	var live=not c.failure and not f.get("failed",false) and s.has("at") and s.mode!="gone" and s.event==Rules.leg(f)
	if is_instance_valid(scene) and (not live or scene.white!=(s.event==Rules.ASH)):
		scene.hide(); scene.queue_free(); scene=null
	if not live:
		reported_turn=false
		return
	if not c.game.authority and s.event==Rules.INK and Rules.running(s): share_turn(s)
	if not is_instance_valid(scene):
		scene=Stage.new()
		scene.start(c.five_day,s)
	scene.present(s,delta)
