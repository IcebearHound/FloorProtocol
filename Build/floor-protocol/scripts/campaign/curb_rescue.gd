extends "res://scripts/campaign/linen_grip.gd"
## The woman on the kerb and the person at the fence share this gesture.
## +Z is toward the rescuer; the right arm offers its wrist, left braces.
var bones={}
var rise=0.
var breath=0.
var copy=false
var waiting=false
var helping=false
var cuff: Node3D
var contact_error=INF
var foot_error=INF
var brace_error=INF
var winch=Transform3D.IDENTITY
var hip_height=0.

func install(avatar,echo: bool):
	bind(avatar,Vector3(.157,1.045,.318))
	name="OutstretchedHand"
	copy=echo
	for i in rig.get_bone_count():
		bones[avatar.Motion.tag(rig.get_bone_name(i))]=i
	cache_palms()
	# One distinctive yellow hospital band with two black bars and a tab.
	var trim=preload("res://scripts/campaign/route_objects.gd").new()
	trim.turn(Vector3.ZERO,[Vector2(.03,-.025),Vector2(.041,-.024),Vector2(.039,.023),Vector2(.03,.024)],trim.SAFFRON)
	for y in [-.013,-.005]:
		trim.turn(Vector3.ZERO,[Vector2(.0415,y),Vector2(.0415,y+.004)],trim.INK)
	trim.soft(Vector3(.04,.009,0),Vector3(.006,.018,.03),.003,trim.IVORY)
	cuff=trim.mount(actor,"WardBand")

func _exit_tree():
	if is_instance_valid(cuff): cuff.queue_free()

# Move hips in rig space and solve against planted soles, without scaling
# shins or changing the collision capsule. Also used by the player leaning in.
static func lower_body(e,hips: int,shift: Vector3,feet: Dictionary) -> float:
	var rig3d=e.rig
	var parent=rig3d.get_bone_parent(hips)
	var frame=rig3d.global_basis if parent<0 else e.world_pose(parent).basis
	rig3d.set_bone_pose_position(hips,rig3d.get_bone_pose_position(hips)+frame.inverse()*shift)
	var error=0.
	for side in feet:
		var chain=e.chains[side]
		if not chain.has("foot") or not chain.has("shin") or not chain.has("thigh"): continue
		var original=e.world_pose(chain.foot)
		var goal=feet[side]
		var out=1. if side=="left" else -1.
		e.bend(chain.thigh,chain.shin,chain.foot,goal,e.actor.global_basis*Vector3(.34*out,1.,1.))
		e.orient(chain.foot,original.basis.orthonormalized())
		error=maxf(error,goal.distance_to(e.world_pose(chain.foot).origin))
	return error

func offer() -> Vector3:
	var at=Vector3(-.123,.743+.018*sin(breath),.413).lerp(Vector3(-.119,1.278,.397),rise)
	at.z+=.078*sin(rise*PI)
	return actor.to_global(at)

func _process_modification_with_delta(delta: float):
	if waiting or copy: reach_out()
	elif helping: push_bar(delta)
	var wrist=world_pose(chains.right.hand).origin
	var axis=world_pose(chains.right.forearm).origin.direction_to(wrist)
	cuff.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,axis)),wrist-axis*.06)

func push_bar(delta: float):
	if carried<.01:
		super._process_modification_with_delta(delta)
		return
	var frame=winch.basis
	var down=-frame.y
	orient(bones.spine,Basis(frame.x,.36)*world_pose(bones.spine).basis.orthonormalized())
	brace_error=0.
	for side in chains:
		var target=winch*Vector3(.148 if side=="left" else -.148,1.092,.315)
		reach_with_clavicle(chains[side],target)
		solve(side,target)
		orient_grip(side,Basis(down,frame.z,down.cross(frame.z)))
		brace_error=maxf(brace_error,world_pose(chains[side].hand).origin.distance_to(target))

func reach_out():
	var frame=actor.global_basis.orthonormalized()
	var lean=sin(rise*PI)
	if not copy:
		var feet={}
		for side in chains:
			var rest=actor.to_local(world_pose(chains[side].foot).origin)
			var start=Vector3(.218,.092,.474) if side=="left" else Vector3(-.291,.093,.779)
			feet[side]=actor.to_global(start.lerp(rest,smoothstep(0.,.88,rise)))
		foot_error=lower_body(self,bones.hips,frame*Vector3(0,-.924*(1.-rise),.109*lean),feet)
		hip_height=actor.to_local(world_pose(bones.hips).origin).y
		orient(bones.spine,Basis(frame.x,.078+.26*lean)*world_pose(bones.spine).basis.orthonormalized())
		var brace=Vector3(.39,.094,-.048).lerp(Vector3(.012,1.21,.245),rise)
		# Push off the pavement, then tuck the free hand across her ribs.
		brace.z+=.265*lean
		brace.y+=.175*lean
		brace.x+=.05*lean
		solve("left",actor.to_global(brace))
	else:
		solve("left",actor.to_global(Vector3(.012,1.21,.245)))
	var fold=smoothstep(.08,.69,rise)
	var fingers_in=-frame.x.rotated(frame.z,1.21*(1.-fold)+.13)
	var inward=-frame.z
	orient_grip("left",Basis(inward,fingers_in,inward.cross(fingers_in)))
	var tilt=Basis(frame.z,.14) if copy else Basis.IDENTITY
	orient(bones.head,tilt*Basis(frame.x,-.47*(1.-rise)-.23*lean-.08)*world_pose(bones.head).basis.orthonormalized())
	var at=offer()
	reach_with_clavicle(chains.right,at)
	solve("right",at)
	var grasp=smoothstep(.06,.42,rise)
	var turn=.46-.21*grasp
	var fingers=frame.z.rotated(frame.x,turn).rotated(frame.y,-.39*grasp)
	var up=frame.y.rotated(frame.x,turn).rotated(frame.y,-.39*grasp).rotated(fingers,.44*grasp)
	orient_grip("right",Basis(up,fingers,up.cross(fingers)))
	contact_error=world_pose(chains.right.hand).origin.distance_to(at)
