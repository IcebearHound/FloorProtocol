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
	socket_detail(base,1)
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

const HEAD=Transform3D(Basis(Vector3(-.001,0,0),Vector3(0,0,-.001),Vector3(0,-.001,0)),Vector3(0,-.109996,.096173))
static var enclosure: ArrayMesh
var hardware=false
var millimetres=false

func surface(finish: int) -> StandardMaterial3D:
	var coat=super.surface(finish)
	if not hardware: return coat
	if finish in [METAL,PAINT]:
		if finish==METAL:
			coat.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
			coat.albedo_color=Color(1.31,1.34,1.36)
			coat.roughness=.384; coat.metallic=.5
		else:
			coat.albedo_texture=preload("res://assets/fieldwork/polyfoam.png")
			coat.albedo_color=Color(1.02,1.06,1.08)
			coat.roughness=.5
		coat.uv1_triplanar=true
		coat.uv1_scale=Vector3.ONE*(.0049 if millimetres else 4.9)
		coat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return coat

func mould():
	# Fit to the factory lens and 413 mm die. Keep the mount below the
	# camera and the narrow cap above the lens, clear of its actual cone.
	hardware=true; pose=HEAD
	soft(Vector3(0,0,-26),Vector3(181,354,184),31,CASE,PAINT,FRONT,6.)
	soft(Vector3(0,0,146),Vector3(182,17,185),29,RUBBER,PAINT,FRONT,3.)
	soft(Vector3(0,0,161),Vector3(185,17,186),29,CASE,PAINT,FRONT,4.)
	soft(Vector3(0,0,-200),Vector3(178,13,181),30,ALLOY,METAL,FRONT,4.)
	soft(Vector3(0,0,-204),Vector3(152,11,154),23,RUBBER,PAINT,FRONT,4.)
	# A captive terminal at the back, with the compression collar and
	# three weather-sealed slip rings of the mating socket underneath.
	turn(Vector3(0,-23,-221),[Vector2(0,0),Vector2(19,0),Vector2(27,6),Vector2(27,12),Vector2(30,16)],ALLOY,METAL,8,FRONT)
	rod(Vector3(0,-23,-220),Vector3(0,-23,-223),14.,RUBBER,PAINT,16)
	for j in 3:
		var p=Vector3(-22+j*22,34,-209)
		rod(p,p-Vector3.BACK*4,8.,BRASS,METAL,16)
		rod(p-Vector3.BACK*4,p-Vector3.BACK*5,5.,RUBBER,PAINT,12)
	turn(Vector3(0,0,-110),[Vector2(0,-97),Vector2(26,-97),Vector2(41,-95),Vector2(52,-88),Vector2(52,-82)],RUBBER,PAINT,32)
	for side in [-1.,1.]:
		for edge in [-1.,1.]:
			rod(Vector3(side*62,edge*60,-209),Vector3(side*62,edge*60,-215),6.,ALLOY,METAL,8)
		# Wrap the cooling ribs around the open end of the upper cover.
		for j in 3:
			var y=53+j*12
			soft(Vector3(side*92,y,-15),Vector3(7,5,263),3,CASE,PAINT)

func machine():
	hardware=true; millimetres=true
	# A continuous rubber lip below the visor. Leave the lens centre
	# and its optical near plane free of the hood on every yaw.
	soft(Vector3(0,0,169),Vector3(169,9,170),26,RUBBER,PAINT,FRONT,3.)
	barrel(168,54,4,ALLOY)
	barrel(172,50,5,RUBBER,PAINT)
	barrel(176,35,2,OCHRE)
	barrel(178,32,2,PUPIL)
	barrel(180,26,2,BLUE,GLAZE)
	turn(Vector3.ZERO,[Vector2(23,180),Vector2(22,183),Vector2(17,187),Vector2(9,188),Vector2(0,188)],PUPIL,GLAZE,40,FRONT)
	for side in [-1,1]:
		soft(Vector3(30*side,66,174),Vector3(29,2.5,7),3,RUBBER,PAINT,FRONT)
		box(Vector3(30*side,66,175.5),Vector3(21,3,1),OCHRE)
	for j in 7:
		box(Vector3((j-3)*9,-67,174),Vector3(5,13,1.6),ALLOY,METAL)
	for i in 18:
		var center=Basis(Vector3.BACK,TAU*i/18)*Vector3(0,42,176)
		turn(center,[Vector2(5,0),Vector2(4,1.5),Vector2(0,1.5)],ALLOY,METAL,10,FRONT)
		turn(center,[Vector2(3,1.5),Vector2(2,2.2),Vector2(0,2.2)],Color("583c39"),GLAZE,10,FRONT)
	for mark in [Vector3(-10,10,187),Vector3(-3,13,187)]:
		turn(mark,[Vector2(3,0),Vector2(2,1),Vector2(0,1)],Color("98dcee"),GLAZE,10,FRONT)
	for side in [-1,1]:
		for edge in [-1,1]:
			var screw=Vector3(66*side,66*edge,174)
			turn(screw,[Vector2(5,0),Vector2(4,2),Vector2(0,2)],ALLOY,METAL,10,FRONT)
			box(screw+Vector3.BACK*2,Vector3(6,1.5,1),RUBBER,PAINT,Basis(Vector3.BACK,.55*edge))
	# Rolled sunscreen with a brow, return, ribs and two real side rails.
	soft(Vector3(0,93,-9),Vector3(205,11,418),31,CASE,PAINT,Basis.IDENTITY,4.)
	soft(Vector3(0,89,192),Vector3(174,12,27),10,RUBBER,PAINT)
	for i in [-1.,1.]:
		soft(Vector3(84*i,98,-13),Vector3(8,9,337),4,CASE,PAINT)
		soft(Vector3(80*i,100,105),Vector3(21,9,44),8,ALLOY,METAL)
		box(Vector3(80*i,105,111),Vector3(13,2,4),RUBBER)
	# Ventilation slots sit in a recessed heat shield under the spine.
	for j in 11:
		var z=-147+j*17
		soft(Vector3(0,98.3,z),Vector3(86,2.5,7),3.,ALLOY,METAL)
		box(Vector3(1,100,z-1),Vector3(80,1.5,3),RUBBER)
	for side in [-1.,1.]:
		var wall=Basis(Vector3.BACK,side*PI*.5)
		soft(Vector3(side*91,21,-18),Vector3(127,10,340),23,CASE,PAINT,wall)
		soft(Vector3(side*96,18,112),Vector3(120,4,18),8.,OCHRE,PAINT,wall)
		box(Vector3(side*96,18,96),Vector3(3,107,3),RUBBER)
		for n in 8:
			soft(Vector3(side*96,24,-133+14*n),Vector3(59,5,8),3,RUBBER,PAINT,wall)
			box(Vector3(side*99,27,-133+14*n),Vector3(3,50,3),ALLOY,METAL)
		soft(Vector3(side*96,-7,36),Vector3(38,4,90),6,RUBBER,PAINT,wall)
		for i in 13:
			var w=1+i%3
			box(Vector3(side*98,-7,5+i*5),Vector3(1,24,w),IVORY)
		for y in [-21,65]:
			rod(Vector3(side*95,y,-161),Vector3(side*100,y,-161),6,ALLOY,METAL,8)
			box(Vector3(side*100,y,-161),Vector3(1,3,7),RUBBER)
		var lug=Vector3(side*88,-49,-68)
		soft(lug,Vector3(25,29,111),11,ALLOY,METAL,wall)
		soft(lug+Vector3(side*13,0,0),Vector3(17,4,78),7,RUBBER,PAINT,wall)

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
	if not enclosure:
		var shell=new()
		shell.mould()
		enclosure=shell.bake()
	# Retain the imported aiming pivot, lens, emitter and bracket tree.
	head.material_override=null
	for i in head.get_surface_override_material_count(): head.set_surface_override_material(i,null)
	head.mesh=enclosure
	var sleeve=MeshInstance3D.new()
	sleeve.name="WeatherSeal"
	head.add_child(sleeve)
	sleeve.mesh=trim
	sleeve.transform=HEAD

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

# The vendor riser and its embedded marker already carry aim. Only its
# exposed machining is added. +Y here runs from the support into the room.
static var riser: ArrayMesh

static func socket_detail(base: Node3D,layer: int):
	if base.has_node("SlipClutch"): return
	if not riser:
		var plate=new()
		plate.hardware=true
		plate.pedestal()
		riser=plate.bake()
	var cover=MeshInstance3D.new()
	cover.mesh=riser
	cover.layers=layer
	cover.name="SlipClutch"
	cover.rotation.x=PI
	cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(cover)

static func mounted(home: Node3D,layer: int):
	var parent=home.get_node("Gameplay")
	for base in parent.get_children():
		if str(base.name).begins_with("CameraSocket_"):
			var support=base.find_children("*","MeshInstance3D",true,false)
			if not support.is_empty(): socket_detail(base,support[0].layers if support[0].layers else layer)

func pedestal():
	var centre=Vector3.ZERO
	turn(centre,[Vector2(.101,0),Vector2(.108,.003),Vector2(.108,.01),Vector2(.105,.014),
		Vector2(.103,.041),Vector2(.097,.048),Vector2(.056,.049),Vector2(.049,.055),
		Vector2(.047,.07),Vector2(.041,.075),Vector2(.041,.112),Vector2(.04,.113)],
		CASE,PAINT,36)
	turn(centre,[Vector2(.105,.014),Vector2(.106,.017),Vector2(.106,.021),Vector2(.103,.023)],ALLOY,METAL,36)
	turn(centre,[Vector2(.043,.066),Vector2(.05,.068),Vector2(.05,.075),
		Vector2(.046,.079),Vector2(.046,.103),Vector2(.041,.107)],RUBBER,PAINT,28)
	for j in 4:
		var yaw=Basis(Vector3.UP,(j+.5)*PI*.5)
		var p=yaw*Vector3(.081,.048,0)
		rod(p-Vector3.UP*.004,p+Vector3.UP*.001,.012,RUBBER,PAINT,16)
		rod(p,p+Vector3.UP*.005,.008,ALLOY,METAL,12)
		for k in [0.,PI/2]: box(p+Vector3.UP*.005,Vector3(.011,.001,.002),RUBBER,PAINT,yaw*Basis(Vector3.UP,k))
	# Die-cast adjustment clutch, captive nut and freely turning post.
	turn(centre,[Vector2(.039,.105),Vector2(.052,.112),Vector2(.052,.13),
		Vector2(.054,.139),Vector2(.056,.169),Vector2(.05,.192),Vector2(.045,.211),
		Vector2(.041,.211)],CASE,PAINT,24)
	for side in [-1.,1.]:
		var p=Vector3(.041*side,.164,0)
		var axis=Vector3.RIGHT*side
		rod(p-axis*.008,p+axis*.015,.041,RUBBER,PAINT,24)
		rod(p+axis*.013,p+axis*.026,.035,ALLOY,METAL,24)
		rod(p+axis*.024,p+axis*.03,.028,CASE,PAINT,18)
		rod(p+axis*.026,p+axis*.035,.014,ALLOY,METAL,6)
		box(p+axis*.035,Vector3(.001,.003,.017),RUBBER,PAINT,Basis(Vector3.RIGHT,side*.4))
	turn(centre,[Vector2(.039,.209),Vector2(.042,.21),Vector2(.042,.249),Vector2(.044,.252),
		Vector2(.044,.265),Vector2(.039,.271)],ALLOY,METAL,26)
	for k in 4:
		var y=.227+k*.005
		turn(centre,[Vector2(.042,y),Vector2(.044,y+.001),Vector2(.044,y+.003),Vector2(.042,y+.004)],RUBBER,PAINT,24)
	turn(centre,[Vector2(.036,.266),Vector2(.044,.269),Vector2(.044,.277),Vector2(.054,.288),
		Vector2(.054,.3)],CASE,PAINT,24)
	turn(centre,[Vector2(.055,.286),Vector2(.055,.291),Vector2(.054,.292)],OCHRE,PAINT,24)
	var gland=Vector3(0,.043,.078)
	rod(gland,gland+Vector3.UP*.023,.015,RUBBER,PAINT,12)
	rod(gland+Vector3.UP*.011,gland+Vector3.UP*.02,.017,ALLOY,METAL,6)
	tube([gland,gland+Vector3.UP*.042,Vector3(0,.139,.096),Vector3(0,.174,.099),
		Vector3(0,.211,.091),Vector3(0,.254,.057),Vector3(0,.257,.036)],.006,RUBBER,PAINT)
	rod(Vector3(0,.25,.035),Vector3(0,.252,.061),.014,RUBBER,PAINT,12)
