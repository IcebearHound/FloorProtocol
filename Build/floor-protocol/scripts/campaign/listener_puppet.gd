extends Node3D
## A single, local optical apparition. Only the player and pillow cameras
## see this layer; it is not an actor, a thermal source or an interaction.
const LAYER=1<<16
const SKIN=preload("res://assets/fieldwork/listener.png")
const MASK=preload("res://shaders/listener_mask.gdshader")
const SILK=preload("res://shaders/listener_silk.gdshader")
const HAND=preload("res://assets/fieldwork/listener/hand.res")
const COAT=preload("res://assets/fieldwork/listener/coat.res")
const LOCKS=preload("res://assets/fieldwork/listener/hair.res")
const FACE=preload("res://assets/fieldwork/listener/mask.res")
var head: MeshInstance3D
var coat: MeshInstance3D
var hair: MeshInstance3D
var thread: MeshInstance3D
var hands: Array[MeshInstance3D]=[]

func piece(parent: Node3D,shape: Mesh,label: String,kind=-1) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=label
	part.mesh=shape
	part.layers=LAYER
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.extra_cull_margin=.16
	part.set_meta("optical_only",true)
	var mat=ShaderMaterial.new()
	if kind<0:
		mat.shader=MASK
		mat.set_shader_parameter("skin",SKIN)
	elif kind==3:
		mat.shader=preload("res://shaders/listener_thread.gdshader")
	else:
		mat.shader=SILK
		mat.set_shader_parameter("fibre",SKIN)
		mat.set_shader_parameter("fabric",kind)
	part.material_override=mat
	parent.add_child(part)
	return part

func _init():
	name="UpstairsTenant"
	set_meta("optical_only",true)
	head=piece(self,FACE,"Face")
	hair=piece(head,LOCKS,"WetLocks",2)
	coat=piece(self,COAT,"SundayBest",0)
	hands=[piece(self,HAND,"Left",1),piece(self,HAND,"Right",1)]
	var yarn=CylinderMesh.new()
	yarn.height=.46
	yarn.top_radius=.0018
	yarn.bottom_radius=.001
	yarn.radial_segments=6
	yarn.rings=42
	thread=piece(self,yarn,"LooseStitch",3)
	hide()

# Origin at eye height, +Z points out from the wall. Keep the shoulders
# pinned to the fixture. Only the mask can turn to follow someone walking by.
func hang(at: Transform3D,eye: Vector3,age: float,roll: float,stare: float,jaw: float,light: float,jerk: float,extension: float):
	global_transform=at
	var ray=to_local(eye)
	var pan=clampf(atan2(ray.x,ray.z),-.8,.8)
	var nod=clampf(atan2(-ray.y,Vector2(ray.x,ray.z).length()),-.87,.87)
	var swivel=Basis(Vector3.UP,pan)*Basis(Vector3.RIGHT,nod)
	head.basis=swivel*Basis(Vector3.BACK,PI+roll)
	head.position=Vector3(.0025*sin(2.2*age),.0033*sin(3.7*age),.014+.007*cos(5.8*age))
	# Roll leaves the thread hanging. When the face tips back, carry the
	# short free length over the brow instead of cutting through the skull.
	thread.basis=Basis(Vector3.UP,pan)*Basis(Vector3.RIGHT,clampf(nod,-.43,0.))
	thread.position=head.transform*Vector3(.042,-.106-.014*jaw,.084)-thread.basis.y*.23
	thread.material_override.set_shader_parameter("clock",age)
	thread.material_override.set_shader_parameter("catch_up",jerk)
	coat.position=Vector3(0,.006,-.043)
	var skin=head.material_override
	skin.set_shader_parameter("clock",age)
	skin.set_shader_parameter("glance",Vector2(-pan*10.+sin(age*2.1)*2.,nod*9.))
	skin.set_shader_parameter("stare",stare)
	skin.set_shader_parameter("mouth",jaw)
	skin.set_shader_parameter("recoil",light)
	for part in [coat,hair,hands[0],hands[1]]:
		var fabric=part.material_override
		fabric.set_shader_parameter("clock",age)
		fabric.set_shader_parameter("reach",extension)
		fabric.set_shader_parameter("catch_up",jerk)
	for part in [head,coat,hair,hands[0],hands[1]]:
		part.material_override.set_shader_parameter("beam",light)
	show()

func grasp(which: int,knuckle: Vector3,fingers: float,tip: float,bend: float):
	var part=hands[which]
	var side=-1. if which==0 else 1.
	part.position=knuckle
	part.basis=(Basis(Vector3.RIGHT,bend)*Basis(Vector3.BACK,tip)).scaled_local(Vector3(side,1.,1.))
	part.material_override.set_shader_parameter("curl",fingers)

func spread(age: float,tension: float):
	for i in 2:
		var s=-1. if i==0 else 1.
		var t=age*2.1+float(i)*2.
		var x=.226+.017*sin(t)+.057*tension
		var y=.138+.055*s+.023*cos(t)-tension*.151
		var z=.022+.024*cos(t)+.045*tension
		grasp(i,Vector3(x*s,y,z),.32+.18*sin(t)+.37*tension,s*(.14+.05*cos(t)),.015+.05*sin(t))
