extends RefCounted
## Offline only. Fit to the imported Skin bind space, not the FBX node axes.
const DIR="res://assets/cast_detail/"
const Motion=preload("res://scripts/actor_motion.gd")
const SOURCE="res://dev/cast/"
var fits: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"fits.json"))
var models={}
var rests={}
var heads={}
var folder=ProjectSettings.globalize_path("user://cast-bake-"+str(OS.get_process_id()))

func collect(id: String, node: MeshInstance3D, rest: Transform3D):
	var rig=node.get_node(node.skeleton) as Skeleton3D
	var joints=[]
	var joint_x=[]
	for i in node.skin.get_bind_count():
		var b=node.skin.get_bind_bone(i)
		if b<0: b=rig.find_bone(node.skin.get_bind_name(i))
		var point=(rig.global_transform*rig.get_bone_global_pose(b)).origin*1000.
		if Motion.tag(rig.get_bone_name(b))=="head":
			heads[id]=(rig.global_transform*rig.get_bone_global_pose(b)).affine_inverse()
		joint_x.append(point.x)
		var label=rig.get_bone_name(b)
		joints.append([Motion.tag(label),point.y,point.z,label])
	var src=node.mesh.surface_get_arrays(0)
	var vertices=[]
	var uv=[]
	for p in src[Mesh.ARRAY_VERTEX]:
		var pt=(rest*p)*1000.
		vertices.append([pt.x,pt.y,pt.z])
	for t in src[Mesh.ARRAY_TEX_UV]: uv.append([t.x,t.y])
	models[id]={"p":vertices,"uv":uv,"joints":joints,"joint_x":joint_x,"tri":Array(src[Mesh.ARRAY_INDEX]),
		"binds":Array(src[Mesh.ARRAY_BONES]),"w":Array(src[Mesh.ARRAY_WEIGHTS])}
	rests[id]=rest

func prepare() -> bool:
	if models.is_empty(): return true
	var python=OS.get_environment("FLOOR_CAST_PYTHON")
	if python=="":
		python=ProjectSettings.globalize_path("res://../tools/blender-4.5.9-windows-x64/4.5/python/bin/python.exe")
	if not FileAccess.file_exists(python):
		push_error("Set FLOOR_CAST_PYTHON to the Python bundled with Blender 4.5.9.")
		return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var file=FileAccess.open(folder.path_join("models.json"),FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(models))
	file.close()
	var messages=[]
	var exit=OS.execute(python,["-B",ProjectSettings.globalize_path(SOURCE+"build.py"),folder],messages,true)
	if exit!=0: push_error("Cast fitting failed: "+"\n".join(messages))
	return exit==0

func finish():
	if models.is_empty(): return
	for id in models: DirAccess.remove_absolute(folder.path_join(id+".bin"))
	DirAccess.remove_absolute(folder.path_join("models.json"))
	DirAccess.remove_absolute(folder)

func assemble(id: String) -> ArrayMesh:
	var input=FileAccess.open(folder.path_join(id+".bin"),FileAccess.READ)
	var inv=rests[id].affine_inverse()
	var params=fits[id]
	var mesh=ArrayMesh.new()
	var lips=input.get_buffer(12).to_vector3_array()[0]*.001
	mesh.set_meta("lip_socket",heads[id]*Transform3D(Basis.IDENTITY,lips))
	add_surface(mesh,input,inv,"garment",clothes(id,params))
	if params.has("frames"): spectacles(mesh,id,inv)
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/cast_skin.gdshader")
	var slot=int(params.tailor)
	var index=0 if slot<6 else 1 if slot<22 else 4+(slot-22)/20
	var plate=load(DIR+"plates_%d.res"%index)
	skin.set_shader_parameter("plate",plate)
	if params.has("lens"): skin.set_shader_parameter("iris_tint",Color(params.lens))
	skin.set_shader_parameter("skin_tone",Color(params.skin))
	var align=params.landmarks
	var dims=Vector2(plate.get_size())
	var pitch=align[2]/32.9
	var cheek=(Vector2(align[0],align[1])+Vector2(37.,34.)*pitch)/dims
	skin.set_shader_parameter("cheek",Vector4(cheek.x,cheek.y,pitch/dims.x,pitch/dims.y))
	skin.set_shader_parameter("root_tone",Color(params.hair))
	skin.set_shader_parameter("mm",inv.basis.x.length()*.001)
	add_surface(mesh,input,inv,"portrait",skin)
	if params.style=="hood":
		var cover=ShaderMaterial.new()
		cover.shader=preload("res://shaders/cast_knit.gdshader")
		add_surface(mesh,input,inv,"hood",cover)
	elif params.style!="bare":
		var hair=ShaderMaterial.new()
		hair.shader=preload("res://shaders/cast_hair.gdshader")
		hair.set_shader_parameter("hair_color",Color(params.hair))
		add_surface(mesh,input,inv,"hair",hair)
	assert(input.get_position()==input.get_length())
	input.close()
	return mesh

func clothes(id: String, params: Dictionary) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/cast_detail.gdshader")
	mat.set_shader_parameter("atlas",load("res://assets/library/cast/psx/textures/Character_"+id+".png"))
	mat.set_shader_parameter("fabric",Color(params.cloth))
	mat.set_shader_parameter("skin_tone",Color(params.skin))
	var cell=int(params.get("panel",params.tailor))
	mat.set_shader_parameter("trim",Color(params.trim))
	mat.set_shader_parameter("style",cell)
	mat.set_shader_parameter("drop",float(params.drop))
	mat.set_shader_parameter("sleeveless",params.cut=="tank")
	mat.set_shader_parameter("yoke_length",float(params.get("yoke",67.)))
	if params.has("exposed"):
		var band=params.exposed
		mat.set_shader_parameter("skin_bands",Vector4(band[0],band[1],band[2],band[3]))
		mat.set_shader_parameter("eye_height",params.shape[7])
	if cell>=0:
		var index=2 if cell<6 else 3 if cell<22 else 7
		var tile=cell if cell<6 else cell-6 if cell<22 else cell-22
		var columns=3 if cell<6 else 4
		var rows=2 if cell<6 else 4 if cell<22 else 5
		mat.set_shader_parameter("tailoring",load(DIR+"plates_%d.res"%index))
		mat.set_shader_parameter("panel",Vector4((tile%columns+.5)/columns,float(tile/columns)/rows,1./columns,1./rows))
	return mat

func add_surface(mesh: ArrayMesh, input: FileAccess, inv: Transform3D, label: String, mat: Material):
	# Matches Surface.write in geometry.py. Only transient data crosses this
	# boundary; the saved assets use Godot's ordinary indexed ArrayMesh format.
	var count=input.get_32()
	var index_count=input.get_32()
	var motion=input.get_32()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	var points=input.get_buffer(count*12).to_vector3_array()
	var normals=input.get_buffer(count*12).to_vector3_array()
	for i in count:
		points[i]=inv*(points[i]*.001)
		normals[i]=(inv.basis*normals[i]).normalized()
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=input.get_buffer(count*8).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2]=input.get_buffer(count*8).to_vector2_array()
	data[Mesh.ARRAY_COLOR]=input.get_buffer(count*16).to_color_array()
	data[Mesh.ARRAY_WEIGHTS]=input.get_buffer(count*32).to_float32_array()
	data[Mesh.ARRAY_BONES]=input.get_buffer(count*32).to_int32_array()
	data[Mesh.ARRAY_INDEX]=input.get_buffer(index_count*4).to_int32_array()
	var flags=Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	if motion:
		data[Mesh.ARRAY_CUSTOM0]=input.get_buffer(count*16).to_float32_array()
		flags|=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var slot=mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
	mesh.surface_set_name(slot,label)
	mesh.surface_set_material(slot,mat)

func spectacles(mesh: ArrayMesh,id: String,inv: Transform3D):
	var head=-1
	var joints=models[id].joints
	for i in joints.size():
		if joints[i][0]=="head": head=i
	assert(head>=0)
	var shape=fits[id].shape
	var center=Vector3(0,shape[7],joints[head][2]+8.)
	var size=Vector3(shape[0],shape[1],.945 if "Female" in id else .976)
	var frames=fits[id].frames
	var round_rim=frames=="wire"
	var depth=(2. if round_rim else 4.)+maxf(0.,shape[4])
	var wire=SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	wire.set_color(Color.BLACK)
	wire.set_bones(PackedInt32Array([head,0,0,0]))
	wire.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
	for side in [-1.,1.]:
		var rim=[]
		for i in 49:
			var t=i*TAU/48.
			var x=cos(t); var y=sin(t)
			if not round_rim:
				x=signf(x)*pow(absf(x),.60)
				y=signf(y)*pow(absf(y),.64)
			rim.append(Vector3(side*(34.+25.*x),-3.+(19. if round_rim else 16.)*y,104.+depth-5.*x))
		tube(wire,inv,center,size,rim,1.18 if round_rim else 2.35)
		if frames=="shades":
			var mid=Vector3(side*34.,-3.,104.+depth)
			for j in 48:
				for point in [mid,rim[j],rim[j+1]]:
					wire.set_normal(Vector3.BACK)
					wire.add_vertex(inv*((center+size*point)*.001))
		tube(wire,inv,center,size,[Vector3(side*59,0,99+depth),Vector3(side*70,0,98),Vector3(side*76,1,78),Vector3(side*80,5,14),Vector3(side*79,5,-2),Vector3(side*77,-21,-21)],1.6)
	var z=109.+depth
	tube(wire,inv,center,size,[Vector3(-10,2,z),Vector3(-6,6,z+1),Vector3(0,7,z+1),Vector3(6,6,z+1),Vector3(10,2,z)],1.35 if round_rim else 2.1)
	var metal=StandardMaterial3D.new()
	metal.albedo_color=Color({"black":"242220","amber":"60341b","shades":"192635"}.get(frames,"644838"))
	metal.metallic=.68; metal.roughness=.33; metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	wire.set_material(metal)
	wire.commit(mesh)
	mesh.surface_set_name(1,"spectacles")

func tube(wire: SurfaceTool,inv: Transform3D,center: Vector3,size: Vector3,path: Array,radius: float):
	var previous=[]
	for i in path.size():
		var tangent=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var axis=tangent.cross(Vector3.BACK if path.size()>5 else Vector3.UP).normalized()
		var ring=[]
		for j in 8:
			var normal=axis.rotated(tangent,j*TAU/8.)
			var p=center+size*(path[i]+normal*radius)
			ring.append([inv*(p*.001),(inv.basis*normal).normalized()])
		if i>0:
			for j in 8:
				var k=(j+1)%8
				for v in [previous[j],ring[j],ring[k],previous[j],ring[k],previous[k]]:
					wire.set_normal(v[1]); wire.add_vertex(v[0])
		previous=ring
