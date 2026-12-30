extends SkeletonModifier3D
## A close conversation is an overlay on the original gait, not a second
## full-body take. Only the actor actually addressing this viewer has one.
const EYES=Vector3(0,.068,-.013)
var actor
var face: MeshInstance3D
var rig: Skeleton3D
var mouth: Transform3D
var skull=-1
var neck=-1
var elbow=-1
var side=1.
var started=-1.
var last_voice=-10.
var emphasis=-10.
var reading=false

func bind(avatar):
	actor=avatar; face=actor.detailed_face; rig=actor.skeleton
	mouth=face.mesh.get_meta(&"lip_socket")
	side=1. if actor.get_instance_id()%2 else -1.
	var lead="left_forearm" if side>0. else "right_forearm"
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag=="head": skull=i
		elif tag=="neck": neck=i
		elif tag==lead: elbow=i
	name="ConversationPose"
	rig.add_child(self)

func release():
	if reading and is_instance_valid(face): face.set_instance_shader_parameter(&"attention",Vector4.ZERO)
	reading=false; started=-1.

func close():
	release()
	active=false
	queue_free()

# The first stressed vowel after a pause gets a single response. Never
# pump the head on each syllable or keep gesturing through silent text.
func voiced():
	if actor.clock-last_voice>.29 and actor.clock-emphasis>1.24: emphasis=actor.clock
	last_voice=actor.clock

func available() -> bool:
	if skull<0 or not is_instance_valid(face) or not is_instance_valid(actor.dialogue_camera): return false
	if actor.animation_sleeping or actor.uncanny or actor.drives_view or actor.action!="": return false
	if actor.locomotion not in ["idle","seated","walk","run"] or actor.run_metres>0.: return false
	if face.has_meta(&"fixed_stare") or not actor.is_visible_in_tree(): return false
	# A dedicated service/portrait pose owns its entire contact, even if
	# it became active in the middle of this line.
	for i in rig.get_child_count():
		var child=rig.get_child(i)
		if child!=self and child is SkeletonModifier3D and child.active and child.influence>.001: return false
	return true

func rotate_joint(index: int,adjust: Basis):
	var parent=rig.get_bone_parent(index)
	var base=rig.global_basis
	if parent>=0: base*=rig.get_bone_global_pose(parent).basis
	var local=base.inverse()*adjust*base*Basis(rig.get_bone_pose_rotation(index))
	rig.set_bone_pose_rotation(index,local.orthonormalized().get_rotation_quaternion())

func _process_modification_with_delta(_delta: float):
	if not available():
		release()
		return
	var head=rig.global_transform*rig.get_bone_global_pose(skull)
	var socket=head*mouth
	var offset=actor.dialogue_camera.global_position-socket*EYES
	var distance=offset.length()
	if distance<.095 or distance>=6.:
		release()
		return
	if not reading: started=actor.clock; reading=true
	var t=actor.clock-started
	var near=1.-smoothstep(3.8,6.,distance)
	var settle=smoothstep(.08,.47,t)*near
	var beat=actor.clock-emphasis
	var nod=smoothstep(.06,.24,beat)*(1.-smoothstep(.24,.61,beat))
	var answer=smoothstep(.02,.17,beat)*(1.-smoothstep(.23,.75,beat))
	var upright=actor.global_basis.orthonormalized()
	var normal=socket.basis.z.normalized()
	var target=offset/distance
	var turn=Quaternion(normal,target)
	var weight=minf(.68,.23/maxf(.001,turn.get_angle()))*settle
	var pitch=.068*nod+.039*smoothstep(.12,.32,t)*(1.-smoothstep(.32,.69,t))
	var tilt=side*(.041+.012*sin(t*1.61)-.026*answer)
	var adjust=Basis(upright.x,pitch*near)*Basis(normal,tilt*settle)*Basis(Quaternion.IDENTITY.slerp(turn,weight))
	# Share a small part of the arc with the throat instead of hinging the
	# chin on a rigid collar. Keep the active hand free during locomotion.
	if neck>=0:
		var throat=Basis.IDENTITY.slerp(adjust,.31)
		rotate_joint(neck,throat)
		adjust=adjust*throat.inverse()
	rotate_joint(skull,adjust)
	if elbow>=0 and actor.locomotion=="idle" and not actor.moving:
		rotate_joint(elbow,Basis(upright.x,-(.11+.29*answer)*settle))
	# Resolve the residual angle *after* both joints, including the motion
	# of the eye centre. Eyes acquire the target before the chin follows.
	socket=rig.global_transform*rig.get_bone_global_pose(skull)*mouth
	offset=actor.dialogue_camera.global_position-socket*EYES
	var gaze=socket.basis.orthonormalized().inverse()*offset.normalized()*12.1
	var cue=Vector4(clampf(gaze.x,-3.35,3.35),clampf(gaze.y,-2.55,1.9),answer,.35/maxf(.45,offset.length()))
	face.set_instance_shader_parameter(&"attention",cue*smoothstep(0.,.092,t)*near)
