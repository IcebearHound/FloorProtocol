extends RefCounted
## Shared reach for camera selection and authoritative transactions.
const RANGE=4.6
static func may_be_near(target: Node3D,point: Vector3,range_limit: float=RANGE) -> bool:
	# A swung-open leaf can be reachable when its fixed frame is far away.
	if surface_may_be_near(target,point,range_limit): return true
	for path in target.get_meta("interaction_peers",[]):
		var peer=target.get_node_or_null(path) as Node3D
		if is_instance_valid(peer) and surface_may_be_near(peer,point,range_limit): return true
	return false
static func surface_may_be_near(target: Node3D,point: Vector3,range_limit: float) -> bool:
	# Story props, furniture and actors can join after collect_targets().
	# Bound their current surface as well: sending every distant runtime prop
	# straight to the exact inverse-transform/LOS path defeats the broad phase.
	# Derive this bound live so resized or repositioned child shapes stay valid.
	if not target.has_meta("reach_extent") or not target.has_meta("reach_basis_scale"):
		for child in target.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var half=child.shape.size*.5; var basis=child.global_basis
				var extent=basis.x.length()*half.x+basis.y.length()*half.y+basis.z.length()*half.z
				var radius=range_limit+extent
				return child.global_position.distance_squared_to(point)<=radius*radius
		return target.global_position.distance_squared_to(point)<=range_limit*range_limit
	var basis=target.global_basis
	if not Vector3(basis.x.length(),basis.y.length(),basis.z.length()).is_equal_approx(target.get_meta("reach_basis_scale")): return true
	var radius=range_limit+float(target.get_meta("reach_extent"))
	return target.global_position.distance_squared_to(point)<=radius*radius
static func nearest(target: Node3D,point: Vector3) -> Vector3:
	var result=nearest_surface(target,point)
	for path in target.get_meta("interaction_peers",[]):
		var peer=target.get_node_or_null(path) as Node3D
		if not is_instance_valid(peer): continue
		var candidate=nearest_surface(peer,point)
		if point.distance_squared_to(candidate)<point.distance_squared_to(result): result=candidate
	return result
static func nearest_surface(target: Node3D,point: Vector3) -> Vector3:
	for child in target.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var local_point=child.to_local(point); var half=child.shape.size*.5
			return child.to_global(local_point.clamp(-half,half))
	return target.global_position
static func accessible(player,target: Node3D,range_limit: float=RANGE) -> bool:
	if accessible_surface(player,target,range_limit): return true
	for path in target.get_meta("interaction_peers",[]):
		var peer=target.get_node_or_null(path) as Node3D
		if is_instance_valid(peer) and accessible_surface(player,peer,range_limit): return true
	return false
static func accessible_surface(player,target: Node3D,range_limit: float=RANGE) -> bool:
	var eye=player.global_position+Vector3(0,1.5,0)
	var at=nearest_surface(target,eye)
	if eye.distance_to(at)>range_limit: return false
	var q=PhysicsRayQueryParameters3D.create(eye,at,9); q.exclude=[player.get_rid()]
	var hit=player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return true
	# Furniture and door leaves may own the interaction surface itself.
	if hit.collider.get_meta("campaign_target","")==target.get_meta("campaign_target","!"): return true
	return hit.collider==target or target.is_ancestor_of(hit.collider)
