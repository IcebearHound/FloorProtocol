extends "res://scripts/campaign/neighborhood_pursuer.gd"
var pursuit=preload("res://scripts/campaign/five_day_pursuit.gd").new()
const Retreat=preload("res://scripts/campaign/east_retreat.gd")
var street_motion
var max_step=.24
var precise_steps=false
var step_guard=preload("res://scripts/player_motion_guard.gd").new()
func near(goal: Vector3,radius: float) -> bool:
	var diff=global_position-goal
	return Vector2(diff.x,diff.z).length()<radius and absf(diff.y)<.75
## Shared physical body for normal visitors and exposed mimics. Unlike the old
## door encounter, a normal visitor does not carry a weapon or auto-open doors.
func build(skin: String):
	build_resident(skin,{})

func build_resident(skin: String,runner: Dictionary):
	can_jump=false
	collision_layer=2; collision_mask=9; floor_snap_length=.3
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.26; shape.shape.height=1.68; shape.position.y=.87; add_child(shape)
	original_collider=shape
	avatar=load("res://scripts/staff_avatar.gd").new(); add_child(avatar)
	avatar.set_meta("visitor_tell",true)
	avatar.build(false,3,skin,not runner.is_empty())
	if not runner.is_empty():
		avatar.remove_from_group("dialogue_actors")
		street_motion=Retreat.new()
		Retreat.dress(avatar,runner)
		avatar.add_to_group(preload("res://scripts/campaign/moving_receivers.gd").RUNNERS)

func normal_door_waypoint(c,goal: Vector3) -> Vector3:
	# Slide contacts may contain only the floor, or exhaust their iterations
	# against a leaf before reporting it. Probe the intended segment instead.
	if can_jump or not c.five_day.enabled(): return Vector3.INF
	if moving and not c.five_day.chase_lanes.has(get_instance_id()):
		# Notice an open leaf before walking into it. Native recovery from an
		# existing leaf overlap can add lateral motion before a stall is seen.
		if navigator.route.is_empty(): return Vector3.INF
		var ahead=c.ORIGIN+navigator.route[0]-global_position; ahead.y=0
		if ahead.length()<.02: return Vector3.INF
		ahead=ahead.normalized()*minf(.35,ahead.length())
		var capsule: CollisionShape3D
		for child in get_children():
			if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled: capsule=child; break
		if not is_instance_valid(capsule): return Vector3.INF
		var query=step_guard.motion_query(global_position+ahead,self)
		query.shape=capsule.shape; query.transform=capsule.global_transform; query.transform.origin+=ahead
		var approaching=false
		for contact in get_world_3d().direct_space_state.intersect_shape(query,8):
			if is_instance_valid(c.five_day.open_leaf_pivot(contact.collider)): approaching=true; break
		if not approaching: return Vector3.INF
	var waypoint=c.ORIGIN+navigator.waypoint(c,"pursuer",global_position-c.ORIGIN,goal-c.ORIGIN+Vector3.UP)
	var cached=c.five_day.chase_lanes.get(get_instance_id(),{})
	if not cached.is_empty() and near(cached.goal,.02):
		# Retire a completed detour before the ordinary path moves beyond it;
		# otherwise its stale goal pulls the body back on the following tick.
		c.five_day.chase_lanes.erase(get_instance_id()); cached={}
	if not cached.is_empty(): waypoint=cached.goal
	else:
		# Native corners can lie inside the current leaf's capsule clearance.
		# Rejoin a nearby continuation before the next room corner; a longer
		# chord can cut a real wall beyond the leaf's small local route graph.
		for point in navigator.route:
			var at=c.ORIGIN+point
			if absf(at.y-global_position.y)>.35 or at.distance_to(global_position)>3: break
			waypoint=at
			if at.distance_to(global_position)>=1: break
	if Vector2(waypoint.x-global_position.x,waypoint.z-global_position.z).length()<.02: return Vector3.INF
	var started=Time.get_ticks_usec() if "--profile-loading" in OS.get_cmdline_user_args() else 0
	var doorway=c.five_day.chase_door_waypoint(self,waypoint)
	if started>0: set_meta("normal_door_query_max_us",maxi(int(get_meta("normal_door_query_max_us",0)),Time.get_ticks_usec()-started))
	return doorway

func move_direct(goal: Vector3,delta: float,arrival: float=.05):
	if not pursuit.swing.is_empty(): return
	# Short, prevalidated same-room route segments still use swept collision.
	var direction=goal-global_position; direction.y=0
	velocity=direction.normalized()*minf(travel_speed,direction.length()/maxf(delta,.001)) if direction.length()>arrival else Vector3.ZERO
	velocity.y=-.5 if is_on_floor() else -6
	var before=global_position; physical_motion(delta)
	var motion=global_position-before; motion.y=0; moving=motion.length()>.002
	if moving: rotation.y=atan2(motion.x,motion.z)

func travel(c,goal: Vector3,delta: float):
	if not pursuit.swing.is_empty(): return
	# An idle walker at a final stop used to plan a fresh doorway route
	# sixty times a second. Recheck static support every tick: moving ground,
	# displacement, pursuit and an active doorway lane still use normal travel.
	var stopped=not can_jump and not hopping and not precise_steps and not moving and near(goal,.02) and absf(global_position.y-goal.y)<.38 and not c.five_day.chase_lanes.has(get_instance_id())
	if stopped and preload("res://scripts/player_motion_guard.gd").idle_supported(self):
		velocity=Vector3.ZERO
		hop_cooldown=maxf(0,hop_cooldown-delta)
		if is_instance_valid(avatar): avatar.locomotion="idle"
		c.compound_gates.contact(self)
		return
	# A resting capsule can touch its own floor closely enough to require
	# a real slide. Keep that slide, but don't plan two routes back to this
	# exact spot or run the same support query again before moving.
	var settle=stopped and goal==global_position and velocity==Vector3.ZERO and is_on_floor() and navigator.route.is_empty()
	if not settle:
		var doorway=normal_door_waypoint(c,goal)
		if doorway.is_finite(): move_direct(doorway,delta,.005); return
		if can_jump: super.travel(c,goal,delta); return
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_actor_motion",false) else null
	var waypoint=goal if settle else c.ORIGIN+navigator.waypoint(c,"pursuer",global_position-c.ORIGIN,goal-c.ORIGIN+Vector3.UP)
	if trace: trace.mark("motion/"+str(name)+"/navigation")
	var toward=waypoint-global_position; toward.y=0
	var before=global_position
	var vertical=-.5 if precise_steps or is_on_floor() else maxf(-12,velocity.y-18*delta)
	velocity=(toward.normalized()*minf(travel_speed,toward.length()/maxf(delta,.001)) if toward.length()>.02 else Vector3.ZERO)+Vector3.UP*vertical
	if not precise_steps:
		hop_cooldown=maxf(0,hop_cooldown-delta)
		if hopping and is_on_floor() and velocity.y<=0: hopping=false
	if not settle and not hopping and toward.length()<=.02 and near(goal,.02) and preload("res://scripts/player_motion_guard.gd").idle_supported(self): velocity.y=0
	else: physical_motion(delta)
	if trace: trace.mark("motion/"+str(name)+"/travel_physics")
	if not precise_steps: c.compound_gates.contact(self)
	var traveled=global_position-before; traveled.y=0; moving=traveled.length()>.002
	if not precise_steps and is_instance_valid(avatar): avatar.locomotion="jump" if hopping else "run" if travel_speed>3.2 and moving else "walk" if moving else "idle"
	if moving: rotation.y=atan2(traveled.x,traveled.z)

func flat_ground_motion(delta: float) -> bool:
	# Avoid native lateral penetration recovery on imported coplanar seams.
	# This is a swept move of the original capsule, only across flat support.
	if can_jump or hopping or not is_on_floor(): return false
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001: return false
	var shape: CollisionShape3D
	for child in get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled: shape=child; break
	if not is_instance_valid(shape): return false
	var space=get_world_3d().direct_space_state; var ground=[]
	for at in [global_position,global_position+motion]:
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.08,at-Vector3.UP*.14,collision_mask))
		if hit.is_empty() or hit.normal.y<.995: return false
		ground.append(hit.position.y)
	if absf(ground[1]-ground[0])>.015: return false
	var sole=shape.global_position.y-shape.shape.height*shape.global_basis.y.length()*.5-global_position.y
	var endpoint=global_position+motion; endpoint.y=ground[1]-sole+.003
	if absf(endpoint.y-global_position.y)>.02: return false
	var raised=global_transform; raised.origin.y=maxf(global_position.y,endpoint.y)+.02
	if test_move(raised,motion): return false
	# Match the actual rig's .87m capsule center, including its live transform,
	# rather than a player's more conservative clearance-query offset.
	var query=step_guard.query(endpoint,self); query.shape=shape.shape; query.transform=shape.global_transform
	query.transform.origin+=endpoint-global_position
	if not space.intersect_shape(query,1).is_empty(): return false
	global_position=endpoint; return true

var original_collider: CollisionShape3D
var straight_query: PhysicsShapeQueryParameters3D

# An uninterrupted step across level ground. The 56 cm prism encloses
# every point swept by the 52 cm capsule over <= 4 cm of translation.
# One obstacle anywhere in that hull falls back to the full step/slide.
# Never use an old clearance result: shutters and gates can move each tick.
func straight_step(delta: float) -> bool:
	if can_jump or hopping or velocity.y>0 or not is_instance_valid(original_collider) or original_collider.disabled: return false
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length_squared()>.0016: return false
	var shape=original_collider.shape
	if not shape is CapsuleShape3D or shape.radius>.26001 or not is_equal_approx(shape.height,1.68): return false
	if not original_collider.global_basis.get_scale().is_equal_approx(Vector3.ONE) or not original_collider.global_basis.y.is_equal_approx(Vector3.UP): return false
	var center=original_collider.global_position
	var foot=center-Vector3.UP*.84
	var space=get_world_3d().direct_space_state
	var floor_height=INF
	for point in [foot,foot+motion]:
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.014,point-Vector3.UP*.018,collision_mask))
		if hit.is_empty() or hit.normal.y<.99999 or hit.position.y>foot.y or foot.y-hit.position.y>.01: return false
		if floor_height<INF and absf(floor_height-hit.position.y)>.0001: return false
		var ground=hit.collider
		if not ground is StaticBody3D or ground is AnimatableBody3D or not ground.constant_linear_velocity.is_zero_approx() or not ground.constant_angular_velocity.is_zero_approx(): return false
		floor_height=hit.position.y
		if motion==Vector3.ZERO: break
	if straight_query==null:
		var hull=BoxShape3D.new()
		hull.size=Vector3(.561,1.68,.561)
		straight_query=PhysicsShapeQueryParameters3D.new()
		straight_query.shape=hull
	straight_query.collision_mask=collision_mask
	straight_query.transform=Transform3D(Basis.IDENTITY,center+.5*motion)
	if not space.intersect_shape(straight_query,1).is_empty(): return false
	if motion!=Vector3.ZERO: global_position+=motion
	return true

func physical_motion(delta: float):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_actor_motion",false) else null
	if precise_steps:
		if straight_step(delta):
			if trace: trace.mark("motion/"+str(name)+"/level")
			velocity.y=0; return
		if swept_step(delta):
			if trace: trace.mark("motion/"+str(name)+"/swept_success")
			velocity.y=0; return
		if trace: trace.mark("motion/"+str(name)+"/swept_rejected")
		var stop=floor_stop_on_slope; floor_stop_on_slope=false; move_and_slide(); floor_stop_on_slope=stop
		if trace: trace.mark("motion/"+str(name)+"/slide")
	else:
		if flat_ground_motion(delta):
			velocity.y=0
			if trace: trace.mark("motion/"+str(name)+"/flat_ground")
			return
		if not hopping: step_up(delta)
		if trace: trace.mark("motion/"+str(name)+"/direct_step")
		move_and_slide()
		if trace: trace.mark("motion/"+str(name)+"/direct_slide")

func swept_step(delta: float) -> bool:
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001: return false
	if not step_guard.supported(self,global_position): return false
	# Always certify the raised sweep: at a shared floor triangle edge a
	# nearly horizontal contact can alternate between blocked and clear.
	var raised=global_transform; var lift=max_step
	if test_move(raised,Vector3.UP*lift): return false
	raised.origin.y+=lift
	if test_move(raised,motion): return false
	raised.origin+=motion
	var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*(max_step+.04),hit): return false
	var rise=lift+hit.get_travel().y
	# A coplanar triangle seam can report the floor as an obstruction.
	# A clear raised sweep and a walkable landing also certify that flat step.
	if absf(rise)>max_step: return false
	var endpoint=raised.origin+hit.get_travel()+Vector3.UP*.002
	# A downward query may include lateral penetration recovery. It certifies
	# a landing, not extra walking distance; retain the requested step budget.
	if Vector2(endpoint.x-global_position.x,endpoint.z-global_position.z).length()>motion.length()+.001: return false
	if not step_guard.walkable_contact(self,endpoint,hit): return false
	if not get_world_3d().direct_space_state.intersect_shape(step_guard.motion_query(endpoint,self),1).is_empty(): return false
	global_position=endpoint
	return true

func step_up(delta: float):
	if max_step<=.24: super.step_up(delta); return
	if not is_on_floor(): return
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001 or not test_move(global_transform,motion): return
	if test_move(global_transform,Vector3.UP*max_step): return
	var raised=global_transform; raised.origin.y+=max_step; motion=motion.normalized()*(.52 if max_step>.4 else .32)
	if test_move(raised,motion): return
	raised.origin+=motion; var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*(max_step+.06),hit) or hit.get_normal().y<.99: return
	var rise=max_step+hit.get_travel().y
	if rise>.005 and rise<=max_step: global_position=raised.origin+hit.get_travel()+Vector3.UP*.002
