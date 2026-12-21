extends RefCounted
## A local CCTV performer; poses never touch the live NPC or player camera.
const TURN_AT=2.1
const SMILE_AT=3.0
const FLASH_AT=4.25
const VANISH_AT=5.75
const KNOCKS=[.55,1.05,1.55]
const DOOR_POSITION=Vector3(-1.18,0,.04)
var actor
var camera: Camera3D
var face: Node3D
var smile: MeshInstance3D
var teeth: MeshInstance3D
var phase="knock"
var smile_amount=0.0
var last_clock=-1.0
var head_bone=-1
var head_origin=Vector3.ZERO
var head_basis=Basis.IDENTITY
var smile_material: StandardMaterial3D
var teeth_material: StandardMaterial3D

func setup(visitor,view_camera: Camera3D):
	actor=visitor; camera=view_camera
	actor.set_process(false)
	actor.animation.play("motion/idle"); actor.animation.seek(0,true); actor.animation.pause()
	var rig=actor.skeleton
	for i in rig.get_bone_count():
		if preload("res://scripts/actor_motion.gd").tag(rig.get_bone_name(i))=="head": head_bone=i; break
	var head_in_actor=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(head_bone)
	head_origin=head_in_actor.origin; head_basis=head_in_actor.basis
	build_knock(rig)
	# Features use the same head space as the textured source, attached to its rig.
	var attachment=BoneAttachment3D.new(); attachment.name="ImpostorExpression"; attachment.bone_name=rig.get_bone_name(head_bone); rig.add_child(attachment)
	face=Node3D.new(); attachment.add_child(face); face.basis=head_basis.inverse()
	smile_material=skin(Color("271a18"))
	teeth_material=skin(Color.WHITE)
	teeth_material.roughness=.74
	teeth_material.vertex_color_use_as_albedo=true
	teeth_material.vertex_color_is_srgb=true
	smile=MeshInstance3D.new(); smile.name="StretchedSmile"; face.add_child(smile); smile.material_override=smile_material
	teeth=MeshInstance3D.new(); teeth.name="SmileTeeth"; face.add_child(teeth); teeth.material_override=teeth_material
	# Retain the source face's eyes; the unnatural expression comes from its grin.
	smile.mesh=ribbon(false)
	teeth.mesh=ribbon(true)
	face.hide(); pose(0)

func skin(color: Color) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=1; mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

func build_knock(rig: Skeleton3D):
	var clip=actor.animation.get_animation("motion/idle").duplicate(true); clip.length=TURN_AT; clip.loop_mode=Animation.LOOP_NONE
	for track in clip.get_track_count():
		if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D: continue
		var bone_name=str(clip.track_get_path(track)).get_slice(":",1)
		var role=preload("res://scripts/actor_motion.gd").tag(bone_name)
		if role not in ["right_arm","right_forearm","right_hand"]: continue
		var index=rig.find_bone(bone_name); var basis=(actor.global_basis.inverse()*rig.global_basis*rig.get_bone_global_pose(index).basis).orthonormalized()
		var base=clip.rotation_track_interpolate(track,0)
		while clip.track_get_key_count(track)>0: clip.track_remove_key(track,0)
		for k in 85:
			var seconds=TURN_AT*k/84.0; var lift=smoothstep(0,.28,seconds)
			var tap=0.0
			for impact in KNOCKS: tap=maxf(tap,maxf(0,1-absf(seconds-impact)/.12))
			var pitch=(-1.35 if role=="right_arm" else -.95 if role=="right_forearm" else -.1)*lift
			if role=="right_forearm": pitch+=tap*.48
			clip.rotation_track_insert_key(track,seconds,base*Quaternion(basis.inverse()*Vector3.RIGHT,pitch))
	var library=AnimationLibrary.new(); library.add_animation("knock",clip); actor.animation.add_animation_library("cctv",library)
	actor.animation.play("cctv/knock"); actor.animation.seek(0,true); actor.animation.pause()

# No shader synthesis or changing topology at the three-second turn.
# Traces on both strips hold the same head-local coordinates at rest
# and at full stretch. Each tooth has a dark root and an uneven tip.
static func enamel(s: float,t: float) -> Color:
	var tooth=s*13.0+.07*sin(s*31.0)
	var seam=smoothstep(.395,.5,absf(fposmod(tooth,1.)-.5))
	var edge=smoothstep(.085,.38,absf(s-.5))
	var shade=(1.-.80*seam)*(1.-.84*edge)*(1.-.45*t)
	shade*=.925+.075*sin(floorf(tooth)*7.4)
	return Color(.075,.05,.045).lerp(Color(.69,.65,.58),shade).linear_to_srgb()

static func strip(teeth_only: bool,amount: float) -> Array:
	var vertices=PackedVector3Array()
	var normals=PackedVector3Array()
	var indices=PackedInt32Array()
	var finish=PackedColorArray()
	var width=lerpf(.026,.046,amount)
	var height=lerpf(.004,.012,amount)
	var steps=208 if teeth_only else 48
	for i in steps+1:
		var s=float(i)/steps
		var u=s*2.-1.
		var x=u*width
		var arc=u*u
		var center=.016+.011*arc+.0025*u+.0006*sin(u*9.)
		var gap=height*(1.-arc)
		var top=center+gap*.42
		var bottom=top-gap*(.46+.068*sin(s*76.8)) if teeth_only else center-gap*.58
		var depth=.116-4.8*x*x+(.001 if teeth_only else 0.)
		var normal=Vector3(7*x,0,1).normalized()
		vertices.append(Vector3(x,top,depth))
		vertices.append(Vector3(x,bottom,depth))
		normals.append(normal)
		normals.append(normal)
		if amount>0.: continue
		if teeth_only:
			finish.append(enamel(s,0.))
			finish.append(enamel(s,1.))
		if i<steps:
			var a=i*2
			indices.append_array([a,a+1,a+2,a+1,a+3,a+2])
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	if not finish.is_empty(): arrays[Mesh.ARRAY_COLOR]=finish
	if not indices.is_empty(): arrays[Mesh.ARRAY_INDEX]=indices
	return arrays

static func ribbon(teeth_only: bool) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	mesh.add_blend_shape("Grin")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,strip(teeth_only,0.),[strip(teeth_only,1.)])
	mesh.custom_aabb=AABB(Vector3(-.048,.004,.102),Vector3(.096,.031,.020))
	return mesh

func expression(amount: float):
	if is_equal_approx(smile_amount,amount): return
	smile_amount=amount; face.visible=amount>.01
	smile.set_blend_shape_value(0,amount)
	teeth.set_blend_shape_value(0,amount)

func face_target() -> Vector3:
	return actor.global_transform*(head_origin+Vector3(0,.09,.09))

func closeup_transform() -> Transform3D:
	# +Z is this rig's forward axis. Aim the face up at the fixed security camera.
	var forward=(camera.global_basis.z+camera.global_basis.y*.19).normalized()
	var right=Vector3.UP.cross(forward).normalized(); var up=forward.cross(right).normalized()
	var basis=Basis(right,up,forward)
	var face_position=camera.to_global(Vector3(-.041,.048,-.219))
	return Transform3D(basis,face_position-basis*(head_origin+Vector3(0,.09,.09)))

func pose(seconds: float,empty: bool=false):
	actor.visible=not empty and seconds<VANISH_AT
	if not actor.visible: phase="empty"; return
	actor.position=DOOR_POSITION; actor.rotation=Vector3(0,-PI/2,0)
	if seconds<TURN_AT:
		phase="knock"; actor.animation.seek(seconds,true); expression(0)
	else:
		actor.animation.play("motion/idle"); actor.animation.seek(0,true); actor.animation.pause()
		var toward=camera.global_position-actor.global_position; var yaw=atan2(toward.x,toward.z)
		actor.rotation.y=lerp_angle(-PI/2,yaw,smoothstep(TURN_AT,SMILE_AT,seconds))
		phase="turn" if seconds<SMILE_AT else "smile"
		expression(smoothstep(SMILE_AT,SMILE_AT+.6,seconds))
		if seconds>=FLASH_AT:
			phase="closeup"; actor.global_transform=closeup_transform(); expression(1)
			# Keep the jump a discontinuous relocation, then hold a still stare.
			actor.rotate_object_local(Vector3.FORWARD,.04*sin((seconds-FLASH_AT)*2))

func advance(seconds: float,empty: bool,sound) -> float:
	pose(seconds,empty)
	if not empty:
		for impact in KNOCKS:
			if last_clock<impact and seconds>=impact: sound.effect("locker_tap",-24,.72)
		if last_clock<FLASH_AT and seconds>=FLASH_AT: sound.effect("threat",-20,.9)
	last_clock=seconds
	return .55*(1-smoothstep(FLASH_AT,FLASH_AT+.07,seconds)) if phase=="closeup" else 0.0
