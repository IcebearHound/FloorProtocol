extends "res://scripts/campaign/residential_mesh.gd"
## Cabinet under the original hinged glass, measured in ReturnFlight's metre
## frame. The lid, support plane, collider, control faces and switch stay real.
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const BADGE=preload("res://assets/fieldwork/refuge/swallow_badge.png")
const SHELL=Color("e0dac6")
const LIP=Color("f4e7ca")
const CHROME=Color("c7bfaa")
const PRESS=Color("bbb6a7")
const BLUE=Color("334960")
const RUBBER=Color("25262a")
const REVEAL=Color("12151c")
const FRONT=Basis(Vector3.RIGHT,PI*.5)
const BASE=Vector3(1.4906,0,.5983)

func build(room):
	# From the surveyed slab to the rolled deck, just below the glass.
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			turn(Vector3(.319*sx,.002,.337*sz),[Vector2(.045,0),Vector2(.049,.005),Vector2(.048,.028),Vector2(.037,.034),Vector2(.037,.049),Vector2(0,.049)],RUBBER,PAINT,14)
	soft(Vector3(0,.062,0),Vector3(.736,.055,.788),.048,RUBBER,PAINT,Basis.IDENTITY,.008)
	soft(Vector3(0,.115,0),Vector3(.78,.081,.823),.06,BLUE,GLAZE,Basis.IDENTITY,.014)
	soft(Vector3(0,.154,0),Vector3(.77,.015,.814),.047,REVEAL)
	soft(Vector3(0,.596,0),Vector3(.778,.874,.812),.054,SHELL,GLAZE,Basis.IDENTITY,.012)
	# A pressed front skin with rolled edges, two fine shadow gaps and
	# a small kick panel. The lower filter really projects from its socket.
	soft(Vector3(0,.602,.405),Vector3(.679,.009,.84),.035,PRESS,PAINT,FRONT)
	soft(Vector3(0,.602,.408),Vector3(.67,.014,.831),.032,SHELL,GLAZE,FRONT,.006)
	soft(Vector3(0,.635,.415),Vector3(.574,.005,.486),.059,PRESS,GLAZE,FRONT)
	soft(Vector3(0,.635,.417),Vector3(.56,.006,.472),.055,Color("d9d5c3"),GLAZE,FRONT)
	# A shallow press stiffens the centre sheet. Stop the ribs before
	# the filter hatch rather than running a grille down the entire front.
	for y in [.493,.55,.607]:
		soft(Vector3(0,y,.42),Vector3(.435,.013,.026),.013,SHELL,GLAZE,FRONT,.006)
	filter_cover()
	sides()
	deck()
	drain()
	var machine=mount(room,"TopLoader",1,0.)
	machine.position=BASE
	Enamel.fit(machine,"SwallowBadge",BADGE,Vector3(-.174,.945,.4175),Basis.IDENTITY,Vector2(.203,.0675))

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish==GLAZE:
		mat.clearcoat_enabled=true
		mat.clearcoat=.34
		mat.clearcoat_roughness=.27
		mat.roughness=.37
	return mat

func deck():
	soft(Vector3(0,1.035,0),Vector3(.768,.023,.812),.052,REVEAL)
	soft(Vector3(0,1.054,0),Vector3(.796,.027,.847),.051,BLUE,GLAZE,Basis.IDENTITY,.007)
	soft(Vector3(0,1.112,0),Vector3(.799,.103,.849),.053,LIP,GLAZE,Basis.IDENTITY,.018)
	soft(Vector3(0,1.166,0),Vector3(.80,.021,.85),.051,SHELL,GLAZE,Basis.IDENTITY,.008)
	# A dark gasket seats the inset glass below its existing raised lip.
	soft(Vector3(0,1.175,.060),Vector3(.672,.008,.677),.02,RUBBER,PAINT)
	# Recess under the lid and rounded bar reachable below the treatment mat.
	soft(Vector3(0,1.119,.422),Vector3(.331,.013,.068),.027,BLUE,PAINT,FRONT)
	soft(Vector3(0,1.12,.429),Vector3(.288,.006,.046),.021,REVEAL,PAINT,FRONT)
	for side in [-1.,1.]:
		soft(Vector3(.143*side,1.138,.436),Vector3(.026,.025,.039),.01,CHROME,METAL)
	soft(Vector3(0,1.14,.45),Vector3(.301,.021,.019),.009,LIP,GLAZE,Basis.IDENTITY,.006)
	# The artwork and mechanical dial are mounted by SwallowRoom.controls.
	var slope=Vector3(0,.15064,-.03829).normalized()
	var n=Vector3.RIGHT.cross(slope)
	var centre=Vector3(0,1.2468,.2929-BASE.z)
	var panel=Basis(Vector3.RIGHT,n,-slope)
	soft(Vector3(0,1.239,-.378),Vector3(.741,.151,.09),.023,BLUE,GLAZE,Basis.IDENTITY,.008)
	soft(centre-n*.022,Vector3(.767,.05,.169),.016,CHROME,METAL,panel,.008)
	soft(centre-n*.011,Vector3(.748,.028,.157),.012,BLUE,GLAZE,panel)

func sides():
	for side in [-1.,1.]:
		var face=Basis(Vector3.UP,PI*.5*side)*FRONT
		var recess=Vector3(.389*side,.909,0)
		soft(recess,Vector3(.257,.008,.084),.028,PRESS,PAINT,face)
		soft(recess+Vector3(.004*side,0,0),Vector3(.221,.006,.057),.024,RUBBER,PAINT,face)
		soft(recess+Vector3(.006*side,.016,0),Vector3(.203,.011,.024),.009,SHELL,GLAZE,face)
		for i in 4:
			soft(Vector3(.388*side,.511,-.221+.147*i),Vector3(.067,.017,.547),.033,SHELL,GLAZE,face,.007)

func filter_cover():
	var cover=Vector3(.195,.279,.416)
	turn(cover,[Vector2(.086,0),Vector2(.088,.004),Vector2(.084,.009),Vector2(.072,.009),Vector2(.067,.003),Vector2(0,.003)],RUBBER,PAINT,32,FRONT)
	turn(cover,[Vector2(.071,.003),Vector2(.071,.011),Vector2(.065,.015),Vector2(0,.015)],LIP,GLAZE,32,FRONT)
	soft(cover+Vector3(0,0,.019),Vector3(.086,.018,.02),.009,CHROME,METAL,FRONT*Basis(Vector3.UP,-.28))
	for i in 5:
		var slot=Vector3(-.111,.228+.026*i,.416)
		soft(slot,Vector3(.294,.005,.012),.005,RUBBER,PAINT,FRONT)
		box(slot+Vector3(0,.006,.004),Vector3(.29,.009,.011),SHELL,GLAZE,Basis(Vector3.RIGHT,.31))

func drain():
	# Ribbed flexible drain and a metal clamp on the open side facing
	# the drum washer. Turn it over the standpipe behind this machine.
	var elbow=Vector3(-.405,.21,-.254)
	rod(elbow+Vector3.RIGHT*.042,elbow,.033,RUBBER,PAINT)
	var path=PackedVector3Array([elbow,elbow+Vector3.LEFT*.042,Vector3(-.462,.224,-.254),Vector3(-.463,.273,-.254),Vector3(-.463,.795,-.254),Vector3(-.46,.838,-.264),Vector3(-.44,.865,-.30),Vector3(-.42,.87,-.46),Vector3(-.42,.86,-.526),Vector3(-.42,.797,-.535),Vector3(-.42,.01,-.535)])
	sweep(path,.019,Color("857e70"),PAINT,10)
	for i in 17:
		var at=Vector3(-.463,.278+i*.031,-.254)
		rod(at,at+Vector3.UP*.008,.021,Color("544f48"),PAINT)
	for h in [.327,.713]:
		rod(Vector3(-.463,h,-.254),Vector3(-.463,h+.018,-.254),.023,CHROME)
		box(Vector3(-.425,h+.009,-.254),Vector3(.061,.016,.019),CHROME,METAL)
