extends "res://scripts/campaign/rain_guest.gd"
## The Wrapped V2 has its own lateral weight shifts and an asymmetric run.
## Drive those clips with the same clock as the street, not a second timer.
const KEY="cast/wrapper/MonsterPSX"
const IDLE="MonsterPSX_Rig|Idle_Watchful"
const WALK="MonsterPSX_Rig|Walk_Nervous"
const RUN="MonsterPSX_Rig|Run_Frantic"
const Puddle=preload("res://shaders/rain_puddle.gdshader")
var skeleton: Skeleton3D
var player: AnimationPlayer
var skin: MeshInstance3D
var floor_mark: MeshInstance3D
var pose=""
var base=Vector3.ZERO
var probes=[]
var joints={}
var head_id=-1
var heels=[Vector3.ZERO,Vector3.ZERO]
var wet_step=-1
var head=Vector3.ZERO

func dress() -> bool:
	skin=fit(KEY,true)
	if not skin: return false
	skeleton=skin.get_node_or_null(skin.skeleton) as Skeleton3D
	player=model.find_children("*","AnimationPlayer",true,false).front()
	if not skeleton or not player: return false
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for action in [IDLE,WALK,RUN]:
		if not player.has_animation(action): return false
	base=model.position
	skin.mesh=cast_piece("Bindings")
	head_id=skeleton.find_bone("head")
	if not foot_probes() or head_id<0: return false
	var quad=QuadMesh.new()
	quad.size=Vector2(1.91,2.14)
	floor_mark=MeshInstance3D.new()
	optical(floor_mark)
	floor_mark.mesh=quad
	var pool=ShaderMaterial.new()
	pool.shader=Puddle
	pool.set_shader_parameter("grain",Grain)
	floor_mark.material_override=pool
	add_child(floor_mark)
	model.show()
	return true

# The baked heel/toe supports carry the same weights as the visible feet.
# Only the short list of affected bone frames is evaluated on each step.
func foot_probes() -> bool:
	for i in 2:
		var contacts=skin.mesh.get_meta("sole_%d"%i,[])
		if contacts.is_empty(): return false
		for probe in contacts:
			for bind in probe.binds:
				if joints.has(bind): continue
				var id=skin.skin.get_bind_bone(bind)
				if id<0: id=skeleton.find_bone(skin.skin.get_bind_name(bind))
				if id<0: return false
				joints[bind]=id
		probes.append(contacts)
	return true

func feet(frame: Transform3D,plane: Vector3) -> Vector2:
	var poses={}
	for bind in joints:
		poses[bind]=frame*skeleton.get_bone_global_pose(joints[bind])*skin.skin.get_bind_pose(bind)
	var low=Vector2.INF
	for i in 2:
		for probe in probes[i]:
			var anchor=Vector3.ZERO
			for j in probe.binds.size():
				anchor+=(poses[probe.binds[j]]*probe.vertex)*probe.weights[j]
			var h=anchor.dot(plane)
			if h<low[i]:
				low[i]=h
				heels[i]=anchor
	return low

func listen(frame: Transform3D,beam: float,speed: float):
	# The native walk studies the pavement. It tips the blindfold up before
	# the feet accelerate, without cancelling the off-axis tilt of the run.
	var bone=skeleton.get_bone_global_pose(head_id)
	var rest=frame*skeleton.get_bone_global_rest(head_id)
	var face=(frame*bone*rest.affine_inverse()).basis.z.normalized()
	var align=Quaternion(face,Vector3(.0,-.102,1.).normalized())
	var turn=Quaternion.IDENTITY.slerp(align,beam*lerpf(.83,.27,smoothstep(.7,4.,speed)))
	var axes=frame.basis.orthonormalized()
	bone.basis=axes.inverse()*Basis(turn)*axes*bone.basis
	skeleton.set_bone_global_pose(head_id,bone)

func animate(dt: float,age: float,speed: float,beam: float,normal: Vector3,fade: float) -> bool:
	var clip=IDLE if speed<.12 else WALK if speed<2.02 else RUN
	var rate=.77+.29*beam if clip==IDLE else clampf(speed*.25,.75,1.58) if clip==RUN else clampf(speed*1.47,.66,1.87)
	if pose!=clip:
		player.play(clip,.18 if not pose.is_empty() else 0.)
		pose=clip
	if not player.is_playing(): player.play(clip)
	player.advance(dt*rate)
	model.position=base
	var frame=global_transform.affine_inverse()*skeleton.global_transform
	var plane=global_basis.inverse()*normal
	listen(frame,beam,speed)
	var low=feet(frame,plane)
	var floor_gap=minf(low[0],low[1])
	var flight=clampf(floor_gap-.058,.0,.066) if pose==RUN else 0.
	var fold=Vector3.UP*((flight-floor_gap-.003)/plane.y)
	model.position+=fold
	var lead=0 if low[0]<low[1] else 1
	var step=pose!=IDLE and lead!=wet_step and flight<.009
	if step: wet_step=lead
	head=frame*skeleton.get_bone_global_pose(head_id).origin+fold
	cloth.set_shader_parameter("beam",beam)
	cloth.set_shader_parameter("clock",age)
	cloth.set_shader_parameter("slip",(Vector3.UP*.131-global_basis.z*.188)*smoothstep(.06,5.,speed))
	cloth.set_shader_parameter("runoff",Vector4(global_position.x,global_position.y,global_position.z,fade))
	var center=(heels[0]+heels[1])*.5
	center.y=-(center.x*plane.x+center.z*plane.z)/plane.y
	floor_mark.transform=Transform3D(Basis(Quaternion(Vector3.UP,plane))*Basis(Vector3.RIGHT,-PI*.5),center+plane*.012)
	var pool=floor_mark.material_override
	pool.set_shader_parameter("spread",1.-fade)
	pool.set_shader_parameter("clock",age)
	pool.set_shader_parameter("beam",beam)
	for i in 2:
		var foot=floor_mark.transform.affine_inverse()*(heels[i]+fold)
		pool.set_shader_parameter("left" if i==0 else "right",foot)
	return step
