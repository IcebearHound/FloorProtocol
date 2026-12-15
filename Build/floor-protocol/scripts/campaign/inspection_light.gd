extends "res://scripts/campaign/residential_mesh.gd"
## Fittings for the shop's six-sided inspection lamp. Coordinates are in
## millimetres on the imported 200 mm body. Keep the original lens, underside
## grip and painted shell; all views mount the same fittings in that space.
const AXIS=Basis(Vector3.RIGHT,PI*.5)
const BLACK=Color("191d20")
const RUBBER=Color("313438")
const RIM=Color("aaaba0")
const STEEL=Color("606663")
const OCHRE=Color("df9237")
const SCRAPE=Color("e2c69a")
static var shells={}
static var enamel: StandardMaterial3D
static var lens: GradientTexture2D

static func focus(lamp: SpotLight3D):
	# Shape the existing cone rather than adding an unshadowed halo through
	# closed doors. Compatibility uses the native angular falloff alone.
	lamp.light_color=Color("fff1dd")
	lamp.light_energy=1.32
	lamp.light_specular=.32
	lamp.spot_attenuation=.72
	lamp.spot_angle_attenuation=.46
	lamp.shadow_bias=.028
	lamp.shadow_normal_bias=.52
	lamp.shadow_blur=1.28
	if RenderingServer.get_current_rendering_method()!="forward_plus": return
	if not lens:
		var falloff=Gradient.new()
		falloff.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.98),Color(1,1,1,.78),Color(1,1,1,.42),Color(1,1,1,0)])
		falloff.offsets=PackedFloat32Array([0.,.25,.5,.76,1.])
		falloff.interpolation_mode=Gradient.GRADIENT_INTERPOLATE_CUBIC
		lens=GradientTexture2D.new(); lens.gradient=falloff
		lens.fill=GradientTexture2D.FILL_RADIAL
		lens.fill_from=Vector2(.5,.5); lens.fill_to=Vector2(1.,.5)
		lens.width=256; lens.height=256
	lamp.light_projector=lens

func collar(a,b,r,c: Color,finish=METAL,lip=.65):
	turn(Vector3.ZERO,[Vector2(r-4,a),Vector2(r-lip,a),Vector2(r,a+lip),
		Vector2(r,b-lip),Vector2(r-lip,b),Vector2(r-4,b)],c,finish,36,AXIS)

func teeth(a,b,r,n,c: Color):
	for i in n:
		var t=Basis(Vector3.BACK,i*TAU/n)
		box(t*Vector3(0,r,(a+b)*.5),Vector3(PI*r/n,1.1,b-a),c,PAINT,t)

func machine():
	# Bezel, impact ribs, worn enamel and spun metal behind the reflector.
	collar(-100,-97,29.3,RIM)
	collar(-97,-76,30.,RUBBER,PAINT,1.5)
	teeth(-95,-78,30.,42,BLACK)
	collar(-77,-74,28.7,RIM)
	collar(-73.8,-66,28.2,OCHRE,PAINT)
	collar(-66,-64,28.,BLACK)
	collar(-62,-59,27.9,STEEL)
	collar(-57,-54,27.6,STEEL)
	turn(Vector3.ZERO,[Vector2(26,-53),Vector2(27.2,-52),Vector2(21.4,-34),Vector2(20,-33)],STEEL,METAL,32,AXIS)
	collar(-36,-32,22.25,BLACK,PAINT)
	# Six grippy inserts. Leave the contact plane of the palm unobstructed.
	for i in [0,1,2,4,5]:
		var t=Basis(Vector3.BACK,i*PI/3)
		soft(t*Vector3(0,17.9,27),Vector3(16.5,1.65,61),3,RUBBER,PAINT,t,.6)
		for j in 11:
			box(t*Vector3(0,18.8,2+5*j),Vector3(13.6,.65,1.8),BLACK,PAINT,t*Basis(Vector3.UP,-.16))
	# Slide switch, guard rails and two recessed slotted screws.
	soft(Vector3(0,18,-17),Vector3(19,4,29),3,STEEL,METAL)
	soft(Vector3(0,20,-17),Vector3(16.5,2.6,26),3,BLACK)
	for i in [-1,1]:
		var at=Vector3(0,21.2,-17+i*10.6)
		turn(at,[Vector2(2,0),Vector2(1.6,.54),Vector2(0,.54)],RIM,METAL,12)
		box(at+Vector3.UP*.55,Vector3(2.5,.25,.5),BLACK,PAINT,Basis(Vector3.UP,.7*i))
	# Endcap: dark retaining collar, bright witness stripe and recessed button.
	collar(62,67,23.3,STEEL)
	collar(67,72,23.9,BLACK,PAINT)
	collar(72,76.5,24.1,OCHRE,PAINT)
	collar(76.5,90,24.5,RUBBER,PAINT,1.4)
	teeth(78,89,24.4,36,BLACK)
	turn(Vector3.ZERO,[Vector2(23,89),Vector2(24,90),Vector2(22,95),Vector2(18,100),
		Vector2(16,100),Vector2(15,98)],STEEL,METAL,36,AXIS)
	turn(Vector3.ZERO,[Vector2(16,99.7),Vector2(16,100.3),Vector2(0,100.3)],BLACK,PAINT,36,AXIS)
	collar(99.9,100.6,14.6,RIM,METAL,.22)
	for i in 21:
		var t=Basis(Vector3.BACK,i*2.39996)
		box(t*Vector3(0,28.24,-72+(i%4)),Vector3(1.3+i%3,.16,.43),SCRAPE,PAINT,t*Basis(Vector3.UP,.53*sin(i)))

func slider():
	soft(Vector3.ZERO,Vector3(13,3.4,11),2.5,OCHRE)
	for i in [-1,0,1]: box(Vector3(0,1.76,i*2.55),Vector3(10,.8,1.2),BRASS)

func dial(level: int):
	# Handheld has a switch, not a charge meter. Only a fixed bedside light
	# has a draining cell. Its four arcs go dark with the actual reserve.
	var colour=Color("ffa65d") if level==-1 else Color("ff5b34") if level<=1 else Color("86ebbb")
	for i in 32:
		var lit=level<0 or i<level*8
		var t=Basis(Vector3.BACK,TAU*(i+.5)/32.)
		var width=2.44 if level<0 or i%8 not in [0,7] else 1.25
		box(t*Vector3(0,12.1,100.85),Vector3(width,2.2,.37),colour if lit else STEEL,GLAZE if lit else PAINT,t)
	for i in 20:
		var t=Basis(Vector3.BACK,.64+(TAU-1.28)*(i+.5)/20.)
		box(t*Vector3(0,5.8,100.55),Vector3(1.52,2.,.39),colour,GLAZE,t)
	box(Vector3(0,5,100.55),Vector3(2.,7,.39),colour,GLAZE)
	box(Vector3(0,22.08,-25),Vector3(8,1.6,2),colour,GLAZE)

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish==GLAZE: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func part(holder: Node3D,id: String,shape: ArrayMesh):
	var node=MeshInstance3D.new()
	node.name=id; node.mesh=shape; node.scale=Vector3.ONE*.001
	holder.add_child(node)
	return node

static func fit(holder: Node3D,model: Node3D):
	var barrel=model.find_children("*","MeshInstance3D",true,false)[0]
	if shells.is_empty():
		var factory=load("res://scripts/campaign/inspection_light.gd")
		var s=factory.new(); s.machine(); shells.trim=s.bake()
		s=factory.new(); s.slider(); shells.switch=s.bake()
		for i in range(-1,5):
			s=factory.new(); s.dial(i); shells[i]=s.bake()
		enamel=barrel.get_active_material(0).duplicate()
		enamel.albedo_color=Color("d19b78")
		enamel.roughness=.56
	barrel.set_surface_override_material(0,enamel)
	part(holder,"Ferrule",shells.trim)
	part(holder,"Slider",shells.switch)
	part(holder,"Power",shells[-1])
	indicate(holder,false)

static func indicate(holder: Node3D,on: bool,seconds: float=-1.):
	var level=-1 if seconds<0. else clampi(ceili(seconds/300.),0,4)
	var index=level if on or seconds>=0. else -2
	if holder.get_meta("lamp_index",-3)==index: return
	holder.set_meta("lamp_index",index)
	var indicator=holder.get_node("Power")
	indicator.visible=index!=-2
	indicator.mesh=shells[level]
	holder.get_node("Slider").position=Vector3(0,.022,-.020 if on else -.014)
