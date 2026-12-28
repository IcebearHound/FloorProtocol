extends Node3D
## A02, in metres from HouseA. The room is a second, quiet record of the
## walk home. A guest never needs to have been online for the previous days.
const Bench=preload("res://scripts/campaign/residential_mesh.gd")
const LANE=preload("res://assets/threshold_lane/crossing.png")
const BLOCK=preload("res://shaders/lantern_print.gdshader")
const PANEL=Color("42615a")
const PINE=Color("637c6e")
const EDGE=Color("af8a53")
const DARK=Color("48332a")
const OAK=Color("875639")
const CARMINE=Color("b72619")
const FRAME=Vector3(5.824,2.786,4.764)
const HANGER=Vector3(-.559,2.172,5.477)
const FACE=Basis(Vector3.RIGHT,PI*.5)
const OUT=Basis(Vector3.UP,PI*.5)
const IN=Basis(Vector3.UP,-PI*.5)
const WALKS=[
	Vector3.ZERO,Vector3(.202,.562,.147),Vector3(.334,.782,.174),
	Vector3(.492,.813,.272),Vector3(.767,.868,.436),Vector3.ZERO
]

var block=ShaderMaterial.new()
var bulb=StandardMaterial3D.new()
var umbrella: MeshInstance3D
var stage=-1
var light=-1

static func install(home: Node3D,layer: int):
	if home.has_node("FerryLane"): return
	var room=new()
	room.name="FerryLane"
	home.add_child(room)
	room.fit(layer)

func fit(layer: int):
	var b=Bench.new()
	# The low rails double as the sills. Leave both emergency screens,
	# the inlet for the telephone and the cabinet returns clear.
	wall(b,Vector3(5.824,0,2.352),-PI*.5,9.868,.938)
	wall(b,Vector3(2.632,0,7.286),PI,6.365,.938)
	wall(b,Vector3(-.559,0,6.139),PI*.5,2.28,.938)
	wall(b,Vector3(.195,0,3.103),0,1.79,1.284,1.67)
	wall(b,Vector3(-2.376,0,4.047),PI*.5,1.87,1.284)
	wall(b,Vector3(-.874,0,4.992),PI,.614,1.284,.955)
	wall(b,Vector3(-2.253,0,4.992),PI,.224,1.284)
	wall(b,Vector3(1.098,0,1.54),PI*.5,1.468,1.284,.822)
	for x in [[.731,.916],[2.625,1.884],[4.504,.916]]:
		sash(b,Vector3(x[0],0,7.286),PI,x[1])
	for z in [[-1.115,.916],[.77,1.884],[2.658,.916]]:
		sash(b,Vector3(5.824,0,z[0]),-PI*.5,z[1])
	sash(b,Vector3(-.559,0,6.3945),PI*.5,.917)
	for point in [Vector3(-.559,0,4.992),Vector3(1.098,0,3.103)]:
		var dir=-1 if point.x<0 else 1
		b.pose=Transform3D(Basis.IDENTITY,point)
		b.box(Vector3(.006,2.028,0),Vector3(.055,3.108,.053),OAK,b.WOOD)
		b.box(Vector3(-.012,2.037,.009*dir),Vector3(.064,3.091,.056),DARK,b.WOOD)
		b.box(Vector3(.02,2.035,.03*dir),Vector3(.007,3.086,.006),EDGE,b.METAL)
	b.mount(self,"RiverOak",layer,21.)
	print_case(layer)
	entry(layer)

func wall(b: Bench,point: Vector3,yaw: float,width: float,rail: float,over:=.0):
	b.pose=Transform3D(Basis(Vector3.UP,yaw),point)
	var h=rail-.66
	var y=.574+h*.5
	b.box(Vector3(0,y,.009),Vector3(width,h+.08,.022),PANEL,b.WOOD)
	b.box(Vector3(0,.515,.013),Vector3(width,.093,.036),DARK,b.WOOD)
	b.box(Vector3(0,.558,.019),Vector3(width,.022,.04),OAK,b.WOOD)
	b.box(Vector3(0,rail-.058,.015),Vector3(width,.072,.038),Color("38524b"),b.WOOD)
	b.box(Vector3(0,rail-.036,.018),Vector3(width,.009,.042),EDGE,b.METAL)
	b.box(Vector3(0,rail-.014,.023),Vector3(width,.028,.051),OAK,b.WOOD)
	var top=width+over
	var offset=over*.5*(1. if yaw==PI else -1.)
	b.box(Vector3(offset,3.525,.013),Vector3(top,.034,.03),Color("99886e"),b.WOOD)
	b.box(Vector3(offset,3.562,.021),Vector3(top,.05,.046),Color("ded0ac"))
	if width<.31: return
	var count=maxi(roundi(width/.61),1)
	var cell=width/count
	for i in count:
		var x=(i+.5)*cell-width*.5
		var color=PANEL.lerp(PINE,.19+.14*sin(i*41.))
		b.box(Vector3(x,y,.022),Vector3(cell-.104,h-.072,.01),color,b.WOOD)
		for side in [-1,1]:
			b.box(Vector3(x+(cell*.5-.041)*side,y,.025),Vector3(.016,h-.023,.013),PINE,b.WOOD)
			b.box(Vector3(x,y+(h*.5-.021)*side,.025),Vector3(cell-.097,.016,.013),PINE,b.WOOD)

func sash(b: Bench,point: Vector3,yaw: float,w: float):
	b.pose=Transform3D(Basis(Vector3.UP,yaw),point)
	b.box(Vector3(0,.941,.002),Vector3(w+.154,.019,.144),Color("c4b593"))
	b.box(Vector3(0,3.134,.006),Vector3(w+.129,.057,.039),OAK,b.WOOD)
	b.box(Vector3(0,3.11,.009),Vector3(w+.134,.015,.051),DARK,b.WOOD)
	for side in [-1,1]:
		b.box(Vector3((w*.5+.022)*side,2.029,.006),Vector3(.044,2.165,.027),DARK,b.WOOD)
		b.box(Vector3((w*.5+.038)*side,2.029,.018),Vector3(.017,2.165,.014),OAK,b.WOOD)

# Concentric paper, bevel and frame. Work in the local plane facing +Z.
func border(b: Bench,w: float,h: float,strip: float,depth: float,z: float,c: Color,finish: int):
	for side in [-1,1]:
		b.box(Vector3(0,(h-strip)*.5*side,z),Vector3(w,strip,depth),c,finish)
		b.box(Vector3((w-strip)*.5*side,0,z),Vector3(strip,h-strip*2.,depth),c,finish)

func print_case(layer: int):
	var b=Bench.new()
	b.pose=Transform3D(IN,FRAME)
	b.box(Vector3(0,0,.013),Vector3(2.436,1.083,.034),DARK,b.WOOD)
	b.box(Vector3(0,0,.031),Vector3(2.37,1.016,.012),Color("e6d8b4"))
	border(b,2.446,1.094,.046,.039,.045,OAK,b.WOOD)
	border(b,2.437,1.085,.015,.013,.067,DARK,b.WOOD)
	border(b,2.371,1.019,.012,.014,.065,b.BRASS,b.METAL)
	border(b,2.232,.880,.01,.006,.04,EDGE,b.METAL)
	for x in [-.41,.41]:
		b.rod(Vector3(x,.581,0),Vector3(x,.581,.037),.031,EDGE)
		b.sweep(PackedVector3Array([
			Vector3(x,.581,.03),Vector3(x,.615,.134),
			Vector3(x,.616,.193),Vector3(x,.57,.253)
		]),.009,EDGE)
	b.rod(Vector3(-.664,.572,.255),Vector3(.664,.572,.255),.034,EDGE,b.METAL,20)
	for s in [-1,1]:
		b.rod(Vector3(.639*s,.572,.255),Vector3(.67*s,.572,.255),.037,DARK)
		b.rod(Vector3(.655*s,.572,.255),Vector3(.66*s,.572,.255),.04,b.BRASS)
	b.mount(self,"Woodcut",layer,24.)
	var glass=MeshInstance3D.new()
	glass.name="Filament"; glass.layers=layer
	var tube=BoxMesh.new(); tube.size=Vector3(1.249,.019,.021)
	tube.material=bulb; bulb.albedo_color=Color("f2d8a7")
	bulb.emission_enabled=true; bulb.emission=Color("ffdfa3")
	glass.mesh=tube
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.transform=Transform3D(IN,FRAME+IN*Vector3(0,.545,.24))
	glass.visibility_range_end=16.
	add_child(glass)
	var panel=MeshInstance3D.new()
	panel.name="LanternPrint"; panel.layers=layer
	var face=QuadMesh.new(); face.size=Vector2(2.2,.847)
	face.material=block; block.shader=BLOCK
	block.set_shader_parameter("sheet",LANE)
	block.set_shader_parameter("shore",Vector3.ZERO)
	block.set_shader_parameter("guest",preload("res://assets/threshold_lane/neighbour.png"))
	panel.mesh=face
	panel.transform=Transform3D(IN,FRAME+IN*Vector3(0,0,.042))
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end=23.
	add_child(panel)

func entry(layer: int):
	var b=Bench.new()
	b.pose=Transform3D(OUT,HANGER)
	b.soft(Vector3(0,0,.021),Vector3(.799,.047,.166),.046,DARK,b.WOOD,FACE,.009)
	b.soft(Vector3(0,0,.045),Vector3(.754,.02,.14),.038,OAK,b.WOOD,FACE,.006)
	for x in [-.237,0.,.237]:
		b.turn(Vector3(x,.0,.053),[Vector2(.046,0),Vector2(.044,.008),Vector2(.033,.013),Vector2(0,.015)],EDGE,b.METAL,16,FACE)
		b.sweep(PackedVector3Array([Vector3(x,.01,.066),Vector3(x,-.029,.085),
			Vector3(x,-.034,.11),Vector3(x,-.029,.13),Vector3(x,.009,.145)]),.008,b.BRASS)
		b.turn(Vector3(x,.01,.146),[Vector2(.006,-.01),Vector2(.014,-.005),Vector2(.015,.006),Vector2(.01,.012),Vector2(0,.014)],b.BRASS,b.METAL,10)
	for x in [-.323,.323]:
		b.rod(Vector3(x,0,.049),Vector3(x,0,.059),.011,EDGE)
		b.box(Vector3(x,0,.059),Vector3(.003,.017,.001),b.INK,b.PAINT,Basis(Vector3.BACK,x))
	# A loop of twine and a woven palm fan. The high rib, bamboo stalk
	# and the old thread sit in front of (not through) the plaster.
	b.sweep(PackedVector3Array([Vector3(-.237,-.144,.075),Vector3(-.246,-.039,.101),
		Vector3(-.237,-.022,.104),Vector3(-.227,-.04,.106),Vector3(-.236,-.15,.075)]),.0035,b.IVORY,b.WOOD)
	b.pose*=Transform3D(Basis(Vector3.BACK,-.044),Vector3(-.245,-.4,.062))
	b.soft(Vector3(0,0,0),Vector3(.302,.011,.303),.148,Color("e2bd7e"),b.WOOD,FACE)
	var rim=PackedVector3Array()
	for i in 41:
		var a=TAU*i/40.
		rim.append(Vector3(.15*sin(a),.15*cos(a),.003))
		if i in [0,40]: continue
		b.rod(Vector3(0,.119,.008),rim[i]+Vector3.BACK*.004,.0019,Color("b98f54"),b.WOOD,5)
	b.sweep(rim,.005,Color("83603f"),b.WOOD)
	b.rod(Vector3(0,-.027,.012),Vector3(0,.268,.012),.008,OAK,b.WOOD)
	for y in [.16,.17,.246,.253]: b.rod(Vector3(0,y,.012),Vector3(0,y+.005,.012),.01,CARMINE,b.CLOTH)
	b.pose=Transform3D(OUT,HANGER)
	# The key never becomes a pickup. Its two wings hang from the last
	# hook all week so the missing space is visible from the sitting room.
	var wire=PackedVector3Array()
	for i in 23:
		var t=TAU*i/22.
		wire.append(Vector3(.237+.038*sin(t),-.067+.038*cos(t),.108))
	b.sweep(wire,.0038,EDGE)
	for side in [-1,1]:
		b.pose=Transform3D(OUT,HANGER)*Transform3D(Basis(Vector3.BACK,side*.22),Vector3(.237+side*.012,-.103,.108))
		var c=EDGE if side>0 else Color("d6b98d")
		b.turn(Vector3(0,-.018,0),[Vector2(.026,-.004),Vector2(.026,.005),Vector2(.013,.005),Vector2(.013,-.004)],c,b.METAL,16,FACE)
		b.box(Vector3(0,-.079,0),Vector3(.014,.095,.008),c,b.METAL)
		for j in 3: b.box(Vector3(.012,-.093-.011*j,0),Vector3(.016-.003*(j%2),.008,.008),c,b.METAL)
	b.mount(self,"FanAndKeys",layer,11.)
	b=Bench.new()
	b.pose=Transform3D(OUT,HANGER)
	var base=Vector3(0,-1.693,.145)
	b.turn(base,[Vector2(.083,.002),Vector2(.108,.023),Vector2(.108,.049),Vector2(.1,.052),Vector2(.094,.027),Vector2(.079,.017),Vector2(.0,.017)],Color("629082"),b.GLAZE)
	b.turn(base,[Vector2(.109,.031),Vector2(.109,.039)],DARK,b.GLAZE)
	b.mount(self,"Celadon",layer,10.)
	umbrella=fold(layer)
	umbrella.visible=false

func fold(layer: int) -> MeshInstance3D:
	var b=Bench.new()
	b.pose=Transform3D(OUT,HANGER)*Transform3D(Basis(Vector3.RIGHT,-.061),Vector3(-.051,-.086,.105))
	var bail=PackedVector3Array([Vector3(0,-.233,0)])
	for i in 15:
		var angle=PI*i/14.
		bail.append(Vector3(.051-.051*cos(angle),-.004+.051*sin(angle),0))
	bail.append(Vector3(.102,-.038,0))
	b.sweep(bail,.014,Color("663c26"),b.WOOD,12)
	b.rod(bail[-1],bail[-1]+Vector3.DOWN*.014,.016,EDGE)
	b.rod(Vector3(0,-.12,0),Vector3(0,-.144,0),.015,b.BRASS)
	b.rod(Vector3(0,-.14,0),Vector3(0,-1.02,0),.009,EDGE)
	b.turn(Vector3(0,-1.025,0),[Vector2(0,0),Vector2(.012,.008),Vector2(.013,.095),Vector2(.025,.109),Vector2(.024,.122),Vector2(.0,.123)],DARK,b.METAL,12)
	# Eight pleats, twisted and pinched at the tie. Vary the last seam
	# length so that the edge does not read as the mouth of a cylinder.
	var rows=[Vector2(.014,-.92),Vector2(.032,-.852),Vector2(.048,-.675),Vector2(.069,-.524),
		Vector2(.061,-.449),Vector2(.055,-.402),Vector2(.07,-.345),Vector2(.081,-.245),Vector2(.082,-.205)]
	b.use(b.CLOTH)
	for j in rows.size():
		for i in 32:
			var angle=TAU*i/32.+j*.16
			var r=rows[j].x*[.68,.99,1.,.89][i%4]
			var edge=sin(angle*8.+.17)+sin(angle*5.)
			var y=rows[j].y+(edge*.019 if j==8 else .0)
			var dye=CARMINE.lerp(Color("ef4c23"),[.0,.26,.57,.22][i%4])
			var a=angle+[-.4,-.9,.25,.76][i%4]
			b.point(Vector3(cos(angle)*r,y,sin(angle)*r),Vector3(cos(a),-.08,sin(a)),dye)
		if j>0: b.join(b.count-64,32)
	b.turn(Vector3.ZERO,[Vector2(.059,-.431),Vector2(.059,-.392)],Color("7a1612"),b.CLOTH)
	b.turn(Vector3.ZERO,[Vector2(.066,-.429),Vector2(.066,-.421)],b.BRASS,b.METAL)
	b.turn(Vector3(0,-.412,.055),[Vector2(.012,0),Vector2(.012,.006),Vector2(.0,.008)],b.BRASS,b.METAL,14,FACE)
	return b.mount(self,"Return",layer,17.)

func sync(day: int,event: String,night: bool,lit: bool):
	var which=1 if event=="D1-05" else (0 if day==1 or event.is_empty() else mini(day,5))
	if which!=stage:
		stage=which
		block.set_shader_parameter("walker",WALKS[stage])
		block.set_shader_parameter("on_bridge",stage==1)
		umbrella.visible=stage==5
	var state=int(night)*2+int(lit)
	if state!=light:
		light=state
		bulb.emission_energy_multiplier=2.3 if lit else .0
		block.set_shader_parameter("pool",1.12 if lit else .0)
		block.set_shader_parameter("shade",.003 if night else .122)
