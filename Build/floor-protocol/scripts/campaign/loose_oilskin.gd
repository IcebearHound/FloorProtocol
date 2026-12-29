extends Node3D
## Yellow civil-defence slicker. The torso is closed around air. Each cuff
## is a real anchor on the swinging sleeve, not a fixed point on the coat.
const Shell=preload("res://scripts/campaign/guest_stage.gd")
const Make=Shell.Meshwork
const WAX=Color("bc7517")
const SEAM=Color("593219")
const SOOT=Color("19171a")
const BAND=Color("bebfa8")
const LABEL=Color("401419")
var chest
var cowl
var under
var arms=[]
var marks=[]
var boots=[]
var hook
var lamp

static func slick(s: int):
	var b=Make.new()
	var profile=[Vector2(.112,-.817),Vector2(.111,-.769),Vector2(.101,-.747),Vector2(.118,-.666),Vector2(.088,-.571),Vector2(.1,-.511),Vector2(.078,-.465),Vector2(.105,-.416),Vector2(.09,-.34),Vector2(.101,-.29),Vector2(.092,-.212),Vector2(.115,-.124),Vector2(.116,-.051),Vector2(.088,.009),Vector2(.04,.042),Vector2(.0,.049)]
	b.turn(Vector3.ZERO,profile,WAX,b.GLAZE,22)
	b.turn(Vector3.ZERO,[Vector2(.097,-.816),Vector2(.11,-.817),Vector2(.106,-.81),Vector2(.046,-.63),Vector2(.0,-.62)],SOOT,b.GLAZE,19)
	for i in [-.655,-.298]:
		b.turn(Vector3.ZERO,[Vector2(.117,i-.03),Vector2(.119,i-.025),Vector2(.116,i+.021),Vector2(.107,i+.027)],BAND,b.METAL,26)
	b.soft(Vector3(s*.11,-.779,0.),Vector3(.017,.044,.137),.009,SEAM)
	b.rod(Vector3(s*.124,-.779,.034),Vector3(s*.109,-.779,.034),.012,BAND)
	return b

static func gumboot():
	var b=Make.new()
	var boot=Color("251c20")
	b.turn(Vector3.ZERO,[Vector2(.0,.028),Vector2(.073,.036),Vector2(.067,.152),Vector2(.078,.199),Vector2(.089,.379),Vector2(.087,.418),Vector2(.084,.428),Vector2(.073,.424),Vector2(.066,.146),Vector2(.0,.115)],boot,b.GLAZE,22,Basis.from_scale(Vector3(1.,1.,1.26)))
	b.soft(Vector3(0,.064,.064),Vector3(.151,.1,.294),.042,boot,b.GLAZE)
	b.soft(Vector3(0,.021,.062),Vector3(.161,.04,.296),.02,Color("131317"),b.PAINT)
	for j in 8:
		b.box(Vector3(0,.008,j*.032-.055),Vector3(.137,.014,.013),SOOT)
	b.turn(Vector3.ZERO,[Vector2(.088,.363),Vector2(.092,.366),Vector2(.092,.384),Vector2(.089,.387)],WAX,b.PAINT,24,Basis.from_scale(Vector3(1.,1.,1.26)))
	return b

static func mackintosh():
	var b=Make.new()
	var cross=Basis.from_scale(Vector3(1.,1.,.715))
	var profile=[Vector2(.26,.47),Vector2(.331,.47),Vector2(.344,.5),Vector2(.308,.704),Vector2(.269,.87),Vector2(.228,1.032),Vector2(.247,1.142),Vector2(.261,1.264),Vector2(.296,1.38),Vector2(.302,1.442),Vector2(.25,1.491),Vector2(.155,1.543),Vector2(.124,1.581),Vector2(.039,1.582)]
	b.turn(Vector3.ZERO,profile,WAX,b.GLAZE,36,cross)
	b.turn(Vector3.ZERO,[Vector2(.293,.47),Vector2(.254,.492),Vector2(.218,.93),Vector2(0.,.96)],SOOT,b.PAINT,31,cross)
	b.turn(Vector3.ZERO,[Vector2(.338,.547),Vector2(.342,.556),Vector2(.331,.611),Vector2(.324,.616)],BAND,b.METAL,31,cross)
	b.turn(Vector3.ZERO,[Vector2(.285,1.324),Vector2(.291,1.329),Vector2(.308,1.391),Vector2(.297,1.401)],BAND,b.METAL,31,cross)
	var edge=PackedVector3Array()
	for p in profile.slice(2):
		edge.append(Vector3(.016,p.y,p.x*.712))
	b.sweep(edge,.011,SEAM,b.GLAZE,7)
	for j in 9:
		var y=.6+j*.109
		var z=(.166+.058*minf(1.,absf(y-1.03)*2.3))
		b.rod(Vector3(.022,y,z-.036),Vector3(.022,y,z),.009,SOOT)
		b.rod(Vector3(.022,y,z),Vector3(.022,y,z+.005),.007,BAND)
	for s in [-1,1]:
		b.soft(Vector3(s*.163,.819,.144),Vector3(.172,.233,.043),.019,Color("a96a1b"),b.GLAZE,Basis(Vector3.UP,s*.39))
		b.soft(Vector3(s*.163,.915,.165),Vector3(.185,.049,.029),.009,SEAM,b.GLAZE,Basis(Vector3.UP,s*.39))
		for j in 4:
			var tail=PackedVector3Array()
			var angle=j*.79+.41
			for n in range(2,11):
				var p=profile[n]
				var a=angle+.04*sin(j*13.+n)
				tail.append(Vector3(s*p.x*cos(a),p.y,p.x*.715*sin(a)))
			b.sweep(tail,.006,Color("995715") if j%2 else Color("c8852a"),b.GLAZE,6)
	var seal=Basis(Vector3.UP,-.39)
	b.soft(Vector3(-.11,1.255,.19),Vector3(.105,.128,.006),.006,Color("dac893"),b.PAINT,seal)
	b.box(Vector3(-.112,1.279,.197),Vector3(.093,.037,.003),LABEL,b.PAINT,seal)
	b.box(Vector3(-.112,1.225,.198),Vector3(.076,.008,.005),SOOT,b.PAINT,seal)
	return b

static func hood():
	var b=Make.new()
	var oval=Basis(Vector3.RIGHT,PI*.5).scaled(Vector3(.914,1.14,1.))
	b.turn(Vector3.ZERO,[Vector2(.0,-.198),Vector2(.103,-.179),Vector2(.167,-.126),Vector2(.209,-.053),Vector2(.208,.01),Vector2(.176,.073),Vector2(.203,.131),Vector2(.197,.171),Vector2(.189,.184),Vector2(.17,.179)],WAX,b.GLAZE,31,oval)
	b.turn(Vector3.ZERO,[Vector2(.203,.142),Vector2(.208,.147),Vector2(.207,.152),Vector2(.202,.158)],Color("efac41"),b.GLAZE,34,oval)
	for s in [-1,1]:
		b.sweep([Vector3(.103*s,-.154,.151),Vector3(.089*s,-.226,.103),Vector3(.076*s,-.291,.139),Vector3(.088*s,-.371,.194)],.004,SOOT,b.GLAZE,6)
		b.rod(Vector3(.088*s,-.371,.194),Vector3(.09*s,-.411,.201),.007,BAND)
	return b

func weave():
	chest=Shell.branch(self,Vector3.ZERO)
	Shell.prop(mackintosh(),chest,"IssuedCoat")
	cowl=Shell.branch(chest,Vector3(0,1.673,.053))
	Shell.prop(hood(),cowl,"Cowl")
	var under_b=Make.new()
	var oval=Basis(Vector3.RIGHT,PI*.5).scaled(Vector3(.914,1.14,1.))
	under_b.turn(Vector3.ZERO,[Vector2(.17,.18),Vector2(.16,.16),Vector2(.148,-.078),Vector2(.106,-.13),Vector2(0,-.14)],Color("070409"),under_b.PAINT,31,oval)
	under=Shell.prop(under_b,cowl,"Unoccupied")
	var void_mat=StandardMaterial3D.new()
	void_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	void_mat.albedo_color=Color("0b0508")
	void_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	under.material_override=void_mat
	var b=Make.new()
	for i in 23:
		var s=-1 if i%2 else 1
		var x=.13*s*absf(sin(i*19.2))
		var from=Vector3(x,.092*sin(i*3.76),.013)
		var v=Vector3(.008*s,-.016-.071*absf(sin(i*19.8)),.074)
		b.sweep([from,from+v*.85,from+v+Vector3(0,-.033,.048),from+v+Vector3(-.011*s,-.042,.083)],.0028,Color("45282b"),b.GLAZE,4)
	hook=Shell.prop(b,cowl,"WetThreads")
	for s in [-1,1]:
		var arm=Shell.branch(chest,Vector3(.281*s,1.391,.021))
		Shell.prop(slick(s),arm,"EmptySleeve")
		arms.append(arm)
		marks.append(Shell.branch(arm,Vector3(0,-.798,.029)))
		var shoe=Shell.branch(self,Vector3(s*.093,.003,0))
		Shell.prop(gumboot(),shoe,"WetBoot")
		boots.append(shoe)
	var kit=Shell.Fit.new()
	lamp=kit.light(self,Vector3(-.17,1.83,.84),Color("f0ae70"),.47,2.16)
	kit.free()

func pose(t: float,width: float,close: float,look_at_person: Vector3):
	var bend=sin(t*2.9)
	var swing=sin(t*3.16)
	chest.position.y=.095+.055*bend
	chest.rotation.z=.044*swing
	chest.rotation.x=.047*bend+.08
	chest.scale.y=1.+.026*swing
	var ray=look_at_person-Vector3.UP*1.64
	var swivel=atan2(ray.x,ray.z)
	var dip=-atan2(ray.y,Vector2(ray.x,ray.z).length())
	cowl.rotation=Vector3(dip+.12*bend,swivel,.17*sin(t*1.98)+.77*close)
	hook.scale=Vector3(1.,.69+.26*sin(t*5.2),1.+.21*bend+.5*close)
	for i in 2:
		var s=-1 if i==0 else 1
		arms[i].rotation=Vector3(-.17+.13*sin(t*2.71+i*4.),-.19*s,s*(.34+.119*bend+.63*width-.47*close))
		var step=sin(t*4.2+s*PI*.5)
		boots[i].position=Vector3(s*.121,.01+.064*maxf(0.,step),.094*step)
		boots[i].rotation=Vector3(.13*step,.24*s,.03*s)
