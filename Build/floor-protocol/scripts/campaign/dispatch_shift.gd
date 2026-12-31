extends "res://scripts/actor_equipment.gd"
## The real courier remains the dialogue actor and sound source. All marks
## here are in the moving B07 counter frame, not the original map frame.
const Tailor=preload("res://scripts/campaign/magpie_vest.gd")
const SCALE=Vector3(-.7,.39,.05)
var counter: Node3D
var courier: Node3D
var dialogue_hit: StaticBody3D
var body={}
var socket={}
var original=Transform3D.IDENTITY
var vest: MeshInstance3D
var eye=Vector3(0,.6,1.7)
var attention=0.
var on_scale=false
var travel=0.
var delivery=Transform3D.IDENTITY
var rail=0.
var elapsed=0.
var leave=-1.
var clock=0.
var look_at_mark=Vector3.ZERO
var final_pose={}

static func slide(value: float,offer:=Transform3D.IDENTITY) -> Transform3D:
	if offer!=Transform3D.IDENTITY: return Transform3D.IDENTITY.interpolate_with(offer,value)
	# Overhang the edge of the pan by a finger breadth; the box never
	# leaves its support until the holder actually draws it.
	return Transform3D(Basis(Vector3.UP,-.083*value),Vector3(.052,0,.093)*value)

func attach(wrapper,avatar,station):
	courier=wrapper
	actor=avatar
	rig=avatar.skeleton
	counter=station
	original=courier.transform
	name="DispatchShift"
	active=false
	rig.add_child(self)
	set_process(false)
	# Keep the baked conversation body, voice and costume at one mark.
	var mark=Vector3(-.449,counter.to_local(courier.global_position).y,-.546)
	courier.global_transform=Transform3D(counter.global_basis.scaled_local(courier.global_basis.get_scale()),counter.to_global(mark))
	# Directly looking up at him should select the same reachable desk as
	# the shipping slip. Use the baked layer-4 capsule, never a new trigger.
	var capsule=courier.get_node_or_null("Body")
	if capsule is StaticBody3D and capsule.collision_layer==4 and not capsule.has_meta("campaign_target"):
		dialogue_hit=capsule
	chains={"right":{},"left":{}}
	for i in rig.get_bone_count():
		var label=actor.Motion.tag(rig.get_bone_name(i))
		if label.is_empty(): continue
		socket[i]=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_rest(i)
		if label.begins_with("left_"): chains.left[label.trim_prefix("left_")]=i
		elif label.begins_with("right_"): chains.right[label.trim_prefix("right_")]=i
		else: body[label]=i
	if not body.has_all(["head","neck","hips","spine","chest"]): return
	for side in chains:
		var arm=chains[side]
		if not arm.has_all(["arm","forearm","hand"]): return
		var pad=Vector3.FORWARD if side=="right" else Vector3.BACK
		arm.local=Basis(pad,Vector3.UP,pad.cross(Vector3.UP))
		arm.digits=[]
		for i in rig.get_bone_children(arm.hand):
			if not "index1" in rig.get_bone_name(i).to_lower(): continue
			for j in 3:
				arm.digits.append(i)
				var next=rig.get_bone_children(i)
				if next.is_empty(): break
				i=next[0]
			break
	var cut=Tailor.new()
	cut.sew()
	vest=cut.mount(self,"PostVest",1,24.)
	Tailor.new().underlayer(self)
	preload("res://scripts/campaign/palm_relief.gd").fit_worker(actor.detailed_face)
	rig.skeleton_updated.connect(stitch)
	stitch()

func close_shift():
	active=false
	if is_instance_valid(courier): courier.transform=original
	if is_instance_valid(dialogue_hit) and dialogue_hit.has_meta("campaign_target"): dialogue_hit.remove_meta("campaign_target")
	if is_instance_valid(actor):
		if is_instance_valid(actor.detailed_face): actor.detailed_face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
	if rig.skeleton_updated.is_connected(stitch): rig.skeleton_updated.disconnect(stitch)
	queue_free()

func serve(visitor: Vector3,boxed: bool,after_stamp: float,advance: float,away: float,delta: float):
	if not is_instance_valid(vest): return
	if is_instance_valid(dialogue_hit) and courier.visible!=dialogue_hit.has_meta("campaign_target"):
		if courier.visible: dialogue_hit.set_meta("campaign_target","parcel_desk")
		else: dialogue_hit.remove_meta("campaign_target")
	var near=visitor.is_finite()
	attention=move_toward(attention,1. if near else 0.,delta*(2.38 if near else 1.42))
	# Ease into the shop's idle clip if both people leave; a customer
	# arriving from the side must not see the arms pop to the carton.
	influence=1. if away>=0. else smoothstep(.0,.27,attention)
	active=courier.visible and influence>0.
	if not active: return
	if near: eye=eye.lerp(visitor,1.-exp(-delta*8.))
	clock+=delta
	on_scale=boxed
	elapsed=after_stamp
	leave=away
	travel=advance

func wrist(side: String,pose: Transform3D,folds: Vector3,depth: float):
	var arm=chains[side]
	var contact=Vector3(depth,.086,0)
	var basis=counter.global_basis*pose.basis
	var goal=counter.to_global(pose.origin)-basis*contact
	var outward=-1. if side=="right" else 1.
	reach_with_clavicle(arm,goal)
	bend(arm.arm,arm.forearm,arm.hand,goal,counter.global_basis*Vector3(.52*outward,-.96,-.32))
	var elbow=world_pose(arm.forearm)
	var palm=world_pose(arm.hand)
	var axis=(palm.origin-elbow.origin).normalized()
	var old=palm.basis.orthonormalized()*arm.local.x
	var roll=old.slide(axis).signed_angle_to(basis.x.slide(axis),axis)
	orient(arm.forearm,Basis(axis,roll*.64)*elbow.basis.orthonormalized())
	orient(arm.hand,basis*arm.local.inverse())
	for i in arm.digits.size():
		var joint=arm.digits[i]
		rig.reset_bone_pose(joint)
		orient(joint,Basis(-basis.z,folds[i])*world_pose(joint).basis.orthonormalized())
	hand_error=maxf(hand_error,palm.origin.distance_to(goal))
	arm.contact=contact

func place_hand(side: String,parcel: Transform3D,pressure: float):
	var right=side=="right"
	# Once the tray is empty the left wrist rests on the top of the
	# code reader. The other hand hangs behind the scale, not in the
	# volume occupied by later loan cases and supplemental orders.
	var idle=Transform3D(Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT),Vector3(-.148,.278,-.217))
	var relaxed=Vector3.ZERO
	var depth=.06
	if right:
		var axis=Vector3(.02,-.82,.58).normalized()
		var from=Vector3(-.668,.162+.008*sin(clock*2.3),-.363)
		idle=Transform3D(Basis(Vector3.RIGHT,axis,Vector3.RIGHT.cross(axis)).orthonormalized(),from)
		relaxed=Vector3(.54,.72,.28)*.31
		depth=.054
	if not on_scale and leave<0.:
		wrist(side,idle,relaxed,depth)
		return
	var guide=Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)
	var point=Vector3(.252,.049,-.081)
	var load_depth=depth
	var folds=Vector3.ZERO
	var stroke=travel*rail
	if right:
		guide=Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT)*Basis(Vector3.RIGHT,-.24)
		# Turn the lid from the back edge as the left palm steers the
		# end panel. Keep the customer's half of both seams free.
		point=Vector3(-.115,.156,-.078).lerp(Vector3(.144,.156,-.147),stroke)
	else:
		point.z-=.05*stroke
		# 08 has just one Index chain. The thumb shares binds 1 and 2;
		# roll it onto the high seam and curl the long pads back onto
		# the side. Opening the heel compensates for the distal bend.
		guide*=Basis(Vector3.RIGHT,-.257-.11*pressure)*Basis(Vector3.UP,.097+.014*pressure)
		guide*=Basis(Vector3.BACK,.228+.057*pressure)
		folds=Vector3(.085,.18,.245)+Vector3(.027,.055,.085)*pressure
		load_depth=.063+.0018*pressure
	var grip=parcel*Transform3D(guide,point)
	if right:
		var tap=smoothstep(.01,.09,elapsed)*(1.-smoothstep(.09,.18,elapsed))
		grip.origin.y+=.023*tap
	if on_scale:
		var reach=smoothstep(.24,.94,attention)
		var touch=idle.interpolate_with(grip,reach)
		# Clear the rear flap with the fingertips before laying the palm
		# down. The other hand sweeps along the near side of the dial.
		touch.origin+=Vector3(0,.205 if right else .065,-.142)*sin(PI*reach)
		wrist(side,touch,relaxed.lerp(folds,reach),lerpf(depth,load_depth,reach))
		return
	# The owner draws the box off the pan. Clear the rising
	# lid first, peel off the side, then fold each elbow back to its
	# own station. Never park both palms facing the customer.
	var t=clampf(leave/.145,0.,1.)
	var clear=t*(2.-t)
	var settle: float
	if right:
		grip.origin+=Vector3(.016,.096,-.147)*clear
		settle=smoothstep(.103,.63,leave)
		folds=Vector3(.18,.32,.21)*smoothstep(.09,.27,leave)
	else:
		grip.origin+=Vector3(.171,.009,-.161)*clear
		settle=smoothstep(.065,.485,leave)
		folds.x*=1.-smoothstep(.0,.072,leave)
		folds.y*=1.-smoothstep(.022,.125,leave)
		folds.z*=1.-smoothstep(.061,.173,leave)
	var back=grip.interpolate_with(idle,settle)
	var arc=Vector3(0,.045,-.098) if right else Vector3(0,.025,-.03)
	back.origin+=arc*sin(PI*settle)
	wrist(side,back,folds.lerp(relaxed,settle),lerpf(load_depth,depth,settle))

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(vest) or not is_instance_valid(counter): return
	var pan=Transform3D(Basis.IDENTITY,SCALE)*slide(travel,delivery)
	var hands=1. if on_scale else 1.-smoothstep(0.,.46,leave) if leave>=0. else 0.
	var show=smoothstep(.08,.68,leave)*(1.-smoothstep(.74,1.15,leave))
	# Read the code as the customer enters, lift the eyes to greet them,
	# check the adhesive slip once and look back before letting go.
	var greet=smoothstep(.0,.96,attention)
	var check_slip=smoothstep(.0,.19,elapsed)*(1.-smoothstep(.31,.69,elapsed))*hands
	var lean=.055+.11*hands+.064*travel*hands+.049*check_slip+.007*sin(2.53*clock)
	var frame=counter.global_basis
	var stroke=travel*rail*(1.-smoothstep(.012,.35,leave))
	if stroke>0.:
		# Lean from the waist, not the dialogue root or its selection
		# capsule. The original two-link arms keep their actual lengths.
		var root=world_pose(rig.get_bone_parent(body.hips)) if rig.get_bone_parent(body.hips)>=0 else rig.global_transform
		var at=counter.to_local(actor.to_global(socket[body.hips].origin))
		at+=Vector3(-.035,.008,.163)*stroke
		rig.set_bone_pose_position(body.hips,root.affine_inverse()*counter.to_global(at))
	var torso_yaw=.40*delivery.basis.z.x*stroke
	var torso=Basis.from_euler(Vector3(lean+.40*stroke,-.094*hands+.02*sin(clock*1.8)+torso_yaw,.032*hands))
	orient(body.spine,frame*Basis(Vector3.RIGHT,lean*.42+.745*stroke)*socket[body.spine].basis.orthonormalized())
	orient(body.chest,frame*torso*socket[body.chest].basis.orthonormalized())
	look_at_mark=Vector3(.015,.19,-.204).lerp(eye,greet).lerp(pan.origin+Vector3.UP*.19,.74*check_slip)
	var aim=frame.inverse()*(counter.to_global(look_at_mark)-world_pose(body.head).origin)
	var yaw=clampf(atan2(aim.x,aim.z),-.83,.83)
	var pitch=clampf(atan2(-aim.y,Vector2(aim.x,aim.z).length()),-.25,.69)
	pitch+=.085*show+.017*sin(clock*3.2)
	var turn=Basis.from_euler(Vector3(pitch,yaw,.027*cos(clock*2.27)-.068*show))
	orient(body.head,frame*turn*socket[body.head].basis.orthonormalized())
	hand_error=0.
	var pressure=smoothstep(.045,.28,elapsed)*(1.-.32*travel)
	for side in chains:
		place_hand(side,pan,pressure)

func stitch():
	if not is_instance_valid(vest) or not courier.visible: return
	var base=world_pose(body.hips).origin
	var up=(world_pose(body.neck).origin-base).normalized()
	var width=world_pose(chains.left.arm).origin-world_pose(chains.right.arm).origin
	var x=width.slide(up).normalized()
	vest.global_transform=Transform3D(Basis(x,up,x.cross(up)).scaled_local(actor.global_basis.get_scale().abs()),base)
	if not active or not chains.right.has("contact"):
		if is_instance_valid(actor.detailed_face): actor.detailed_face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
		return
	var head=world_pose(body.head)
	if is_instance_valid(actor.detailed_face):
		var lip=head*actor.detailed_face.mesh.get_meta("lip_socket")
		var delta=lip.affine_inverse()*counter.to_global(look_at_mark)-Vector3(0,.067,-.013)
		var aim=delta.normalized()*7.
		actor.detailed_face.set_instance_shader_parameter(&"offer",Vector4(clampf(aim.x,-2.55,2.55),clampf(aim.y,-2.1,1.4),0.,.33/maxf(.56,delta.length())))
	final_pose.head=counter.to_local(head.origin)
	for side in chains:
		var arm=chains[side]
		var grip=world_pose(arm.hand)
		var basis=grip.basis.orthonormalized()*arm.local
		final_pose[side]=counter.to_local(grip.origin+basis*arm.contact)
