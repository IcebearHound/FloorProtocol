extends RefCounted
## Moving leaves may pass through players, then separate them onto a safe side.
## Exceptions affect only this leaf, never walls, furniture or stair floors.
static func geometry(pivot: Node3D) -> Dictionary:
	if pivot.has_meta("door_separation"): return pivot.get_meta("door_separation")
	var data={"shapes":[],"bodies":[],"passengers":[],"bounds":AABB()}
	var first=true
	for node in pivot.find_children("*","CollisionShape3D",true,false):
		if node.disabled or not node.shape or not node.get_parent() is PhysicsBody3D: continue
		var body=node.get_parent()
		if body not in data.bodies: data.bodies.append(body)
		var shape: Shape3D=node.shape
		if shape is ConcavePolygonShape3D:
			var hull=ConvexPolygonShape3D.new(); hull.points=shape.get_faces(); shape=hull
		var local=pivot.global_transform.affine_inverse()*node.global_transform
		var bounds=local*shape.get_debug_mesh().get_aabb()
		data.bounds=bounds if first else data.bounds.merge(bounds); first=false
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=2; query.margin=.015
		data.shapes.append({"query":query,"local":local})
	pivot.set_meta("door_separation",data)
	# A room can unload halfway through the swing. Players survive map changes;
	# retire the leaf's exceptions while its physics bodies are still valid.
	pivot.tree_exiting.connect(retire.bind(data))
	return data

static func retire(data: Dictionary):
	for player in data.passengers:
		if not is_instance_valid(player): continue
		for body in data.bodies:
			if is_instance_valid(body): player.remove_collision_exception_with(body)
	data.passengers.clear()

static func place(p,at: Vector3):
	p.global_position=at; p.target_pos=p.position; p.last_safe=p.position
	p.velocity=Vector3.ZERO; p.step_supported=false; p.grounded=true; p.jump_buffer=0.
	p.motion_guard.air_since=-1; p.campaign_pose_history.clear()

static func occupied(p,at: Vector3) -> bool:
	# Walking contacts are soft. A forced placement must nevertheless avoid
	# putting two real capsules on exactly the same spot if there is room.
	var body=p.motion_guard.motion_query(at,null,true)
	body.transform.origin=at+Vector3.UP*.88
	body.collision_mask=2; body.exclude=[p.get_rid()]
	return not p.get_world_3d().direct_space_state.intersect_shape(body,1).is_empty()

static func safe_side(p,pivot: Node3D,data: Dictionary) -> Vector3:
	var space=p.get_world_3d().direct_space_state
	var bounds: AABB=data.bounds; var center=pivot.to_global(bounds.get_center())
	var axis=Vector3.RIGHT if bounds.size.x<bounds.size.z else Vector3.BACK
	var normal=(pivot.global_basis*axis).normalized(); var tangent=Vector3.UP.cross(normal)
	var half=(bounds.size.x*pivot.global_basis.x.length() if axis==Vector3.RIGHT else bounds.size.z*pivot.global_basis.z.length())*.5
	var start=p.global_position; var distance=(start-center).dot(normal)
	var side=1.0 if distance>=0 else -1.0
	var excluded: Array[RID]=[p.get_rid()]
	for body in data.bodies: excluded.append(body.get_rid())
	for direction in [side,-side]:
		var fallback=Vector3.INF
		for offset in [0.0,.15,-.15,.3,-.3,.45,-.45,.6,-.6]:
			if absf(offset)>.45 and not fallback.is_finite(): break
			var at=start+normal*(direction*(half+.32)-distance)+tangent*offset
			var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.4,at-Vector3.UP*.65,9,excluded)
			var floor=space.intersect_ray(ray)
			if floor.is_empty() or floor.normal.y<.65: continue
			at.y=floor.position.y+.006
			if at.distance_to(start)>1.25 or at.y-start.y>.38: continue
			var query=p.motion_guard.motion_query(at,null,true)
			query.transform.origin=at+Vector3.UP*.88; query.margin=.005; query.exclude=[p.get_rid()]
			if not space.intersect_shape(query,1).is_empty(): continue
			# Ignore only the moving leaf for this short transfer. The sweep
			# still rejects a route through a wall, frame, ceiling or furniture.
			query.exclude=excluded; query.transform.origin=start+Vector3.UP*.88; query.motion=at-start
			var sweep=space.cast_motion(query)
			if sweep.size()!=2 or sweep[0]<=.995: continue
			if not occupied(p,at): return at
			if not fallback.is_finite(): fallback=at
		# Don't push through a closed leaf just to avoid a soft contact.
		if fallback.is_finite(): return fallback
	return Vector3.INF

static func advance(c,pivot: Node3D,angle: float,delta: float,settle: bool=true):
	var yaw:=pivot.rotation.y
	if yaw==angle and not pivot.has_meta("door_separation"): return
	var next:=move_toward(yaw,angle,maxf(0,delta)*2.5)
	apply_yaw(c,pivot,next,settle and (is_equal_approx(next,angle) or is_equal_approx(yaw,next)))

# An authored swing supplies its own eased yaw. Keep collision exceptions
# and the final safe-side correction identical to the linear motor.
static func apply_yaw(c,pivot: Node3D,next: float,settle: bool):
	var pose:=pivot.rotation
	var yaw:=pose.y
	var moving:=not is_equal_approx(yaw,next)
	# Compare at Node3D precision. A resting fractional target (e.g. PI/2)
	# can otherwise dirty the leaf and every collider on every physics tick.
	pose.y=next
	# Lazy cache: stationary untouched doors have no per-frame shape queries.
	if not moving and not pivot.has_meta("door_separation"):
		if yaw!=pose.y: pivot.rotation=pose
		return
	var data=geometry(pivot)
	if moving:
		for p in c.game.players.values():
			if p.hidden or p.traversing or p.lift_riding: continue
			if p in data.passengers: continue
			data.passengers.append(p)
			for body in data.bodies: p.add_collision_exception_with(body)
	if yaw!=pose.y: pivot.rotation=pose
	if not settle: return # A caller may provide an interpolated angle each frame.
	if data.passengers.is_empty(): return
	var overlapping=[]
	for entry in data.shapes:
		entry.query.transform=pivot.global_transform*entry.local
		for hit in pivot.get_world_3d().direct_space_state.intersect_shape(entry.query,32):
			if hit.collider not in overlapping: overlapping.append(hit.collider)
	for p in data.passengers.duplicate():
		if not is_instance_valid(p): data.passengers.erase(p); continue
		# A player may have started hiding after this door started moving.
		# Its cabinet sequence now owns its position, including entry and exit.
		if p.hidden or p.traversing or p.lift_riding:
			for body in data.bodies: p.remove_collision_exception_with(body)
			data.passengers.erase(p); continue
		if p in overlapping:
			# Host owns relocation; clients keep the leaf exception until its
			# reliable correction arrives, so prediction cannot wedge them.
			if not c.game.authority: continue
			var safe=safe_side(p,pivot,data)
			if not safe.is_finite(): continue # Let the player walk out through this leaf.
			place(p,safe)
			p.reset_physics_interpolation()
			if not p.local and not c.game.practice:
				# Reject pre-separation trail packets instead of letting them
				# pull the owner back to the closing leaf on the next tick.
				p.trail_revision+=1
				p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
				p.motion_guard.travel_credit=0.
				p.remote_walk.reset()
				c._door_unstuck.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,p.position)
		for body in data.bodies: p.remove_collision_exception_with(body)
		data.passengers.erase(p)
