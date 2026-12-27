extends "res://scripts/campaign/casting_surface.gd"
## The platform side of the facility car faces -X. X in these stampings runs
## along the car (+Z), Y is up and positive depth points out onto the platform.
## The two live labels, three independent lenses and all glass stay original.
const STREET=Basis(Vector3.UP,-PI*.5)
const BLACK=Color("202629")
const MILK=Color("efe4c6")
const TARNISH=Color("ac9c70")
const SILL=Color("758783")
# Outer corners on the PSX rubber seals, not the oversize glass panes.
const WINDOWS=[[-10.6289,-8.4886],[-5.0824,-1.9147],[1.9104,5.0781],[8.4672,9.1566]]

static func install(train: Node3D):
	if train.has_node("RouteDrum"): return
	var b=new()
	b.destination()
	b.telltales()
	for window in WINDOWS: b.seal(window[0],window[1])
	b.belt_line()
	b.hammer_plate()
	var trim=b.attach(train,"RouteDrum")
	trim.visibility_range_end=34.
	trim.visibility_range_end_margin=2.

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish==ZINC: m.albedo_color=Color(1.52,1.40,1.18)
	if finish==JADE: m.albedo_color=Color(1.23,1.32,1.24)
	return m

# A folded return around an open rectangle. Each section point gives the
# distance OUT from the opening and the projection towards the viewer.
# One segment per corner reproduces the carriage's clipped window corners.
func bezel(at: Vector3,size: Vector2,radius: float,section: Array,tint: Color,finish: int,arcs=2):
	use(finish)
	var span=size*.5-Vector2.ONE*radius
	var steps=4*(arcs+1)
	for k in range(1,section.size()):
		var a: Vector2=section[k-1]; var b: Vector2=section[k]
		var slope=(b-a).normalized()
		var start=count
		for row in [a,b]:
			for corner in 4:
				var base=span*Vector2(1 if corner in [0,3] else -1,1 if corner<2 else -1)
				for j in arcs+1:
					var d=Vector2.from_angle((corner+float(j)/arcs)*PI*.5)
					var v=base+d*(radius+row.x)
					point(at+Vector3(v.x,v.y,row.y),Vector3(d.x*slope.y,d.y*slope.y,-slope.x),tint)
		for i in steps:
			var p=start+i; var q=start+(i+1)%steps
			tri(p,p+steps,q+steps); tri(p,q+steps,q)

func pan_head(at: Vector3):
	rod(at,at+Vector3.BACK*.008,.014,Color.WHITE,ZINC,8)
	box(at+Vector3.BACK*.008,Vector3(.018,.003,.002),BLACK,PAINT,Basis(Vector3.BACK,.56))

func destination():
	# Skin over the black box at -1.98, stopping short of the live type
	# at -1.99. The destination is on the cloth, between two perforated edges.
	pose=Transform3D(STREET,Vector3(-1.98,4.23,0))
	casting(Vector3(0,0,-.052),Vector3(1.91,.506,.11),.046,JADE)
	bezel(Vector3.ZERO,Vector2(1.795,.405),.028,[Vector2(.024,0),Vector2(.019,.014),Vector2(.004,.014),Vector2(0,0)],MILK,ZINC)
	box(Vector3(0,0,.004),Vector3(1.062,.325,.006),Color("131f1f"))
	bezel(Vector3.ZERO,Vector2(1.03,.313),.019,[Vector2(.04,.002),Vector2(.032,.024),Vector2(.011,.024),Vector2(0,.006)],Color.WHITE,ZINC)
	for side in [-1,1]:
		var x=.477*side
		box(Vector3(x,0,.008),Vector3(.021,.309,.003),SILL)
		for i in 7: box(Vector3(x,(i-3)*.042,.01),Vector3(.012,.023,.002),BLACK)
		for y in [-.156,.156]: pan_head(Vector3(.854*side,y,.003))
	# Cast rail badge on the left. The right cheek carries the winding spindle
	# and the narrow slits through which the old belt could be tensioned.
	var hub=Vector3(-.709,0,.002)
	turn(hub,[Vector2(.133,0),Vector2(.133,.012),Vector2(.123,.024),Vector2(.109,.024),Vector2(.104,.009)],MILK,ZINC,24,FACE)
	rod(hub,hub+Vector3.BACK*.012,.108,BLACK,PAINT,24)
	box(hub+Vector3(0,.017,.015),Vector3(.108,.086,.009),MILK)
	box(hub+Vector3(0,.022,.021),Vector3(.084,.039,.006),BLACK)
	for side in [-1,1]:
		box(hub+Vector3(.042*side,-.042,.017),Vector3(.018,.054,.01),MILK,PAINT,Basis(Vector3.BACK,.64*side))
	hub=Vector3(.65,0,.002)
	turn(hub,[Vector2(.061,0),Vector2(.061,.015),Vector2(.05,.025),Vector2(0,.025)],TARNISH,ZINC,12,FACE)
	rod(hub+Vector3.BACK*.024,hub+Vector3.BACK*.042,.034,Color.WHITE,ZINC,8)
	box(hub+Vector3.BACK*.042,Vector3(.046,.009,.003),BLACK,PAINT,Basis(Vector3.BACK,-.52))
	for i in 6:
		var at=Vector3(.792,(i-2.5)*.036,.005)
		box(at,Vector3(.088,.018,.006),BLACK)
		box(at+Vector3(0,.008,.005),Vector3(.093,.008,.014),SILL,ZINC)

func telltales():
	# Datum is the front of the existing middle lens. Recess the contacts,
	# never filter, tint or replace their live white/red materials.
	pose=Transform3D(STREET,Vector3(-2.07,4.02,-7.))
	casting(Vector3(0,.204,-.16),Vector3(1.281,.411,.077),.042,ZINC,SILL)
	casting(Vector3(0,.163,-.085),Vector3(1.332,.521,.138),.047,JADE)
	bezel(Vector3(0,.246,0),Vector2(1.243,.221),.022,[Vector2(.024,-.017),Vector2(.017,-.007),Vector2(.005,-.007),Vector2(0,-.017)],MILK,ZINC)
	casting(Vector3(0,.245,-.012),Vector3(.595,.172,.028),.023,PAINT,BLACK)
	for i in [-1,0,1]:
		bezel(Vector3(i*.36,0,0),Vector2(.202,.119),.011,[Vector2(.042,-.021),Vector2(.039,.003),Vector2(.027,.012),Vector2(.007,.012),Vector2(0,-.014)],Color.WHITE,ZINC)
		box(Vector3(i*.36,.096,.006),Vector3(.291,.014,.062),SILL,ZINC)
	for side in [-1,1]:
		for y in [.017,.309]: pan_head(Vector3(.568*side,y,-.016))
		for y in [.228,.256]:
			box(Vector3(.424*side,y,-.014),Vector3(.164,.009,.012),MILK)

func seal(left: float,right: float):
	pose=Transform3D(STREET,Vector3(-1.9085,3.13,(left+right)*.5))
	var span=right-left
	# Follow the real octagon, leaving its black inner gasket visible.
	bezel(Vector3.ZERO,Vector2(span-.042,1.262),.092,[Vector2(.052,-.034),Vector2(.052,-.006),Vector2(.044,.006),Vector2(.009,.006),Vector2(0,-.002)],Color("c6d0c9"),ZINC,1)
	box(Vector3(0,.704,-.0045),Vector3(span-.132,.033,.057),SILL,ZINC)
	box(Vector3(0,.692,.016),Vector3(span-.132,.023,.012),Color.WHITE,ZINC)
	box(Vector3(0,-.708,-.0165),Vector3(span-.154,.06,.035),SILL,ZINC)
	for side in [-1,1]:
		box(Vector3((span*.5-.193)*side,-.708,.002),Vector3(.098,.021,.006),BLACK)
		for y in [-.48,.48]:
			rod(Vector3((span*.5+.005)*side,y,.005),Vector3((span*.5+.005)*side,y,.012),.012,SILL,ZINC,6)

func belt_line():
	# Interrupt the waist trim BEFORE the moving leaves and platform gates.
	pose=Transform3D(STREET,Vector3(-1.8835,2.278,0))
	for run in [[-11.15,-7.924],[-6.07,-.923],[.921,6.051],[7.907,9.787]]:
		var at=Vector3((run[0]+run[1])*.5,0,0)
		var w=run[1]-run[0]
		box(at,Vector3(w,.164,.014),Color.WHITE,JADE)
		box(at+Vector3(0,.045,.007),Vector3(w,.018,.006),MILK)
		box(at-Vector3.UP*.083,Vector3(w,.013,.018),SILL,ZINC)

func hammer_plate():
	# Small, weathered emergency-glass pictogram on solid sheet, not the
	# observation pane. Flat enamel without a handle, target or red light.
	pose=Transform3D(STREET,Vector3(-1.878,2.998,-5.57))
	casting(Vector3.ZERO,Vector3(.171,.197,.008),.013,ZINC)
	box(Vector3(0,0,.005),Vector3(.153,.177,.004),Color("864c37"))
	var tool_axis=Basis(Vector3.BACK,-.66)
	box(Vector3(-.011,.021,.008),Vector3(.013,.102,.003),MILK,PAINT,tool_axis)
	box(Vector3(.020,.057,.008),Vector3(.069,.021,.003),MILK,PAINT,tool_axis)
	for i in 5:
		var rot=Basis(Vector3.BACK,(i-2)*.68)
		box(Vector3(.023,-.019,.008)-rot.y*.044,Vector3(.006,.034,.003),MILK,PAINT,rot)
