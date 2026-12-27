extends "res://scripts/campaign/linen_grip.gd"
## Short post-clip performance for the first flank. Same imported man's
## clothes, skin, joints and dimensions as on the street before the impact.
var joints={}
var rest={}
var lens: Vector3
var shadow: MeshInstance3D
var elapsed=0.
var duration=0.
var moving_at=-1.
var floor_y=0.

static func release(m):
	if not is_instance_valid(m): return
	m.active=false
	if is_instance_valid(m.shadow):
		m.shadow.hide()
		m.shadow.queue_free()
	m.queue_free()

static func follow(m,body,f: Dictionary,bot,bearing: float,age: float,cut: float):
	var state=f.get("world",{}).get("actors",{}).get("lure_flank_0",{})
	var duty=state.get("phase","") in ["flank_approach","wreck_wait"] and not state.get("chasing",false) and not state.has("tell")
	if age>=cut or f.event!="D4-04" or not duty or not is_instance_valid(body) or not body.visible or not bot.visible or not body.pursuit.swing.is_empty():
		release(m); return null
	var avatar=body.avatar
	if is_instance_valid(m) and m.rig!=avatar.skeleton:
		release(m); m=null
	if not is_instance_valid(m):
		m=new()
		m.prepare(avatar,body.original_collider,bot.shade.multimesh.mesh)
	m.elapsed=age
	m.duration=cut
	m.lens=bot.global_position+Vector3.UP*.18+Vector3.FORWARD.rotated(Vector3.UP,bearing)*.306
	# Do not pin the feet of a late walker, including a remote interpolant.
	var at=avatar.to_local(bot.global_position)
	m.active=not body.moving and not state.get("moving",false) and at.z>.66 and at.z<1.43 and absf(at.x)<.21 and absf(at.y)<.15
	if not m.active: m.moving_at=age
	m.shadow.visible=m.active
	return m

func prepare(avatar,collider: CollisionShape3D,contact: Mesh):
	bind(avatar)
	name="FlankInspection"
	# The attack clip advances the entire fitted model 20 cm. Measure the
	# imported bind soles BEFORE that advance, even on a mid-action load.
	var fit=avatar.model.get_meta("equipment_rest_transform")*avatar.Motion.local_transform(rig,avatar.model)
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag in ["hips","spine","chest","neck","head"]: joints[tag]=i
		if tag in ["hips","head","left_foot","right_foot"]: rest[i]=fit*rig.get_bone_global_rest(i)
	floor_y=collider.position.y-collider.shape.height*.5-.002
	shadow=MeshInstance3D.new()
	shadow.name="SoleWeight"; shadow.mesh=contact
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y=floor_y+.005
	shadow.scale=Vector3(.54,1.,.38)
	actor.add_child(shadow)

func brace(side: String,reach: float,close: float,lift: float):
	var arm=chains[side]
	var sign_x=1. if side=="left" else -1.
	var knee=actor.to_local(world_pose(arm.shin).origin)
	# Press the right hand against the bent knee. The other hand swings
	# forward, slowing short of the aiming glass rather than occluding it.
	var wrist=knee+Vector3(-.019,.115-.007*close+lift,-.046)
	var fingers=Vector3(.16,-.24,1.)
	var across=Vector3(.1,-1.,0.)
	if side=="left":
		var eye=actor.to_local(lens)
		wrist=Vector3(.398-(.117-.095*close)*reach,.471-.054*reach,minf(.315+.14*reach,eye.z-.142))
		fingers=Vector3(-.16-.14*reach,-1.,.29+.23*reach)
		across=Vector3(-1.,-.2,0.)
	bend(arm.arm,arm.forearm,arm.hand,actor.to_global(wrist),actor.global_basis*Vector3(sign_x*.63,-.44,-1.))
	fingers=fingers.normalized()
	across=across.slide(fingers).normalized()
	# On Character_03 both fingers lie along +Y, the two palms face
	# opposite Z axes. Calibration must not depend on a mid-strike join.
	orient(arm.hand,actor.global_basis*Basis(across,fingers,across.cross(fingers))*Basis(Vector3.UP,-sign_x*PI*.5))

func _process_modification_with_delta(_delta: float):
	var up=1.-smoothstep(duration-.72,duration,elapsed)
	var planted=up*smoothstep(moving_at,moving_at+.6,elapsed)
	if planted<=0.: return
	var recoil=smoothstep(0.,.36,elapsed)*(1.-smoothstep(.36,.88,elapsed))*planted
	var lower=smoothstep(.48,1.4,elapsed)*planted
	var peer=smoothstep(.65,1.56,elapsed)*planted
	var turn=smoothstep(1.68,2.09,elapsed)*(1.-smoothstep(2.41,2.98,elapsed))
	var reach=smoothstep(1.27,1.85,elapsed)*(1.-smoothstep(2.25,2.91,elapsed))
	var arm_source={}
	for arm in chains.values():
		for i in [arm.arm,arm.forearm,arm.hand]: arm_source[i]=world_pose(i).basis.orthonormalized()
	var hips=joints.hips
	var close=1.-smoothstep(.436,.61,actor.to_local(lens).z)
	var shift=Vector3(-.022*lower,-.126*recoil-.432*lower,.054*recoil-(.202+.092*close)*lower+.036*peer)
	var root=rig.get_bone_global_pose(hips)
	root.origin=rig.to_local(actor.to_global(rest[hips].origin+shift))
	rig.set_bone_global_pose(hips,root)
	for i in [hips,joints.spine,joints.chest]:
		var pitch=.742*lower+.17*recoil if i==hips else .304*peer
		orient(i,Basis(actor.global_basis.x.normalized(),pitch)*world_pose(i).basis.orthonormalized())

	for side in chains:
		var chain=chains[side]
		var ankle=rest[chain.foot]
		var x=1. if side=="left" else -1.
		var at=ankle.origin+Vector3.UP*floor_y*smoothstep(0.,.23,elapsed)*planted
		bend(chain.thigh,chain.shin,chain.foot,actor.to_global(at),actor.global_basis*Vector3(x*(.12+.27*lower),0.,1.))
		orient(chain.foot,actor.global_basis*ankle.basis.orthonormalized())
		var lift=.053*(1.-smoothstep(.48,1.,lower))+.052*(1.-smoothstep(.77,1.,planted))
		brace(side,reach,close,lift)
		# Retain the original attack arc before transferring weight.
		var take=smoothstep(.56,1.01,elapsed)*planted
		var target_pose={}
		for i in [chain.arm,chain.forearm,chain.hand]:
			target_pose[i]=world_pose(i).basis.orthonormalized()
		for i in [chain.arm,chain.forearm,chain.hand]:
			orient(i,arm_source[i].slerp(target_pose[i],take))

	var glance=smoothstep(.08,.65,elapsed)*planted
	var neck=world_pose(joints.neck)
	orient(joints.neck,Basis(actor.global_basis.x.normalized(),.31*glance*(1.-peer))*neck.basis.orthonormalized())
	var face=world_pose(joints.head)
	var target=actor.global_basis.inverse()*(lens-face.origin)
	var nod=atan2(-target.y,Vector2(target.x,target.z).length())+.107
	var yaw=clampf(atan2(target.x,target.z),-.5,.5)
	var stare=actor.global_basis*Basis.from_euler(Vector3(nod,yaw,.054-.34*turn))*rest[joints.head].basis.orthonormalized()
	# A fitted or network-interpolated avatar can carry a small scale.
	# Blend only rotations. The rig and its collision body keep their fit.
	orient(joints.head,face.basis.orthonormalized().slerp(stare.orthonormalized(),glance))
