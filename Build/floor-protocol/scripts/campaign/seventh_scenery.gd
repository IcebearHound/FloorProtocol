extends "res://scripts/campaign/residential_mesh.gd"
## Reusable scenery for the far side of the rail. Metres before projection.
## Pack the finish into UV.x so a hundred timber galleries still share one
## surface. UV.y is the loose fraction of a banner, zero on a fixed edge.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const LAMP=2
const PANE=3
const ENAMEL=4
const SILK=5
const SCRAP=6
const FILAMENT=7
const TRAPDOOR=8
const PITCH=Color("1b1019")
const LACQUER=Color("80231d")
const BEAM=Color("4e2321")
const SLATE=Color("2e3941")
const GOLD=Color("f3ad54")
const WAX=Color("f5e1b7")
const RED=Color("df2319")
const COLD=Color("bcdbd6")
var channel=0
var slack=0.

func use(finish: int):
	channel=finish
	super.use(PAINT)

func point(p: Vector3,n: Vector3,c: Color):
	tool.set_uv(Vector2(channel,slack))
	super.point(p,n,c)

func surface(_finish: int) -> StandardMaterial3D:
	return null

func strip(a: Vector3,b: Vector3,width: Vector3,bend: Vector3,c: Color,steps=20,free=false):
	use(SILK)
	var normal=width.cross(b-a).normalized()
	for i in steps+1:
		var u=float(i)/steps
		var bow=sin(u*PI)
		var at=a.lerp(b,u)+bend*bow+normal*(.091*bow*sin(19.*u))
		slack=u if free else bow
		var hem=width*(.46+.04*cos(18.*u))
		point(at-hem,normal,c)
		point(at+hem+normal*.044*sin(u*23.),normal,c.lightened(.08))
		if i>0: join(count-4,2,false)
	slack=0.

# Interior shutters. Each includes half the ceiling and its own ribs; the
# opening transformation therefore never leaves a lid across the void.
func shutter(night: int):
	var cold=night==3
	var wood=SLATE if cold else BEAM
	var cloth=COLD if cold else RED if night==2 else GOLD
	var w=Rite.BAY
	box(Vector3(0,1.76,-.102),Vector3(w,3.55,.126),wood)
	box(Vector3(0,3.48,.79),Vector3(w,.116,1.72),wood)
	box(Vector3(0,1.69,-.028),Vector3(2.34,2.12,.047),cloth,PANE)
	for i in range(-6,7):
		var x=i*.192
		box(Vector3(x,1.706,.016),Vector3(.031,2.09,.047),PITCH)
		for y in [.96,2.43]:
			box(Vector3(x,y,.048),Vector3(.132,.132,.041),wood,PAINT,Basis(Vector3.BACK,PI*.25))
	for y in [.29,.611,1.12,2.273,2.745,3.13]:
		box(Vector3(0,y,.054),Vector3(w,.061,.098),PITCH)
		box(Vector3(0,y+.038,.09),Vector3(w,.008,.025),GOLD,METAL)
	for x in [-1.235,1.235]:
		box(Vector3(x,1.72,.031),Vector3(.084,3.46,.159),wood)
		box(Vector3(x,3.29,.76),Vector3(.084,.27,1.69),wood)
		for j in 3:
			box(Vector3(x,2.96+j*.081,.153+j*.071),Vector3(.13+j*.053,.083,.26+j*.14),PITCH if j==1 else wood)
	for i in 4:
		box(Vector3(0,3.397,.28+i*.389),Vector3(w,.075,.091),PITCH)
	var seal=Vector3(0,1.741,.11)
	var face=Basis(Vector3.RIGHT,PI*.5)
	turn(seal,[Vector2(.55,.0),Vector2(.515,.048),Vector2(0,.048)],wood,PAINT,32,face)
	for j in 2:
		var r=.489-.06*j
		turn(seal,[Vector2(r,.049),Vector2(r-.014,.052)],GOLD,METAL,32,face)
	for i in 8:
		var rot=Basis(Vector3.BACK,TAU*i/8.)
		var start=seal+rot*Vector3.UP*.241+Vector3.BACK*.065
		box(start,Vector3(.12,.196,.016),cloth,ENAMEL,rot*Basis(Vector3.BACK,PI*.25))
	turn(seal,[Vector2(.124,.056),Vector2(.064,.133),Vector2(.0,.154)],GOLD,METAL,12,face)

# The wings and curved ridges are silhouettes against the moving moon.
func eaves(y: float,half: float):
	use(PAINT)
	for i in 15:
		var t=(i-7.)/7.
		var flare=.39*pow(absf(t),4.)
		var x=t*half
		point(Vector3(x,y+.62+flare,-.77),Vector3.UP,SLATE)
		point(Vector3(x,y+.146+flare,.32),Vector3.UP,PITCH)
		point(Vector3(x,y+flare,.95),Vector3.UP,SLATE)
		point(Vector3(x,y-.18+flare,.95),Vector3.BACK,PITCH)
		if i: join(count-8,4,false)
	# One crisp gold line traces the upturned roof tips.
	for i in range(-7,7):
		var t=i/7.
		var u=(i+1)/7.
		var a=Vector3(t*half,y-.034+.39*pow(absf(t),4.),.96)
		var b=Vector3(u*half,a.y-.39*pow(absf(t),4.)+.39*pow(absf(u),4.),.96)
		rod(a,b,.027,GOLD,METAL,4)
	for s in [-1.,1.]:
		var tip=Vector3(half*s,y+.39,.94)
		rod(tip,tip+Vector3(.16*s,.331,.12),.062,PITCH,PAINT,5)

func lantern(at: Vector3,r: float):
	var rot=Basis.from_scale(Vector3.ONE*r)
	turn(at,[Vector2(.32,-1.),Vector2(.94,-.47),Vector2(.94,.47),Vector2(.32,1.)],WAX,LAMP,8,rot)
	for s in [-1.,1.]:
		box(at+Vector3.UP*s*r,Vector3(.81,.16,.81)*r,PITCH)
	box(at+Vector3.DOWN*r*1.48,Vector3(.116,.91,.116)*r,RED,ENAMEL)

func balcony(theatre: bool):
	box(Vector3(0.,1.58,-.914),Vector3(4.96,3.51,.264),PITCH)
	box(Vector3(0.,.0,-.19),Vector3(5.,.29,1.88),BEAM)
	for i in range(-1,2):
		var x=i*1.58
		box(Vector3(x,1.495,-.68),Vector3(1.42,2.36,.04),RED,PANE)
		for edge in [-.744,.744]:
			box(Vector3(x+edge,1.573,-.398),Vector3(.119,3.26,.665),LACQUER)
		# An audience with no features except their bone-white masks.
		var at=Vector3(x,.81,.15)
		turn(at,[Vector2(.31,0.),Vector2(.34,.579),Vector2(.118,.72)],PITCH,PAINT,6)
		var head=at+Vector3.UP*.877
		turn(head,[Vector2(.081,-.193),Vector2(.173,-.077),Vector2(.171,.136),Vector2(.06,.239)],IVORY if theatre else PITCH,ENAMEL,7)
		if theatre:
			box(head+Vector3(0,.034,.165),Vector3(.289,.041,.02),PITCH)
			box(head+Vector3(0,-.08,.146),Vector3(.088,.028,.024),RED)
	for s in [-1.,1.]:
		box(Vector3(s*2.27,1.43,.61),Vector3(.253,3.,.253),LACQUER)
		for y in [.23,2.61,2.72]:
			box(Vector3(s*2.27,y,.61),Vector3(.316,.075,.316),GOLD,METAL)
		var at=Vector3(s*1.643,2.13,.817)
		box(at+Vector3.UP*.529,Vector3(.024,.572,.024),PITCH)
		lantern(at,.257)
	for y in [.136,.73,.839,2.852]:
		box(Vector3(0,y,.714),Vector3(5.,.07,.127),GOLD if y==.73 else LACQUER,METAL)
	for i in 17:
		box(Vector3((i-8)*.274,.42,.69),Vector3(.064,.735,.073),BEAM)
	eaves(3.08,2.501)

func festival_lamp():
	lantern(Vector3.ZERO,.244)
	box(Vector3(0,.97,0),Vector3(.014,1.48,.014),RED)
	box(Vector3(0,-.534,0),Vector3(.078,.51,.075),RED,SILK)

func sedan():
	# An open palanquin around a five-unit portrait. The bearers never
	# arrive; the ends of the carrying poles project towards the bridge.
	eaves(2.731,3.21)
	eaves(3.26,2.42)
	for i in [-2,-1,0,1,2]:
		var peak=Vector3(i*.84,3.74,-.23)
		turn(peak,[Vector2(.161,0.),Vector2(.198,.24),Vector2(.061,.43),Vector2(.0,.62)],GOLD,METAL,8)
	box(Vector3(0,-2.08,-.027),Vector3(5.49,.46,2.31),LACQUER)
	for y in [-2.27,-2.17,-1.95,-1.858]:
		box(Vector3(0,y,1.147),Vector3(5.52,.032,.059),GOLD,METAL)
	for i in range(-9,10):
		var knot=Vector3(i*.276,-2.066,1.172)
		box(knot,Vector3(.136,.136,.022),WAX,ENAMEL,Basis(Vector3.BACK,PI*.25))
		strip(knot,knot+Vector3(.161*sin(i),-2.21-.42*cos(.97*i),-.36),Vector3.RIGHT*.23,Vector3.BACK*.35,RED,12,true)
	for s in [-1.,1.]:
		var post=Vector3(2.587*s,0.,.757)
		box(post+Vector3.UP*.37,Vector3(.19,4.74,.245),LACQUER)
		for y in [-1.73,-1.574,2.3,2.42]:
			box(post+Vector3.UP*y,Vector3(.26,.058,.297),GOLD,METAL)
		var bar=Vector3(2.27*s,-2.325,-1.7)
		rod(bar,bar+Vector3.BACK*4.58,.112,PITCH,PAINT,10)
		rod(bar+Vector3.BACK*4.38,bar+Vector3.BACK*4.61,.123,GOLD,METAL,10)
		for i in 3:
			var tie=post+Vector3(s*(.33-.191*i),2.676,.151)
			var end=tie+Vector3(-s*.094,-1.63+.46*i,0.)
			rod(tie,end,.011,GOLD,METAL,4)
			lantern(end,.163)
		strip(post+Vector3.UP*2.62,post+Vector3(-s*.67,2.51,-1.),Vector3.UP*.38,Vector3.DOWN*.54,RED)
		strip(post+Vector3.UP*2.61,post+Vector3(s*.643,-3.5,-1.371),Vector3.RIGHT*.51,Vector3(s*1.32,0.,.95),RED,28,true)

func spillway():
	# One pair per board, hinged just below the rigid bronze grating.
	for s in [-1.,1.]:
		var p=Vector3(s*1.052,-.096,0.)
		box(p,Vector3(.86,.057,Rite.BOARD-.006),Color("745c52"),TRAPDOOR)
		for x in [.71,1.32]:
			var stud=Vector3(x*s,-.062,.071)
			box(stud,Vector3(.049,.015,.049),GOLD,TRAPDOOR,Basis(Vector3.UP,PI*.25))
		box(Vector3(1.26*s,-.064,.0),Vector3(.015,.009,Rite.BOARD-.007),COLD,TRAPDOOR)

func stilts():
	# The same marks on each pier give the falling river a scale. From
	# above, the submerged lamps reappear one storey at a time.
	var h=Rite.STOREY
	box(Vector3(0,-h+.13,0),Vector3(3.91,.25,.265),SLATE)
	for s in [-1.,1.]:
		var foot=Vector3(1.54*s,-h,0.)
		turn(foot,[Vector2(.231,.0),Vector2(.193,.28),Vector2(.139,.47),Vector2(.139,h-.43),Vector2(.21,h)],SLATE,PAINT,8)
		for y in [.47,.61,h-.541]:
			turn(foot,[Vector2(.148,y),Vector2(.148,y+.076)],GOLD,METAL,8)
		for j in 8:
			box(foot+Vector3(s*.143,1.08+.346*j,0.),Vector3(.012,.048,.172 if j%2 else .29),COLD,ENAMEL)
		rod(foot+Vector3.UP*.27,Vector3(.0,-.04,0.),.081,PITCH,PAINT,5)
		var lamp=foot+Vector3(s*.48,-.618,0.)
		rod(foot+Vector3(.31*s,.14,0.),lamp,.024,PITCH,PAINT,4)
		lantern(lamp,.162)

func litter():
	# A black lacquer coffin, paired poles and four paper bearers. Only
	# the upper tier is afloat until the hot chopsticks leave their bowl.
	box(Vector3(0,.133,0),Vector3(1.35,.154,3.921),SLATE)
	for s in [-1.,1.]:
		box(Vector3(s*.573,.53,0),Vector3(.099,.111,4.48),PITCH)
		box(Vector3(0,.54,s*1.12),Vector3(2.13,.112,.123),PITCH)
		for z in [-1.07,1.07]:
			var head=Vector3(s*.86,.89,z)
			turn(head,[Vector2(.193,-.69),Vector2(.146,-.18),Vector2(.081,-.11)],COLD,PAINT,6)
			turn(head,[Vector2(.084,-.14),Vector2(.126,.06),Vector2(.113,.147),Vector2(.016,.18)],WAX,ENAMEL,8)
			box(head+Vector3(0,.022,.112),Vector3(.184,.026,.014),PITCH)
			box(head+Vector3(0,.183,0),Vector3(.287,.149,.273),PITCH)
			var staff=Vector3(.553*s,.213,z*1.5)
			box(staff+Vector3.UP*.539,Vector3(.041,1.21,.041),WAX)
			lantern(staff+Vector3.UP*1.187,.132)
		var pole=Vector3(s*.53,.35,-1.315)
		box(pole+Vector3.UP*1.41,Vector3(.047,2.82,.047),SLATE)
		strip(pole+Vector3.UP*2.74,pole+Vector3(s*.354,1.12,.25),Vector3.RIGHT*.36,Vector3.BACK*.21,COLD,7,true)
	var axis=Basis.from_scale(Vector3(.62,1.,1.43))
	var profile=[Vector2(.72,.43),Vector2(.85,.56),Vector2(.924,1.079),Vector2(1.,1.143),Vector2(.931,1.266),Vector2(.67,1.429),Vector2(.0,1.43)]
	turn(Vector3.ZERO,profile,PITCH,PAINT,8,axis)
	turn(Vector3.ZERO,[Vector2(1.01,1.126),Vector2(1.01,1.171)],GOLD,METAL,8,axis)
	for s in [-1.,1.]:
		box(Vector3(.0,1.451,s*.685),Vector3(1.02,.041,.152),WAX,ENAMEL)
		for side in [-1.,1.]:
			box(Vector3(side*.501,.989,s*.685),Vector3(.045,.95,.15),WAX,ENAMEL)

func streamer():
	box(Vector3(0,0,0),Vector3(.109,28.,.109),SLATE)
	box(Vector3(0,13.7,0),Vector3(2.92,.098,.098),SLATE)
	for i in range(-1,2):
		var a=Vector3(.765*i,13.71,.138)
		strip(a,a+Vector3(i*.42,-(14.3-2.13*abs(i)),.29),Vector3.RIGHT*(.84 if i==0 else .48),Vector3.BACK*.66,COLD,22,true)
	lantern(Vector3(0.,14.,0.),.415)

func sleeve():
	# Overhead articulated hand, palm facing downstage, with brass pins
	# through each bent finger. Its five thread paths have distinct lengths.
	turn(Vector3.ZERO,[Vector2(1.08,2.15),Vector2(1.15,.58),Vector2(1.52,.49),Vector2(1.68,2.8),Vector2(2.09,6.81)],LACQUER,PAINT,18)
	turn(Vector3.ZERO,[Vector2(1.55,.57),Vector2(1.56,.769),Vector2(1.56,.837)],GOLD,METAL,18)
	turn(Vector3.ZERO,[Vector2(.762,-1.81),Vector2(1.17,-.92),Vector2(.71,.38),Vector2(.64,.76)],WAX,ENAMEL,12,Basis.from_scale(Vector3(1.,1.,.62)))
	for i in 5:
		var u=float(i-2)
		var root=Vector3(.409*u,-1.35+.14*absf(u),.14)
		var elbow=root+Vector3(.24*u,-1.257+.101*u*u,.435)
		var tip=elbow+Vector3(.041*u,-.911-.124*cos(2.2*u),-.44)
		rod(root,elbow,.178,WAX,ENAMEL,8)
		rod(elbow,tip,.121,WAX,ENAMEL,8)
		rod(tip,tip+Vector3(.031,-.214,-.212),.073,PITCH,PAINT,6)
		for pin in [root,elbow]:
			rod(pin, pin+Vector3.BACK*.231,.165,GOLD,METAL,9)
			rod(pin+Vector3.BACK*.23,pin+Vector3.BACK*.26,.096,LACQUER,PAINT,7)
		# The other end is tied to the outside of the bridge, not to the
		# hand's coordinate system. UV.y measures distance from this pin.
		use(FILAMENT)
		for j in 13:
			slack=j/12.
			for k in 4:
				var n=Vector3(cos(k*PI*.5),0.,sin(k*PI*.5))
				point(tip+n*.025+Vector3.DOWN*slack,n,RED)
			if j>0: join(count-8,4)
		slack=0.

func scraps(night: int):
	if night==3:
		use(SCRAP)
		for i in 12:
			var d=Vector3(cos(i*TAU/12.),sin(i*TAU/12.),0)
			point(d*.118,Vector3.BACK,WAX)
			point(d*(.038/maxf(absf(d.x),absf(d.y))),Vector3.BACK,WAX)
		for i in 12:
			var k=i*2; var j=(k+2)%24
			tri(k,k+1,j+1); tri(k,j+1,j)
	else:
		use(SCRAP)
		var tint=RED if night==2 else GOLD
		point(Vector3(-.056,.012,0.),Vector3.BACK,tint)
		point(Vector3(.0,-.12,.016),Vector3.BACK,tint)
		point(Vector3(.052,.0,0.),Vector3.BACK,tint)
		point(Vector3(.0,.062,-.013),Vector3.BACK,tint)
		tri(0,1,2); tri(0,2,3)
