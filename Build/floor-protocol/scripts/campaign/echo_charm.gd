extends "res://scripts/campaign/prop_surface.gd"
## This fob appears only between the two ends of a call. It has no
## inventory entry, pickup or collision, and the three studs follow the reply.
const RED=Color("a9281e")
const THREAD=Color("da4e33")
const OXIDE=Color("544331")
const EDGE=Color("d39b46")
const ENAMEL=Color("733429")
const INK=Color("ffd694")
static var metal: ArrayMesh
static var lens: SphereMesh
static var bright: StandardMaterial3D

func strand(a: Vector2,b: Vector2,c: Vector2,d: Vector2,y: float):
	var start=a
	for i in range(1,27):
		var next=a.bezier_interpolate(b,c,d,i/26.)
		strip(start,next,4.3,y,y+3,RED)
		disc(next,2.12,y,y+3,RED,8)
		var edge=(next-start).orthogonal().normalized()
		strip(start+edge*1.4,next-edge*.85,1.1,y+3,y+3.5,THREAD)
		start=next

func faceplate() -> ArrayMesh:
	strand(Vector2(-8,-32),Vector2(-62,-52),Vector2(-62,56),Vector2(-23,38),-1)
	strand(Vector2(-23,38),Vector2(42,9),Vector2(1,56),Vector2(46,17),0)
	strand(Vector2(46,17),Vector2(69,-31),Vector2(4,-54),Vector2(-8,-32),-1)
	for layer in [[1.,2.,5.,OXIDE],[.975,5.,6.5,EDGE],[.896,6.5,7.1,ENAMEL]]:
		var path=PackedVector2Array()
		for pt in [Vector2(-17,-19),Vector2(-8,-29),Vector2(8,-29),Vector2(17,-19),Vector2(17,27),Vector2(13,31),Vector2(-13,31),Vector2(-17,27)]:
			path.append(pt*layer[0])
		slab(path,layer[1],layer[2],layer[3])
	disc(Vector2(0,-21),4,7,8,EDGE)
	disc(Vector2(0,-21),2.6,8,8.2,OXIDE)
	strip(Vector2(0,-22),Vector2(-6,-33),3,0,8.6,RED)
	for i in 3:
		disc(Vector2(-9+9*i,19),3.45,7,8,EDGE)
		disc(Vector2(-9+9*i,19),2.65,8,8.4,OXIDE)
	for j in [-1,1]:
		strip(Vector2(j*13,-10),Vector2(j*13,12),.65,7,7.5,EDGE)
	return finish()

static func make() -> Node3D:
	if metal==null:
		metal=new().faceplate()
		lens=SphereMesh.new(); lens.radius=.0023; lens.height=.0046
		bright=StandardMaterial3D.new(); bright.albedo_color=INK
		bright.emission_enabled=true; bright.emission=THREAD; bright.emission_energy_multiplier=3.
		lens.material=bright
	var fob=Node3D.new(); fob.name="BorrowedKey"
	var body=MeshInstance3D.new(); body.mesh=metal; fob.add_child(body)
	var number=Label3D.new(); number.name="Extension"; number.text="07"
	number.font=preload("res://scripts/registry_skin.gd").INDEX; number.font_size=68
	number.position=Vector3(0,.008,-.001); number.rotation.x=-PI*.5
	number.pixel_size=.00041; number.modulate=INK; number.outline_size=0
	fob.add_child(number)
	for i in 3:
		var stud=MeshInstance3D.new(); stud.mesh=lens
		fob.add_child(stud); stud.position=Vector3((i-1)*.009,.0085,.019)
	return fob

# The other end of the call is at floor level. Let the loop slip over
# the fingertips so the enamel face can be seen from below the palm.
static func hang(fob: Node3D,frame: Basis,points: PackedVector3Array,progress: float):
	var tip=points[0]
	for pt in points:
		if frame.z.dot(pt-tip)>0: tip=pt
	var body=fob.get_child(0)
	if not body.material_override:
		var enamel=metal.surface_get_material(0).duplicate()
		enamel.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		body.material_override=enamel
	var sway=.11*sin(progress*TAU*3.)
	var pendant=frame*Basis(Vector3.BACK,sway)*Basis(Vector3.RIGHT,1.92)
	pendant=pendant.scaled(Vector3.ONE*1.64)
	fob.global_transform=Transform3D(pendant,tip-pendant*Vector3(0,0,-.036))
	update(fob,progress)

static func update(fob: Node3D,progress: float):
	var number=fob.get_child(1)
	number.text="13" if progress>=2./3. else "07"
	for i in 3: fob.get_child(2+i).visible=progress*3>i
