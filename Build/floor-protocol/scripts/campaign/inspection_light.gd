extends "res://scripts/campaign/portable_mesh.gd"
## The inspection light retains the six-flat retail body, actual contact
## planes, 6 mm slide, lens datum and 200 mm length in every presentation.
const AXIS=Basis(Vector3.RIGHT,PI*.5)
const BLACK=Color("191d20")
const RUBBER=Color("313438")
const RIM=Color("bdbcb0")
const STEEL=Color("747b7b")
const OCHRE=Color("e7a345")
const SCRAPE=Color("f6d497")
static var shells={}
static var enamel: StandardMaterial3D

static func focus(lamp: SpotLight3D):
	preload("res://scripts/campaign/beam_optics.gd").setup(lamp)

# Open only the opaque flat front of the imported reflector. Work in the
# measured holder frame, not in the FBX's pre-rotated import coordinates.
static func bore(barrel: MeshInstance3D,holder: Node3D) -> ArrayMesh:
	var local=barrel.transform
	var ancestor=barrel.get_parent()
	while ancestor!=holder:
		local=ancestor.transform*local
		ancestor=ancestor.get_parent()
	var mesh=ArrayMesh.new()
	for surface_index in barrel.mesh.get_surface_count():
		var data=barrel.mesh.surface_get_arrays(surface_index)
		var points: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var old=data[Mesh.ARRAY_INDEX]
		if old==null: old=range(points.size())
		var triangles=PackedInt32Array()
		for i in range(0,old.size(),3):
			if (local*points[old[i]]).z<-.0998 and (local*points[old[i+1]]).z<-.0998 and (local*points[old[i+2]]).z<-.0998: continue
			triangles.append(old[i]); triangles.append(old[i+1]); triangles.append(old[i+2])
		data[Mesh.ARRAY_INDEX]=triangles
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		mesh.surface_set_material(surface_index,barrel.get_active_material(surface_index))
	return mesh

func collar(a,b,r,c: Color,finish=METAL,lip=.65):
	turn(Vector3.ZERO,[Vector2(r-4,a),Vector2(r-lip,a),Vector2(r,a+lip),
		Vector2(r,b-lip),Vector2(r-lip,b),Vector2(r-4,b)],c,finish,48,AXIS)

func reflector():
	# Returning the profile from the die toward the glass gives the cup
	# inward normals. Small changes of slope catch the six facet returns.
	turn(Vector3.ZERO,[Vector2(0,-80),Vector2(7,-80),Vector2(10,-81),
		Vector2(13,-83),Vector2(16,-86),Vector2(19,-90),Vector2(21,-94),
		Vector2(22,-98),Vector2(23,-99)],Color.WHITE,GLAZE,48,AXIS)
	collar(-99.3,-98.1,23.5,BLACK,PAINT,.23)
	collar(-100,-98.4,26.6,RIM,OXIDE,.36)
	# Alpha marks the ceramic LED seat instead of the aluminium cup.
	turn(Vector3.ZERO,[Vector2(0,-82),Vector2(4.6,-82),Vector2(5.6,-81),Vector2(5.6,-80)],Color(1,1,1,0),GLAZE,18,AXIS)
	box(Vector3(0,0,-82.1),Vector3(5,5,.32),OCHRE)
	for i in 6:
		var t=Basis(Vector3.BACK,PI*(i+.5)/3.)
		box(t*Vector3(0,24.6,-99.93),Vector3(2.3,1.35,.26),BLACK,PAINT,t)
		box(t*Vector3(0,30,-96.),Vector3(7.5,2.7,8.0),RUBBER,PAINT,t)

func optical_blank():
	turn(Vector3.ZERO,[Vector2(0,-99.85),Vector2(14,-99.69),Vector2(20,-99.53),
		Vector2(22.9,-99.34)],Color.WHITE,PAINT,48,AXIS)

func focus_ring():
	# Travel along a fine helix; a white index runs past the fixed scale.
	collar(-92,-76,31.,Color.WHITE,VULCANITE)
	for i in 36:
		var t=Basis(Vector3.BACK,i*TAU/36.)
		var rib=3.8 if i%3 else 4.1
		box(t*Vector3(0,31.,-84),Vector3(rib,1.8,12.),STEEL if i%3==0 else RUBBER,PAINT,t)
	collar(-76,-73,31.,RIM,OXIDE,.38)
	for i in 3:
		var t=Basis(Vector3.BACK,i*TAU/3.)
		box(t*Vector3(0,31.8,-83),Vector3(2.4,.65,13),SCRAPE,PAINT,t)

func machine():
	reflector()
	collar(-100,-97,30.,RIM)
	collar(-97,-72,28.9,STEEL,OXIDE,1.25)
	collar(-73.1,-64,28.8,OCHRE,PAINT)
	for i in 36:
		var t=Basis(Vector3.BACK,i*TAU/36.)
		var h=5 if i%3==0 else 3
		box(t*Vector3(0,28.87,-72.+h*.5),Vector3(1.5,.28,h),BLACK,PAINT,t)
	collar(-65,-51,27.,BLACK,PAINT)
	for i in 3: collar(-64+i*4,-61+i*4,29.6-i*.45,RIM,OXIDE)
	turn(Vector3.ZERO,[Vector2(26,-53),Vector2(27.2,-52),Vector2(21.4,-34),Vector2(20,-33)],Color.WHITE,BLUE,32,AXIS)
	for i in 12:
		var t=Basis(Vector3.BACK,i*TAU/12.)
		box(t*Vector3(0,24.3,-43),Vector3(3.2,2.,14),RIM,OXIDE,t*Basis(Vector3.RIGHT,.32))
	collar(-36,-32,22.25,BLACK,PAINT)
	# Six grippy inserts. Leave the contact plane of the palm unobstructed.
	for i in [0,1,2,4,5]:
		var t=Basis(Vector3.BACK,i*PI/3)
		soft(t*Vector3(0,17.9,27),Vector3(16.5,1.65,61),3,Color.WHITE,VULCANITE,t,.6)
		for j in 11:
			box(t*Vector3(0,18.8,2+5*j),Vector3(13.6,.65,1.8),BLACK,PAINT,t*Basis(Vector3.UP,-.16))
	# Slide switch, guard rails and two recessed slotted screws.
	soft(Vector3(0,18,-17),Vector3(19,4,29),3,STEEL,METAL)
	soft(Vector3(0,20,-17),Vector3(16.5,2.6,26),3,BLACK)
	for i in [-1,1]:
		var at=Vector3(0,21.2,-17+i*10.6)
		turn(at,[Vector2(2,0),Vector2(1.6,.54),Vector2(0,.54)],RIM,METAL,12)
		box(at+Vector3.UP*.55,Vector3(2.5,.25,.5),BLACK,PAINT,Basis(Vector3.UP,.7*i))
	# Cast alloy end plate; three scalloped protectors stand proud of the
	# switch. The recessed face remains visible from the player's wrist.
	collar(62,67,23.3,RIM,OXIDE)
	collar(67,72,23.9,BLACK,PAINT)
	collar(72,76.5,24.1,OCHRE,PAINT)
	collar(76.5,90,24.5,Color.WHITE,VULCANITE,1.4)
	for i in 30:
		var t=Basis(Vector3.BACK,i*TAU/30.)
		box(t*Vector3(0,24.6,83.),Vector3(2.45,1.95,10.),STEEL if i%3==0 else BLACK,PAINT,t)
	collar(89,95,24.2,Color.WHITE,OXIDE)
	turn(Vector3.ZERO,[Vector2(23,93),Vector2(24.2,94.2),Vector2(23,97),Vector2(21.2,99.8),
		Vector2(17,99.8),Vector2(16,98)],RIM,METAL,48,AXIS)
	for i in 3:
		var a=TAU*i/3.+.38
		var t=Basis(Vector3.BACK,a)
		fastener(t*Vector3(0,19.1,99.75),AXIS,1.31*a)
		for j in [-1,1]:
			var q=t*Basis(Vector3.BACK,.25*j)
			box(q*Vector3(0,19.2,99.9),Vector3(.7,2.4,.27),BLACK,PAINT,q)
		var slot=t*Basis(Vector3.BACK,PI/3.)
		box(slot*Vector3(0,23.45,95.),Vector3(11.,3.35,7.5),RUBBER,PAINT,slot)
		box(slot*Vector3(0,23.45,98.75),Vector3(7.,1.55,.27),BLACK,PAINT,slot)
	collar(98.9,100.4,17.3,Color.WHITE,BRONZE,.38)
	turn(Vector3.ZERO,[Vector2(16,99.7),Vector2(16,100.35),Vector2(0,100.35)],BLACK,PAINT,36,AXIS)
	collar(99.9,100.55,10.,STEEL,METAL,.22)
	turn(Vector3.ZERO,[Vector2(9.4,100.4),Vector2(8.7,100.9),Vector2(0,100.9)],Color.WHITE,VULCANITE,36,AXIS)
	for i in 21:
		var t=Basis(Vector3.BACK,i*2.39996)
		box(t*Vector3(0,28.86,-71+(i%4)),Vector3(1.3+i%3,.16,.43),SCRAPE,PAINT,t*Basis(Vector3.UP,.53*sin(i)))
	legend(Color("a5a491"),PAINT,100.95)

func legend(ink: Color,finish: int,z: float):
	for i in 22:
		var t=Basis(Vector3.BACK,.64+(TAU-1.28)*(i+.5)/22.)
		box(t*Vector3(0,5.55,z),Vector3(1.39,1.65,.22),ink,finish,t)
	box(Vector3(0,4.6,z),Vector3(1.75,6.8,.22),ink,finish)

func slider():
	soft(Vector3.ZERO,Vector3(13,3.4,11),2.5,OCHRE)
	for i in [-1,0,1]: box(Vector3(0,1.76,i*2.55),Vector3(10,.8,1.2),BRASS)

func dial(level: int):
	# Only the fixed bedside lamp has a draining cell. Never present a
	# fictitious charge on the handheld switch.
	var colour=Color("ffc685") if level==-1 else Color("ff5b34") if level<=1 else Color("86ebbb")
	for i in 32:
		var lit=level<0 or i<level*8
		var t=Basis(Vector3.BACK,TAU*(i+.5)/32.)
		var width=2.37 if i%8 not in [0,7] else 1.24
		box(t*Vector3(0,12.7,100.5),Vector3(width,1.87,.37),colour if lit else STEEL,GLAZE if lit else PAINT,t)
	legend(colour,GLAZE,101.16)
	box(Vector3(0,22.08,-25),Vector3(8,1.6,2),colour,GLAZE)
	if level!=0: box(Vector3(0,0,-82.38),Vector3(5,5,.2),Color("fff7de"),GLAZE)

static func fit(holder: Node3D,model: Node3D):
	var barrel=model.find_children("*","MeshInstance3D",true,false)[0]
	if shells.is_empty():
		var factory=load("res://scripts/campaign/inspection_light.gd")
		var s=factory.new(); s.machine(); shells.trim=s.bake()
		# Just the inside of the reflector returns light from the die. The
		# outside trim and the thin cover still take their light from the room.
		var cup=ShaderMaterial.new()
		cup.shader=preload("res://shaders/torch_reflector.gdshader")
		shells.trim.surface_set_material(s.sections.keys().find(GLAZE),cup)
		s=factory.new(); s.focus_ring(); shells.focus=s.bake()
		s=factory.new(); s.optical_blank(); shells.glass=s.glazing()
		shells.barrel=bore(barrel,holder)
		s=factory.new(); s.slider(); shells.switch=s.bake()
		for i in range(-1,5):
			s=factory.new(); s.dial(i); shells[i]=s.bake()
		enamel=barrel.get_active_material(0).duplicate()
		enamel.albedo_color=Color("d19b78")
		enamel.roughness=.56
	barrel.mesh=shells.barrel
	barrel.set_surface_override_material(0,enamel)
	part(holder,"Cover",shells.glass)
	part(holder,"Focus",shells.focus)
	part(holder,"Ferrule",shells.trim)
	part(holder,"Slider",shells.switch)
	part(holder,"Power",shells[-1])
	indicate(holder,false)

static func indicate(holder: Node3D,on: bool,seconds: float=-1.):
	var level=-1 if seconds<0. else clampi(ceili(seconds/300.),0,4)
	var index=level if on or seconds>=0. else -2
	if holder.get_meta("lamp_index",-3)==index and holder.get_meta("lamp_on",false)==on: return
	holder.set_meta("lamp_index",index)
	holder.set_meta("lamp_on",on)
	holder.get_node("Ferrule").set_instance_shader_parameter("die_on",1. if on else 0.)
	var indicator=holder.get_node("Power")
	indicator.visible=index!=-2
	indicator.mesh=shells[level]
	holder.get_node("Slider").position=Vector3(0,.022,-.020 if on else -.014)
