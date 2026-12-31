extends RefCounted
## One set of landing points for first person, observers and the brief
## refuge manoeuvre. Grip switches are functions of height, not time.
const Iron=preload("res://scripts/campaign/drain_ironwork.gd")

static func grasp(at: Vector3,basis: Basis,weight: float,swing: float) -> Dictionary:
	return {"at":at,"basis":basis,"weight":weight,"swing":swing}

static func contact(feet: Vector3,side: float,boot: bool,solo: bool,reach: float=1.32) -> Vector3:
	# x and y on the bar, z = release arc. Alternate contralateral limbs.
	# The loaded climber uses each successive rung with the free hand.
	var stride=1. if solo and not boot else 2.
	var parity=1. if stride>1. and ((side>0.)!=boot) else 0.
	var level=feet.y+(.15 if boot else reach)
	var cursor=((Iron.FIRST-level)/Iron.PITCH-parity)/stride
	var t=smoothstep(.265,.735,cursor-floorf(cursor))
	var first=floorf(cursor)*stride+parity
	var a=clampf(first,0.,Iron.RUNG_COUNT-1)
	var b=clampf(first+stride,0.,Iron.RUNG_COUNT-1)
	var arc=sin(PI*t)*(b-a)/stride
	return Vector3((.146 if boot else .192)*side,Iron.FIRST-lerpf(a,b,t)*Iron.PITCH,arc)

static func rungs(frame: Transform3D,feet: Vector3,loaded: bool=false,reach: float=1.32) -> Dictionary:
	var pair={}
	var mount=smoothstep(.33,.99,-feet.y)*(1.-smoothstep(.12,.59,feet.z))
	if mount<=0.: return pair
	for side in [-1.,1.]:
		if loaded and side>0.: continue
		var pt=contact(feet,side,false,loaded,reach)
		var at=Vector3(pt.x+.02*side*pt.z,pt.y+.036*pt.z,Iron.BAR+.102*pt.z)
		pair[side]=grasp(frame*at,frame.basis,mount,pt.z)
	return pair

static func kneel(eq,hips: int,spine: int,handle: Vector3,weight: float):
	# Transfer weight into the pull without animating the gameplay capsule.
	# Solve back to the planted soles after the hip and spine have moved.
	var forward=(handle-eq.actor.global_position).slide(Vector3.UP)
	if forward.length_squared()<.001: forward=eq.actor.global_basis.z
	forward=forward.normalized()
	var right=forward.cross(Vector3.UP)
	var soles={}
	for side in eq.chains:
		var leg=eq.chains[side]
		if leg.has_all(["thigh","shin","foot"]): soles[side]=eq.world_pose(leg.foot).origin
	var rig=eq.rig
	var parent=rig.get_bone_parent(hips)
	var basis=eq.world_pose(parent).basis if parent>=0 else rig.global_basis
	var seat=eq.actor.global_position+Vector3.UP*.395+forward*.094
	var shift=seat-eq.world_pose(hips).origin
	rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+basis.inverse()*shift*weight)
	eq.orient(spine,Basis(right,-.72*weight)*eq.world_pose(spine).basis.orthonormalized())
	for side in soles:
		var leg=eq.chains[side]
		var pole=forward+right*(.55 if side=="right" else -.55)
		eq.bend(leg.thigh,leg.shin,leg.foot,soles[side],pole)

static func solve(eq,frame: Transform3D,pair: Dictionary):
	var feet=frame.affine_inverse()*eq.actor.global_position
	var legs=smoothstep(-.04,.46,-feet.y)*(1.-smoothstep(.13,.5,feet.z))
	eq.hand_error=0.
	for side in eq.chains:
		var chain=eq.chains[side]
		var sign_x=1. if side=="right" else -1.
		if legs>0. and chain.has("thigh") and chain.has("shin") and chain.has("foot"):
			var foot=contact(feet,sign_x,true,false)
			var ankle=frame*Vector3(foot.x,foot.y+.107+.039*foot.z,Iron.BAR+.128+.09*foot.z)
			var target=eq.world_pose(chain.foot).origin.lerp(ankle,legs)
			eq.bend(chain.thigh,chain.shin,chain.foot,target,frame.basis*Vector3(sign_x*.56,0,-1.))
		if not pair.has(sign_x): continue
		var hold=pair[sign_x]
		var wrist=hold.at+hold.basis*Vector3(0,.029,.075)
		wrist=eq.world_pose(chain.hand).origin.lerp(wrist,hold.weight)
		eq.reach_with_clavicle(chain,wrist)
		eq.solve(side,wrist)
		if not eq.palms.has(side): continue
		var before=eq.world_pose(chain.hand).basis.orthonormalized()*eq.palms[side].frame
		var grip=hold.basis*Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
		eq.orient_grip(side,before.slerp(grip,hold.weight*(1.-.57*hold.swing)))

static func show_hands(arms,pair: Dictionary,dt: float):
	var p=arms.player
	if pair.is_empty() or p.game.ui_block or not is_instance_valid(p.equipment) or not p.equipment.palms.has("right") or p.get_viewport().get_camera_3d()!=p.camera:
		arms.conceal()
		return
	arms.stow_for_contact(dt)
	arms.fit_hand(p.equipment)
	if not is_instance_valid(arms.driver_hand.model): arms.driver_hand.build(p)
	arms.driver_hand.match_sleeve(arms.hand)
	var eye=arms.view_camera.global_position
	var scale_y=arms.view_camera.get_camera_projection().y.y
	var plane=Vector3(0,1,-1./scale_y).normalized()
	var factor=p.camera.get_camera_projection().y.y/scale_y
	var shown=false
	for side in [-1.,1.]:
		var palm=arms.hand if side>0. else arms.driver_hand
		palm.model.hide()
		if not pair.has(side): continue
		var hold=pair[side]
		var point=p.camera.to_local(hold.at)
		if point.z>-.105 or absf(point.y)>-.99*point.z or absf(point.x)>-1.56*point.z: continue
		# Same screen ray in the hands' separate, narrower view camera.
		var at=eye+Vector3(point.x*side*factor,point.y*factor,point.z)
		var basis=p.camera.global_basis.inverse()*hold.basis*Basis(Vector3.RIGHT,-.94+.25*hold.swing)
		if side<0.: basis=Basis.FLIP_X*basis*Basis.FLIP_X
		var seat=(eye+Vector3(.25,-.41,-.27)).lerp(at,hold.weight)
		palm.model.show()
		palm.place(Transform3D(basis,seat),"Clutch",.86-.66*hold.swing,true)
		arms.tuck_sleeve(eye,plane,palm,seat)
		if side<0.: palm.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*palm.model.global_transform
		shown=true
	p.held_arms.visible=shown; arms.overlay.visible=shown; arms.set_drawing(shown)
