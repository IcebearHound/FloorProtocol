extends "res://scripts/campaign/rain_guest.gd"
## Character_Monster_03 is an unskinned A pose. Refit only this local copy.
## Both wrists solve to fixed contacts while the shoulders haul the head up.
const KEY="cast/psx/Character_Monster_03"
const Style=preload("res://scripts/style_motion.gd")
const Fingers=preload("res://shaders/rain_fingers.gdshader")
const Porcelain=preload("res://shaders/rain_porcelain.gdshader")
const Locks=preload("res://shaders/rain_tresses.gdshader")
const NECK=Vector3(0,1.664,.033)
const MOUTH=Vector3(0,1.739,.159)
const SHOULDER=Vector3(.168,1.55,-.036)
const ELBOW=Vector3(.352,1.273,-.074)
const WRIST=Vector3(.54,.998,.026)
const CUFF=Vector3(.004,.131,-.004)
const JOINTS=["back","head","left","left_forearm","right","right_forearm","left_cuff","right_cuff"]
var bones: Skeleton3D
var body: MeshInstance3D
var skin: ShaderMaterial
var hair: MeshInstance3D
var hands: Array[MeshInstance3D]=[]
var temple=Transform3D.IDENTITY
var mouth=Vector3.ZERO
var strain=0.
var searching=Style.take("inspect")

func piece(parent: Node3D,label: String,material: Material) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	optical(node)
	node.name=label
	node.mesh=cast_piece(label)
	node.material_override=material
	parent.add_child(node)
	return node

func dress() -> bool:
	if not fit(KEY,false): return false
	model.free()
	bones=Skeleton3D.new()
	add_child(bones)
	for joint in JOINTS: bones.add_bone(joint)
	body=piece(bones,"Torso",cloth)
	skin=ShaderMaterial.new()
	skin.shader=Porcelain
	skin.set_shader_parameter("wax",Wax)
	skin.set_shader_parameter("grain",Grain)
	var head=piece(bones,"Wax",skin)
	var shared=bones.create_skin_from_rest_transforms()
	for part in [body,head]:
		part.skin=shared
		part.skeleton=NodePath("..")
	var silk=ShaderMaterial.new()
	silk.shader=Locks
	hair=piece(self,"Waterlogged",silk)
	for i in 2:
		var palm=ShaderMaterial.new()
		palm.shader=Fingers
		palm.set_shader_parameter("fibre",Grain)
		palm.set_shader_parameter("wax",Wax)
		hands.append(piece(self,"Fingers",palm))
	return true

static func between(a: Vector3,b: Vector3,p: Vector3,q: Vector3) -> Transform3D:
	var turn=Basis(Quaternion(a.direction_to(b),p.direction_to(q)))
	turn=turn.scaled(Vector3.ONE*(p.distance_to(q)/a.distance_to(b)))
	return Transform3D(turn,p-turn*a)

func plant(i: int,knuckle: Vector3,curl: float,age: float,beam: float):
	var side=-1. if i==0 else 1.
	var mirror=Vector3(side,1.,1.)
	var hand=hands[i]
	var bent=.32+.105*cos(2.3*age+i*3.14)
	hand.position=knuckle-position-Vector3.BACK*.151*sin(bent)
	var angle=-side*(.258+.066*sin(2.*age+i))
	hand.basis=(Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,PI+bent)).scaled_local(mirror)
	var fingers=hand.material_override
	fingers.set_shader_parameter("curl",curl)
	fingers.set_shader_parameter("clock",age)
	fingers.set_shader_parameter("beam",beam)
	var pivot=SHOULDER*mirror
	var joint=ELBOW*mirror
	var tip=WRIST*mirror
	var target=hand.transform*CUFF
	var span=pivot.distance_to(target)
	var line=pivot.direction_to(target)
	var upper=SHOULDER.distance_to(ELBOW)
	var lower=ELBOW.distance_to(WRIST)
	var run=clampf((upper*upper-lower*lower+span*span)/maxf(.001,2.*span),.0,upper)
	var bend=Vector3(side*.68,-1.07,-1.13).slide(line).normalized()
	var elbow=pivot+line*run+bend*sqrt(maxf(.0,upper*upper-run*run))
	bones.set_bone_pose(2+2*i,between(pivot,joint,pivot,elbow))
	bones.set_bone_pose(3+2*i,between(joint,tip,elbow,target))
	var wrist=Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,PI+bent)
	bones.set_bone_pose(6+i,Transform3D(wrist,target-wrist*tip))
	strain=maxf(strain,span/(upper+lower))

func lean(eye: Vector3,age: float,watch: float,roll: float,beam: float):
	var ray=eye-position-NECK
	var yaw=clampf(atan2(ray.x,ray.z),-.79,.79)*watch
	var pitch=clampf(-atan2(ray.y,Vector2(ray.x,ray.z).length()),-.59,.39)*watch
	var turn=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch+.57*(1.-watch))*Basis(Vector3.BACK,roll)
	# Search with the captured neck and skull until the eyes find their
	# target. Leave the knuckles, sill and reveal timing in window space.
	var phase=fposmod(age/3.2,1.)
	var glance=Style.sample(searching.neck,phase)-searching.neck[0]
	glance+=Style.sample(searching.head,phase)-searching.head[0]
	turn*=Basis(Style.turn(glance*(1.-watch)))
	temple=Transform3D(turn,NECK-turn*NECK)
	bones.set_bone_pose(1,temple)
	mouth=position+temple*MOUTH
	# The roots turn with the skull. Long locks fall toward the ground.
	hair.transform=temple
	skin.set_shader_parameter("beam",beam)
	var silk=hair.material_override
	silk.set_shader_parameter("clock",age)
	silk.set_shader_parameter("drift",roll)
	silk.set_shader_parameter("beam",beam)
	cloth.set_shader_parameter("clock",age)
	cloth.set_shader_parameter("beam",beam)
	strain=0.
