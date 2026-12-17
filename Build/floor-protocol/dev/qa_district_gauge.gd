extends "res://dev/qa_hallway_hud.gd"
## The host owns the return. Only guide() draws the bearing: no through-wall
## text and no marker positioned in another room on the far side of town.
func drill():
	var b=c.boundary
	var gauge=b.warning
	var bounds=c.residential_space.bounds(c)
	var edge=c.ORIGIN+Vector3(bounds.end.x-5.,1.,0.)
	check(not gauge.visible,"no meter in the starting room")
	var previous=p.global_position
	p.global_position=edge
	await physics_frame; await process_frame
	b.tick()
	var target=b.nearest(p.position)
	var first=gauge.turn
	check(gauge.is_visible_in_tree() and absf(gauge.gap-5.)<.12 and gauge.metres==roundi(target.distance_to(p.position)),"road margin and distance to an actual safe landing")
	p.yaw+=PI*.5
	b.tick()
	check(absf(angle_difference(first,gauge.turn)-PI*.5)<.02 and not c.map.has_node("SafeReturnMarker"),"quarter turn updates heading, no floating marker")
	p.global_position=edge+Vector3.RIGHT*3.4
	await physics_frame; await process_frame
	b.tick()
	check(gauge.visible and gauge.gap<2.,"last two metres light the warning")
	await floor_test.shot("margin")
	p.global_position=edge+Vector3.RIGHT*5.2
	b.tick()
	check(b.margin(p.position)>0. and p.position==p.last_safe and p.velocity==Vector3.ZERO,"crossing still returns the host")
	p.global_position=previous
	b.tick()
	check(not gauge.visible,"step back inside dismisses the warning")
