extends "res://scripts/campaign/route_objects.gd"
## Compiled together with the adapted chassis. Metres; game forward is -Z.
const PIVOT=Vector3(0,.965,-.463)
const RED=Color("9c3028")
const TEAL=Color("1a6466")
const TAN=Color("613b2c")
const Kit=preload("res://scripts/campaign/route_objects.gd")

static func part(parent: Node3D,key: String,at: Vector3) -> Node3D:
	var out=Node3D.new()
	out.name=key; out.position=at; parent.add_child(out)
	return out

static func fit_cruiser(bike,fork,main,steering,lamp,tail):
	# The donor's trim floats at the side stands and above the tank. Build
	# one linked steering head and a two-place, stepped bench instead.
	steering.pose.origin=-PIVOT
	var head=Vector3(0,.986,-.459)
	steering.rod(Vector3(0,.88,-.522),head,.038,STEEL)
	steering.tube([Vector3(-.421,1.19,-.196),Vector3(-.276,1.19,-.209),Vector3(-.167,1.103,-.325),Vector3(-.086,1.079,-.38),Vector3(.086,1.079,-.38),Vector3(.167,1.103,-.325),Vector3(.276,1.19,-.209),Vector3(.421,1.19,-.196)],.014,STEEL)
	steering.rod(Vector3(0,.781,-.559),Vector3(0,.781,-.629),.022,RUBBER)
	steering.turn(Vector3(0,.78,-.699),[Vector2(.071,-.008),Vector2(.087,-.004),Vector2(.088,.003),Vector2(.083,.006),Vector2(.072,.006)],BRASS,METAL,36,Basis(Vector3.RIGHT,-PI*.5))
	for i in range(-3,4):
		var y=i*.018
		var w=sqrt(.071*.071-y*y)
		steering.rod(Vector3(-w,.78+y,-.701),Vector3(w,.78+y,-.701),.00135,STEEL,METAL,6)
	steering.turn(Vector3(0,1.098,-.42),[Vector2(.039,-.041),Vector2(.051,-.021),Vector2(.051,.009),Vector2(0,.009)],RUBBER,PAINT,28,Basis(Vector3.RIGHT,.52))
	steering.rod(head,Vector3(0,1.08,-.433),.011,STEEL)
	main.rod(Vector3(0,.605,.43),Vector3(0,.746,.86),.027,RUBBER)
	main.turn(Vector3(0,.996,-.176),[Vector2(.046,-.008),Vector2(.046,.005),Vector2(.039,.009),Vector2(0,.009)],STEEL,METAL,28)
	main.rod(Vector3(-.09,.32,-.06),Vector3(.09,.32,-.06),.158,INK)
	main.rod(Vector3(0,.81,-.414),Vector3(0,.96,-.46),.037,RUBBER)
	# Solid cylinder cores below the cooling fins, ignition leads, oil
	# inspection covers and a bolted centre spine between the two pads.
	for row in [[-.14,-.06],[.079,.065]]:
		main.rod(Vector3(0,.424,row[0]),Vector3(0,.782,row[0]+row[1]),.066,Color("434749"))
		main.tube([Vector3(0,.738,row[0]+row[1]),Vector3(.102,.72,row[0]),Vector3(.113,.623,.024),Vector3(.1,.354,.059)],.008,INK,PAINT)
	main.soft(Vector3(0,.725,.468),Vector3(.328,.12,.124),.047,TAN,PAINT,Basis(Vector3.RIGHT,-.21),.025)
	for s in [-1.,1.]:
		steering.rod(Vector3(s*.096,.39,-.808),Vector3(s*.057,.679,-.798),.0085,STEEL)
		steering.rod(Vector3(s*.057,.679,-.798),Vector3(s*.057,.646,-.972),.005,BRASS)
		main.rod(Vector3(s*.132,.352,-.038),Vector3(s*.198,.352,-.038),.09,RUBBER)
		main.rod(Vector3(s*.194,.352,-.038),Vector3(s*.205,.352,-.038),.068,Color("696a65"))
		for i in 6:
			var cap=Vector3(s*.198,.352,-.038)+Vector3.UP.rotated(Vector3.RIGHT,i*PI/3.)*.076
			main.rod(cap,cap+Vector3.RIGHT*s*.005,.005,STEEL,METAL,6)
		main.tube([Vector3(.147*s,.307,.013),Vector3(.211*s,.196,.016),Vector3(.209*s,.198,.258),Vector3(.191*s,.28,.351)],.022,STEEL)
		main.rod(Vector3(.19*s,.27,.351),Vector3(.19*s,.417,.841),.04,Color("999b97"),METAL,24)
		main.rod(Vector3(.19*s,.417,.841),Vector3(.19*s,.427,.873),.036,RUBBER,PAINT,24)
		main.rod(Vector3(.097*s,.568,.866),Vector3(.175*s,.568,.928),.007,INK)
		main.rod(Vector3(.175*s,.568,.928),Vector3(.175*s,.568,.968),.026,SAFFRON,GLAZE,20)
		steering.rod(Vector3(.093*s,.795,-.581),Vector3(.169*s,.795,-.581),.008,STEEL)
		steering.rod(Vector3(.169*s,.795,-.581),Vector3(.169*s,.795,-.61),.026,SAFFRON,GLAZE,20)
		main.rod(Vector3(.12*s,.589,.869),Vector3(.124*s,.729,.855),.013,STEEL)
		main.rod(Vector3(.12*s,.575,.867),Vector3(.101*s,.562,1.021),.012,STEEL)
	main.soft(Vector3(0,.454,1.019),Vector3(.182,.103,.012),.006,INK,PAINT,Basis(Vector3.RIGHT,-.18))
	main.soft(Vector3(0,.454,1.026),Vector3(.163,.088,.009),.004,Color("dcc795"),PAINT,Basis(Vector3.RIGHT,-.18))
	for n in 9:
		main.box(Vector3((n-4)*.015,.455,1.033),Vector3(.006,.023 if n%3!=0 else .035,.002),INK,PAINT,Basis(Vector3.RIGHT,-.18))
	for s in [-1.,1.]:
		var grip=Vector3(.35*s,1.19,-.202)
		part(fork,"GripL" if s<0 else "GripR",grip-PIVOT)
		steering.rod(Vector3(.06*s,.972,-.46),Vector3(.06*s,1.085,-.38),.021,STEEL)
		steering.rod(Vector3(.288*s,1.19,-.209),Vector3(.419*s,1.19,-.196),.019,RUBBER,PAINT,16)
		steering.rod(Vector3(.418*s,1.19,-.196),Vector3(.427*s,1.19,-.195),.02,BRASS,METAL,16)
		steering.soft(Vector3(.27*s,1.185,-.21),Vector3(.043,.058,.058),.009,INK)
		steering.tube([Vector3(.27*s,1.2,-.213),Vector3(.302*s,1.206,-.25),Vector3(.407*s,1.187,-.25)],.0055,STEEL)
		steering.tube([Vector3(.27*s,1.195,-.225),Vector3(.276*s,1.304,-.292),Vector3(.359*s,1.344,-.302)],.006,STEEL)
		var glass=Vector3(.366*s,1.351,-.3)
		steering.soft(glass,Vector3(.138,.024,.092),.043,RUBBER,PAINT,FACE,.009)
		steering.soft(glass+Vector3.BACK*.011,Vector3(.125,.005,.081),.038,STEEL,METAL,FACE)
		steering.tube([Vector3(.254*s,1.163,-.24),Vector3(.197*s,1.021,-.353),Vector3(.138*s,.98,-.513),Vector3(.1*s,.887,-.515)],.005,RUBBER,PAINT)
		# Extend the subframe to the pillion, upholster it, and add two
		# load-bearing rails. Peg heights account for the boot sole.
		main.tube([Vector3(.117*s,.431,.327),Vector3(.117*s,.698,.763),Vector3(.117*s,.756,.876),Vector3(.114*s,.776,.604)],.018,RUBBER)
		main.rod(Vector3(.099*s,.47,.357),Vector3(.161*s,.379,.417),.016,STEEL)
		main.tube([Vector3(.129*s,.727,.576),Vector3(.207*s,.951,.622),Vector3(.207*s,.969,.742),Vector3(.207*s,.962,.865),Vector3(.143*s,.767,.881)],.014,STEEL)
		main.rod(Vector3(.207*s,.965,.683),Vector3(.207*s,.965,.838),.018,RUBBER,PAINT)
		for row in [[.262,-.112],[.373,.428]]:
			main.rod(Vector3(.09*s,row[0],row[1]),Vector3(.309*s,row[0],row[1]),.017,STEEL)
			main.rod(Vector3(.201*s,row[0],row[1]),Vector3(.304*s,row[0],row[1]),.021,RUBBER,PAINT)
			for n in 5:
				var x=(.209+n*.021)*s
				main.rod(Vector3(x,row[0],row[1]),Vector3(x+.004*s,row[0],row[1]),.022,INK,PAINT)
		main.rod(Vector3(.13*s,.292,.214),Vector3(.109*s,.262,-.112),.018,RUBBER)
		main.rod(Vector3(.091*s,.447,.337),Vector3(.217*s,.373,.428),.018,RUBBER)
		main.rod(Vector3(.104*s,.292,.046),Vector3(.104*s,.252,-.123),.012,STEEL)
		# Pinstripe and a small enameled watch badge either side of the tank.
		main.rod(Vector3(.188*s,.881,-.194),Vector3(.204*s,.881,-.194),.061,BRASS,METAL,32)
		main.rod(Vector3(.204*s,.881,-.194),Vector3(.206*s,.881,-.194),.054,TEAL,GLAZE,32)
		sprig(main,Vector3(.208*s,.881,-.194))
	for bench in [[.27,.724,.371,.44],[.714,.815,.347,.423]]:
		var mid=Vector3(0,bench[1],bench[0])
		var span=Vector3(bench[2],.095,bench[3])
		main.soft(mid-Vector3.UP*.044,span,.097,Color("2b201c"),PAINT,Basis.IDENTITY,.028)
		main.soft(mid,span,.1,TAN,PAINT,Basis.IDENTITY,.032)
		for n in range(-3,4):
			main.soft(mid+Vector3(0,.04,n*.046),Vector3(span.x-absf(n)*.019-.04,.022,.043),.021,Color("724634"),PAINT,Basis.IDENTITY,.009)
		for s in [-1.,1.]:
			for n in range(-7,8):
				main.box(mid+Vector3((span.x*.5+.0003)*s,.014,n*.017),Vector3(.001,.002,.009),KRAFT)
	main.soft(Vector3(0,.835,.938),Vector3(.285,.15,.073),.033,RUBBER,PAINT,Basis(Vector3.RIGHT,.18),.028)
	main.soft(Vector3(0,.853,.91),Vector3(.264,.125,.058),.026,TAN,PAINT,Basis(Vector3.RIGHT,.18),.023)
	main.soft(Vector3(0,.534,1.012),Vector3(.18,.069,.058),.023,INK)
	tail.soft(Vector3(0,.538,1.045),Vector3(.148,.041,.018),.009,Color("dc3019"),GLAZE)
	var stand=Kit.new()
	stand.rod(Vector3.ZERO,Vector3(-.166,-.301,.089),.014,INK)
	stand.soft(Vector3(-.166,-.301,.089),Vector3(.06,.012,.065),.018,STEEL,METAL)
	stand.mount(bike,"Stand",1,40.).position=Vector3(-.128,.307,.047)
	main.mount(bike,"Heritage",1,70.)
	steering.mount(fork,"Bars",1,64.)
	lamp.mount(fork,"Head",1,80.)
	tail.mount(bike,"Tail",1,80.)

static func sprig(mesh,at: Vector3):
	mesh.rod(at-Vector3.UP*.035,at+Vector3.UP*.033,.0028,BRASS)
	for n in range(-1,2):
		var h=at+Vector3.UP*(n*.016-.008)
		for s in [-1.,1.]:
			mesh.rod(h,h+Vector3(0,.014,.022*s),.0047,BRASS)

static func balance_board(board):
	var deck=Kit.new()
	var lamps=Kit.new()
	var tail=Kit.new()
	deck.rod(Vector3(-.341,.122,0),Vector3(.341,.122,0),.051,RUBBER,PAINT,24)
	for s in [-1.,1.]:
		var center=Vector3(.15*s,.128,0)
		deck.soft(center-Vector3.UP*.025,Vector3(.282,.094,.319),.065,TEAL,GLAZE,Basis.IDENTITY,.03)
		deck.soft(center+Vector3.UP*.009,Vector3(.276,.024,.311),.065,BRASS,METAL)
		deck.soft(center+Vector3.UP*.019,Vector3(.251,.028,.289),.051,RUBBER,PAINT,Basis.IDENTITY,.01)
		for j in range(-7,8):
			var width=.097-maxf(0,absi(j)-5)*.01
			for side in [-1.,1.]:
				deck.rod(center+Vector3(0,.034,j*.016+.009),center+Vector3(width*side,.034,j*.016-.008),.0033,Color("43474a"),PAINT,6)
		# Radiused wheel fairings follow a 142-degree arc over each tyre.
		var hub=Vector3(.337*s,.133,0.)
		for j in range(-16,16):
			var angle=(j+.5)*.0785
			var rot=Basis(Vector3.RIGHT,angle)
			deck.box(hub+rot.y*.151,Vector3(.122,.009,.0123),TEAL,GLAZE,rot)
			deck.box(hub+rot.y*.156+Vector3(.046*s,0,0),Vector3(.009,.002,.0124),SAFFRON,METAL,rot)
		deck.rod(hub-Vector3(.057*s,0,0),hub+Vector3(-.057*s,.151,0),.014,TEAL,GLAZE)
		var wheel=Kit.new()
		var axis=Basis(Vector3.BACK,PI*.5*s)
		wheel.turn(Vector3.ZERO,[Vector2(0,-.046),Vector2(.101,-.046),Vector2(.123,-.041),Vector2(.132,-.032),Vector2(.132,.032),Vector2(.123,.041),Vector2(.101,.046),Vector2(0,.046)],Color("1f2223"),PAINT,40,axis)
		for j in 28:
			var rot=Basis(Vector3.RIGHT,j*TAU/28.)
			for side in [-1.,1.]:
				wheel.box(rot.y*.133+Vector3.RIGHT*.019*side,Vector3(.04,.004,.013),RUBBER,PAINT,rot*Basis(Vector3.UP,.24*side))
		var cap=Vector3(.049*s,0,0)
		wheel.rod(cap-Vector3(.01*s,0,0),cap,.096,STEEL,METAL,32)
		wheel.rod(cap,cap+Vector3(.003*s,0,0),.084,TEAL,GLAZE,32)
		for j in 6:
			var dir=Vector3.UP.rotated(Vector3.RIGHT,j*TAU/6.)
			wheel.rod(cap+dir*.072,cap+dir*.072+Vector3(.005*s,0,0),.005,BRASS)
		sprig(wheel,cap+Vector3(.005*s,0,0))
		wheel.mount(board,"Left" if s<0 else "Right",1,50.).position=hub
		lamps.soft(center+Vector3(0,-.017,-.158),Vector3(.152,.014,.011),.004,Color("d4fff2"),GLAZE)
		tail.soft(center+Vector3(0,-.017,.158),Vector3(.108,.014,.011),.004,Color("fe6231"),GLAZE)
		deck.soft(center+Vector3(0,-.017,-.154),Vector3(.177,.027,.011),.005,INK)
	deck.rod(Vector3(-.027,.123,0),Vector3(.027,.123,0),.059,BRASS,METAL,32)
	deck.mount(board,"Deck",1,50.)
	lamps.mount(board,"Head",1,58.)
	tail.mount(board,"Tail",1,58.)
