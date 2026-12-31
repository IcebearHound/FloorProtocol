extends SkeletonModifier3D
## Run on the original passenger before the optional card grip. The bench
## and the eye use player axes (-Z forward); the fitted cast faces +Z.
const FLOOR=-.03
const EYE=1.235
const PITCH=-.22
const MEDIC=Vector3(.61,FLOOR,-.69)
const STAND_CLEAR=Vector3(1.44,FLOOR,-.69)
var eq
var rise:=0.
var receiving:=false
var pad:=0.
var hips:=-1
var spine:=-1
var rest:={}

static func eye(turn: float,pitch: float,standing: float) -> Vector3:
	var lean:=.13*smoothstep(.43,1.36,-pitch)
	var over_lap:=Vector3.FORWARD*(.052+.082*sin(PI*standing))*(1.-standing)
	return Vector3.UP*lerpf(EYE,1.64,standing)+over_lap+Vector3.FORWARD.rotated(Vector3.UP,turn)*lean

func bind(e,height: float) -> void:
	eq=e
	name="TrainSeatPose"
	pad=height
	# Measure the standing costume, never the root lowered by motion/seated.
	var model=e.actor.model
	var frame: Transform3D=model.get_meta("equipment_rest_transform",model.transform)
	if e.rig!=model: frame=frame*e.actor.Motion.local_transform(e.rig,model)
	for i in e.rig.get_bone_count():
		var role: String=e.actor.Motion.tag(e.rig.get_bone_name(i))
		if role=="hips": hips=i
		elif role=="spine": spine=i
		if not role.is_empty(): rest[i]=frame*e.rig.get_bone_global_rest(i)
	e.rig.add_child(self)

func detach() -> void:
	active=false
	queue_free()

func _process_modification_with_delta(_delta: float) -> void:
	if hips<0 or not is_instance_valid(eq) or not is_instance_valid(eq.player): return
	var p=eq.player
	var parent: int=eq.rig.get_bone_parent(hips)
	var frame: Basis=eq.rig.global_basis if parent<0 else eq.world_pose(parent).basis
	# The pelvis pivot sits above the underside of the clothed thighs.
	# Do not add the clip's fixed 58 cm drop to the measured pad height.
	var seated:=Vector3(0,pad+.164,.035)
	var at: Vector3=p.to_global(seated.lerp(Vector3.UP*rest[hips].origin.y,rise))
	var shift: Vector3=at-eq.world_pose(hips).origin
	eq.rig.set_bone_pose_position(hips,eq.rig.get_bone_pose_position(hips)+frame.inverse()*shift)
	if spine>=0:
		var lean:=.085*(1.-rise)+.27*sin(PI*rise)
		eq.orient(spine,Basis(p.global_basis.x,-lean)*eq.world_pose(spine).basis.orthonormalized())
	for side in eq.chains:
		var chain: Dictionary=eq.chains[side]
		if not (chain.has("thigh") and chain.has("shin") and chain.has("foot")): continue
		var sign_x: float=-signf(rest[chain.thigh].origin.x-rest[hips].origin.x)
		plant(p,chain,sign_x)
		# Never roll the receiving hand palm-down before the grip rolls it up.
		if receiving and side=="right": continue
		if eq.palms.has(side): rest_hand(p,chain,side,sign_x)

func plant(p,chain: Dictionary,s: float) -> void:
	var thigh: Vector3=rest[chain.thigh].origin
	var knee: Vector3=rest[chain.shin].origin
	var ankle: Transform3D=rest[chain.foot]
	var depth:=thigh.distance_to(knee)+.036+.032*s
	# Short shins leave the heel slightly raised, with the toe on the floor.
	var ground:=FLOOR*(1.-rise)+ankle.origin.y
	var lift:=clampf(pad+.065-ground-knee.distance_to(ankle.origin),0.,.065)*(1.-rise)
	var step:=Vector3(s*lerpf(.155,.11,rise),ground+lift,-depth*(1.-rise))
	eq.bend(chain.thigh,chain.shin,chain.foot,p.to_global(step),p.global_basis*Vector3(.11*s,.74,-1.))
	var flat: Basis=p.avatar.global_basis*Basis(Vector3.UP,-s*.10)*Basis(Vector3.RIGHT,asin(lift/.18))*ankle.basis.orthonormalized()
	eq.orient(chain.foot,flat)

func rest_hand(p,chain: Dictionary,side: String,s: float) -> void:
	# Anchor the heel on the solved thigh, fingers falling toward the knee.
	# The later handoff can lift one arm without moving the other.
	var socket: Vector3=p.to_local(eq.world_pose(chain.thigh).origin)
	var knee: Vector3=p.to_local(eq.world_pose(chain.shin).origin)
	var lap:=socket.lerp(knee,.49+.03*s)+Vector3(.043*s,.144,0)
	var hand: Transform3D=eq.world_pose(chain.hand)
	var pressure:=1.-smoothstep(.08,.8,rise)
	var target:=hand.origin.lerp(p.to_global(lap),pressure)
	eq.reach_with_clavicle(chain,target)
	eq.bend(chain.arm,chain.forearm,chain.hand,target,p.global_basis*Vector3(.63*s,-.74,.62))
	var fingers: Vector3=p.global_basis*Vector3(-.23*s,-.16,-1.).normalized()
	var down:=Vector3.DOWN.slide(fingers).normalized()
	var palm: Basis=Basis(down,fingers,down.cross(fingers))*eq.palms[side].frame.inverse()
	eq.orient(chain.hand,hand.basis.orthonormalized().slerp(palm,pressure))
