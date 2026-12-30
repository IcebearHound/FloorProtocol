extends "res://scripts/campaign/lost_architecture.gd"
## Night 07. The bonnet, side pillars and seat spacing belong to the
## same short wheelbase. +Z is the front, +X is the kerbside row.
const Stop=preload("res://scripts/campaign/lost_shelter.gd")
const Print=preload("res://scripts/campaign/forecourt_print.gd")
const Guest=preload("res://scripts/campaign/airless.gd")
const MIST=preload("res://assets/fieldwork/carriage_condensation.png")
const SIDE_PANE=preload("res://shaders/lost_coach_glass.gdshader")
const DECK=Color("244646")
const COAT=Color("196361")
const PARCHMENT=Color("c1b794")
const NICKEL=Color("bbc6bc")
const BELT=Color("df9d52")
const SEAL=Color("141b1d")
const TIRE=Color("292c2a")
const AXLE=3.28
const RADIUS=.475
const HALF=1.157
const PITCH=1.214
const LAMP_X=.81
const LAMP_Y=.903
const LAMP_Z=5.249
const SEATS=8
const TYRE=8
const ENAMEL=9

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(PAINT if finish in [TYRE,ENAMEL] else finish)
	if finish==TYRE:
		mat.albedo_texture=preload("res://assets/fieldwork/vulcanite.png")
		mat.albedo_color=Color(2.35,2.38,2.39)
		mat.uv1_scale=Vector3.ONE*1.67
		mat.uv1_triplanar=true
		mat.roughness=.73
	elif finish==ENAMEL:
		mat.albedo_texture=ZINC
		mat.albedo_color=Color(1.86,1.82,1.74)
		mat.uv1_scale=Vector3.ONE*.79
		mat.uv1_triplanar=true
		mat.roughness=.346
		mat.metallic=.257
	return mat

# A side service panel, one warm stripe and two strips of brightwork
# run around the nose. The step wells leave both real axles exposed.
func body():
	soft(Vector3(0,1.253,0),Vector3(2.314,.472,10.203),.192,COAT,ENAMEL,Basis.IDENTITY,.049)
	soft(Vector3(0,.696,0),Vector3(2.248,.674,10.187),.176,DECK,ENAMEL)
	soft(Vector3(0,.271,0),Vector3(2.121,.234,9.757),.156,SEAL,TYRE)
	soft(Vector3(0,1.514,0),Vector3(2.335,.127,10.24),.186,PARCHMENT,ENAMEL)
	soft(Vector3(0,1.433,0),Vector3(2.341,.038,10.254),.195,NICKEL,METAL)
	soft(Vector3(0,1.327,0),Vector3(2.335,.048,10.231),.188,BELT,GLAZE)
	soft(Vector3(0,1.174,0),Vector3(2.328,.041,10.231),.19,NICKEL,METAL)
	soft(Vector3(0,2.921,0),Vector3(2.342,.375,10.191),.217,PARCHMENT,ENAMEL,Basis.IDENTITY,.088)
	soft(Vector3(0,2.784,0),Vector3(2.398,.059,10.271),.206,DECK,METAL)
	soft(Vector3(0,3.128,0),Vector3(2.102,.124,9.815),.29,STEEL,METAL,Basis.IDENTITY,.06)
	soft(Vector3(0,3.24,-1.96),Vector3(1.51,.197,3.81),.207,ASH,METAL)
	for z in [-1.,-2.,-3.]:
		soft(Vector3(0,3.338,z),Vector3(1.22,.038,.75),.113,SOOT,METAL)
	for side in [-1,1]:
		# Pressed skirts stop on either side of the wheel openings.
		for s in [-1,1]:
			box(Vector3(side*1.133,.747,4.392*s),Vector3(.05,.594,1.01),COAT,ENAMEL)
			box(Vector3(side*1.144,.464,4.392*s),Vector3(.05,.062,1.01),NICKEL,METAL)
			box(Vector3(side*1.163,.68,4.33*s),Vector3(.039,.087,.21),ORANGE,LIT)
			rod(Vector3(0,.484,AXLE*s),Vector3(1.056*side,.484,AXLE*s),.106,SOOT)
		box(Vector3(1.126*side,.732,0),Vector3(.065,.603,5.349),COAT,ENAMEL)
		box(Vector3(1.156*side,.434,0),Vector3(.046,.068,5.385),STEEL,METAL)
		for i in 4:
			var panel=Vector3(1.16*side,.725,(i-1.5)*1.27)
			box(panel,Vector3(.023,.499,1.229),SEAL,TYRE)
			box(panel+Vector3(side*.016,0,0),Vector3(.018,.48,1.206),DECK,ENAMEL)
			box(panel+Vector3(side*.034,.154,0),Vector3(.024,.057,.164),SEAL)
			box(panel+Vector3(side*.047,.168,0),Vector3(.019,.029,.129),NICKEL,METAL)
			if i==0:
				for j in 5:
					box(panel+Vector3(side*.029,.042-.053*j,.0),Vector3(.021,.026,.895),SEAL)
		for z in [-4.914,4.914]:
			rod(Vector3(1.044*side,1.516,z),Vector3(1.044*side,2.79,z),.118,COAT,ENAMEL,16)
	for z in [-AXLE,AXLE]: wheels(z)
	for end in [-1,1]: box(Vector3(0,.506,5.043*end),Vector3(2.325,.177,.242),SEAL,TYRE)

func wheels(z: float):
	for side in [-1,1]:
		var centre=Vector3(1.043*side,RADIUS-.001,z)
		var out=Vector3.RIGHT*side
		# Brake rotor inside the rim; the pressed wheel is a moving part.
		rod(centre-out*.188,centre+out*.143,.232,ASH,METAL,28)
		box(centre+Vector3(0,-.131,-.528),Vector3(.331,.437,.034),SEAL,TYRE)
		box(centre+Vector3(0,-.291,-.547),Vector3(.304,.026,.017),STEEL,METAL)
		var arch=PackedVector3Array()
		for k in 17:
			var arc=PI*k/16.
			arch.append(centre+Vector3(side*.118,sin(arc)*.55,cos(arc)*.565))
		sweep(arch,.063,SEAL,TYRE)
		for k in arch.size(): arch[k]+=out*.051
		sweep(arch,.024,STEEL)
		# The near wall of the wheel well masks the steel floor pan.
		rod(centre+out*.026,centre+out*.089,.473,SEAL,TYRE,32)

func rim():
	var axial=Basis(Vector3.BACK,-PI*.5)
	turn(Vector3.ZERO,[Vector2(.277,-.158),Vector2(.407,-.155),Vector2(.455,-.126),
		Vector2(RADIUS,-.093),Vector2(RADIUS,.091),Vector2(.463,.123),
		Vector2(.431,.151),Vector2(.349,.168),Vector2(.316,.164),Vector2(.292,.151),
		Vector2(.282,.119),Vector2(.277,-.158)],TIRE,TYRE,40,axial)
	turn(Vector3.ZERO,[Vector2(.301,.133),Vector2(.304,.17),Vector2(.288,.188),
		Vector2(.265,.183),Vector2(.23,.148),Vector2(.128,.174),Vector2(.108,.207),
		Vector2(.077,.219),Vector2(0,.219)],STEEL,METAL,40,axial)
	turn(Vector3.ZERO,[Vector2(.295,.181),Vector2(.286,.194),Vector2(.274,.189)],NICKEL,METAL,40,axial)
	for i in 10:
		var axis=Basis(Vector3.RIGHT,i*TAU/10.)
		var vent=axis*Vector3(0,.211,0)
		rod(vent+Vector3.RIGHT*.145,vent+Vector3.RIGHT*.174,.037,SEAL,TYRE,12)
		var lug=axis*Vector3(0,.137,0)
		rod(lug+Vector3.RIGHT*.167,lug+Vector3.RIGHT*.202,.019,NICKEL,METAL,6)
		rod(lug+Vector3.RIGHT*.202,lug+Vector3.RIGHT*.208,.009,ASH,METAL,8)
	rod(Vector3.RIGHT*.205,Vector3.RIGHT*.227,.079,NICKEL,METAL,24)
	rod(Vector3.RIGHT*.227,Vector3.RIGHT*.235,.056,DECK,ENAMEL,24)
	box(Vector3(.167,.351,0),Vector3(.009,.039,.051),PARCHMENT,TYRE)

static func fit_axles(bus: Node3D,hubs: Array):
	var press=new()
	press.rim()
	var rim_mesh=press.bake()
	for side in [-1,1]:
		for z in [-AXLE,AXLE]:
			var pivot=Node3D.new()
			pivot.position=Vector3(1.043*side,RADIUS-.001,z)
			bus.add_child(pivot)
			var wheel=press.mount_mesh(pivot,"Wheel",rim_mesh,1,54.)
			if side<0: wheel.rotation.y=PI
			hubs.append(pivot)

func fascia():
	soft(Vector3(0,2.925,5.064),Vector3(2.047,.32,.165),.047,SEAL,METAL)
	box(Vector3(0,2.926,5.152),Vector3(1.938,.248,.018),Color("2d2417"),LIT)
	box(Vector3(0,1.612,4.873),Vector3(2.168,.098,.473),SEAL,TYRE)
	box(Vector3(0,2.171,5.049),Vector3(.064,1.155,.052),ASH,METAL)
	box(Vector3(0,1.065,5.121),Vector3(1.173,.556,.112),NICKEL,METAL)
	box(Vector3(0,1.066,5.178),Vector3(1.113,.492,.018),SEAL)
	for i in 7:
		box(Vector3(0,.851+i*.073,5.193),Vector3(1.01,.023,.027),STEEL,METAL)
	rod(Vector3(0,1.153,5.199),Vector3(0,1.153,5.236),.123,SEAL,METAL,24)
	rod(Vector3(0,1.153,5.23),Vector3(0,1.153,5.242),.084,BELT,GLAZE,24)
	soft(Vector3(0,.504,5.113),Vector3(2.395,.178,.206),.081,STEEL,METAL)
	box(Vector3(0,.627,5.223),Vector3(.517,.177,.027),SEAL)
	box(Vector3(0,.628,5.242),Vector3(.481,.149,.016),BELT,LIT)
	for side in [-1,1]:
		var pivot=Vector3(side*.557,1.59,5.117)
		var hinge=pivot+Vector3(.184,.342,.022)
		rod(pivot,hinge,.015,ASH)
		rod(hinge-Vector3(.399,.11,0.),hinge+Vector3(.319,.088,0.),.017,SEAL,TYRE)
		# Mirror brackets and chrome eyelids catch the stop light before
		# the empty seat behind the windscreen becomes legible.
		var hook=Vector3(side*1.399,2.773,5.258)
		tube([Vector3(side*1.054,2.744,4.885),hook,hook-Vector3.UP*.405],.023,STEEL)
		soft(hook-Vector3.UP*.473,Vector3(.237,.405,.138),.057,SEAL,METAL,Basis(Vector3.UP,side*.32),.048)
		var lamp=Vector3(side*LAMP_X,LAMP_Y,LAMP_Z)
		rod(lamp-Vector3.BACK*.199,lamp-Vector3.BACK*.046,.218,SEAL,METAL,24)
		rod(lamp-Vector3.BACK*.083,lamp-Vector3.BACK*.025,.182,NICKEL,METAL,24)
		rod(lamp-Vector3.BACK*.033,lamp,.149,Color("fff4cd"),LIT,24)
		# Fluted headlight lens, rain visor and recessed side indicator.
		for k in range(-4,5):
			var span=sqrt(.144*.144-k*k*.03*.03)
			var flute=lamp+Vector3(k*.03,0,.002)
			rod(flute-Vector3.UP*span,flute+Vector3.UP*span,.004,Color("dfd2aa"),GLAZE,6)
		var brim=PackedVector3Array()
		for k in 17:
			var arc=k*PI/16.
			brim.append(lamp+Vector3(.183*cos(arc),.18*sin(arc),-.005))
		sweep(brim,.018,NICKEL,METAL)
		soft(Vector3(side*.819,1.243,5.115),Vector3(.298,.128,.063),.031,SEAL,TYRE)
		box(Vector3(side*.819,1.243,5.147),Vector3(.257,.088,.044),ORANGE,LIT)
		box(Vector3(side*1.062,2.917,5.081),Vector3(.102,.095,.079),ORANGE,LIT)
		box(Vector3(side*.929,.995,-5.126),Vector3(.211,.407,.078),SIGNAL,LIT)
		box(Vector3(side*.929,1.239,-5.126),Vector3(.211,.063,.078),ORANGE,LIT)
		box(Vector3(side*.817,.479,5.215),Vector3(.155,.298,.119),SEAL,TYRE)
	# Driver's seat, empty, with a single loop of worn steering wheel.
	soft(Vector3(-.61,1.719,3.986),Vector3(.639,.933,.179),.068,SOOT,TYRE)
	var wheel=PackedVector3Array()
	var hub=Vector3(-.591,1.822,4.696)
	for i in 25: wheel.append(hub+Vector3(sin(TAU*i/24.)*.28,cos(TAU*i/24.)*.12,cos(TAU*i/24.)*.247))
	sweep(wheel,.023,SEAL,TYRE)
	rod(hub,hub-Vector3(0,.346,.09),.032,ASH)
	rod(hub-Vector3.RIGHT*.28,hub+Vector3.RIGHT*.28,.016,ASH)

static func seat_z(i: int) -> float:
	return ((SEATS-1)*.5-i)*PITCH

func cabin():
	# Black out the opposite row. Only the near panes reveal occupants.
	box(Vector3(-1.108,2.161,0),Vector3(.074,1.23,9.974),Color("1b2427"),TYRE)
	box(Vector3(0,2.161,-4.998),Vector3(2.183,1.176,.069),SEAL)
	box(Vector3(0,2.708,0),Vector3(2.243,.102,9.789),Color("485254"),METAL)
	rod(Vector3(.17,2.491,4.799),Vector3(.17,2.491,-4.799),.024,BELT)
	for i in SEATS+1:
		var at=Vector3(1.103,2.166,seat_z(i)+.5*PITCH)
		box(at,Vector3(.115,1.196,.126),SEAL,TYRE)
		box(at+Vector3.RIGHT*.058,Vector3(.029,1.2,.061),DECK,ENAMEL)
		if i==SEATS: continue
		var z=seat_z(i)
		# Recessed rubber gaskets, sliding vent, catches and a pull strap.
		for h in [1.613,2.521,2.705]:
			box(Vector3(HALF-.051,h,z),Vector3(.128,.075,PITCH-.081),SEAL,TYRE)
			box(Vector3(HALF+.009,h,z),Vector3(.037,.028,PITCH-.015),STEEL,METAL)
		for s in [-1,1]:
			box(Vector3(HALF-.022,2.156,z+s*.53),Vector3(.072,1.152,.029),STEEL,METAL)
			box(Vector3(HALF+.031,2.511,z+s*.399),Vector3(.027,.056,.115),NICKEL,METAL)
		box(Vector3(HALF-.008,2.61,z-.066),Vector3(.04,.178,.047),STEEL,METAL)
		soft(Vector3(.662,1.744,z-.404),Vector3(.67,.801,.116),.048,DECK,TYRE)
		rod(Vector3(.378,1.44,z-.383),Vector3(.378,2.237,z-.383),.023,STEEL)
		rod(Vector3(.378,2.237,z-.383),Vector3(.96,2.237,z-.383),.022,STEEL)
		if i%2==0:
			rod(Vector3(.17,2.491,z),Vector3(.17,2.343,z),.015,ASH)
			sweep(PackedVector3Array([Vector3(.17,2.351,z),Vector3(.17,2.196,z-.093),Vector3(.17,2.196,z+.093),Vector3(.17,2.351,z)]),.014,BELT)
		box(Vector3(-.338,2.636,z),Vector3(.148,.043,.977),Color("78a594"),LIT)
		rod(Vector3(-.119,1.47,z-.545),Vector3(-.119,2.681,z-.545),.021,STEEL)
		if i in [1,4,6]:
			var hammer=Vector3(HALF-.174,2.189,z+.52)
			box(hammer,Vector3(.052,.21,.041),CORD)
			rod(hammer+Vector3(0,.093,-.059),hammer+Vector3(0,.093,.059),.039,SIGNAL,GLAZE,8)

static func assemble(stage,kit,mist: ShaderMaterial,hubs: Array) -> Array:
	var bus=stage.bus
	var shell=new()
	await stage.split()
	shell.body()
	await stage.split()
	shell.fascia()
	await stage.split()
	shell.cabin()
	await stage.split()
	shell.mount(bus,"LastBus",1,54.)
	await stage.split()
	fit_axles(bus,hubs)
	Print.mount(bus,Vector3(0,2.927,5.17),Vector2(1.93,.247),Print.LANE,Print.BUS,0.,.91,54.)
	Print.mount(bus,Vector3(0,.627,5.255),Vector2(.48,.148),Print.LANE,Print.BUS_ID,0.,.12,33.)
	Print.mount(bus,Vector3(1.176,1.259,0.),Vector2(1.92,.131),Print.LANE,Print.NIGHT,PI*.5,.12,36.)
	await stage.split()
	var glass=ShaderMaterial.new()
	glass.shader=SIDE_PANE
	glass.set_shader_parameter("mist",MIST)
	Stop.panel(bus,"Front",Vector3(0,2.171,5.023),Vector2(2.143,1.181),glass)
	var riders=[]
	for i in SEATS:
		if i%2==0: await stage.split()
		var z=seat_z(i)
		Stop.panel(bus,"Rain",Vector3(HALF-.06,2.161,z),Vector2(1.12,1.129),glass,PI*.5)
		var rider=Guest.new()
		bus.add_child(rider)
		rider.build(1,true)
		rider.slip.hide()
		rider.position=Vector3(.716,.137,z)
		rider.pose(3.2,.14,.08,0.)
		riders.append(rider)
	for side in [-1,1]:
		var at=Vector3(side*LAMP_X,LAMP_Y,LAMP_Z)
		Stop.panel(bus,"Headlamp",at+Vector3.BACK*.087,Vector2(3.45,2.46),mist)
		var head=kit.light(bus,at+Vector3.BACK*.434,Color("ffe5b5"),0.,7.84)
		head.light_specular=.217
		stage.headlights.append(head)
	return riders

# Silent until the brakes catch. One movement, eight sight lines; even
# the person in the last window follows you as it rolls past.
static func turn_to_window(riders: Array,eye: Vector3,passing: float):
	var rise=smoothstep(.804,.986,passing)
	for rider in riders:
		var gaze=eye-rider.position
		var angle=atan2(gaze.x,gaze.z)
		rider.rotation.y=rise*PI*.403
		rider.head.rotation=Vector3(-.39+.376*rise,(angle-PI*.403)*rise,.086-.219*rise)
		Guest.Cast.pose(rider.head,.051+.287*rise,0.,.062*rise,.53)
