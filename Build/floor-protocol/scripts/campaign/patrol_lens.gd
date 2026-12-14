extends "res://scripts/campaign/residential_mesh.gd"
## Forward is +Z for this machining pass. Dimensions in millimetres,
## measured from the centre of the imported, pivoting CCTV head.
const FRONT=Basis(Vector3.RIGHT,PI*.5)
const CASE=Color("d6d2bc")
const RUBBER=Color("1a2024")
const ALLOY=Color("828888")
const OCHRE=Color("e4973b")
const PUPIL=Color("0b131f")
const BLUE=Color("29627a")
static var trim: ArrayMesh
static var socket_ring: ArrayMesh

# Spring collar at the free end of each base. Its amber rim is visible
# overhead in the dark; the camera head replaces it when seated.
static func empty_socket(base: Node3D) -> MeshInstance3D:
	if not socket_ring:
		var s=load("res://scripts/campaign/patrol_lens.gd").new()
		s.turn(Vector3.ZERO,[Vector2(.046,.29),Vector2(.055,.298),Vector2(.055,.32),Vector2(.051,.324),Vector2(0,.324)],RUBBER,PAINT,32)
		s.turn(Vector3.ZERO,[Vector2(.056,.302),Vector2(.056,.321),Vector2(.052,.326),Vector2(.040,.326)],IVORY,GLAZE,32)
		s.turn(Vector3.ZERO,[Vector2(.019,.324),Vector2(.016,.33),Vector2(0,.33)],ALLOY,METAL,16)
		for i in 3:
			var point=Basis(Vector3.UP,i*TAU/3.)*Vector3(.029,.324,0)
			s.turn(point,[Vector2(.005,0),Vector2(.004,.004),Vector2(0,.004)],BRASS,METAL,8)
		socket_ring=s.bake()
		var guide=socket_ring.surface_get_material(1)
		guide.albedo_color=OCHRE
		guide.emission_enabled=true
		guide.emission=OCHRE
		guide.emission_energy_multiplier=.78
	var ring=MeshInstance3D.new()
	ring.name="Seat"
	ring.rotation.x=PI
	ring.mesh=socket_ring
	base.add_child(ring)
	return ring

func barrel(z: float,r: float,depth: float,c: Color,finish=METAL):
	turn(Vector3.ZERO,[Vector2(r,z),Vector2(r,z+depth-1),Vector2(r-1,z+depth),Vector2(0,z+depth)],c,finish,48,FRONT)

func machine():
	# A continuous rubber lip below the visor. Leave the lens centre
	# and its optical near plane free of the hood on every yaw.
	soft(Vector3(0,0,169),Vector3(155,4,155),13,RUBBER,PAINT,FRONT)
	barrel(168,54,4,ALLOY)
	barrel(172,50,4,RUBBER,PAINT)
	barrel(176,35,2,OCHRE)
	barrel(178,32,2,PUPIL)
	barrel(180,26,2,BLUE,GLAZE)
	barrel(182,21,2,PUPIL,GLAZE)
	for i in 18:
		var center=Basis(Vector3.BACK,TAU*i/18)*Vector3(0,42,176)
		turn(center,[Vector2(5,0),Vector2(4,1.5),Vector2(0,1.5)],ALLOY,METAL,10,FRONT)
		turn(center,[Vector2(3,1.5),Vector2(2,2.2),Vector2(0,2.2)],Color("583c39"),GLAZE,10,FRONT)
	for mark in [Vector3(-10,10,184),Vector3(-3,13,184)]:
		turn(mark,[Vector2(3,0),Vector2(2,1),Vector2(0,1)],Color("98dcee"),GLAZE,10,FRONT)
	for side in [-1,1]:
		for edge in [-1,1]:
			var screw=Vector3(66*side,66*edge,171)
			turn(screw,[Vector2(5,0),Vector2(4,2),Vector2(0,2)],ALLOY,METAL,10,FRONT)
			box(screw+Vector3.BACK*2,Vector3(6,1.5,1),RUBBER,PAINT,Basis(Vector3.BACK,.55*edge))
	# Weather guard, split seam, ridged heat sink and inspection stripes.
	soft(Vector3(0,96,4),Vector3(202,10,412),11,CASE)
	for side in [-1,1]:
		var wall=Basis(Vector3.BACK,side*PI*.5)
		soft(Vector3(side*96,0,-19),Vector3(177,7,339),12,CASE,PAINT,wall)
		box(Vector3(side*100,0,123),Vector3(2,175,13),OCHRE)
		box(Vector3(side*100,0,111),Vector3(2,175,3),RUBBER)
		for n in 8:
			soft(Vector3(side*100,23,-135+14*n),Vector3(65,3,8),3,RUBBER,PAINT,wall)
		soft(Vector3(side*100,-25,53),Vector3(38,3,90),4,RUBBER,PAINT,wall)
		for i in 13:
			var w=1+i%3
			box(Vector3(side*102,-25,20+i*5),Vector3(1,24,w),IVORY)
		for mark in [-1,1]:
			turn(Vector3(side*99,68*mark,-163),[Vector2(6,0),Vector2(5,3),Vector2(0,3)],ALLOY,METAL,8,wall)

static func fit(model: Node3D,portable=false):
	var head: MeshInstance3D
	for part in model.find_children("*","MeshInstance3D",true,false):
		if "assembled" in str(part.name) or "stick" in str(part.name):
			if portable: part.mesh=null
		elif "rectangular" in str(part.name): head=part
	if not head: return
	if not trim:
		var lathe=load("res://scripts/campaign/patrol_lens.gd").new()
		lathe.machine()
		trim=lathe.bake()
	var sleeve=MeshInstance3D.new()
	sleeve.name="WeatherSeal"
	head.add_child(sleeve)
	sleeve.mesh=trim
	sleeve.transform=Transform3D(Basis(Vector3.LEFT,Vector3.FORWARD,Vector3.DOWN).scaled(Vector3.ONE*.001),Vector3(0,-.109996,.096173))

static func carry(holder: Node3D,library):
	var model=library.instantiate("home/cctv")
	holder.add_child(model)
	holder.set_meta("asset_key","home/cctv")
	fit(model,true)
	model.rotation.x=-PI*.5
	var box=library.bounds(model)
	var factor=.23/box.size.z
	model.scale*=factor
	model.position=-box.get_center()*factor
