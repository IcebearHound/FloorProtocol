extends "res://scripts/campaign/residential_mesh.gd"
## Folded silk, pleated lamps and turned porcelain. One surface per finish;
## dye the existing cloth in place, without rebuilding when the eye turns.
const SILK=5
const BORDER=6
const LAMP=7
const FLAME=8
const TABLET=9
const REVERSE=10
const FACE=Basis(Vector3.RIGHT,PI*.5)
const WAX=Color("ffe2a2")
const OXBLOOD=Color("581c18")
const TEA=Color("9c321d")
const NIGHT=Color("191719")
const GOLD=Color("f8c774")
const MILK=Color("fff1cf")
var dyes={}

func mount(parent: Node3D,key: String,layer=1,distance=18.) -> MeshInstance3D:
	# The phone's ordinary lens sees the apparition. It neither radiates
	# heat nor hides a warm body from the thermal sensor.
	var mesh=super.mount(parent,key,layer,distance)
	mesh.set_meta("optical_only",true)
	return mesh

func bake() -> ArrayMesh:
	var mesh=super.bake()
	# The veil can change colour again, but never needs its builders again.
	tool=null
	offsets.clear()
	sections.clear()
	count=0
	return mesh

func surface(finish: int) -> StandardMaterial3D:
	if finish<SILK: return super.surface(finish)
	var m=super.surface(CLOTH if finish==SILK else PAINT)
	m.roughness=.74 if finish!=BORDER else .37
	if finish in [LAMP,FLAME]:
		m.emission_enabled=true
		m.emission=Color("ffa343")
		m.emission_energy_multiplier=2.5
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if finish==REVERSE: m.cull_mode=BaseMaterial3D.CULL_DISABLED
	dyes[finish]=m
	return m

func mourning(white: bool):
	bleach(1. if white else 0.)

func bleach(amount: float):
	for finish in dyes:
		var m: StandardMaterial3D=dyes[finish]
		match finish:
			SILK: m.albedo_color=Color(1.77,.21,.22).lerp(Color(1.63,1.7,1.92),amount)
			BORDER: m.albedo_color=GOLD.lerp(Color("322a23"),amount)
			LAMP:
				m.albedo_color=Color("da2211").lerp(Color("d0c9ac"),amount)
				m.emission=Color("ff3010").lerp(Color("afc8c0"),amount)
				m.emission_energy_multiplier=lerpf(.73,.44,amount)
			TABLET: m.albedo_color=Color("a92519").lerp(Color("181616"),amount)
			REVERSE: m.albedo_color=Color("e43d20").lerp(Color("201f21"),amount)

# A top curtain with compressed pleats at the two anchor points. Each
# return is cut on the bias; the side cloth gathers into a narrow knot.
func swag(a: Vector3,b: Vector3,dip: float):
	var steps=29
	var hem=PackedVector3Array()
	use(SILK)
	for i in steps:
		var u=float(i)/(steps-1)
		# Both halves present the dyed face, not the back of the lining.
		if a.x<b.x: u=1.-u
		var hang=sin(u*PI)
		var line=a.lerp(b,u)+Vector3.DOWN*dip*hang
		for j in 11:
			var v=j/10.
			var theta=v*TAU*2.5
			var p=line+Vector3(0,-v*(.071+.191*hang),(.037+.026*cos(theta))*hang)
			if j==10: hem.append(p)
			point(p,Vector3(.28*cos(u*PI),-sin(theta)*.76,1.).normalized(),Color.WHITE.darkened(.17*(1.-cos(theta))))
		if i>0: join(count-22,11,false)
	sweep(hem,.007,Color.WHITE,BORDER,6)

func drape(x: float):
	use(SILK)
	for j in 25:
		var v=float(j)/24.
		var cinch=1.-smoothstep(0.,.50,absf(v-.59))
		var width=.61-.467*cinch
		for i in 23:
			var u=i/22.
			var t=TAU*u*5+.21*j
			var p=Vector3(x+width*(u-.5)+signf(x)*(.13*cinch-.072),3.46-v*2.92,.063+.032*cos(t)+.036*sin(PI*v))
			point(p,Vector3(sin(t),.09,1.).normalized(),Color.WHITE.darkened(.165*(1.-cos(t))))
		if j: join(count-46,23,false)

func rosette(at: Vector3,r: float):
	use(SILK)
	for j in 5:
		for i in 48:
			var a=TAU*i/48.
			var radius=[.069,.43,.77,1.,.63][j]*r*(1.-.10*(i%3))
			var p=Vector3(cos(a)*radius,sin(a)*radius,(.49+.15*sin(a*16.+j)-.09*j)*r)
			point(at+p,Vector3(.4*cos(a),.4*sin(a),1.).normalized(),Color.WHITE.darkened(.17*(i%3)))
		if j: join(count-96,48)
	turn(at,[Vector2(.21*r,.416*r),Vector2(.22*r,.59*r),Vector2(0,.67*r)],Color.WHITE,BORDER,16,FACE)

func lantern(at: Vector3,top: float,scale_factor=1.):
	var original=pose
	pose=pose*Transform3D(Basis.from_scale(Vector3.ONE*scale_factor),at)
	rod(Vector3.UP*.25,Vector3.UP*((top-at.y)/scale_factor),.009,NIGHT,PAINT)
	turn(Vector3.ZERO,[Vector2(.125,-.238),Vector2(.228,-.194),Vector2(.29,-.115),Vector2(.31,0),Vector2(.29,.115),Vector2(.228,.194),Vector2(.125,.238)],Color.WHITE,LAMP,36)
	for s in [-1.,1.]:
		turn(Vector3.ZERO,[Vector2(.102,.226*s),Vector2(.144,.241*s),Vector2(.142,.277*s),Vector2(.12,.286*s),Vector2(.11,.299*s),Vector2(.0,.299*s)],OXBLOOD,PAINT,28,Basis.IDENTITY if s>0. else Basis.FLIP_X)
		turn(Vector3.ZERO,[Vector2(.145,.245*s),Vector2(.145,.257*s)],GOLD,PAINT,28,Basis.IDENTITY if s>0. else Basis.FLIP_X)
	# Fine bent bamboo ribs let a thin strip of light through between them.
	for i in 18:
		var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18.)
		sweep(PackedVector3Array([d*.136-Vector3.UP*.235,d*.231-Vector3.UP*.194,d*.293-Vector3.UP*.115,d*.313,d*.293+Vector3.UP*.115,d*.231+Vector3.UP*.194,d*.136+Vector3.UP*.235]),.0039,Color.WHITE,BORDER,4)
		rod(d*.125-Vector3.UP*.282,d*.127-Vector3.UP*(.401+.022*cos(i*2.)),.0055,Color.WHITE,REVERSE,4)
	rod(Vector3.DOWN*.296,Vector3.DOWN*.403,.017,GOLD,PAINT)
	turn(Vector3.ZERO,[Vector2(.055,-.592),Vector2(.034,-.401),Vector2(.014,-.375)],Color.WHITE,SILK,16)
	turn(Vector3.ZERO,[Vector2(.037,-.427),Vector2(.034,-.409)],GOLD,PAINT,16)
	pose=original

func portiere(side: float):
	drape(side*1.91)
	rosette(Vector3(side*1.97,1.751,.16),.152)
	lantern(Vector3(1.47*side,2.56,.495),3.745)
	swag(Vector3(.0,3.44,.139),Vector3(1.964*side,3.4,.101),.246)
	var at=Vector3(side*.91,2.18,.118)
	box(at,Vector3(.323,1.635,.025),Color.WHITE,SILK)
	for edge in [-1.,1.]:
		box(at+Vector3(.139*edge,0,.017),Vector3(.009,1.595,.004),Color.WHITE,BORDER)
		rod(at+Vector3(-.174,.826*edge,0),at+Vector3(.174,.826*edge,0),.019,BRASS,METAL)

func medallion():
	var center=Vector3(0.,2.305,.092)
	box(center+Vector3(0,.26,-.026),Vector3(.644,1.848,.028),Color.WHITE,SILK)
	rosette(Vector3(0.,3.288,.212),.198)
	turn(center,[Vector2(.652,0),Vector2(.652,.033),Vector2(.616,.047),Vector2(0,.053)],Color.WHITE,SILK,64,FACE)
	for ring in [.548,.591,.642]:
		turn(center,[Vector2(ring,.046),Vector2(ring,.055),Vector2(ring-.009,.056)],Color.WHITE,BORDER,60,FACE)
	for i in 24:
		var a=TAU*i/24.
		var d=Vector3(cos(a),sin(a),0.)
		box(center+d*.571+Vector3.BACK*.059,Vector3(.023,.023,.007),Color.WHITE,BORDER,Basis(Vector3.BACK,a+PI*.25))

# Paper-cut double happiness: a single continuous bridge connects both
# characters. The old Ming font in the house does not include this ligature.
func double_joy():
	var red=Color("ffdc83")
	for side in [-1.,1.]:
		var at=Vector3(.191*side,2.31,.159)
		for span in [[.308,.36],[.217,.319],[.138,.287],[.019,.287],[-.068,.383],[-.15,.35],[-.219,.307],[-.345,.307]]:
			box(at+Vector3.UP*span[0],Vector3(span[1],.038,.008),red)
		box(at+Vector3.UP*.279,Vector3(.046,.187,.009),red)
		for s in [-1.,1.]:
			box(at+Vector3(s*.121,.078,0),Vector3(.044,.147,.009),red)
			box(at+Vector3(s*.131,-.282,0),Vector3(.045,.159,.009),red)
			box(at+Vector3(s*.088,-.026,0),Vector3(.041,.078,.009),red,PAINT,Basis(Vector3.BACK,-s*.36))
		box(at+Vector3.DOWN*.11,Vector3(.044,.084,.009),red)

func bowl(at: Vector3):
	turn(at,[Vector2(.046,.001),Vector2(.05,.013),Vector2(.083,.038),Vector2(.101,.081),Vector2(.106,.11),Vector2(.099,.112),Vector2(.094,.09),Vector2(0,.07)],MILK,GLAZE)
	for y in [.088,.1]:
		turn(at,[Vector2(.103,y),Vector2(.106,y+.004)],Color("294062"),GLAZE)
	turn(at,[Vector2(.099,.1),Vector2(.071,.129),Vector2(.025,.137),Vector2(0,.137)],MILK,PAINT)
	for i in 36:
		var p=at+Vector3(sin(i*2.4),0.,cos(i*2.4))*.0152*sqrt(i)
		p.y+=.136-.00066*i
		rod(p,p+Vector3(.007,.003,.004),.004,Color.WHITE,PAINT,4)

func table():
	# The west 63 cm are reserved for the live pad and the sealed parcel.
	var at=Vector3(0,1.365,1.405)
	box(at,Vector3(1.225,.006,1.151),Color.WHITE,SILK)
	for side in [-1.,1.]:
		var edge=at+Vector3(side*.615,0,0)
		# Allow for the occupied chair behind the edge of the apron.
		box(edge-Vector3.UP*.133,Vector3(.007,.266,1.152),Color.WHITE,SILK)
		for y in [-.213,-.243]:
			box(edge+Vector3(0,y,0),Vector3(.012,.013,1.152),Color.WHITE,BORDER)
		bowl(at+Vector3(.295*side,.004,.277))
		var stick=at+Vector3(.44*side,.004,-.131)
		turn(stick,[Vector2(0,0),Vector2(.088,.007),Vector2(.091,.022),Vector2(.054,.043),Vector2(.021,.068),Vector2(.015,.163),Vector2(.037,.195),Vector2(.079,.206),Vector2(.082,.229),Vector2(0,.223)],BRASS,METAL)
		turn(stick,[Vector2(.039,.217),Vector2(.038,.524),Vector2(.033,.534),Vector2(0.,.521)],Color.WHITE,SILK,20)
		rod(stick+Vector3.UP*.522,stick+Vector3.UP*.555,.003,NIGHT,PAINT)
		turn(stick,[Vector2(.003,.541),Vector2(.02,.559),Vector2(.016,.589),Vector2(0,.634)],WAX,FLAME,12)
	# On the reverse, just the old knots in the wood. No floating type.
	var base=at+Vector3.UP*.004
	for row in [[.031,.407,.053,.212],[.077,.332,.05,.146],[.14,.306,.047,.14],[.73,.31,.048,.13]]:
		soft(base+Vector3.UP*row[0],Vector3(row[1],row[2],row[3]),.014,Color.WHITE,TABLET)
	box(base+Vector3.UP*.41,Vector3(.259,.633,.086),Color.WHITE,TABLET)
	for side in [-1.,1.]:
		box(base+Vector3(.119*side,.424,.045),Vector3(.01,.564,.008),GOLD)
	for y in [.091,.143,.726]:
		box(base+Vector3(0,y,.013),Vector3(.319,.01,.126),GOLD)

func chopsticks(standing: bool):
	for side in [-1.,1.]:
		for offset in [-.014,.014]:
			var foot=Vector3(.295*side+offset,1.469,1.679) if standing else Vector3(.295*side-.15,1.378,1.873+offset)
			var axis=Vector3(offset,.34,0.) if standing else Vector3(.3,0.,0)
			rod(foot,foot+axis,.007,TEA,PAINT,8)
			rod(foot+axis*.875,foot+axis*.94,.0077,GOLD,PAINT,8)
	if standing:
		for s in [-1.,0.,1.]:
			var stem=Vector3(s*.037,1.43,1.78)
			rod(stem,stem+Vector3.UP*.324,.004,NIGHT,PAINT,6)
			rod(stem+Vector3.UP*.324,stem+Vector3.UP*.333,.004,TEA,FLAME,6)
		turn(Vector3(0.,1.37,1.78),[Vector2(.06,0),Vector2(.103,.04),Vector2(.093,.069),Vector2(.083,.081),Vector2(0,.078)],BRASS,METAL)
