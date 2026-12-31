extends "res://scripts/campaign/linen_grip.gd"
## Only this 08 at B02. Work in the trolley's frame, with the same two
## loaded crates throughout. His right palm takes weight even as he turns.
const Load=preload("res://scripts/campaign/forecourt_supply.gd")
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Ground=preload("res://scripts/campaign/home_footprints.gd")
const STANCE={"left":Vector3(-.086,.0954,.842),"right":Vector3(.225,.0959,1.023)}
const PERIOD=6.8
# 08's fitted finger reaches the cap here with the metacarpals inclined.
# The two palm pads differ slightly in depth at the 52 mm rubber grip.
const TIP=Vector3(.0506,-.1765,-.0123)
# The imported 08 wrist frames point down the fingers (+Y), but their
# pad normals are opposite: +Z on the left and -Z on the right.
const LEFT_PALM=Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
const RIGHT_PALM=Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
const BRACE=Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
var cart: Node3D
var body={}
var rest=[]
var phase=0.
var alarm=0.
var last=-1.

func attach(avatar,returns: Node3D):
	cart=returns
	bind(avatar)
	name="MilkRound"
	var to_model=actor.global_basis.inverse()*rig.global_basis
	for i in rig.get_bone_count():
		var key=actor.Motion.tag(rig.get_bone_name(i))
		rest.append((to_model*rig.get_bone_global_rest(i).basis).orthonormalized())
		if not key.is_empty(): body[key]=i
	preload("res://scripts/campaign/palm_relief.gd").fit_worker(actor.detailed_face)
	plant()

func plant():
	# The ankles are planted on the slab, not at the +4 mm parking mark.
	var marks=Ground.new()
	# Keep a soft pool between the feet; only the heels and forefeet
	# receive the full fitted contact above the wet finish.
	marks.footprint(Vector3(.07,-.02,.852),Vector3(.6,.074,.55),Ground.Moving.BODY)
	for side in STANCE:
		var yaw=.102 if side=="left" else -.102
		var toe=Vector3.FORWARD.rotated(Vector3.UP,yaw)
		var at=STANCE[side]*Vector3(1,0,1)
		marks.footprint(at+toe*.074,Vector3(.201,.067,.353),Ground.Moving.SOLE,yaw)
		marks.footprint(at,Vector3(.15,.061,.15),Ground.Moving.BODY)
		marks.footprint(at+toe*.151,Vector3(.174,.061,.159),Ground.Moving.BODY)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=marks.poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,marks.poses[i])
		batch.set_instance_custom_data(i,Color(float(marks.shapes[i])/3.,0.,0.))
	var shade=ShaderMaterial.new()
	shade.shader=Ground.Moving.CONTACT
	shade.set_shader_parameter("fitted_base",true)
	shade.render_priority=1
	var node=MultiMeshInstance3D.new()
	node.name="ShoeContact"
	node.multimesh=batch
	node.visibility_range_end=12.
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	Ground.fit(cart,node,shade,1)

func present(now: float,alerted: bool):
	phase=fposmod(now,PERIOD)
	var elapsed=maxf(0.,now-last)
	last=now
	alarm=move_toward(alarm,1. if alerted else 0.,elapsed*(1.16 if alerted else .87))

func wrist(side: String,goal: Vector3,pad: Basis,pole: Vector3):
	var arm=chains[side]
	var aim=cart.to_global(goal)
	var target=cart.global_basis*pad
	bend(arm.arm,arm.forearm,arm.hand,aim,cart.global_basis*pole)
	# Share the pronation with the forearm instead of wringing the cuff.
	var elbow=world_pose(arm.forearm)
	var palm=world_pose(arm.hand)
	var axis=(palm.origin-elbow.origin).normalized()
	var socket=RIGHT_PALM if side=="right" else LEFT_PALM
	var before=palm.basis.orthonormalized()*socket.x
	var roll=before.slide(axis).signed_angle_to(target.x.slide(axis),axis)
	orient(arm.forearm,Basis(axis,roll*.64)*elbow.basis.orthonormalized())
	orient(arm.hand,target*socket.inverse())

func glance(frame: Basis,cap: Vector3,turn: float):
	var head=world_pose(body.head)
	var near=frame.inverse()*(cart.to_global(cap)-head.origin)
	var far=frame.inverse()*(cart.to_global(Sheet.BAY-Sheet.BOTTLES)-head.origin)
	var yaw=lerpf(clampf(atan2(near.x,near.z),-.63,.63),atan2(far.x,far.z),turn)
	var pitch=lerpf(minf(1.30,atan2(-near.y,Vector2(near.x,near.z).length())),atan2(-far.y,Vector2(far.x,far.z).length()),turn)
	orient(body.head,frame*Basis.from_euler(Vector3(pitch,yaw,0))*rest[body.head])
	var face=actor.detailed_face
	if is_instance_valid(face) and face.mesh.has_meta("lip_socket"):
		var lip=world_pose(body.head)*face.mesh.get_meta("lip_socket")
		var point=head.origin+frame*near.lerp(far.normalized()*near.length(),turn)
		var ray=lip.affine_inverse()*point-Vector3(0,.067,-.013)
		var eyes=ray.normalized()*7.
		face.set_instance_shader_parameter(&"offer",Vector4(clampf(eyes.x,-2.55,2.55),clampf(eyes.y,-2.1,1.4),0.,.33*(1.-turn)/maxf(.56,ray.length())))

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(cart) or not actor.is_visible_in_tree() or actor.animation_sleeping: return
	# Lift before crossing the 122 mm bottle pitch. Read the next row in
	# the longer pause; the eyes lead the shoulder when the call arrives.
	var first=smoothstep(.14,.94,phase)*(1.-smoothstep(1.47,2.04,phase))
	var second=smoothstep(2.31,2.99,phase)*(1.-smoothstep(3.97,4.85,phase))
	var column=smoothstep(1.57,2.82,phase)*(1.-smoothstep(5.25,6.74,phase))
	var hold=smoothstep(.12,1.,alarm)
	var lift=(1.-first-second)*(1.-hold)
	var shift=(1.-hold)*(1.-column)
	var cap=Load.near_cap(0).lerp(Load.near_cap(1),column)
	var scan=smoothstep(4.,5.18,phase)*(1.-smoothstep(5.38,6.7,phase))
	var lean=1.02-.16*lift-.41*hold+.011*sin(phase*TAU*2./PERIOD)
	var frame=cart.global_basis*Basis(Vector3.UP,PI)
	var hips=Vector3(.054-.023*shift+.018*hold,.95+.017*lift+.035*hold,.89+.025*lift+.034*hold)
	# Clear only this modifier's transient poses, including toe and finger
	# joints. Solve both planted chains after the idle clip's root motion.
	for i in rig.get_bone_count(): rig.reset_bone_pose(i)
	var parent=rig.get_bone_parent(body.hips)
	var root=world_pose(parent) if parent>=0 else rig.global_transform
	rig.set_bone_pose_position(body.hips,root.affine_inverse()*cart.to_global(hips))
	orient(body.hips,frame*Basis(Vector3.RIGHT,.49*lean)*rest[body.hips])
	orient(body.spine,frame*Basis(Vector3.RIGHT,.74*lean)*rest[body.spine])
	var middle=rig.get_bone_parent(body.chest)
	var chest=frame*Basis.from_euler(Vector3(lean,.084*shift-.15*hold,.033*shift))
	orient(middle,chest*rest[middle])
	orient(body.chest,chest*rest[body.chest])
	for side in chains:
		var leg=chains[side]
		var s=-1. if side=="left" else 1.
		bend(leg.thigh,leg.shin,leg.foot,cart.to_global(STANCE[side]),cart.global_basis*Vector3(.235*s,0,-1))
		orient(leg.foot,frame*Basis(Vector3.UP,-.102*s)*rest[leg.foot])
	glance(frame,cap+Vector3(.14,0,-.115)*scan,smoothstep(0.,.64,alarm))
	var rail=Basis(Vector3.RIGHT,-.38)*BRACE
	wrist("right",Load.PUSH_RAIL+Vector3(.175,.0955,.058),rail*Basis(Vector3.UP,.20),Vector3(.73,-.55,.73))
	var reach=cap-TIP+Vector3(-.022,.117,.024)*lift
	var grip=Load.PUSH_RAIL+Vector3(-.165,.099,.058)
	var goal=reach.lerp(grip,hold)+Vector3(-.022,.139,-.04)*sin(PI*hold)
	var down=Basis.from_euler(Vector3(.15,-.34,0))*Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.FORWARD)
	var pad=down.slerp(rail*Basis(Vector3.UP,-.20),hold)
	wrist("left",goal,pad,Vector3(-.78,.18-.73*hold,-.61+1.34*hold))
