extends RefCounted
## The station carton is in world space. Fit the two Carry skins to its
## opposite seams, then project them through the equipment lens together.
const Grip=preload("res://scripts/campaign/parcel_hold.gd")
const Sleeve=preload("res://scripts/walk_fitting.gd")
const FLIP=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const CARRY=Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)
const MIDDLE=Vector3(-.08873,-.00061,-.01223)
var left=Sleeve.new()
var right=Sleeve.new()
var active=false

func finish(view):
	if not active: return
	active=false
	left.reset(); right.reset()
	for palm in [view.hand,view.driver_hand]:
		palm.finish.set_shader_parameter(&"taking_parcel",false)

# Two separated, fully weighted pads from the distal phalanges of
# field_hand. Measure both in box space after elbow and lens correction.
func loaded(palm,local: Transform3D,side: float) -> bool:
	var index=local*palm.bone_pose(palm.rig.find_bone("IndexTip"))*Vector3(-.00136,.01557,-.00888)
	var ring=local*palm.bone_pose(palm.rig.find_bone("RingTip"))*Vector3(-.0011,.01596,-.01154)
	for point in [index,ring]:
		if absf(point.x*side-Grip.RIM)>.002 or absf(point.y)>.145 or absf(point.z)>.17: return false
	return index.y-ring.y>.045

# Let the elbows drop outside the two near corners. The stock Carry
# elbow aims at the middle of a one-handed tool, across the waybill.
func bend(palm,aim: Transform3D,draw: float):
	var socket=aim*palm.rig.get_bone_global_pose(palm.socket)
	var back=Vector3(.37,-.63,.69).lerp(Vector3(.31,-.74,.68),draw).normalized()
	var fold=Quaternion(Vector3.DOWN,socket.basis.inverse()*back)
	var fore=palm.forearm
	palm.rig.set_bone_pose_position(fore,fold*palm.rig.get_bone_rest(fore).origin)
	palm.rig.set_bone_pose_rotation(fore,fold)
	palm.rig.set_bone_pose_rotation(palm.wrist,fold.inverse())
	var upper=Vector3(-.14,-.60,.88).normalized()
	palm.rig.set_bone_pose_rotation(palm.sleeve,Quaternion(Vector3.DOWN,palm.bone_pose(fore).basis.inverse()*upper))
	return palm.bone_pose(palm.wrist).origin.distance_to(socket.origin)

func draw(view,box: Node3D,slide):
	active=true
	var cam=view.player.camera
	var lens=view.view_camera
	var focal=cam.get_camera_projection().y.y
	var ratio=focal/lens.get_camera_projection().y.y
	var project=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
	# Keep the full sleeve radius below the equipment frustum even
	# when the walking lens is much wider than the close-up lens.
	var plane=project.basis*Vector3(0,1,-1./lens.get_camera_projection().y.y).normalized()
	var frame=cam.get_camera_transform().affine_inverse()*box.global_transform
	var box_from_eye=(project*frame).affine_inverse()
	var local=box_from_eye*lens.get_camera_transform().affine_inverse()
	var reach=smoothstep(0.,.079,slide.release)
	var close=smoothstep(.046,.104,slide.release)
	var draw=smoothstep(.024,.26,slide.release-slide.seated_at) if slide.seated_at>=0. else 0.
	var grip=Basis(Vector3.RIGHT,lerpf(.52,.13,draw))*CARRY
	var both=close>=.999
	for side in [-1.,1.]:
		var palm=view.driver_hand if side<0. else view.hand
		var cuff=left if side<0. else right
		var flip=FLIP if side<0. else Transform3D.IDENTITY
		# Reach around the near corners, not through the label. The heel
		# seats 14 cm behind the fingertips on the same side panel.
		var seat=Vector3(Grip.RIM+.00061+.052*(1.-close),Grip.RISE,.019)-grip*MIDDLE
		var aim=flip*frame*flip*Transform3D(grip,seat)
		aim.origin=Vector3(.315,-.51,-.34).lerp(aim.origin,reach)
		aim.origin+=Vector3(.075,.016,.044)*sin(PI*reach)
		palm.place(aim,"Carry",close)
		var error=bend(palm,aim,draw)
		if side<0.: view.driver_error=error
		else: view.grip_error=error
		cuff.cover_elbow(palm,plane.normalized(),.069/plane.length())
		palm.model.global_transform=lens.get_camera_transform()*project*flip*aim
		palm.finish.set_shader_parameter(&"carton_from_eye",box_from_eye)
		palm.finish.set_shader_parameter(&"taking_parcel",true)
		both=both and palm.visible() and error<.003 and loaded(palm,local,side)
	if both and slide.seated_at<0.: slide.seated_at=slide.release
