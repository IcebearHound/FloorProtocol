extends RefCounted
## A local CCTV performer; poses never touch the live NPC or player camera.
const TURN_AT=2.1
const SMILE_AT=3.0
const FLASH_AT=4.25
const VANISH_AT=5.75
const KNOCKS=[.55,1.05,1.55]
const DOOR_POSITION=Vector3(-1.18,0,.04)
const APPEARANCE="cast/psx/Character_01"
const PORTRAIT_PATH="res://assets/cast_detail/01.res"
var actor
var camera: Camera3D
var face: Node3D
var smile: MeshInstance3D
var teeth: MeshInstance3D
var phase="knock"
var smile_amount=0.0
var last_clock=-1.0
var head_bone=-1
var rest_head: Transform3D
var portrait: MeshInstance3D
const Dental=preload("res://scripts/campaign/surveillance_arch.gd")

func setup(visitor,view_camera: Camera3D):
	actor=visitor; camera=view_camera
	actor.set_process(false)
	actor.animation.play("motion/idle"); actor.animation.seek(0,true); actor.animation.pause()
	var rig=actor.skeleton
	for i in rig.get_bone_count():
		if preload("res://scripts/actor_motion.gd").tag(rig.get_bone_name(i))=="head": head_bone=i; break
	rest_head=rig.get_bone_global_pose(head_bone)
	build_knock(rig)
	# The mouth and its two dental arches move on the sculpt's own central
	# seam. Use the same bind-space socket even for non-rendering probes.
	portrait=actor.detailed_face
	var shape=portrait.mesh if portrait else load(PORTRAIT_PATH)
	var attachment=BoneAttachment3D.new()
	attachment.name="ImpostorExpression"
	attachment.bone_name=rig.get_bone_name(head_bone)
	rig.add_child(attachment)
	face=Node3D.new()
	attachment.add_child(face)
	face.transform=shape.get_meta("lip_socket")
	var enamel=StandardMaterial3D.new()
	enamel.roughness=.42
	enamel.metallic_specular=.34
	enamel.vertex_color_use_as_albedo=true
	enamel.vertex_color_is_srgb=true
	teeth=arch("UpperIncisors",0,enamel)
	smile=arch("LowerJaw",1,enamel)
	face.hide()
	pose(0)

func arch(label: String,jaw: int,enamel: Material) -> MeshInstance3D:
	var result=MeshInstance3D.new()
	result.name=label
	result.mesh=Dental.new().build(jaw)
	result.material_override=enamel
	face.add_child(result)
	return result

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

func expression(amount: float):
	if is_equal_approx(smile_amount,amount): return
	smile_amount=amount; face.visible=amount>.01
	smile.set_blend_shape_value(0,amount)
	teeth.set_blend_shape_value(0,amount)
	if portrait:
		# The cheeks lift first. The jaw only opens once the corners have
		# pulled taut; the eyebrows do not follow the oversized smile.
		portrait.set_instance_shader_parameter(&"expression",2.02*amount)
		portrait.set_instance_shader_parameter(&"speech",Vector2(1.06*smoothstep(.12,1.,amount),0.))

func look(lift: float,near_lens: bool):
	var rig=actor.skeleton
	var joint=rest_head
	var axis=(rig.global_basis.inverse()*actor.global_basis.x).normalized()
	joint.basis=Basis(axis,-.183*lift)*joint.basis
	rig.set_bone_global_pose(head_bone,joint)
	if portrait:
		# No blink after he notices the camera. Converge at the distance
		# of the new lens position, not at the wall behind the camera.
		var eyes=Vector4(-.24*lift,.91*lift,.48*smile_amount,.09)
		if near_lens: eyes=Vector4(.26,-.09,.48,1.64)
		portrait.set_instance_shader_parameter(&"offer",eyes)

func closeup_transform(seconds: float) -> Transform3D:
	# Use the same rig as the wide shot. Place the near cheek a little off
	# axis, preserving the scale of the 1.82 m actor and its shirt.
	var joint=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(head_bone)
	var lips=actor.global_transform.affine_inverse()*joint*face.transform
	var center=Transform3D(lips.basis.orthonormalized(),lips*Vector3(0,.044,-.014))
	var cant=Basis(Vector3.FORWARD,.047+.04*sin((seconds-FLASH_AT)*2))
	var toward=Basis(Vector3.UP,.042)*Basis(Vector3.RIGHT,.06)*cant
	var lens=Transform3D(toward,Vector3(-.012,-.012,-.231))
	return camera.global_transform*lens*center.affine_inverse()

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
		look(smoothstep(TURN_AT+.14,SMILE_AT,seconds),seconds>=FLASH_AT)
		if seconds>=FLASH_AT:
			phase="closeup"; actor.global_transform=closeup_transform(seconds)

func advance(seconds: float,empty: bool,sound) -> float:
	pose(seconds,empty)
	if not empty:
		for impact in KNOCKS:
			if last_clock<impact and seconds>=impact: sound.effect("locker_tap",-24,.72)
		if last_clock<FLASH_AT and seconds>=FLASH_AT: sound.effect("threat",-20,.9)
	last_clock=seconds
	return .55*(1-smoothstep(FLASH_AT,FLASH_AT+.07,seconds)) if phase=="closeup" else 0.0
