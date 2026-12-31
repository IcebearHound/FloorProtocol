extends RefCounted
## Mark the back of each hand in a view copy's unused skin dye channel.
## Original colour, normals, weights and UVs stay on the resident. The cast
## tailor measures in millimetres; UV2.y is negative only on its fitted palm.

# The three service rigs use the same open collar and short sleeve.
# The portrait cheek averages below are relative to each wardrobe swatch
# in linear space. Never alter a shared material or a player's view copy.
static func fit_worker(body: MeshInstance3D):
	if not is_instance_valid(body) or not body.mesh is ArrayMesh: return
	var mesh=body.mesh as ArrayMesh
	var cut: Vector4
	match mesh.resource_path:
		"res://assets/cast_detail/07.res": cut=Vector4(1.01,1.076,1.27,0.)
		"res://assets/cast_detail/08.res": cut=Vector4(.968,1.005,1.19,0.)
		"res://assets/cast_detail/09.res": cut=Vector4(.974,1.026,1.28,0.)
		_: return
	# tailor.sew appends the neck band and two lapels after hand.attach's
	# second palm and six seam vertices. qa_cast_detail checks the real UV run.
	cut.w=mesh.surface_get_array_len(0)-(73*9+2*47*16)-(761+6)
	body.set_instance_shader_parameter(&"counter_cut",cut)

static func mark(mesh: Mesh,surface: int,arrays: Array,rolled: bool=false):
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
		if uv[i].y>=0.:
			# Only the isolated arm copy can be rolled. Its jacket already
			# covers the upper arm. Reuse the tailor's signed cuff distance
			# (dev/cast/hand.py) so the exposed skin matches this hand, even
			# under a dyed shirt. Never recolour the sewn wrist or fingers.
			if rolled and colors[i].b>.5:
				colors[i].g=.75
				colors[i].r=0.
			continue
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
