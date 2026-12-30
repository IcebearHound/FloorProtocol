extends RefCounted
## Soft selection never creates a physics body or grants interaction range.
## Only use this after the ordinary ray and its overlap rules have missed.
const Reach=preload("res://scripts/interaction_reach.gd")
const Train=preload("res://scripts/boarding_pass.gd")

static func active(target: Node3D) -> bool:
	return is_instance_valid(target) and target.is_visible_in_tree() and not (target is Area3D and target.collision_layer==0)

# World-space margin beyond the silhouette. Keep a useful margin at arm's
# length, let it grow with distance, and cap it in dense domestic layouts.
static func margin(distance: float,compact:=false) -> float:
	if compact: return clampf(.17+.06*distance,.21,.33)
	return clampf(.23+.08*distance,.28,.51)

# Measure misses against the live surface, not the angle to the nearest
# corner. A few millimetres of depth bias break ties in favour of the front.
static func surface(target: Node3D,eye: Vector3,stop: Vector3,pad: float) -> float:
	var best:=box_miss(target,eye,stop,pad)
	if target.has_meta(&"interaction_peers"):
		for path in target.get_meta(&"interaction_peers"):
			var peer:=target.get_node_or_null(path) as Node3D
			if active(peer): best=minf(best,box_miss(peer,eye,stop,pad))
	return best

static func box_miss(target: Node3D,eye: Vector3,stop: Vector3,pad: float) -> float:
	var best:=INF
	for child in target.get_children():
		if not child is CollisionShape3D or child.disabled or not child.shape is BoxShape3D: continue
		var pose: Transform3D=child.global_transform
		if (pose.origin-eye).dot(stop-eye)<=0.: continue
		var widths:=pose.basis.get_scale().abs()
		if widths[widths.min_axis_index()]<.0001: continue
		var inv:=pose.affine_inverse()
		var start:=inv*eye; var end:=inv*stop
		var half: Vector3=child.shape.size*.5
		var extra:=Vector3.ONE*pad/widths
		if AABB(-half-extra,(half+extra)*2.).intersects_segment(start,end)==null: continue
		# Find the smallest world-space halo the reticle actually touches.
		var low:=0.; var high:=pad
		for i in 5:
			var mid:=(low+high)*.5
			extra=Vector3.ONE*mid/widths
			if AABB(-half-extra,(half+extra)*2.).intersects_segment(start,end)==null: low=mid
			else: high=mid
		best=minf(best,high+.006*eye.distance_to(pose.origin))
	return best

static func person(p,actor: Node3D,eye: Vector3,stop: Vector3) -> float:
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return INF
	var feet:=actor.global_position
	if (feet+Vector3.UP-eye).dot(stop-eye)<=0.: return INF
	var points:=Geometry3D.get_closest_points_between_segments(eye,stop,feet+Vector3.UP*.22,feet+Vector3.UP*1.63)
	var miss:=points[0].distance_to(points[1])
	var depth:=eye.distance_to(points[1])
	if miss>.30+margin(depth,true): return INF
	# A visible counter doesn't imply the clerk is visible around a corner.
	var ray:=PhysicsRayQueryParameters3D.create(eye,points[1],9,[p.get_rid()])
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider!=actor and not actor.is_ancestor_of(hit.collider): return INF
	return maxf(0.,miss-.30)+.006*depth

# Only explicit work assignments, never the nearest passer-by. A station
# and its attendant have the same key, so they cannot compete for input.
static func attendant(c,key: String,target: Node3D) -> Node3D:
	if c.map_kind=="intake":
		return c.safe07.actors.get(["register","medical","meal"].find(key))
	if key.begins_with("neighbor_"): return target.get_parent()
	match key:
		"shop":
			var seat=c.targets.get("neighbor_3")
			if is_instance_valid(seat) and seat.get_parent().get_meta("resident_index",-1)==3:
				return seat.get_parent()
		"parcel_desk": return c.household_view.courier if is_instance_valid(c.household_view) else null
		"records": return c.household_view.security_guard if is_instance_valid(c.household_view) else null
		"pet_keeper": return c.companions.keeper
		"five_repair_worker": return c.five_day.actors.get("repair")
		"five_medical_nurse": return c.five_day.clinic.nurse
		"five_evac_receiver","five_evac_medic":
			var staff=c.five_day.evacuation.staff
			var index:=0 if key=="five_evac_receiver" else 1
			return staff[index] if staff.size()>index else null
		"five_aunt":
			if c.five_day.conversation(key): return c.five_day.actors.get("aunt")
		"laundry_service":
			if c.five_day.actors.has("laundry_admin"):
				var actor=c.five_day.actors.laundry_admin
				return actor if is_instance_valid(actor) and actor.global_position.distance_to(target.global_position)<2. else null
	if c.civic_view.SPEAKERS.has(key) and c.Layout.active(c):
		return c.map.get_node_or_null(c.civic_view.SPEAKERS[key])
	return null

static func facility(p,eye: Vector3,stop: Vector3,reach: float,read_train:=false) -> String:
	var world=p.game.world
	if not is_instance_valid(world): return ""
	var best:=""; var score:=INF
	var near_stop:=eye.move_toward(stop,reach) if read_train else stop
	for key in world.targets:
		var area=world.targets[key].get("area")
		var marking: bool=read_train and key in Train.FIELDS
		var limit:=Reach.LOOK_RANGE if marking else reach
		if not active(area) or not Reach.may_be_near(area,eye,limit): continue
		var cost:=surface(area,eye,stop if marking else near_stop,margin(eye.distance_to(area.global_position)))
		if key=="reception":
			cost=minf(cost,person(p,world.reception_npc,eye,near_stop))
		elif key.begins_with("person_"):
			cost=minf(cost,person(p,area.get_parent(),eye,near_stop))
		if cost<score and p.game._near(p,key,limit):
			best=key; score=cost
	return best
