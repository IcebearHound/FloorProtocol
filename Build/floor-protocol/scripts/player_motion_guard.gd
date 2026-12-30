extends RefCounted
## Server-owned flight window: allow jumps/falls while retaining capsule
## collision, horizontal speed limits and a bounded ascent above takeoff.
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
var air_since=-1.0
var takeoff_y=0.0
var peak_y=0.0
# Host time not used by a late packet belongs to the following burst. Also
# debit early arrivals, so sending twice as often doesn't double the slack.
var travel_credit=0.
func travel_window(elapsed: float,limit: float) -> float:
	return minf(limit,maxf(0.,elapsed)+travel_credit)

func spend_travel(window: float,distance: float,speed: float):
	travel_credit=minf(.10,window-distance/speed)

const STEP_HEIGHT=.38
const MAX_JUMP_RISE=1.35
# Floor contact and spawn heights are not exactly zero. Keep single-storey
# map bounds above the real 1.30 m arc; validate rise from launch separately.
const FLAT_MAP_TOP=MAX_JUMP_RISE+.15
var motion_shape: CapsuleShape3D
var sweep_shape: CapsuleShape3D

# A host-approved crossing starts a new path; the gap between the endpoints
# is neither a high-speed walk nor a fall. Both peers reset the same state.
static func place(p,safe: Vector3,yaw: float):
	p.global_position=safe; p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	p.yaw=yaw; p.target_yaw=yaw; p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
	p.remote_walk.reset(); p.motion_guard.travel_credit=0.; p.jump_buffer=0.
	p.campaign_pose_history.clear(); p.motion_guard.air_since=-1; p.motion_guard.takeoff_y=p.position.y; p.motion_guard.peak_y=p.position.y
	p.grounded=true; p.step_supported=false; p.step_floor_normal=Vector3.UP
	p.task_target=""; p.task_hold=false; p.hold_key=""; p.hold_progress=0; p.bob=0; p.foot_clock=0
	p.reset_physics_interpolation()

static func idle_supported(body: CharacterBody3D) -> bool:
	# Only skip an idle native slide on current, unchanged flat static support.
	# Re-query every tick so removed floors, new obstacles and platforms fall
	# back immediately. This never changes the capsule, pose or contact flags.
	if not body.is_inside_tree() or not body.is_on_floor() or not body.floor_stop_on_slope or not body.velocity.is_finite() or body.velocity.y>0 or body.velocity.y<-.6 or Vector2(body.velocity.x,body.velocity.z)!=Vector2.ZERO: return false
	if body.get_platform_velocity().length_squared()>.000001 or absf(body.get_real_velocity().y)>.02: return false
	if body.up_direction.dot(Vector3.UP)<.999999: return false
	var capsule: CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D and not child.disabled:
			if capsule!=null or not child.shape is CapsuleShape3D: return false
			capsule=child
	if capsule==null or capsule.global_basis.y.normalized().dot(Vector3.UP)<.999999: return false
	var sole=capsule.global_position-Vector3.UP*capsule.shape.height*capsule.global_basis.y.length()*.5
	var excluded: Array[RID]=[body.get_rid()]
	for exception in body.get_collision_exceptions():
		if is_instance_valid(exception): excluded.append(exception.get_rid())
	var ray=PhysicsRayQueryParameters3D.create(sole+Vector3.UP*.012,sole-Vector3.UP*.025,body.collision_mask,excluded)
	var space=body.get_world_3d().direct_space_state
	var ground=space.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y<.99999 or absf(ground.position.y-sole.y)>.01: return false
	var floor=ground.collider
	if not floor is StaticBody3D or floor is AnimatableBody3D: return false
	if floor.constant_linear_velocity.length_squared()>.000001 or floor.constant_angular_velocity.length_squared()>.000001: return false
	var same_contact=false
	for index in body.get_slide_collision_count():
		var contact=body.get_slide_collision(index)
		for hit in contact.get_collision_count():
			# A direct swept step can leave old wall/gate contacts in the native
			# buffer. Refresh them before consumers use them as live pressure.
			if contact.get_collider_rid(hit)!=ground.rid or contact.get_normal(hit).y<.99: return false
			if contact.get_collider_rid(hit)==ground.rid and contact.get_normal(hit).y>.99999 and absf(contact.get_position(hit).y-ground.position.y)<.001:
				same_contact=true
	if not same_contact: return false
	var query=PhysicsShapeQueryParameters3D.new()
	# Expanding even .1mm can intersect the original native floor gap.
	query.shape=capsule.shape; query.transform=capsule.global_transform; query.margin=0.0
	query.collision_mask=body.collision_mask; query.exclude=excluded
	return space.intersect_shape(query,1).is_empty()
func step_motion(p,raised: Transform3D,motion: Vector3) -> Vector3:
	# A wall beside a tread blocks only the component directed into the wall.
	# Re-sweep the tangent from the original pose; never accept recovery travel
	# or use a riser/ceiling normal to manufacture extra vertical movement.
	var slide=motion
	var space=p.get_world_3d().direct_space_state
	for attempt in 3:
		var q=motion_query(raised.origin,p,true)
		q.transform.origin=raised.origin+Vector3.UP*.88; q.margin=.0001; q.motion=slide
		var fraction=space.cast_motion(q)
		if fraction.size()!=2: return Vector3.INF
		q.transform.origin+=slide; q.motion=Vector3.ZERO
		var hit=KinematicCollision3D.new()
		var blocked=p.test_move(raised,slide,hit)
		if not blocked and fraction[0]>.995 and space.intersect_shape(q,1).is_empty(): return slide
		var normal=hit.get_normal() if blocked else Vector3.ZERO
		if normal.length_squared()<.5:
			q.transform.origin=raised.origin+Vector3.UP*.88+slide*minf(1,fraction[1]+.002/maxf(.001,slide.length()))
			q.margin=.002
			var contact=space.get_rest_info(q)
			if contact.is_empty(): return Vector3.INF
			normal=contact.normal
		if absf(normal.y)>.2: return Vector3.INF
		normal.y=0; normal=normal.normalized()
		if slide.dot(normal)>=-.00001: return Vector3.INF
		slide=slide.slide(normal)
		if slide.length()<.0001: return Vector3.INF
	return Vector3.INF
func supported(p,at: Vector3) -> bool:
	# Either independent probe can certify support. Try the cheaper one first:
	# a door detour checks the entire remaining floor at 10 cm intervals.
	var ground=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.05,at-Vector3.UP*.14,Passage.sight(p)))
	if not ground.is_empty() and ground.normal.y>.65: return true
	# On stair nosings the capsule can be supported ahead of its center.
	var pose=p.global_transform; pose.origin=at
	var hit=KinematicCollision3D.new()
	return p.test_move(pose,Vector3.DOWN*.14,hit) and walkable_contact(p,at,hit)
func walkable_contact(p,at: Vector3,hit: KinematicCollision3D) -> bool:
	if hit.get_normal().y>.65: return true
	# At a stair nose the capsule normal is diagonal even though the tread is
	# horizontal. Verify that tread just inside the contact, within step height.
	# A continuous steep slope or wall has no walkable surface here.
	# A concave curb can report the back of its vertical triangle at the
	# rounded toe. Locate the tread beyond the actual contact, rather than
	# trusting that triangle's inverted normal. Tall walls/slopes still need
	# a horizontal tread within the bounded height and contact distance.
	var inward=Vector3(hit.get_position().x-at.x,0,hit.get_position().z-at.z).normalized()
	for offset in [.015,.04,.08,.12]:
		var tread=hit.get_position()+inward*offset
		if Vector2(tread.x-at.x,tread.z-at.z).length()>.35: break
		var top=Vector3(tread.x,at.y+STEP_HEIGHT+.01,tread.z)
		var bottom=Vector3(tread.x,at.y-.18,tread.z)
		var ground=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top,bottom,Passage.sight(p)))
		if not ground.is_empty() and ground.normal.y>.65 and absf(ground.position.y-hit.get_position().y)<.10: return true
	return false
func query(at: Vector3,p=null) -> PhysicsShapeQueryParameters3D:
	# Public/custom probes retain their independently editable shape.
	var shape=CapsuleShape3D.new(); shape.radius=.26; shape.height=1.68
	return shape_query(at,p,shape)
func motion_query(at: Vector3,p=null,full_body: bool=false) -> PhysicsShapeQueryParameters3D:
	# Movement probes only change query parameters, never their geometry.
	# Keep both capsule RIDs alive instead of allocating/freeing shapes for
	# every stair sweep, overlap test and network validation sample.
	if full_body:
		if sweep_shape==null:
			sweep_shape=CapsuleShape3D.new(); sweep_shape.radius=.27; sweep_shape.height=1.72
		return shape_query(at,p,sweep_shape)
	if motion_shape==null:
		motion_shape=CapsuleShape3D.new(); motion_shape.radius=.26; motion_shape.height=1.68
	return shape_query(at,p,motion_shape)
func shape_query(at: Vector3,p,shape: CapsuleShape3D) -> PhysicsShapeQueryParameters3D:
	var q=PhysicsShapeQueryParameters3D.new(); q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,at+Vector3(0,.89,0)); q.collision_mask=Passage.sight(p) if p!=null else 9; q.margin=.001
	# Match the controller's temporary, host-owned closing-leaf exceptions.
	# Every other world collider and all speed/flight limits remain active.
	if p!=null:
		var excluded: Array[RID]=[]
		for body in p.get_collision_exceptions():
			if is_instance_valid(body): excluded.append(body.get_rid())
		q.exclude=excluded
	return q
func step_path(p,from: Vector3,to: Vector3) -> bool:
	# Short samples can rest on a stair edge before the center-ground ray
	# reaches the tread. Reproduce a clear capsule step and its exact landing.
	if supported(p,from):
		var raised=p.global_transform; raised.origin=from
		var motion=Vector3(to.x-from.x,0,to.z-from.z)
		if not p.test_move(raised,Vector3.UP*STEP_HEIGHT,null,.0001):
			raised.origin.y+=STEP_HEIGHT
			var slide=step_motion(p,raised,motion)
			if slide.is_finite() and slide.distance_to(motion)<.001:
				raised.origin+=motion
				var contact=KinematicCollision3D.new()
				if p.test_move(raised,Vector3.DOWN*(STEP_HEIGHT*2+.04),contact):
					var landing=raised.origin+contact.get_travel()
					if absf(landing.y-to.y)<.025 and walkable_contact(p,landing,contact): return true
	# One network sample can span several physical stair steps. Reconstruct
	# supported short steps instead of treating the packet as a single riser.
	var space=p.get_world_3d().direct_space_state
	var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(from+Vector3.UP*.08,from-Vector3.UP*.24,Passage.sight(p)))
	if ground.is_empty() or ground.normal.y<.65: return false
	var horizontal=Vector3(to.x-from.x,0,to.z-from.z)
	var segments=ceili(horizontal.length()/.1)
	if segments<1 or segments>40: return false
	var at=from
	for i in range(1,segments+1):
		var next=from+horizontal*float(i)/segments; next.y=at.y
		ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(next+Vector3.UP*(STEP_HEIGHT+.08),next-Vector3.UP*(STEP_HEIGHT+.08),Passage.sight(p)))
		if ground.is_empty() or ground.normal.y<.65: return false
		next.y=ground.position.y+.003
		if absf(next.y-at.y)>STEP_HEIGHT+.005: return false
		var lift=STEP_HEIGHT+.005
		var up=motion_query(at,p); up.motion=Vector3.UP*lift
		var across=motion_query(at+Vector3.UP*lift,p); across.motion=Vector3(next.x-at.x,0,next.z-at.z)
		var down=motion_query(Vector3(next.x,at.y+lift,next.z),p); down.motion=Vector3(0,next.y-at.y-lift,0)
		for segment in [up,across]:
			var fraction=space.cast_motion(segment)
			if fraction.size()!=2 or fraction[0]<.995: return false
		# A capsule rests on rounded nosings before its center reaches the next
		# tread. Use the swept landing, rather than pushing it into that edge.
		var landing=space.cast_motion(down)
		if landing.size()!=2: return false
		next.y=at.y+lift+down.motion.y*landing[0]+.002
		if next.y-at.y>STEP_HEIGHT+.005 or not space.intersect_shape(motion_query(next,p),1).is_empty(): return false
		at=next
	return absf(at.y-to.y)<.20
func accept(p,from: Vector3,to: Vector3,dt: float,speed: float,now: float) -> bool:
	if not to.is_finite(): return false
	var d=to-from
	if Vector2(d.x,d.z).length()>speed*dt+.30 or d.y>maxf(6.9*dt+.12,STEP_HEIGHT+.002) or d.y< -18.2*dt-.15: return false
	var space=p.get_world_3d().direct_space_state
	if not space.intersect_shape(motion_query(to,p),1).is_empty(): return false
	var q=motion_query(from,p); q.motion=d; var sweep=space.cast_motion(q)
	if sweep.size()!=2: return false
	# A step detour can explain a blocked sweep, not certify a landing.
	# Its 20 cm reconstruction tolerance used to swallow the second sample
	# of a moving jump, leaving the next sample without a takeoff point.
	if sweep[0]<.995 and not step_path(p,from,to): return false
	var ground=supported(p,to)
	if not ground:
		var started=now if air_since<0 else air_since
		var start_y=from.y if air_since<0 else takeoff_y
		if air_since<0 and not supported(p,from): return false
		if to.y>start_y+MAX_JUMP_RISE or now-started>2.2: return false
		# Once clearly falling, a second upward impulse requires a landing.
		if air_since>=0 and from.y<peak_y-.20 and d.y>.10: return false
		if air_since<0: air_since=started; takeoff_y=start_y; peak_y=start_y
		peak_y=maxf(peak_y,to.y)
	else: air_since=-1
	p.grounded=ground
	return true
