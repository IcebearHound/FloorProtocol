extends RefCounted
## Fit the player's original hands to the two rails in world space. The
## local camera sees fitted arms; peers see the same whole rig.
const Cuff=preload("res://scripts/campaign/insulating_cuff.gd")
var cuffs={}
var sleeves: Node3D
var view: Skeleton3D
var digits=[]
var parts=[]
var spine=-1
var narrow=false
var active=false
var error=0.
var grip=0.
var targets={}
# H03-17 has a transverse bar. The chair has two rear-facing handles
# measured on the imported frame (not on its broad interaction volume).
const BAR=Vector3(.176,1.,-.309)
const CHAIR=Vector3(.397,1.322,-.624)

func release():
	if is_instance_valid(sleeves): sleeves.queue_free()
	parts.clear(); cuffs.clear(); digits.clear()

func present(e):
	if not active:
		if is_instance_valid(sleeves): sleeves.hide()
		return
	var p=e.player
	if not p.local: return
	if not is_instance_valid(sleeves):
		sleeves=Node3D.new(); sleeves.name="PushingArms"; p.add_child(sleeves)
		view=Skeleton3D.new(); sleeves.add_child(view)
		for bone in e.rig.get_bone_count():
			view.add_bone(e.rig.get_bone_name(bone))
			view.set_bone_parent(bone,e.rig.get_bone_parent(bone))
			view.set_bone_rest(bone,e.rig.get_bone_rest(bone))
		view.reset_bone_poses()
		for side in ["left","right"]:
			e.copy_arm(side,sleeves,parts)
			cuffs[side]=Cuff.install(sleeves)
			var stack=Array(e.rig.get_bone_children(e.chains[side].hand))
			while not stack.is_empty():
				var digit=stack.pop_back()
				digits.append(digit); stack.append_array(Array(e.rig.get_bone_children(digit)))
		for part in parts: part.copy.skeleton=part.copy.get_path_to(view)
	sleeves.visible=not p.dev_third_person and p.camera.current
	if not sleeves.visible: return
	e.refresh_arms(parts)
	# The eye sits forward of the real shoulders. Lead the cut ends below
	# the frustum, retaining real bone lengths, grip and finger rotations.
	view.global_transform=e.rig.global_transform
	var inverse=view.global_transform.affine_inverse()
	for side in ["left","right"]:
		var chain=e.chains[side]
		var hand=e.world_pose(chain.hand)
		var fore=e.world_pose(chain.forearm)
		var upper=e.world_pose(chain.arm)
		var sign_x=-1. if side=="left" else 1.
		var flare=.31 if p.inventory.equipped=="parcel" else -.145 if narrow else .52
		var lower_axis=(p.camera.global_basis*Vector3(flare*sign_x,-.74,.68)).normalized()
		var upper_axis=(p.camera.global_basis*Vector3((-.12 if narrow else .22)*sign_x,-.4,.95)).normalized()
		var wrist=hand
		wrist.origin=targets[side]
		var elbow=place(fore,hand,wrist.origin,lower_axis)
		# This is the reprojected eye skeleton. Attaching to the world
		# elbow instead would separate the two when rounding a corner.
		var shoulder=place(upper,fore,elbow.origin,upper_axis)
		var across=(wrist.basis.orthonormalized()*e.palms[side].frame).x
		Cuff.align(cuffs[side][0],wrist.origin,elbow.origin,across,.232)
		Cuff.align(cuffs[side][1],elbow.origin,shoulder.origin,across,.271)
		view.set_bone_global_pose(chain.arm,inverse*shoulder)
		view.set_bone_global_pose(chain.forearm,inverse*elbow)
		view.set_bone_global_pose(chain.hand,inverse*wrist)
	for digit in digits:
		view.set_bone_pose_rotation(digit,e.rig.get_bone_pose_rotation(digit))

func place(from: Transform3D,child: Transform3D,end: Vector3,axis: Vector3) -> Transform3D:
	var bone=from.origin-child.origin
	return Transform3D(Basis(Quaternion(bone.normalized(),axis))*from.basis,end+axis*bone.length())

# The outside arm runs out of reach during a tight turn, and both
# wrists briefly drop below the operator at the front step. Let the
# torso follow the longer reach before bending either arm. No change
# to bone lengths, the player's travel pose, or the physical chassis.
func balance(e,t: float):
	var trunk=e.world_pose(spine)
	var turn=Quaternion.IDENTITY
	var best=0.
	for side in targets:
		var chain=e.chains[side]
		var shoulder=e.world_pose(chain.arm).origin
		var elbow=e.world_pose(chain.forearm).origin
		var reach=shoulder.distance_to(elbow)+elbow.distance_to(e.world_pose(chain.hand).origin)-.006
		var to=targets[side]-trunk.origin
		var lever=shoulder-trunk.origin
		var axis=lever.cross(to)
		if axis.length_squared()<.000001: continue
		var cosine=(lever.length_squared()+to.length_squared()-reach*reach)/(2.*lever.length()*to.length())
		var angle=clampf(lever.angle_to(to)-acos(clampf(cosine,-1.,1.)),0.,.34)
		if angle>best:
			best=angle
			turn=Quaternion(axis.normalized(),angle*t)
	if best>0.: e.orient(spine,Basis(turn)*trunk.basis.orthonormalized())

func pose(e) -> bool:
	var p=e.player; var c=p.game.campaign
	active=false
	# Like pushing the cart, carrying a box uses both original wrists. The
	# generic cargo pose stays available for the older neighbourhood errands.
	if p.inventory.equipped=="parcel" and p.held_item.shows("cargo") and not p.downed and not p.captured and not p.traversing and not e.actor.get_meta("sleep_pose",false):
		grip=0.
		if preload("res://scripts/campaign/parcel_hold.gd").pose(e): return true
	if not is_instance_valid(c) or not c.active or c.public.get("five_day",{}).get("event","")!="D3-02":
		grip=0.; return false
	var ward=c.five_day.clinic
	var body=ward.pushed_by(p.peer_id)
	if not is_instance_valid(body) or p.downed or p.captured or not e.palms.has("left") or not e.palms.has("right"):
		grip=0.; return false
	if spine<0:
		for i in e.rig.get_bone_count():
			if e.actor.Motion.tag(e.rig.get_bone_name(i))=="spine":
				spine=i; break
	var freight=body==ward.cart
	narrow=not freight
	var bar=BAR if freight else CHAIR*ward.CHAIR_SCALE
	var base=body.global_transform.orthonormalized()
	var separation=base.affine_inverse()*p.global_position
	if absf(separation.x)>.95 or separation.z>-.35 or separation.z< -2.:
		grip=0.; return false
	active=true
	grip=move_toward(grip,1.,e.get_process_delta_time()/.37)
	var t=smoothstep(0.,1.,grip)
	var lean=clampf((-separation.z+bar.z-.32)*1.19+(.21 if freight else .09)+maxf(0.,separation.y)*1.3,0.,.82)*t
	if spine>=0:
		e.orient(spine,Basis(base.basis.x,lean)*e.world_pose(spine).basis.orthonormalized())
	error=0.; e.hand_error=0.
	for side in ["left","right"]:
		var sign_x=1. if side=="left" else -1.
		var center=base*(bar*Vector3(sign_x,1,1))
		var forward=base.basis.z
		var normal=Vector3.DOWN if freight else Vector3.DOWN*.6-base.basis.x*sign_x*.8
		var wrist=center-normal*(.042 if freight else .029)-forward*(.071 if freight else .039)
		targets[side]=wrist+base.basis*Vector3(sign_x*.058,-.38,-.23)*(1.-t)
	if spine>=0: balance(e,t)
	for side in targets:
		var chain=e.chains[side]
		var sign_x=1. if side=="left" else -1.
		var normal=Vector3.DOWN if freight else Vector3.DOWN*.6-base.basis.x*sign_x*.8
		var palm=Basis(normal,base.basis.z,normal.cross(base.basis.z))
		var to=targets[side]
		e.reach_with_clavicle(chain,to)
		e.solve(side,to)
		e.orient(chain.hand,palm*e.palms[side].frame.inverse())
		for digit in e.palms[side].fingers:
			var curl=Basis(-palm.z,[0.,1.06,1.31,1.20][digit[1]]*t)
			e.orient(digit[0],curl*e.world_pose(digit[0]).basis.orthonormalized())
		error=maxf(error,to.distance_to(e.world_pose(chain.hand).origin))
	return true
