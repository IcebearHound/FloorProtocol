extends RefCounted
## 07's night watchman wears a door viewer backwards, threaded through a hood.
## The character still owns its original skeleton, timings, hitbox and eye line.
const KEY="cast/watcher/The Watcher of the Hollow Eye/The Watcher of the Hollow Eye"
const SOCKET=Vector3(0,.233,.222)
const ATLAS="res://assets/night_round/watch_glass.png"
const PARTS=["cabeza.011","cuerpo.011","brazos.011","piernas.011"]
static var uniform_mesh: ArrayMesh
static var glass_mesh: ArrayMesh

static func fit(actor):
	var rig: Skeleton3D=actor.skeleton
	var head=rig.find_bone("mixamorig_Head")
	if head<0: return
	# The vendor's left-hand prop blocks the stare prompt; the actual
	# gameplay weapon is the right-hand knife mounted by HeldWeapon.
	for body in actor.model.find_children("*","MeshInstance3D",true,false):
		if body.name=="Cylinder" and body.get_parent() is BoneAttachment3D:
			body.hide()
		elif body.name=="Cube_008" and body.skin:
			if not uniform_mesh: uniform_mesh=tailor(body.mesh)
			body.mesh=uniform_mesh
			for i in PARTS.size(): body.set_surface_override_material(i,null)
	if not glass_mesh: glass_mesh=turn_brass()
	var strap=BoneAttachment3D.new()
	strap.name="ViewerMount"
	rig.add_child(strap)
	strap.bone_idx=head
	var viewer=MeshInstance3D.new()
	viewer.name="ReverseGlass"
	viewer.mesh=glass_mesh
	strap.add_child(viewer)
	# Target dimensions are metres in actor space, not FBX bone units.
	var unit=(actor.global_transform.affine_inverse()*rig.global_transform).basis.x.length()
	viewer.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE/unit),SOCKET/unit)

static func finish(file: String) -> ShaderMaterial:
	var material=ShaderMaterial.new()
	material.shader=load("res://shaders/"+file+".gdshader")
	material.set_shader_parameter("swatches",load(ATLAS))
	return material

static func tailor(original: Mesh) -> ArrayMesh:
	var coat=ArrayMesh.new()
	for i in original.get_surface_count():
		var surface=original.surface_get_material(i)
		var part=PARTS.find(surface.resource_name)
		assert(part>=0)
		var data=original.surface_get_arrays(i)
		var coords=PackedVector2Array()
		var depth=PackedColorArray()
		# Bind-pose panel measurements. These are rest coordinates, NOT
		# rigid UVs projected in world space or sampled each frame.
		var points=data[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var v=points[j]
			if part==0:
				# Fold the tips of the sack inward, unevenly, like tied cloth.
				var tuck=smoothstep(48.,59.,absf(v.x))*smoothstep(68.,128.,v.y)
				v.x*=1.-tuck*.48
				v.y-=tuck*(39. if v.x>0 else 54.)
				v.z-=tuck*29.
				points[j]=v
			coords.push_back(Vector2(v.x,v.y)*.002955+Vector2(0,.102))
			depth.push_back(Color(clampf(.5+v.z*.004,0.,1.),0.,0.))
		if part==0: data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_TEX_UV2]=coords
		data[Mesh.ARRAY_COLOR]=depth
		var flags=original.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		coat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
		var cloth=finish("watch_coat")
		cloth.set_shader_parameter("piece",part)
		coat.surface_set_material(i,cloth)
	# Keep the generated per-bone bounds. The raw FBX AABB is below the
	# feet after binding; using it as a culling override loses close-ups.
	return coat

# Each section runs from the back edge of a bezel toward the optical axis.
# The red channel distinguishes brass, slotted screws, and the convex lens.
static func lathe(st: SurfaceTool,section: PackedVector2Array,center: Vector3,sides: int,style: Color,angle: float=0.):
	var diameter=section[0].x*2.
	for i in section.size()-1:
		var delta=(section[i+1]-section[i]).normalized()
		for k in sides:
			for index in [0,1,2,2,1,3]:
				var v=section[i+(index&1)]
				var t=TAU*float(k+(index>>1))/sides
				var xy=Vector2.from_angle(t)
				var dir=Vector3(xy.x,xy.y,0.)
				var bevel=dir*delta.y-Vector3.BACK*delta.x
				st.set_normal((dir*v.x/.155+Vector3.BACK).normalized() if style.r>.95 else bevel)
				st.set_color(style)
				var uv=xy.rotated(angle)*v.x/diameter
				st.set_uv(Vector2(.5+uv.x,.5-uv.y))
				var pos=center+dir*v.x+Vector3.BACK*v.y
				if style.r>.15 and style.r<.32:
					pos+=dir*(.004*cos(14*t)+.003*sin(17*t))
					pos.z+=.003*cos(11*t)+.003*sin(5*t)
				st.add_vertex(pos)

static func turn_brass() -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis=Vector3.ZERO
	lathe(st,[Vector2(.158,-.136),Vector2(.162,-.059),Vector2(.159,-.026),Vector2(.153,-.016),Vector2(.144,-.015)],axis,80,Color(.28,.03,.01))
	lathe(st,[Vector2(.144,-.113),Vector2(.153,-.021),Vector2(.151,-.015),Vector2(.149,-.009),Vector2(.153,-.006),Vector2(.153,.002),Vector2(.139,.009),Vector2(.067,.021)],axis,56,Color(0,.26,.31))
	lathe(st,[Vector2(.143,-.002),Vector2(.137,.012),Vector2(.131,.015),Vector2(.127,.011),Vector2(.101,.024)],axis,56,Color(0,.51,.84))
	lathe(st,[Vector2(.105,.018),Vector2(.101,.045),Vector2(.095,.048),Vector2(.091,.046),Vector2(.084,.046),Vector2(.082,.043)],axis,56,Color(0,.81,1.))
	lathe(st,[Vector2(.085,.045),Vector2(.074,.034),Vector2(.071,.027)],axis,56,Color(0,.17,.1))
	for i in 6:
		var t=TAU*i/6.+.18
		var center=Vector3(.118*cos(t),.118*sin(t),.014)
		lathe(st,[Vector2(.009,0.),Vector2(.008,.007),Vector2(.006,.009),Vector2(.0001,.009)],center,12,Color(.6,.75,.49),t*3.9)
	var glass=PackedVector2Array()
	for i in 9:
		var r=.075*(1.-float(i)/8.)
		glass.push_back(Vector2(r,.044-.017*pow(r/.075,2)))
	lathe(st,glass,axis,56,Color(1,0,0))
	st.index()
	var result=st.commit()
	result.surface_set_material(0,finish("watch_glass"))
	return result
