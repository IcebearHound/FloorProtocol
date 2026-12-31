extends SkeletonModifier3D
## Observer's view of the person at the latch. Work in the closed cover's
## world frame, not the last network-interpolated yaw of a frozen player.
const PATH=[Vector3(-.096,.104,-.022),Vector3(-.209,.116,-.024),Vector3(-.199,.203,-.006),Vector3(-.038,.155,.063)]
var equipment
var hips=-1
var spine=-1
var pin=Vector3.ZERO
var pull=Vector3.ZERO
var insertion=0.
var trapped=false
var descent=0.
var getting_up=0.
var grip: Node3D
var fingers
var split: Node3D
var wound: Node3D
var dressing: Node3D
var toward=Vector3.ZERO
var attention=0.
var wrap=0.
var working=false

# A missed beat snaps the wrist down, but never undoes a successful pull.
static func strain(escape: Dictionary,clock: float) -> Vector3:
	var phase=clampi(int(escape.get("phase",0)),0,2)
	var t=smoothstep(0.,1.,float(escape.get("progress",0))/1.5)
	var reach: Vector3=PATH[phase].lerp(PATH[phase+1],t)
	reach.y+=sin(clock*23.)*.004
	if escape.get("beat","")=="miss":
		reach+=Vector3(-.023,-.059,-.04)*sin(PI*float(escape.clock)/preload("res://scripts/campaign/hatch_dial.gd").FLINCH)
	if escape.get("beat","")=="drag":
		reach=reach.lerp(Vector3(-.09,-.085,-.16),smoothstep(0.,.24,float(escape.clock)))
	return reach

func attach(eq,visuals):
	name="HatchContact"
	equipment=eq
	grip=visuals.grip; fingers=visuals.fingers; split=visuals.w.hatch_struggle.fittings.split
	wound=visuals.forearm; dressing=visuals.dressing
	for i in eq.rig.get_bone_count():
		match eq.actor.Motion.tag(eq.rig.get_bone_name(i)):
			"hips": hips=i
			"spine": spine=i
	eq.rig.add_child(self)
	eq.hatch_contact=self
	eq.rig.skeleton_updated.connect(follow_arm)

func detach():
	active=false
	if is_instance_valid(equipment):
		equipment.hatch_contact=null
		equipment.rig.skeleton_updated.disconnect(follow_arm)
	queue_free()

func update(at: Vector3,amount: float,grabbed: bool,escape: Dictionary,clock: float):
	if trapped and not grabbed: getting_up=clock+.38
	trapped=grabbed
	descent=preload("res://scripts/campaign/hatch_dial.gd").descent(escape) if trapped else 0.
	if trapped:
		getting_up=0.
		fingers.loosen(escape)
	insertion=amount
	if getting_up>0. and clock>=getting_up: getting_up=0.
	if getting_up>0.:
		influence=smoothstep(0.,.38,getting_up-clock)
		return
	pin=at
	pull=strain(escape,clock)-PATH[0] if trapped else Vector3.ZERO
	influence=smoothstep(0.,.72,amount) if amount>0. and not trapped else 1.

func at_cover() -> bool:
	return trapped or insertion>0. or getting_up>0.

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(equipment) or hips<0 or spine<0: return
	var eq=equipment
	if not eq.chains.has("right") or not eq.chains.has("left"): return
	if not at_cover():
		if attention>0. and eq.current_item in ["","none"] and not eq.carrying:
			offer_arm(eq)
		elif eq.actor.locomotion=="injured_guard" and eq.current_item in ["","none"] and not eq.carrying:
			guard_arm(eq)
		return
	var rig: Skeleton3D=eq.rig
	var direction: Vector3=(pin-eq.actor.global_position).slide(Vector3.UP)
	if direction.length_squared()<.0001: direction=eq.actor.global_basis.z
	var forward=direction.normalized()
	var frame=Basis(Vector3.UP.cross(forward),Vector3.UP,forward)
	var lift=1.-smoothstep(.0,.83,insertion) if insertion>0. else 0.
	var recoil=clampf(pull.y*9.,0.,1.)
	# Imported characters face +Z. The right knee folds beside the latch;
	# the other foot stays under the body as the free palm takes the load.
	var center=pin+frame*Vector3(.105-pull.x*.22,.174+lift*.22+recoil*.034,-.747-pull.z*.54)
	shift(eq,center-eq.world_pose(hips).origin)
	var from_rest=frame*rig.global_basis.orthonormalized().inverse()
	for i in [hips,spine]:
		var angle=.23 if i==hips else 1.22-lift*.37-recoil*.09
		var rest=(rig.global_transform*rig.get_bone_global_rest(i)).basis.orthonormalized()
		var turn=.13 if i==hips else .56-pull.x*.87
		eq.orient(i,Basis(Vector3.UP,turn)*Basis(frame.x,angle)*from_rest*rest)
	var target=pin+frame*Vector3(-.062-pull.x,.028+pull.y,.005-pull.z)+Vector3(.02,.33,-.06)*lift
	# Lean the remaining centimetres into the pull for shorter residents.
	# Resolve the legs only afterwards; neither the shoes nor the latch slide.
	var brace=pin+frame*Vector3(.465,-.13+lift*.24,-.35)
	lean(eq,eq.chains.right,target)
	lean(eq,eq.chains.left,brace)
	for side in ["right","left"]:
		var chain=eq.chains[side]
		if not chain.has("foot"): continue
		var right=side=="right"
		var ankle=pin+frame*(Vector3(-.071,-.096,-1.04) if right else Vector3(.48,-.132,-.64))
		var knee=frame*(Vector3(-.35,-1.,.55) if right else Vector3(.8,.45,1.))
		eq.bend(chain.thigh,chain.shin,chain.foot,ankle,knee)
		var flat=(rig.global_transform*rig.get_bone_global_rest(chain.foot)).basis.orthonormalized()
		eq.orient(chain.foot,Basis(frame.x,.63 if right else 0.)*from_rest*flat)
	place_hand(eq,"right",target,frame*Vector3(-.78,.12,-.55),frame*Vector3(.35,-.44,1.))
	place_hand(eq,"left",brace,frame*Vector3(.8,.28,-.7),forward)
	if descent>0.:
		# Pull the posed skeleton through the opening without relocating the
		# network capsule or sending a teleport through the collision floor.
		var roll=smoothstep(.02,.48,descent)
		var root: Transform3D=eq.world_pose(hips)
		var shaft=split.get_parent().global_position+Vector3(-.17,.31,.33)
		var fall=root.origin.lerp(shaft,roll)+Vector3.DOWN*2.65*smoothstep(.18,.94,descent)
		eq.orient(hips,Basis(frame.x,1.15*roll)*root.basis.orthonormalized())
		shift(eq,fall-root.origin)

func lean(eq,arm: Dictionary,target: Vector3):
	eq.reach_with_clavicle(arm,target)
	var shoulder: Vector3=eq.world_pose(arm.arm).origin
	var elbow: Vector3=eq.world_pose(arm.forearm).origin
	var reach=shoulder.distance_to(elbow)+elbow.distance_to(eq.world_pose(arm.hand).origin)
	var delta=target-shoulder
	if delta.length()>reach-.015: shift(eq,delta.normalized()*(delta.length()-reach+.015))

func shift(eq,offset: Vector3):
	var rig: Skeleton3D=eq.rig
	var parent=rig.get_bone_parent(hips)
	var base: Basis=rig.global_basis if parent<0 else eq.world_pose(parent).basis
	rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+base.inverse()*offset)

# While the patient is standing still, present the injury to one real
# nearby helper. The turn affects the visible rig only, never player aim.
func bedside(direction: Vector3,progress: float,self_wrap: bool):
	var dt=clampf(get_process_delta_time(),0.,.1)
	if direction.length_squared()>.01:
		var facing=direction.normalized()
		if attention==0.: toward=facing
		else: toward=toward.lerp(facing,minf(1.,dt*8.)).normalized()
	attention=move_toward(attention,1. if direction.length_squared()>.01 else 0.,dt*4.)
	working=self_wrap
	wrap=progress

func offer_arm(eq):
	var origin: Basis=eq.actor.global_basis.orthonormalized()
	var turn=Basis(Vector3.UP,origin.z.signed_angle_to(toward,Vector3.UP)*smoothstep(0.,1.,attention))
	eq.orient(hips,turn*eq.world_pose(hips).basis.orthonormalized())
	var frame=turn*origin
	var center: Vector3=eq.world_pose(spine).origin
	var wrist=center+frame*Vector3(.09,.10,.385)
	place_hand(eq,"right",wrist,frame*Vector3(-1,-.66,.55),frame*Vector3(1,.25,.13))
	var right=eq.chains.right
	var support: Vector3=eq.world_pose(right.forearm).origin.lerp(eq.world_pose(right.hand).origin,.55)
	var wave=sin(wrap*TAU*6.) if working else 0.
	var palm=support+frame*Vector3(.127+.028*wave,-.061,.035*wave)
	place_hand(eq,"left",palm,frame*Vector3(1,-1,.15),frame*Vector3(-1,.12,-.20),Vector3.UP)

func guard_arm(eq):
	var frame: Basis=eq.actor.global_basis.orthonormalized()
	var center: Vector3=eq.world_pose(spine).origin
	var wrist=center+frame*Vector3(.08,.085,.25)
	place_hand(eq,"right",wrist,frame*Vector3(-1,-1,.24),frame*Vector3(1,.44,.15))
	place_hand(eq,"left",wrist+frame*Vector3(-.073,-.057,.054),frame*Vector3(1,-1,.23),frame*Vector3(-1,.12,-.34),Vector3.UP)

func place_hand(eq,side: String,target: Vector3,pole: Vector3,digits: Vector3,palm: Vector3=Vector3.DOWN):
	var chain=eq.chains[side]
	eq.reach_with_clavicle(chain,target)
	eq.bend(chain.arm,chain.forearm,chain.hand,target,pole)
	var axis=digits.normalized()
	var normal=palm.slide(axis).normalized()
	var frame=Basis(normal,axis,normal.cross(axis))
	if eq.palms.has(side): eq.orient(chain.hand,frame*eq.palms[side].frame.inverse())

# Bone poses are temporary. Read the final skin callback, including the
# blend back into locomotion, so the bite cannot float beside the elbow.
func follow_arm():
	if not active or not is_instance_valid(equipment) or not is_instance_valid(wound): return
	if not equipment.chains.has("right"): return
	var arm=equipment.chains.right
	var elbow: Vector3=equipment.world_pose(arm.forearm).origin
	var wrist: Vector3=equipment.world_pose(arm.hand).origin
	var axis=(wrist-elbow).normalized()
	var face=(Vector3.UP+(split.global_position-elbow).slide(Vector3.UP).normalized()*.46 if trapped else Vector3.UP).slide(axis)
	if face.length_squared()<.025: face=equipment.actor.global_basis.z.slide(axis)
	face=face.normalized()
	var pose=Transform3D(Basis(axis.cross(face),axis,face),elbow.lerp(wrist,.62))
	if trapped:
		grip.global_transform=pose
		fingers.shoulder.global_position=equipment.world_pose(arm.arm).origin
		fingers.anchor(split)
	else:
		wound.global_transform=pose
		dressing.global_transform=pose.scaled_local(dressing.scale)
