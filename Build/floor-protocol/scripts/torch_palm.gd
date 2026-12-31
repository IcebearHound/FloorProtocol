extends RefCounted
## The cast uses two anatomical hand meshes, but some imported rigs have a
## single finger joint. Fit the closed hand once in wrist space. Keep the
## garment's indices, sleeve seam, UVs, bone weights and original Skin.
const GRIPS=preload("res://assets/fieldwork/torch_palm.res")
static var sleeves: ArrayMesh
var body: MeshInstance3D
var original: ArrayMesh
var closed: ArrayMesh
var active=false
var frame: Basis=GRIPS.get_meta("palm_in_torch")
var pad: Vector3=GRIPS.get_meta("pad")

func select(e,holding: bool):
	if not holding:
		if is_instance_valid(body) and body.mesh==closed: body.mesh=original
		active=false
		return
	if not is_instance_valid(e.actor) or not e.chains.has("right"): return
	body=e.actor.get("detailed_face")
	var slot=-1
	if not body and e.actor.appearance.begins_with("characters/"):
		if not sleeves: sleeves=load("res://assets/fieldwork/torch_sleeves.res")
		slot=sleeves.surface_find_by_name(e.actor.appearance.get_file())
		if slot>=0: body=e.actor.model.find_children("*","MeshInstance3D",true,false).front()
	if not is_instance_valid(body) or not body.skin: return
	if original!=body.mesh:
		original=body.mesh
		closed=join_cuff(slot) if slot>=0 else null
	active=true
	if closed: body.mesh=closed

# The four original role models only have a wedge for the hand. Keep the
# body up to its last forearm loop and join the grip on its existing binds.
func join_cuff(slot: int) -> ArrayMesh:
	var a=original.surface_get_arrays(0)
	a[Mesh.ARRAY_INDEX]=sleeves.get_meta(sleeves.surface_get_name(slot))
	var shell=ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},original.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	shell.surface_set_name(0,original.surface_get_name(0))
	shell.surface_set_material(0,original.surface_get_material(0))
	var result=ArrayMesh.new()
	result.set("_surfaces",[shell.get("_surfaces")[0],sleeves.get("_surfaces")[slot]])
	return result

# Called after forearm twist and finger resets. Each actor needs one fit,
# not a mesh readback or skin solve on every animation frame.
func seat(e):
	if closed: return
	closed=fit(e)
	if closed: body.mesh=closed
	else: active=false

# dev/cast/hand.py appends two equal runs (left, right). Confirm the
# rest-coordinate signature; costume names do not determine anatomy.
static func right_palm(a: Array) -> Vector2i:
	var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray=a[Mesh.ARRAY_COLOR]
	var first=-1; var last=-1
	for i in uv.size():
		if uv[i].y<0. and absf(colors[i].b-.25)<.01:
			if first<0: first=i
			last=i
	return Vector2i((first+last+1)>>1,last+1) if first>=0 else Vector2i(-1,-1)

func fit(e) -> ArrayMesh:
	if original.surface_get_name(0)!="garment": return null
	var a=original.surface_get_arrays(0)
	var uv=a[Mesh.ARRAY_TEX_UV2]
	var span=right_palm(a)
	if span.x<0: return null
	var shape=profile(uv,span)
	if shape.is_empty(): return null
	return fit_panel(e,body,a,span.x,shape,e.palms.right.frame)

# Both the torch and the BP grip are corrective poses of the original
# right-hand panel. The supplied axes and points are wrist-local.
static func fit_panel(e,source: MeshInstance3D,a: Array,start: int,shape: Array,axes_in_hand: Basis) -> ArrayMesh:
	var outfit: ArrayMesh=source.mesh
	var uv=a[Mesh.ARRAY_TEX_UV2]
	var colors=a[Mesh.ARRAY_COLOR]
	preload("res://scripts/campaign/palm_relief.gd").mark(outfit,0,a)
	var relief=a[Mesh.ARRAY_COLOR]
	# Work relative to the actor. A distant map origin must not feed into
	# the inverse skin calculation.
	var model=Transform3D(source.global_basis,Vector3.ZERO)
	var wrist=model*e.rig.get_bone_global_pose(e.chains.right.hand)
	var axes=wrist.basis.orthonormalized()*axes_in_hand
	var to_palm=Transform3D(axes,wrist.origin).affine_inverse()*model
	var binds: Array[Transform3D]=[]
	for i in source.skin.get_bind_count():
		var bone=source.skin.get_bind_bone(i)
		if bone<0: bone=e.rig.find_bone(source.skin.get_bind_name(i))
		if bone<0: return null
		binds.append(to_palm*e.rig.get_bone_global_pose(bone)*source.skin.get_bind_pose(i))
	var fitted=shape[Mesh.ARRAY_VERTEX]
	var points=a[Mesh.ARRAY_VERTEX]; var normals=a[Mesh.ARRAY_NORMAL]
	var bones=a[Mesh.ARRAY_BONES]; var weights=a[Mesh.ARRAY_WEIGHTS]
	var stride=int(bones.size()/points.size())
	for j in fitted.size():
		var i=start+j
		# The palm heel often includes forearm weights. Invert the blended
		# transform, not just the wrist bind, to keep it outside the casing.
		var x=Vector3.ZERO; var y=Vector3.ZERO; var z=Vector3.ZERO; var offset=Vector3.ZERO
		for k in stride:
			var index=i*stride+k
			var w: float=weights[index]
			if w<=0.: continue
			var part=binds[bones[index]]
			x+=part.basis.x*w; y+=part.basis.y*w; z+=part.basis.z*w; offset+=part.origin*w
		var to_bind=Transform3D(x,y,z,offset).affine_inverse()
		# Fade into each costume's own wrist, never move its cut edge.
		var weight=smoothstep(8.,48.,-uv[i].y)
		points[i]=points[i].lerp(to_bind*fitted[j],weight)
		normals[i]=normals[i].lerp((to_bind.basis*shape[Mesh.ARRAY_NORMAL][j]).normalized(),weight).normalized()
		colors[i].r=relief[i].r
		if shape[Mesh.ARRAY_TEX_UV]!=null:
			colors[i].g*=1.-.76*weight*(1.-shape[Mesh.ARRAY_TEX_UV][j].x)
	a[Mesh.ARRAY_VERTEX]=points; a[Mesh.ARRAY_NORMAL]=normals; a[Mesh.ARRAY_COLOR]=colors
	var garment=ArrayMesh.new()
	garment.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	garment.surface_set_name(0,"garment")
	garment.surface_set_material(0,outfit.surface_get_material(0))
	# Preserve the packed face, expression channels, hair and accessories.
	var surfaces=outfit.get("_surfaces")
	surfaces[0]=garment.get("_surfaces")[0]
	var result=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	for key in outfit.get_meta_list(): result.set_meta(key,outfit.get_meta(key))
	return result

static func profile(uv: PackedVector2Array,span: Vector2i) -> Array:
	for s in GRIPS.get_surface_count():
		var shape=GRIPS.surface_get_arrays(s)
		var signature=shape[Mesh.ARRAY_TEX_UV]
		# Every profile ends before the duplicated cuff seam. Those extra
		# vertices belong to the costume and must not move with the grip.
		if signature.size()>span.y-span.x: continue
		var match_count=0
		for i in signature.size():
			if absf(uv[span.x+i].y-signature[i].y)>.01: break
			match_count+=1
		if match_count==signature.size(): return shape
	return []
