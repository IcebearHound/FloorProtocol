extends RefCounted
## Mark the back of each hand in a view copy's unused skin dye channel.
## Original colour, normals, weights and UVs stay on the resident. The cast
## tailor measures in millimetres; UV2.y is negative only on its fitted palm.

static func mark(mesh: Mesh,surface: int,arrays: Array):
	if surface!=0 or not mesh is ArrayMesh or mesh.surface_get_name(surface)!="garment": return
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var xyz: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR].duplicate()
	# In the exported skin (before the bind transform), local Y spans the shoulders.
	# Distal knuckles already carry a nail-side mask. Fit one rest-space
	# direction per palm rather than following the camera or current pose.
	var center=mesh.get_aabb().get_center().y
	var outward=[Vector3.ZERO,Vector3.ZERO]
	var palm:=PackedInt32Array()
	for i in uv.size():
		if uv[i].y>=0.: continue
		palm.append(i)
		if colors[i].a>.85 and uv[i].y< -144.:
			outward[int(xyz[i].y>center)]+=normals[i]
	for side in 2:
		outward[side]=outward[side].normalized()
	for i in palm:
		var d: Vector3=outward[int(xyz[i].y>center)]
		if not d.is_zero_approx():
			colors[i].r=.1+.9*smoothstep(-.38,.68,normals[i].dot(d))
	arrays[Mesh.ARRAY_COLOR]=colors

# Resolve the back of a particular hand in its bind space. Some skin imports
# have an opposite wrist roll: a bone axis or a thumb name is not sufficient.
static func nail_axis(source: MeshInstance3D,rig: Skeleton3D,hand: int) -> Vector3:
	if not source.mesh is ArrayMesh or source.mesh.surface_get_name(0)!="garment": return Vector3.ZERO
	var arm: Skin=source.skin
	for bind in arm.get_bind_count():
		var bone=arm.get_bind_bone(bind)
		if bone<0: bone=rig.find_bone(arm.get_bind_name(bind))
		if bone!=hand: continue
		var data=source.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var xyz: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray=data[Mesh.ARRAY_COLOR]
		var local=arm.get_bind_pose(bind)
		var axis=Vector3.ZERO
		for i in uv.size():
			if colors[i].a<=.85 or uv[i].y>=-144.: continue
			if (local*xyz[i]).length()>.32: continue
			axis+=normals[i]
		return (local.basis*axis).normalized()
	return Vector3.ZERO
