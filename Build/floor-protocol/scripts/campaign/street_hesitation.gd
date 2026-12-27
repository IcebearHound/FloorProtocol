extends RefCounted
## Only three neighbours in the first two rows. Times are seconds from the
## existing broadcast knock. Each joint has a peak and a quieter held pose,
## in degrees about the resident's axes. No loop or per-camera clock.
const Roles=preload("res://scripts/campaign/residential_cast.gd")
const PARTS={
	# White coat: her tilted head stays on the glass. Her sleeve starts to
	# answer the knock, but she changes her mind before her hand gets there.
	"siege_1":{"skin":1,"cue":Vector4(.87,1.54,1.87,2.73),"pose":{
		"RightArm":[Vector3(-20,-4,-5),Vector3(-7,-4,-5)],
		"RightForeArm":[Vector3(-94,0,-2),Vector3(-51,0,-3)],
		"RightHand":[Vector3(17,0,3),Vector3(9,0,0)]}},
	# White polo on the left: hand drifts out, then checks at the hip.
	"siege_2":{"skin":2,"cue":Vector4(1.82,2.31,2.46,3.16),"pose":{
		"LeftArm":[Vector3(-8,9,19),Vector3(4,3,10)],
		"LeftForeArm":[Vector3(-26,0,-4),Vector3(-18,0,-2)],
		"LeftHand":[Vector3(12,4,-10),Vector3(-5,0,-8)]}},
	# Blue shirt: shoulders tighten. Look down once, then stare straight up.
	"siege_9":{"skin":3,"cue":Vector4(.29,.78,1.04,1.72),"pose":{
		"RightShoulder":[Vector3(-3,9,-8),Vector3(0,5,3)],
		"Head":[Vector3(15,0,-2),Vector3.ZERO],
		"RightForeArm":[Vector3(-45,-3,-8),Vector3(-27,-4,-5)]}}
}

class Pause extends SkeletonModifier3D:
	var joints=PackedInt32Array()
	var peak:Array[Quaternion]=[]
	var still:Array[Quaternion]=[]
	var bend:Array[Quaternion]=[]
	var cue:Vector4
	var last=-INF

	func fit(avatar,part):
		cue=part.cue
		var rig:Skeleton3D=avatar.skeleton
		var axes=avatar.global_basis.inverse()*rig.global_basis
		for joint in part.pose:
			# Only a skinned face can move the lips with a late head nod.
			if joint=="Head" and not is_instance_valid(avatar.detailed_face): continue
			var bone=rig.find_bone("mixamorig_"+joint)
			if bone<0: continue
			var frame=(axes*rig.get_bone_global_pose(bone).basis).orthonormalized()
			var turns=part.pose[joint]
			joints.append(bone)
			peak.append((frame.inverse()*Basis.from_euler(turns[0]*(PI/180.))*frame).get_rotation_quaternion())
			still.append((frame.inverse()*Basis.from_euler(turns[1]*(PI/180.))*frame).get_rotation_quaternion())
			bend.append(Quaternion.IDENTITY)
		rig.add_child(self)

	func mark(age:float):
		var time=clampf(age,cue.x,cue.w+.16)
		if time==last: return
		last=time
		for i in joints.size():
			var t=time-i*.08
			bend[i]=Quaternion.IDENTITY.slerp(peak[i],smoothstep(cue.x,cue.y,t)).slerp(still[i],smoothstep(cue.z,cue.w,t))

	func _process_modification_with_delta(_delta:float):
		# Skeleton3D restores the animation after the modifier pass.
		var rig=get_skeleton()
		for i in joints.size():
			var bone=joints[i]
			rig.set_bone_pose_rotation(bone,(rig.get_bone_pose_rotation(bone)*bend[i]).normalized())

var lens:Camera3D
var poses={}

func clear():
	if is_instance_valid(lens) and lens.tree_exiting.is_connected(clear):
		lens.tree_exiting.disconnect(clear)
	lens=null
	for pose in poses.values():
		if not is_instance_valid(pose): continue
		pose.active=false
		pose.queue_free()
	poses.clear()

func frame(footing,actors,rows,age:float,origin:Vector3):
	if not is_instance_valid(footing.camera) or not is_finite(age):
		if lens: clear()
		return
	if lens!=footing.camera:
		clear()
		lens=footing.camera
		lens.tree_exiting.connect(clear)
	for key in PARTS:
		var part=PARTS[key]
		var body=actors.get(key)
		var pose=poses.get(key)
		if age<=part.cue.x or not is_instance_valid(body) or body.avatar.appearance!=Roles.SKINS[part.skin] or not waiting(body,rows.get(key),origin):
			if is_instance_valid(pose) and pose.active: pose.active=false
			continue
		if not is_instance_valid(pose):
			# Bind even on a camera cut while the idle clip is waking.
			# The seat pass checks frustum and the original spawn point.
			if not footing.sites.has(body.avatar): continue
			pose=Pause.new(); pose.fit(body.avatar,part); poses[key]=pose
		pose.mark(age)
		if not pose.active: pose.active=true

func waiting(body,row,origin:Vector3) -> bool:
	if not row or row.phase!="siege_wait" or row.moving or row.chasing or row.get("hopping",false) or row.has("tell"): return false
	if body.moving or body.hopping or not body.is_visible_in_tree() or body.position.distance_squared_to(origin)>64.: return false
	var home=row.get("home")
	if home==null or home.size()!=3 or body.position.distance_squared_to(Vector3(home[0],home[1],home[2]))>.000001: return false
	var avatar=body.avatar
	return avatar.action=="" and avatar.animation.current_animation=="motion/idle"
