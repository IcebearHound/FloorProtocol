extends RefCounted
## Measure the real louvres, including the knob, on their original pivot.
## The telephone's envelope also covers a 28 cm base and a 40 cm handset.
const PHONE=Vector3(1.383,1.354,1.519)
const SHELL=AABB(Vector3(-.226,0,-.153),Vector3(.452,.24,.306))

static func interval_gap(a: AABB,b: AABB) -> float:
	return maxf(maxf(a.position.x-b.end.x,b.position.x-a.end.x),maxf(a.position.z-b.end.z,b.position.z-a.end.z))

static func sweep_clearance(hinge: Transform3D,door: AABB,fixture: Transform3D,box: AABB,angle: float) -> float:
	var gap=INF
	# Test both boxes' horizontal separating axes. One quarter degree is
	# under 4 mm at the outer edge; require more than that at every sample.
	var samples=ceili(rad_to_deg(angle)*4.)
	for index in samples+1:
		var pose=hinge*Transform3D(Basis(Vector3.UP,angle*index/samples),Vector3.ZERO)
		var relative=fixture.affine_inverse()*pose
		gap=minf(gap,maxf(interval_gap(box,relative*door),interval_gap(door,relative.affine_inverse()*box)))
	return gap

static func inspect(qa,rig,pivot,leaf):
	var home=qa.c.map.get_node("Buildings/HouseA")
	var table=qa.c.map.get_node("Buildings/A02/Table_41")
	var hinge=rig.global_transform*Transform3D(Basis.IDENTITY,pivot.position)
	var angle=pivot.rotation.y
	var louvers=pivot.get_node("Louvres")
	var door=louvers.transform*louvers.get_aabb()
	var phone=home.global_transform*Transform3D(Basis(Vector3.UP,PI*.5+.08),PHONE)
	var phone_gap=sweep_clearance(hinge,door,phone,SHELL,angle)
	var bounds=home.global_transform.affine_inverse()*table.global_transform*table.get_aabb()
	var table_gap=sweep_clearance(hinge,door,home.global_transform,bounds,angle)
	print("SERVICE_TABLE ",table.name," bounds=",bounds)
	print("SERVICE_CLEAR hinge=",home.to_local(hinge.origin)," degrees=",rad_to_deg(angle)," door=",door," phone_gap_m=",phone_gap," table_gap_m=",table_gap)
	qa.check(rig.reached_opening(1.) and not rig.needs_advance(1.),"service door settles at its intended stop")
	qa.check(phone_gap>.005 and table_gap>.005,"opening clears the side table and handset envelope")
	var slab=leaf.transform*AABB(-leaf.shape.size*.5,leaf.shape.size)
	qa.check(absf(door.position.y-slab.position.y)<.0005 and absf(door.end.y-slab.end.y)<.0005 and absf(door.end.y-rig.size.y)<.0005,"solid matches both louvre edges without raising the door head")
	# Sweep the added arc against the actual wall, furniture and players.
	# Leave the original 8 cm hinge seat in the jamb out of this check.
	var probe=PhysicsShapeQueryParameters3D.new()
	probe.exclude=[leaf.get_parent().get_rid()]
	probe.collision_mask=11
	var shape=BoxShape3D.new()
	shape.size=leaf.shape.size-Vector3(.08,0,0)
	var floor_body=qa.c.map.get_node("Buildings/A02/Floor_01/AssetCollision")
	var space=pivot.get_world_3d().direct_space_state
	# Reconstruct the full-height original slab at its original 95.4° stop
	# for a direct comparison. The new sweep never excludes the floor.
	var old=BoxShape3D.new()
	old.size=Vector3(shape.size.x,rig.size.y,shape.size.z)
	probe.shape=old
	var center=Vector3(leaf.position.x-.04,rig.size.y*.5,leaf.position.z)
	probe.transform=hinge*Transform3D(Basis(Vector3.UP,.53*PI),Vector3.ZERO)*Transform3D(leaf.basis,center)
	var original_hit=space.intersect_shape(probe).any(func(hit):return hit.collider==floor_body)
	var old_bottom=(probe.transform*AABB(-old.size*.5,old.size)).position.y
	var floor_top=-INF
	for part in floor_body.get_children():
		if part is CollisionShape3D and not part.disabled:
			for point in qa.c.five_day.physical_leaf_points(part.shape):
				floor_top=maxf(floor_top,part.to_global(point).y)
	var new_bottom=(hinge*slab).position.y
	print("SERVICE_FLOOR old_95deg_hit=",original_hit," top=",floor_top," old_gap_m=",old_bottom-floor_top," corrected_gap_m=",new_bottom-floor_top)
	qa.check(is_finite(floor_top) and new_bottom-floor_top>.003,"service door sill clears the actual floor by at least 3 mm")
	probe.shape=shape
	var blocked=[]
	for step in 61:
		var yaw=lerpf(.53*PI,angle,step/60.)
		var frame=hinge*Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
		probe.transform=frame*leaf.transform.translated(Vector3(-.04,0,0))
		for hit in space.intersect_shape(probe):
			var path=hit.collider.get_path()
			if path not in blocked: blocked.append(path)
	qa.check(blocked.is_empty(),"service door sweep has no new physical obstructions: "+str(blocked))
