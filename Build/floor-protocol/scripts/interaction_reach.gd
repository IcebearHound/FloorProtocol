extends RefCounted
## Shared reach for camera selection and authoritative transactions.
const RANGE=2.5
const DISPENSER_RANGE=1.6
const LADDER_RANGE=2.3
const LOOK_RANGE=4.6 # Reading the train or shining a light, not operating a fixture.
const EYE_OFFSET=Vector3(0,1.5,0)

static func limit_for(key: String,requested: float=RANGE) -> float:
	if key.begins_with("water_"): return minf(requested,DISPENSER_RANGE)
	if key.begins_with("access_"): return minf(requested,LADDER_RANGE)
	return requested

static func may_be_near(target: Node3D,point: Vector3,range_limit: float=RANGE) -> bool:
	# A swung-open leaf can be reachable when its fixed frame is far away.
	if surface_may_be_near(target,point,range_limit): return true
	if not target.has_meta(&"interaction_peers"): return false
	for path in target.get_meta(&"interaction_peers"):
		var peer=target.get_node_or_null(path) as Node3D
		if is_instance_valid(peer) and surface_may_be_near(peer,point,range_limit): return true
	return false
static func surface_may_be_near(target: Node3D,point: Vector3,range_limit: float) -> bool:
	# Story props, furniture and actors can join after collect_targets().
	# Bound their current surface as well: sending every distant runtime prop
	# straight to the exact inverse-transform/LOS path defeats the broad phase.
	# Derive this bound live so resized or repositioned child shapes stay valid.
	if not target.has_meta(&"reach_extent") or not target.has_meta(&"reach_basis_scale"):
		var child:=first_box(target)
		if child:
			var half:=(child.shape as BoxShape3D).size*.5; var basis:=child.global_basis
			var extent:=basis.x.length()*half.x+basis.y.length()*half.y+basis.z.length()*half.z
			var radius:=range_limit+extent
			return child.global_position.distance_squared_to(point)<=radius*radius
		return target.global_position.distance_squared_to(point)<=range_limit*range_limit
	var basis:=target.global_basis
	if not Vector3(basis.x.length(),basis.y.length(),basis.z.length()).is_equal_approx(target.get_meta(&"reach_basis_scale")): return true
	var radius:=range_limit+float(target.get_meta(&"reach_extent"))
	return target.global_position.distance_squared_to(point)<=radius*radius
static func nearest(target: Node3D,point: Vector3) -> Vector3:
	var result:=nearest_surface(target,point)
	if not target.has_meta(&"interaction_peers"): return result
	for path in target.get_meta(&"interaction_peers"):
		var peer=target.get_node_or_null(path) as Node3D
		if not is_instance_valid(peer): continue
		var candidate:=nearest_surface(peer,point)
		if point.distance_squared_to(candidate)<point.distance_squared_to(result): result=candidate
	return result
static func first_box(target: Node3D) -> CollisionShape3D:
	# Most targets lead with their box. Stop there without copying the rest
	# of the child list; moving and resized colliders are still read live.
	for i in target.get_child_count():
		var child:=target.get_child(i) as CollisionShape3D
		if child and child.shape is BoxShape3D: return child
	return null
static func nearest_surface(target: Node3D,point: Vector3) -> Vector3:
	var child:=first_box(target)
	if not child: return target.global_position
	var local_point:=child.to_local(point); var half:=(child.shape as BoxShape3D).size*.5
	return child.to_global(local_point.clamp(-half,half))
# The assist cone is just a broad phase. Small domestic props demand
# a near miss on the actual silhouette, not on their nearest corner.
# Pad in metres after scaling; truncate the segment at the real hit.
static func brushes(target: Node3D,eye: Vector3,stop: Vector3,padding: float) -> bool:
	var child:=first_box(target)
	if not child:
		return Geometry3D.get_closest_point_to_segment(target.global_position,eye,stop).distance_squared_to(target.global_position)<=padding*padding
	if child.disabled: return false
	var pose:=child.global_transform
	var b:=pose.basis
	var widths:=Vector3(b.x.length(),b.y.length(),b.z.length())
	if widths[widths.min_axis_index()]<.0001: return false
	var inv:=pose.affine_inverse()
	var half:=(child.shape as BoxShape3D).size*.5+Vector3.ONE*padding/widths
	return AABB(-half,2.*half).intersects_segment(inv*eye,inv*stop)!=null
static func accessible(player,target: Node3D,range_limit: float=RANGE) -> bool:
	range_limit=limit_for(str(target.get_meta(&"campaign_target","")),range_limit)
	if accessible_surface(player,target,range_limit): return true
	if not target.has_meta(&"interaction_peers"): return false
	for path in target.get_meta(&"interaction_peers"):
		var peer=target.get_node_or_null(path) as Node3D
		if is_instance_valid(peer) and accessible_surface(player,peer,range_limit): return true
	return false
static func accessible_surface(player,target: Node3D,range_limit: float=RANGE) -> bool:
	var eye=player.global_position+EYE_OFFSET
	var at=nearest_surface(target,eye)
	if eye.distance_to(at)>range_limit: return false
	# An open hatch has no solid pane for the sight ray. Both the aiming
	# player and the authoritative sale must be on its public side.
	if target.has_meta(&"public_side"):
		var front: Vector3=target.get_meta(&"public_side")
		if target.collision_layer==0 or target.to_local(eye).dot(front)<.09: return false
	var q=PhysicsRayQueryParameters3D.create(eye,at,9); q.exclude=[player.get_rid()]
	var hit=player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return true
	# Furniture and door leaves may own the interaction surface itself.
	if hit.collider.get_meta("campaign_target","")==target.get_meta("campaign_target","!"): return true
	return hit.collider==target or target.is_ancestor_of(hit.collider)
