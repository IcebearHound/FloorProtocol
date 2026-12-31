extends RefCounted
## Corrective pose for the staff's two palm sculpts. Several uniforms share
## one finger bone, so curl the original panel once, as for the flashlight.
## The scene cartridge still follows the final Skin, not this fitting jig.
const PalmPanel=preload("res://scripts/torch_palm.gd")
const Grip=preload("res://scripts/equipment_grip.gd")
const Relax=preload("res://scripts/campaign/parcel_hold.gd")
const HEEL=Vector3(47,-26,98) # mm in cartridge space (+Z toward the label)
const HALF_BASE=Vector2(.055,.085)
var body: MeshInstance3D
var original: ArrayMesh
var fitted: ArrayMesh
var hand_in_module: Basis

func active() -> bool:
	return is_instance_valid(body) and fitted!=null and body.mesh==fitted

func release():
	if active(): body.mesh=original

# Set the shoulder back under load. With the idle clavicle still rolled
# forward, the eye looks down the open end of the upper sleeve. Do this
# before the reach solve, so it can still extend a short arm at the rack.
static func brace(e,amount: float):
	if amount<=0.: return
	var arm=e.chains.right.arm
	var clavicle=e.rig.get_bone_parent(arm)
	if clavicle<0 or not "shoulder" in e.rig.get_bone_name(clavicle).to_lower(): return
	var at=e.world_pose(arm).origin
	var pivot=e.world_pose(clavicle).origin
	var chest=e.actor.global_basis.orthonormalized()
	var lift=clampf(1.535-(.36 if e.player.crouching else 0.)-e.actor.to_local(at).y,0.,.045)
	var pull=chest*Vector3(0,lift,-.043)
	var before=at-pivot
	var angle=before.angle_to(before+pull)
	if angle>.001:
		e.swing(clavicle,arm,pivot+before.slerp(before+pull,amount*minf(1.,.45/angle)))

func pose(e,module: Basis) -> bool:
	var source=e.actor.get("detailed_face")
	if not is_instance_valid(source) or not source.mesh is ArrayMesh or not source.skin: return false
	var hand=e.chains.right.hand
	var data: Array
	var shape: Array
	var start=-1
	if source!=body or (source.mesh!=original and source.mesh!=fitted):
		if source.mesh.surface_get_name(0)!="garment": return false
		body=source; original=source.mesh; fitted=null
		data=original.surface_get_arrays(0)
		var span=PalmPanel.right_palm(data)
		if span.x<0: return false
		start=span.x
		for slot in source.skin.get_bind_count():
			var bone=source.skin.get_bind_bone(slot)
			if bone<0: bone=e.rig.find_bone(source.skin.get_bind_name(slot))
			if bone==hand:
				shape=fold(data,span,source.skin.get_bind_pose(slot).basis)
				break
		if shape.is_empty(): return false
	elif not fitted: return false
	Grip.align_wrist(e,e.chains.right,module*hand_in_module)
	Relax.relax(e,"right")
	if not fitted:
		fitted=PalmPanel.fit_panel(e,body,data,start,shape,hand_in_module.transposed())
		if not fitted: return false
	if body.mesh!=fitted: body.mesh=fitted
	return true

# UV2 is the tailor's flat pattern (dev/cast/hand.py). Recover both gradients
# in bind space; neither the thumb bone nor its local X is common to all rigs.
func fold(data: Array,span: Vector2i,bind: Basis) -> Array:
	var uv: PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var base=vertices[span.x]
	var xx=Vector3.ZERO; var xy=Vector3.ZERO; var xz=Vector3.ZERO
	var across=Vector3.ZERO; var along=Vector3.ZERO
	var seam=Vector3.ZERO; var count=0; var longest=0.
	var end=span.x
	# The duplicated sleeve edge has a (0,-1) tag, not a finger coordinate.
	while end<span.y and uv[end]!=Vector2(0,-1):
		var d=vertices[end]-base
		xx+=d*d.x; xy+=d*d.y; xz+=d*d.z
		across+=d*(uv[end].x-uv[span.x].x)
		along+=d*(uv[span.x].y-uv[end].y)
		if uv[end].y> -5.: seam+=vertices[end]; count+=1
		longest=maxf(longest,-1.-uv[end].y)
		end+=1
	if count==0 or longest<200.: return []
	var inv=Basis(xx,xy,xz).inverse()
	across=inv*across; along=inv*along
	var up=across.cross(along).normalized()
	var axes=Basis(across.normalized(),along.normalized(),up).orthonormalized()
	# Share the diagonal between the wrist and the fan of the metacarpals.
	var diagonal=Basis(Vector3.UP,.79)*Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	hand_in_module=diagonal*(bind*axes).orthonormalized().transposed()
	var points=PackedVector3Array()
	for i in range(span.x,end):
		var depth=up.dot(vertices[i]-seam/count)*across.length()
		var at=fold_point(uv[i].x,-1.-uv[i].y,depth,longest<217.)
		points.append((at-HEEL)*.001)
	# Rebuild just the folded panel's normals with Godot's clockwise winding.
	var normals=PackedVector3Array(); normals.resize(points.size())
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var a=indices[i]-span.x; var b=indices[i+1]-span.x; var c=indices[i+2]-span.x
		if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=points.size(): continue
		var n=(points[c]-points[a]).cross(points[b]-points[a]).normalized()
		normals[a]+=n; normals[b]+=n; normals[c]+=n
	for i in normals.size(): normals[i]=normals[i].normalized()
	var shape=[]; shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=points; shape[Mesh.ARRAY_NORMAL]=normals
	return shape

# Work in millimetres. The palm crosses the underside diagonally, then
# turns up beside the 59 mm slide. Keep the four pads at different heights.
static func fold_point(w: float,v: float,h: float,short_hand: bool) -> Vector3:
	if short_hand: v*=1.035
	var reach=.90*v
	var x=HEEL.x-.875*reach+(.49-.36*smoothstep(85.,165.,v))*w
	var z=HEEL.z-.484*minf(reach,142.)-w*(.875+.25*smoothstep(70.,155.,v))
	var y=minf(-1.,HEEL.y+.8*h+12.*smoothstep(78.,122.,v)-17.*smoothstep(148.,203.,v))
	if x< -44.:
		var arc=(-x-44.)/20.
		var turn=minf(arc,PI*.5)
		var center=2.+10.*smoothstep(10.,28.,-w)+17.*smoothstep(157.,212.,v)
		center+=5.*(1.-smoothstep(4.,23.,w))*smoothstep(166.,198.,v)
		if short_hand: center+=4.*smoothstep(143.,179.,v)
		var radius=lerpf(8.-y,24.-.81*(h-center),smoothstep(0.,1.15,turn))
		y=8.-radius*cos(turn)+(arc-turn)*20.
		x=minf(-44.-radius*sin(turn),-44.-16.5*smoothstep(-14.,-3.,y))
	# Oppose the thumb on the other runner, clear of the release tab.
	var thumb=smoothstep(18.+28.*smoothstep(70.,112.,v),55.,w)*smoothstep(18.,65.,v)
	if thumb>0.:
		x=lerpf(x,72.-(h-24.)*.95,thumb)
		y=lerpf(y,(w-47.)*1.28+v*.12-12.,thumb)
		z=lerpf(z,126.-v*.83+(w-53.)*.12,thumb)
		if x>25.: x=maxf(x,25.+36.*smoothstep(-15.,-5.,y))
		if x<55.: y=minf(y,-5.)
	return Vector3(x,y,z)

func support(points: PackedVector3Array,basis: Basis,wrist: Vector3) -> Vector3:
	# Raised pads beside the runners must not lift the housing off the palm.
	var center=-HEEL*.001
	var inverse=basis.transposed()
	var peak=-INF
	for point in points:
		var d=inverse*(point-wrist)-center
		if absf(d.x)<=HALF_BASE.x and absf(d.z)<=HALF_BASE.y:
			peak=maxf(peak,d.y)
	if not is_finite(peak): return Vector3.INF
	center.y+=peak+.001
	return wrist+basis*center
