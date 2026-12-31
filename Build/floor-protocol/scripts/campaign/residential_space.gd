extends RefCounted
const Intake=preload("res://scripts/campaign/safe07_structure.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const FLAT_HEIGHT=preload("res://scripts/player_motion_guard.gd").FLAT_MAP_TOP+.6
## Shared authoritative space rules for the authored apartment and street.
func bounds(chapter) -> AABB:
	if chapter.map_kind=="intake":
		var hall=Intake.BOUNDS
		return AABB(Vector3(hall.position.x,-.6,hall.position.y),Vector3(hall.size.x,FLAT_HEIGHT,hall.size.y))
	if preload("res://scripts/campaign/campaign_space.gd").active(chapter):
		return AABB(Vector3(-122,-12,-116),Vector3(244,21,232))
	var district=chapter.map.get_node_or_null("District")
	if district:
		var area: AABB=district.get_meta("street_bounds")
		area.position+=district.position
		if not Layout.active(chapter): area.position.y=-10.5; area.size.y=17.0
		return area
	return AABB(Vector3(-8,-.6,-8),Vector3(28,FLAT_HEIGHT,20))
func contains(chapter,pos: Vector3) -> bool:
	if not pos.is_finite(): return false
	if not bounds(chapter).has_point(pos-chapter.ORIGIN):
		return chapter.map_kind=="home" and chapter.map.has_meta("arc_gallery_bounds") and chapter.map.get_meta("arc_gallery_bounds").has_point(pos-chapter.ORIGIN)
	return chapter.map_kind!="intake" or Intake.on_slab(pos-chapter.ORIGIN)
func query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var q=PhysicsShapeQueryParameters3D.new(); q.shape=CapsuleShape3D.new()
	q.shape.radius=.26; q.shape.height=1.68; q.transform=Transform3D(Basis.IDENTITY,at+Vector3(0,.89,0)); q.collision_mask=9; q.margin=.001
	return q
func supported(chapter,pos: Vector3) -> bool:
	var ray=PhysicsRayQueryParameters3D.create(pos+Vector3(0,.2,0),pos-Vector3(0,.45,0),9)
	var hit=chapter.game.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y>.65
func standing_probe(p) -> PhysicsShapeQueryParameters3D:
	var body=p.motion_guard.motion_query(p.position,null,true)
	body.collision_mask=11; body.exclude=[p.get_rid()]
	return body
func can_walk_away(chapter,body: PhysicsShapeQueryParameters3D,at: Vector3,stride: float=.32) -> bool:
	# An empty capsule alone can still be boxed in by chair legs.
	var space=chapter.game.get_world_3d().direct_space_state
	body.transform.origin=at+Vector3.UP*.88; body.motion=Vector3.ZERO
	if not space.intersect_shape(body,1).is_empty(): return false
	for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		body.motion=direction*stride
		var sweep=space.cast_motion(body)
		if sweep.size()==2 and sweep[0]>=.999 and supported(chapter,at+body.motion): return true
	return false
func clear_position(chapter,pos: Vector3) -> bool:
	if not contains(chapter,pos): return false
	return chapter.game.get_world_3d().direct_space_state.intersect_shape(query(pos),1).is_empty() and supported(chapter,pos)
func valid_motion(chapter,from: Vector3,to: Vector3) -> bool:
	if not clear_position(chapter,to): return false
	var q=query(from); q.motion=to-from
	var cast=chapter.game.get_world_3d().direct_space_state.cast_motion(q)
	return cast.size()==2 and cast[0]>.995
func restore_position(chapter,pos: Vector3,fallback: Vector3) -> Vector3:
	var transfer=load("res://scripts/campaign/safe07_transfer.gd") if chapter.map_kind=="intake" else null
	var called=transfer!=null and chapter.public.has("safe07_dispatch")
	if transfer!=null:
		pos=chapter.map.to_global(transfer.restore_point(chapter.map.to_local(pos),called))
	elif chapter.map_kind=="home" and chapter.map.has_node("Buildings/ArcMotors"):
		pos=chapter.ORIGIN+preload("res://scripts/campaign/arc_corner.gd").restore_visitor(pos-chapter.ORIGIN)
	if clear_position(chapter,pos): return pos
	# Nearby supported positions preserve a valid saved floor without leaving
	# players embedded in new furniture or suspended over the removed terrace.
	if contains(chapter,pos):
		for radius in [.5,1.0,1.5]:
			for angle in range(8):
				var next=pos+Vector3(cos(angle*PI/4),0,sin(angle*PI/4))*radius
				# A clear point through the glass may belong to staff, not the guest.
				if transfer!=null:
					var local=chapter.map.to_local(next)
					if transfer.restore_point(local,called)!=local: continue
				if chapter.map_kind=="home":
					# The sweep can leave furniture already overlapping the save.
					# A thin closed leaf can overlap the starting capsule too;
					# keep the centre on its original side in that case.
					if valid_motion(chapter,pos,next) and chapter.game.clear_line(pos+Vector3.UP,next+Vector3.UP,9): return next
				elif clear_position(chapter,next): return next
		# The 2013 interior replaced some formerly empty bays with a lift
		# shaft, beds and cabinets. Keep old saves on the same storey rather
		# than returning a stranded visitor all the way to the housing estate.
		if chapter.map.has_meta("clinic_navigation"):
			var wing=chapter.map.get_node("Buildings/B01")
			var point=wing.to_local(pos)
			if absf(point.x)<12. and absf(point.z)<10. and point.y>-.35 and point.y<7.6:
				var best=INF
				var landing=Vector3.INF
				for threshold in preload("res://assets/clinic_2013/survey.tres").get_meta("thresholds"):
					if absf(threshold.y-point.y)>1.6: continue
					var distance=threshold.distance_squared_to(point)
					var at=wing.to_global(threshold)
					if distance<best and clear_position(chapter,at):
						best=distance; landing=at
				if landing.is_finite(): return landing
	return fallback
func inside_home(chapter,pos: Vector3) -> bool:
	if Layout.active(chapter): return Layout.contains_home(chapter,pos)
	var at=pos-chapter.ORIGIN
	return absf(at.y)<.45 and at.x> -7.8 and at.x<7.8 and at.z> -7.8 and at.z<5.9
