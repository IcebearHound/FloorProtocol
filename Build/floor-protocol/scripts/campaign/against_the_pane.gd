extends "res://scripts/actor_equipment.gd"
## The first face in the broken window. No root motion or local stopwatch:
## a spectator joining halfway sees the same pause, rise and withdrawal.
var bone={}
var age=0.
var rising=false
var mark=Vector3.ZERO

func attach(avatar):
	actor=avatar
	rig=avatar.skeleton
	chains={"left":{},"right":{}}
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag.is_empty(): continue
		if "_" in tag:
			chains[tag.get_slice("_",0)][tag.get_slice("_",1)]=i
		elif not bone.has(tag): bone[tag]=i
	name="AgainstThePane"
	active=false
	rig.add_child(self)
	set_process(false)

func cue(phase: String,elapsed: float,center: Vector3):
	age=elapsed
	rising=phase=="rising"
	mark=actor.to_local(center)
	active=rising or phase=="crouched"

func turn(index: int,rotation: Basis):
	var frame=actor.global_basis.orthonormalized()
	orient(index,frame*rotation*frame.inverse()*world_pose(index).basis.orthonormalized())

func _process_modification_with_delta(_delta: float):
	if not bone.has_all(["hips","spine","chest","neck","head"]): return
	for chain in chains.values():
		if not chain.has_all(["arm","forearm","hand","thigh","shin","foot"]): return
	# Take weight on the leading leg at the break. The hands go first;
	# the jaw is the last part to come up. After the little head turn,
	# yield to the step backwards without sliding both shoes.
	var weight=1.-smoothstep(.68,.897,age) if rising else smoothstep(0.,.27,age)
	if weight<=0.: return
	var t=age if rising else 0.
	var up=smoothstep(.009,.252,t)
	var look=smoothstep(.065,.267,t)
	var startle=smoothstep(.33,.515,t)
	var stretch=sin(PI*smoothstep(.112,.441,t))
	var ankles={}
	for side in chains: ankles[side]=world_pose(chains[side].foot)
	var anchor=world_pose(bone.hips).origin
	var pelvis=Vector3(lerpf(.014,-.026,up),lerpf(.366,.962,up)+stretch*.017,lerpf(-.26,.043,up)+.024*stretch)
	var parent=rig.get_bone_parent(bone.hips)
	var root=world_pose(parent) if parent>=0 else rig.global_transform
	rig.set_bone_pose_position(bone.hips,root.affine_inverse()*anchor.lerp(actor.to_global(pelvis),weight))

	var pitch=weight*lerpf(1.24,.39,up)
	turn(bone.hips,Basis(Vector3.RIGHT,pitch*.385))
	turn(bone.spine,Basis(Vector3.RIGHT,pitch*.327))
	turn(bone.chest,Basis(Vector3.RIGHT,pitch*.288)*Basis(Vector3.UP,-.093*weight))
	var roll=weight*(.036-.334*startle)
	var chin=lerpf(.9,-.29,look)*weight-pitch
	turn(bone.neck,Basis(Vector3.BACK,roll*.38)*Basis(Vector3.RIGHT,chin*.485))
	turn(bone.head,Basis(Vector3.BACK,roll*.62)*Basis(Vector3.RIGHT,chin*.515)*Basis(Vector3.UP,.104*weight))

	for side in chains:
		var leg=chains[side]
		var sign_x=1. if side=="left" else -1.
		var shoe=actor.to_global(Vector3(.161*sign_x,.136,.06 if side=="left" else -.098))
		var ankle=ankles[side]
		var rest=(rig.global_basis*rig.get_bone_global_rest(leg.foot).basis).orthonormalized()
		var level=Basis(Vector3.UP,.15*sign_x)*rest
		bend(leg.thigh,leg.shin,leg.foot,ankle.origin.lerp(shoe,weight),actor.global_basis*Vector3(.62*sign_x,0,1))
		orient(leg.foot,ankle.basis.orthonormalized().slerp(level,weight))
		# The knotted hand drops into the aperture while the other
		# shoots up on the divider side. Fingers follow the wrist.
		var target=Vector3(.279,.27,.299).lerp(Vector3(.242,1.114,mark.z-.009),smoothstep(.041,.254,t))
		if side=="right":
			target=Vector3(-.309,.617,.357).lerp(Vector3(mark.x+.054,1.403,mark.z-.089),smoothstep(.0,.215,t))
		var goal=world_pose(leg.hand).origin.lerp(actor.to_global(target),weight)
		reach_with_clavicle(leg,goal)
		solve(side,goal)
