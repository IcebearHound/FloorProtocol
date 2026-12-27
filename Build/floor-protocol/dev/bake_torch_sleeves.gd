extends "res://dev/qa_equipment_binding.gd"
## Regenerate only the sleeve joins and retained indices of the original four
## low-poly work uniforms. Use --script res://dev/bake_torch_sleeves.gd.
## Set FLOOR_PROTOCOL_QA_DIR to write a trial bake outside the project.
const Grip=preload("res://scripts/torch_palm.gd")
const ROLES=["receptionist","security","technician","employee"]
const TAILOR=preload("res://shaders/cast_detail.gdshader")
var workwear=ArrayMesh.new()

func run():
	root.unfocusable=true
	root.position=Vector2i(-10000,-10000)
	root.size=Vector2i(420,280)
	for role in ROLES:
		var actor=PlayerStub.new();root.add_child(actor)
		var staff=preload("res://scripts/staff_avatar.gd").new()
		actor.add_child(staff);actor.avatar=staff
		staff.build(false,3,"characters/"+role)
		staff.set_process(false);staff.animation.pause()
		var e=preload("res://scripts/actor_equipment.gd").new()
		staff.skeleton.add_child(e);e.build(actor,staff.skeleton)
		var body=staff.model.find_children("*","MeshInstance3D",true,false)[0]
		if not build_sleeve(e,body,role):
			push_error("Missing or changed sleeve "+role); quit(1); return
		actor.free();await process_frame
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): folder="res://assets/fieldwork"
	var path=folder.path_join("torch_sleeves.res")
	quit(ResourceSaver.save(workwear,path,ResourceSaver.FLAG_COMPRESS))

func build_sleeve(e,body,role):
	var b=body.skin
	var hand=e.chains.right.hand
	var bind=-1; var slots=[]
	for i in b.get_bind_count():
		var bone=b.get_bind_bone(i)
		if bone<0: bone=e.rig.find_bone(b.get_bind_name(i))
		if bone==hand:bind=i
		if e.belongs_to(bone,hand):slots.append(i)
	if bind<0 or body.mesh.get_surface_count()!=1:return false
	var wrist=body.global_transform*e.rig.get_bone_global_pose(hand)
	var axes=wrist.basis.orthonormalized()*e.palms.right.frame
	var frame=Transform3D(axes,wrist.origin).affine_inverse()*wrist*b.get_bind_pose(bind)
	var src=body.mesh.surface_get_arrays(0)
	var points=src[Mesh.ARRAY_VERTEX]; var indices=src[Mesh.ARRAY_INDEX]
	var uv=src[Mesh.ARRAY_TEX_UV]; var bones=src[Mesh.ARRAY_BONES]; var weights=src[Mesh.ARRAY_WEIGHTS]
	var stride=int(bones.size()/points.size())
	var mask=PackedByteArray()
	for i in points.size():
		var total=0.
		for j in stride:
			var k=i*stride+j
			if bones[k] in slots:total+=weights[k]
		mask.append(int(total>.045))
	# The atlas splits vertices at UV seams. Locate the common cut edge by
	# position and keep the exact index and bone weights of the sleeve side.
	var groups=[{},{}]; var retained=PackedInt32Array(); var samples=[]
	var mat=body.get_active_material(0)
	var atlas=mat.albedo_texture.get_image()
	if atlas.is_compressed() and atlas.decompress()!=OK:return false
	for i in range(0,indices.size(),3):
		var a=indices[i]; var c=indices[i+1]; var d=indices[i+2]
		var remove=mask[a]&mask[c]&mask[d]
		for k in [a,c,d]:
			groups[remove][points[k].snapped(Vector3.ONE*.00001)]=k
			if not remove:retained.append(k)
		if remove:
			var center=(uv[a]+uv[c]+uv[d])/3.
			samples.append(atlas.get_pixelv(Vector2i(center.posmod(1.)*Vector2(atlas.get_size())))*mat.albedo_color)
	var cuff=[]
	for key in groups[0]:
		if groups[1].has(key):cuff.append(groups[0][key])
	if cuff.size()!=6 or samples.is_empty():return false
	cuff.sort_custom(func(a,b):return angle(frame*points[a])<angle(frame*points[b]))
	samples.sort_custom(func(a,b):return a.get_luminance()<b.get_luminance())
	var tint=samples[int(samples.size()*.6)]
	var female=role=="receptionist"
	var ref=load("res://assets/cast_detail/"+("23_Female_Doctor" if female else "Male_34")+".res")
	var atlas_data=ref.surface_get_arrays(0)
	preload("res://scripts/campaign/palm_relief.gd").mark(ref,0,atlas_data)
	var tc=atlas_data[Mesh.ARRAY_TEX_UV2]
	var col=atlas_data[Mesh.ARRAY_COLOR]
	var span=Grip.right_palm(atlas_data)
	var shape=Grip.profile(tc,span)
	if shape.is_empty(): return false
	var begin=span.x
	var verts=shape[Mesh.ARRAY_VERTEX]; var count=verts.size()
	var normals=shape[Mesh.ARRAY_NORMAL]
	var target=shape[Mesh.ARRAY_TEX_UV]; var tri=shape[Mesh.ARRAY_INDEX]
	var sk=PackedInt32Array(); var wt=PackedFloat32Array()
	var digits=atlas_data[Mesh.ARRAY_TEX_UV].slice(begin,begin+count)
	var lines=tc.slice(begin,begin+count)
	var colors=col.slice(begin,begin+count)
	var inner=[]; var root_y=0.
	for i in cuff:root_y=maxf(root_y,(frame*points[i]).y+.007)
	var inv=frame.affine_inverse()
	for i in count:
		if lines[i].y> -5.:inner.append(i)
		var v=verts[i]
		v.y+=maxf(0.,root_y+.005)*(1.-smoothstep(0.,55.,-lines[i].y))
		verts[i]=inv*v
		normals[i]=(inv.basis*normals[i]).normalized()
		if role=="technician":colors[i].a=0.
		colors[i].g*=.24+.76*target[i].x
		sk.append_array(PackedInt32Array([bind,0,0,0]))
		wt.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	if inner.size()!=20:return false
	inner.sort_custom(func(a,b):return angle(frame*verts[a])<angle(frame*verts[b]))
	for i in cuff:
		verts.append(points[i]);normals.append(src[Mesh.ARRAY_NORMAL][i])
		digits.append(Vector2.ZERO);lines.append(Vector2(0,-1.));colors.append(Color(0,.47,.25,0))
		for j in 4:
			sk.append(bones[i*stride+j]);wt.append(weights[i*stride+j])
		for j in range(4,stride):
			if weights[i*stride+j]>.001:return false
	# Stitch the six-point cuff to the twenty-point wrist loop in angular
	# order. Each advance consumes one edge of exactly one loop.
	var i=0; var j=0
	while i<6 or j<inner.size():
		var outer=count+i%6; var palm=inner[j%inner.size()]
		if (i+1)*inner.size()<=(j+1)*6:
			i+=1;tri.append_array(PackedInt32Array([outer,count+i%6,palm]))
		else:
			j+=1;tri.append_array(PackedInt32Array([outer,inner[j%inner.size()],palm]))
	shape[Mesh.ARRAY_VERTEX]=verts;shape[Mesh.ARRAY_NORMAL]=normals;shape[Mesh.ARRAY_INDEX]=tri
	shape[Mesh.ARRAY_BONES]=sk;shape[Mesh.ARRAY_WEIGHTS]=wt
	shape[Mesh.ARRAY_TEX_UV]=digits;shape[Mesh.ARRAY_TEX_UV2]=lines;shape[Mesh.ARRAY_COLOR]=colors
	var skin=ShaderMaterial.new();skin.shader=TAILOR;skin.set_shader_parameter("skin_tone",tint)
	shape[Mesh.ARRAY_TANGENT]=null
	var slot=workwear.get_surface_count()
	workwear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shape)
	if slot==workwear.get_surface_count():return false
	workwear.surface_set_name(slot,role)
	workwear.surface_set_material(slot,skin)
	workwear.set_meta(role,retained)
	print(role," ",points.size()," cutoff ",retained.size()," tone ",tint)
	return true

func angle(v:Vector3) -> float:
	return atan2(v.z,v.x)
