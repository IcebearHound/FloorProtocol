extends RefCounted
static func pole_base(mesh: MeshInstance3D) -> Vector3:
	var vertices=mesh.mesh.get_faces(); var low=INF
	for v in vertices: low=minf(low,(mesh.global_transform*v).y)
	var center=Vector3.ZERO; var count=0
	for v in vertices:
		var at=mesh.global_transform*v
		if at.y<low+.25: center+=at; count+=1
	return center/maxi(1,count)
static func apply(map: Node3D):
	if map.has_meta("streetlights_aligned"): return
	var meshes=[]; var lamps=[]
	for n in map.get_node("StreetLights").get_children():
		if n is MeshInstance3D: meshes.append(n)
		elif n is OmniLight3D: lamps.append(n)
	var count=0
	# Source layout emits opposite-side pairs on four orthogonal roads.
	for i in range(0,meshes.size()-1,2):
		var bases=[pole_base(meshes[i]),pole_base(meshes[i+1])]
		var across=bases[1]-bases[0]; across.y=0
		across=Vector3(signf(across.x),0,0) if absf(across.x)>absf(across.z) else Vector3(0,0,signf(across.z))
		for side in 2:
			var mesh=meshes[i+side]; var base: Vector3=bases[side]
			var inward=across*(1 if side==0 else -1)
			var arm=mesh.global_basis.x; arm.y=0; arm=arm.normalized()
			var turn=Basis(Vector3.UP,arm.signed_angle_to(inward,Vector3.UP))
			var pose=mesh.global_transform; pose.origin=base+turn*(pose.origin-base); pose.basis=turn*pose.basis
			mesh.global_transform=pose
			mesh.set_meta("road_inward",inward)
			# Move the bulb with the arm; retain the authored intensity/range.
			var lamp: OmniLight3D; var best=4.0
			for candidate in lamps:
				var d=Vector2(candidate.global_position.x-base.x,candidate.global_position.z-base.z).length()
				if d<best: best=d; lamp=candidate
			if lamp:
				var at=lamp.global_position; var bounds=mesh.global_transform*mesh.mesh.get_aabb()
				var reach=maxf(bounds.size.x,bounds.size.z)*.8
				lamp.global_position=Vector3(base.x,at.y,base.z)+inward*reach
			count+=1
	map.set_meta("streetlights_aligned",count)
