extends RefCounted
## Counterpart of the walking jacket for the seated first-person camera.
## The diner still supplies both hands. Only the view copy stops at their
## original cuff islands; the world rig and all contact vertices stay put.
const Field=preload("res://scripts/field_hand.gd")
const Relief=preload("res://scripts/campaign/palm_relief.gd")
const LIP=Vector3(-.0016,-.013,.002)
const SEAT=Vector3(0,.016,.003)
var coats={}
var finish: ShaderMaterial
var cloth: ArrayMesh

func cut(walk):
	# FieldHand has disjoint skin and jacket islands. Keep the actual
	# pleats, ribbing, tab, stud and elbow weights, never a second hand.
	var source: Mesh=walk.mesh.mesh
	var panel=source.surface_get_arrays(0)
	var uv: PackedVector2Array=panel[Mesh.ARRAY_TEX_UV2]
	var triangles: PackedInt32Array=panel[Mesh.ARRAY_INDEX]
	var visible=PackedInt32Array()
	for i in range(0,triangles.size(),3):
		if uv[triangles[i]].y<.1875: continue
		visible.append(triangles[i]); visible.append(triangles[i+1]); visible.append(triangles[i+2])
	panel[Mesh.ARRAY_INDEX]=visible
	cloth=ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,panel)
	finish=walk.finish.duplicate()
	finish.set_shader_parameter("grip",.55)

func mount(arms: Node3D,copies: Array,body: MeshInstance3D):
	for row in copies:
		if row.source.get_ref()==body: row.copy.material_override=finish
	for side in ["left","right"]:
		var coat=Field.new()
		coat.mount(arms)
		coat.poses.active=false
		coat.mesh.mesh=cloth
		coat.mesh.material_override=finish
		coat.mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coats[side]=coat

# Pack the cast's nail and tendon fields into the walking shader's rest
# coordinates and vertex dye. Work in the bind mesh once, never per frame.
static func dye(metric: Vector2,tip: Vector2,mask: Color) -> Color:
	var reach=-metric.y-1.
	var back=clampf((mask.r-.1)/.9,0.,1.)
	var width=lerpf(12.,21.,smoothstep(12.,115.,reach))
	var track=(metric.x+3.+3.*sin(reach*.029))/width
	var ridge=-cos(TAU*track)
	var knuckle=exp(-pow((reach-113.+.011*metric.x*metric.x)/13.,2.))
	var sinew=back*smoothstep(16.,45.,reach)*(1.-smoothstep(110.,144.,reach))
	var warmth=smoothstep(54.,155.,reach)
	var crease=exp(-pow((tip.y-23.)/2.3,2.))+exp(-pow((tip.y-46.)/2.4,2.))
	var shade=clampf(mask.g,0.,1.)*(.75+.25*smoothstep(15.,46.,reach))
	shade*=1.+.128*ridge*sinew+.145*knuckle*back-.115*crease*warmth
	var dye_color=Vector3(.70,.34,.225)*shade*Vector3(1.,1.-.095*warmth,1.-.087*warmth)
	return Color(dye_color.x,dye_color.y,dye_color.z,clampf(mask.g*(.68+.32*back),0.,1.))

func palms(source: MeshInstance3D,grips: Dictionary) -> Dictionary:
	var panel=source.mesh.surface_get_arrays(0)
	Relief.mark(source.mesh,0,panel)
	var xyz: PackedVector3Array=panel[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array=panel[Mesh.ARRAY_TEX_UV]
	var marks: PackedVector2Array=panel[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray=panel[Mesh.ARRAY_COLOR]
	var slots: PackedInt32Array=panel[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=panel[Mesh.ARRAY_WEIGHTS]
	var stride=int(slots.size()/xyz.size())
	var indices: PackedInt32Array=panel[Mesh.ARRAY_INDEX]
	var selected=PackedInt32Array()
	# UV2.y is negative only on the closed hand islands of the fitted body.
	for i in range(0,indices.size(),3):
		if marks[indices[i]].y>=0.: continue
		selected.append(indices[i]); selected.append(indices[i+1]); selected.append(indices[i+2])
	var left=source.skin.get_bind_pose(grips.left.slot)
	var right=source.skin.get_bind_pose(grips.right.slot)
	var seams=[left.affine_inverse()*grips.left.lining,right.affine_inverse()*grips.right.lining]
	for i in marks.size():
		if marks[i].y>=0.: continue
		var reach=-marks[i].y-1.
		if reach<32.:
			# The garment's old wrist seam shares forearm and hand weights.
			# Turn its hidden last ring with the hand, easing back to the
			# untouched palm weights before the beginning of any grip pad.
			var near_left=(left*xyz[i]).length_squared()<(right*xyz[i]).length_squared()
			var slot=grips.left.slot if near_left else grips.right.slot
			var seam=seams[0 if near_left else 1]
			xyz[i]=seam.lerp(xyz[i],.47+.53*smoothstep(6.,32.,reach))
			var keep=smoothstep(12.,32.,reach)
			var anchor=i*stride
			for j in stride:
				var k=i*stride+j
				weights[k]*=keep
				if slots[k]==slot or (slots[anchor]!=slot and weights[k]<weights[anchor]): anchor=k
			slots[anchor]=slot
			weights[anchor]+=1.-keep
		var nail=colors[i].a*(1.-smoothstep(.62,1.12,((uv[i]-Vector2(0,9))/Vector2(5.,7.)).length()))
		colors[i]=dye(marks[i],uv[i],colors[i])
		var rest=xyz[i]*2.5+Vector3.ONE*.5
		uv[i]=Vector2(rest.x,rest.y)
		marks[i]=Vector2(rest.z,nail*.125)
	panel[Mesh.ARRAY_INDEX]=selected
	panel[Mesh.ARRAY_VERTEX]=xyz
	panel[Mesh.ARRAY_COLOR]=colors
	panel[Mesh.ARRAY_TEX_UV]=uv
	panel[Mesh.ARRAY_TEX_UV2]=marks
	panel[Mesh.ARRAY_BONES]=slots
	panel[Mesh.ARRAY_WEIGHTS]=weights
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,panel,[],{},source.mesh.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return {"mesh":result,"surfaces":[0]}

func follow(diner):
	for side in coats:
		var coat=coats[side]
		var hand=diner.equipment.chains[side].hand
		var avatar=diner.player.avatar
		var skin=avatar.detailed_face.global_transform*diner.rig.get_bone_global_pose(hand)
		var wrist=(skin*diner.grips[side].cuff).orthonormalized()
		var sign_x=1. if side=="left" else -1.
		var seat=wrist*SEAT
		var pole=avatar.to_global(Vector3(sign_x*.324,.665,.084))
		var aim=(seat-pole).normalized()
		var lead=wrist.basis.y
		# A raised wrist should not aim straight back into the camera.
		# Limit deviation from the hand, then bend the upper sleeve down
		# towards the seat. Its open shoulder stays below the view.
		var limit=.485+.045*smoothstep(.95,1.10,avatar.to_local(seat).y)
		var along=lead.slerp(aim,minf(1.,limit/maxf(.001,lead.angle_to(aim))))
		var frame=Basis(Quaternion(lead,along))*wrist.basis
		coat.model.global_transform=Transform3D(frame,seat-frame*LIP)
		var elbow=coat.bone_pose(coat.forearm)
		var shoulder=avatar.to_global(Vector3(sign_x*.27,.59,-.095))
		var back=elbow.basis.inverse()*(shoulder-elbow.origin).normalized()
		coat.rig.set_bone_pose_rotation(coat.sleeve,Quaternion(Vector3.DOWN,back))
