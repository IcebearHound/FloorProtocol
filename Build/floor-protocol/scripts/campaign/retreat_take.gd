extends Resource
## A short 100STYLE performance in a forward-facing T stance. Fit absolute
## turns to each resident's own bind, not to a guessed local elbow axis.
## Only this actor's run is replaced. No runtime BVH reader or model swap.
const Motion=preload("res://scripts/actor_motion.gd")
@export var metres: float
@export var period: float
@export var grip: float
@export var joints: PackedStringArray
@export var shift: PackedVector3Array
@export var turns: PackedVector4Array
@export var glance: PackedVector3Array

func fit(avatar,phase: float):
	var rig: Skeleton3D=avatar.skeleton
	var names={}
	var chain=[]
	var slots={}
	for i in rig.get_bone_count():
		var joint=String(rig.get_bone_name(i)).replace("mixamorig_","").replace("mixamorig:","")
		var slot=joints.find(joint)
		if slot<0: continue
		names[joint]=i
		slots[i]=slot
		var bone=i
		while bone>=0 and bone not in chain:
			chain.append(bone)
			bone=rig.get_bone_parent(bone)
	chain.sort()
	var mount=Motion.local_transform(rig,avatar)
	var across=mount.basis*(rig.get_bone_global_rest(names.LeftUpLeg).origin-rig.get_bone_global_rest(names.RightUpLeg).origin)
	# Both A- and T-bound PSX casts occur. The motion always travels along
	# the actor's +Z, even if the imported armature faces sideways.
	avatar.rotation.y=atan2(across.z,across.x)
	var yaw=Basis(Vector3.UP,avatar.rotation.y)
	mount=Transform3D(yaw,Vector3.ZERO)*mount
	var neutral={}
	var alignment={}
	var clip=Animation.new()
	clip.length=period
	clip.loop_mode=Animation.LOOP_LINEAR
	var tracks={}
	for bone in chain:
		var rest=mount*rig.get_bone_global_rest(bone)
		neutral[bone]=rest.origin
		alignment[bone]=rest.basis.orthonormalized()
		if not slots.has(bone): continue
		var track=clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath(str(avatar.get_path_to(rig))+":"+String(rig.get_bone_name(bone))))
		tracks[bone]=track
	var metres_per_leg=neutral[names.LeftUpLeg].distance_to(neutral[names.LeftLeg])+neutral[names.LeftLeg].distance_to(neutral[names.LeftFoot])
	var scale_factor=metres_per_leg/.86958
	var soles=[]
	for side in ["Left","Right"]:
		var outward=Vector3.RIGHT if side=="Left" else Vector3.LEFT
		var axis=[outward,outward,Vector3.DOWN,Vector3.DOWN,Vector3(0,-.097,.1915).normalized()]
		var upper=["Arm","ForeArm","UpLeg","Leg","Foot"]
		var lower=["ForeArm","Hand","Leg","Foot","ToeBase"]
		for j in upper.size():
			var bone=names[side+upper[j]]
			var child=rig.get_bone_children(bone)[0]
			for index in rig.get_bone_children(bone):
				if String(rig.get_bone_name(index)).ends_with(side+lower[j]): child=index; break
			var direction=(alignment[bone]*rig.get_bone_rest(child).origin).normalized()
			alignment[bone]=Basis(Quaternion(direction,axis[j]))*alignment[bone]
		soles.append([names[side+"Foot"],names[side+"ToeBase"]])
	# One curled strip on the mitten rigs, four fingers on detailed casts.
	# Rotate around the thumb edge of each fitted hand, not a guessed bone axis.
	for side in ["Left","Right"]:
		var elbow=names[side+"ForeArm"]
		var bind=(mount*rig.get_bone_global_rest(elbow)).basis.orthonormalized()
		var crease=bind*alignment[elbow].inverse()*(Vector3.FORWARD if side=="Left" else Vector3.BACK)
		var prefix=String(rig.get_bone_name(elbow)).trim_suffix("ForeArm")+"Hand"
		for digit in ["Index","Middle","Ring","Pinky"]:
			for segment in 3:
				var bone=rig.find_bone(prefix+digit+str(segment+1))
				if bone<0: break
				var rest=(mount*rig.get_bone_global_rest(bone)).basis.orthonormalized()
				var axis=(rest.inverse()*crease).normalized()
				var curl=Quaternion(axis,grip*[.51,.81,.64][segment])
				var track=clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track,NodePath(str(avatar.get_path_to(rig))+":"+String(rig.get_bone_name(bone))))
				clip.rotation_track_insert_key(track,0.,rig.get_bone_rest(bone).basis.get_rotation_quaternion()*curl)
	var weight=clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(weight,NodePath(str(avatar.get_path_to(avatar.model))+":position"))
	var home: Transform3D=avatar.model.get_meta("equipment_rest_transform")
	for frame in shift.size():
		var at=period*float(frame)/shift.size()
		var poses={-1:mount}
		for bone in chain:
			var inherited: Transform3D=poses[rig.get_bone_parent(bone)]
			var local=rig.get_bone_rest(bone)
			if slots.has(bone):
				var v=turns[frame*joints.size()+slots[bone]]
				var world=Basis(Quaternion(v.x,v.y,v.z,v.w).normalized())*alignment[bone]
				var pose=inherited.basis.orthonormalized().inverse()*world
				clip.rotation_track_insert_key(tracks[bone],at,pose.get_rotation_quaternion())
				local.basis=pose*Basis.from_scale(local.basis.get_scale())
			poses[bone]=inherited*local
		# Ground the actual heel or toe, whichever is lower. Keep the
		# captured airborne interval; never move the network capsule.
		var lowest=INF
		for pair in soles:
			for bone in pair:
				lowest=minf(lowest,poses[bone].origin.y-neutral[bone].y)
		var offset=yaw.inverse()*(shift[frame]*scale_factor-Vector3.UP*lowest)
		clip.track_insert_key(weight,at,home.origin+offset)
	avatar.animation.get_animation_library("motion").add_animation("run",clip)
	avatar.run_metres=metres*scale_factor*avatar.scale.y
	avatar.run_phase=phase
	return names
