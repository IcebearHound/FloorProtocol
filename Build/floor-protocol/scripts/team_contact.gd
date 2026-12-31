extends RefCounted
## One controller per local walker. Never displace a remote body, its accepted
## trail or its delayed render rig. Each owner sends the ordinary swept result.
const Freight=preload("res://scripts/campaign/safe07_freight.gd")
const REST=.53 # Two 27 cm capsules, minus a centimetre of contact slop.
const CUSHION=.05 # Ease the approach over one walk packet, not one render frame.
const RETURN_RATE=9.
const MAX_PUSH=.78
const JAM_TIME=.36
const YIELD_TIME=.16
var blocked={}
var previous=Vector3.ZERO
var last_frame=-2

static func available(p) -> bool:
	if p.dev_flying or p.dev_noclip or p.restrained() or p.collision_layer==0 or p.health<=0.: return false
	if p.lift_riding:
		return not (p.downed or p.hidden or p.captured or p.traversing or p.death_until>p.game.state.get("elapsed",0.))
	if not p.free_remote_walk(): return false
	var c=p.game.campaign
	if not is_instance_valid(c) or not c.active: return not Freight.aboard(p.game.state,p.peer_id)
	var id=p.peer_id
	if c.game.authority and not p.local and not c.ready_peers.has(id): return false
	if c.rides.riders.has(id) or not c.furniture.session(id).is_empty() or c.fence_vault.sessions.has(id): return false
	var shift=c.five_day
	if shift.pizza.seated(id) or shift.medical_care.rest.poses.has(id) or shift.hatch_struggle.escape.poses.has(id): return false
	return not is_finite(shift.invitation.speed(id))

func resolve(p,motion: Vector2,wish: Vector2,dt: float) -> Vector2:
	if dt<=0. or not p.local or not available(p): return motion
	# A bystander must not push a stationary rescuer out of reach mid-hold.
	# Others still feel this shoulder, and a deliberate step still slides.
	if p.revive_target!=0 and wish.is_zero_approx(): return motion
	var frame=Engine.get_physics_frames()
	var travel: Vector3=p.position-previous
	var speed=Vector2(travel.x,travel.z).length()/dt
	var prior=blocked if last_frame+1==frame and travel.length_squared()<1. else {}
	previous=p.position; last_frame=frame; blocked={}
	var reach=REST+maxf(.10,motion.length()*maxf(dt,CUSHION))
	var change=Vector2.ZERO
	var total=0.
	for id in p.game.players:
		var other=p.game.players[id]
		if other==p or not other is CharacterBody3D or other.is_queued_for_deletion(): continue
		if other.lift_riding!=p.lift_riding or other.collision_mask!=p.collision_mask: continue
		# The lift moves both passengers together. Elsewhere use the last
		# accepted pose, not the interpolated skeleton or packet velocity.
		var at: Vector3=other.position if p.lift_riding else other.target_pos
		var offset: Vector3=p.position-at
		var gap=Vector2(offset.x,offset.z)
		if gap.length_squared()>reach*reach or absf(offset.y)>=1.25 or not available(other): continue
		var chest=p.global_position+Vector3.UP*.86
		if not p.lift_riding and not p.game.clear_line(chest,chest-offset,p.collision_mask): continue
		var distance=gap.length()
		var normal=gap/distance if distance>.001 else (Vector2.RIGHT if p.peer_id<id else Vector2.LEFT)
		var depth=REST*(1.-smoothstep(.40,1.25,absf(offset.y)))-distance
		var press=maxf(0.,-wish.dot(normal))
		# A wall can consume the whole requested slide. Count actual lack of
		# progress, then yield only this pair until they clear one another.
		var jam=float(prior.get(id,0.))
		var pinned=depth>-.005 and press>.01 and speed<minf(.24,wish.length()*.6)
		if not wish.is_zero_approx() and (jam>=JAM_TIME or pinned):
			jam+=dt
			blocked[id]=jam
		else: jam=0.
		var response=contact(motion,wish,normal,depth,press,dt)
		response*=1.-smoothstep(JAM_TIME,JAM_TIME+YIELD_TIME,jam)
		# Parallel contacts must not multiply a shove; opposing ones balance.
		var weight=smoothstep(0.,.08,response.length())
		change+=response*weight
		total+=weight
	if total==0.: return motion
	return (motion+change/maxf(1.,total)).limit_length(maxf(motion.length(),MAX_PUSH))

static func contact(motion: Vector2,wish: Vector2,normal: Vector2,depth: float,press: float,dt: float) -> Vector2:
	# Spend the free gap first. Held input can compress a few centimetres;
	# release restores that space without adding a spring impulse every tick.
	var rebound=minf(MAX_PUSH,maxf(0.,depth)*RETURN_RATE)
	var minimum=rebound-minf(.42,press*.22)+minf(0.,depth)/maxf(dt,CUSHION)
	var correction=normal*maxf(0.,minimum-motion.dot(normal))
	# A glancing hit already has a tangent. On a dead-centre approach both
	# walkers favour their own right, so opposite inputs choose opposite sides.
	if depth>0. and press>.995*wish.length():
		var side=Vector2(normal.y,-normal.x)
		var slip=minf(.36,press*.25)*smoothstep(0.,.025,depth)
		correction+=side*clampf(slip-motion.dot(side),0.,6.*dt)
	return correction
