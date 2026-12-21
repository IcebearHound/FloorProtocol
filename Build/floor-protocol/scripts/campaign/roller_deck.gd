extends "res://scripts/campaign/casting_surface.gd"
## Public equipment uses the same 76 mm running gear. The rear handle
## remains on its original interaction target in every chapter.
const RAD=.038
const GREY=Color("b6c0c2")
const BOSS=Color("beac82")
const BOARD=Color("a78970")
const BLUE=Color("a0c5ce")
const MOSS=Color("8bb8ae")
var axles=[]
var chassis: Node3D
var traveled=0.

func tyre():
	turn(Vector3.ZERO,[Vector2(.034,-.017),Vector2(.044,-.017),Vector2(.048,-.013),Vector2(.049,-.009),Vector2(.049,.009),Vector2(.048,.013),Vector2(.044,.017),Vector2(.034,.017),Vector2(.034,-.017)],Color.WHITE,RUBBER,28,AXLE)
	turn(Vector3.ZERO,[Vector2(.011,-.018),Vector2(.016,-.016),Vector2(.033,-.011),Vector2(.033,-.017),Vector2(.036,-.017),Vector2(.036,.017),Vector2(.033,.017),Vector2(.033,.011),Vector2(.016,.016),Vector2(.011,.018)],Color.WHITE,ZINC,28,AXLE)
	rod(Vector3.LEFT*.021,Vector3.RIGHT*.021,.013,Color.WHITE,IRON,18)
	for i in 6:
		var q=Basis(Vector3.RIGHT,i*TAU/6.)
		var y=q*Vector3(0,.023,.0)
		rod(y-Vector3.RIGHT*.0147,y+Vector3.RIGHT*.0147,.0054,GREY,RUBBER,10)
		box(q*Vector3(0,.0487,0),Vector3(.022,.001,.002),GREY,RUBBER,q)
	for side in [-1.,1.]:
		box(Vector3(.0178*side,.033,0),Vector3(.001,.005,.019),LIGHT,ORANGE)

func fork():
	for side in [-1.,1.]:
		var x=.022*side
		rod(Vector3(x,0,.009),Vector3(x,.042,-.01),.008,Color.WHITE,ZINC,12)
		rod(Vector3(x,0,.009),Vector3(x,.042,.003),.006,Color.WHITE,ZINC,12)
		rod(Vector3(x,0,.009),Vector3(side*.031,0,.009),.010,Color.WHITE,COPPER,6)
	rod(Vector3(-.022,.042,-.005),Vector3(.022,.042,-.005),.0035,SHADE,ZINC,16)
	rod(Vector3(-.028,0,.009),Vector3(.028,0,.009),.006,GREY,IRON)
	turn(Vector3(0,.042,0),[Vector2(0,0),Vector2(.025,0),Vector2(.026,.004),Vector2(.022,.009),Vector2(.021,.019),Vector2(0,.019)],BOSS,ZINC,18)

func skate(width: float):
	var steel=width-.019
	soft(Vector3(0,.103,0),Vector3(width,.036,.613),.036,GREY,ZINC,Basis.IDENTITY,.004)
	soft(Vector3(0,.122,0),Vector3(steel,.006,.59),.019,Color.WHITE,RUBBER,Basis.IDENTITY,.001)
	for x in [-1.,1.]:
		var rim=x*width*.5
		for z in [-1.,1.]:
			soft(Vector3(x*(width*.5-.035),.099,z*.267),Vector3(.083,.042,.092),.019,Color.WHITE,RUBBER)
			soft(Vector3(x*(width*.5-.035),.112,z*.267),Vector3(.085,.013,.093),.019,Color.WHITE,ORANGE)
		for j in 4:
			var pos=Vector3(rim,.104,-.176+j*.116)
			stud(pos,.47,Basis(Vector3.FORWARD,PI*x*.5))
	for j in 4:
		var yy=-.19+j*.127
		box(Vector3(0,.124,yy),Vector3(steel-.027,.002,.014),SHADE,ZINC)
	for j in 2:
		var z=1. if j else -1.
		box(Vector3(0,.104,.307*z),Vector3(width-.14,.024,.002),GREY,RUBBER)
		for pos in [-1.,1.]:
			casting(Vector3(pos*(width*.5-.113),.104,.309*z),Vector3(.052,.013,.004),.003,ORANGE)

func bar():
	for s in [-1.,1.]:
		var x=s*.19
		rod(Vector3(x,.093,.27),Vector3(x,.85,.27),.016,Color.WHITE,ZINC,16)
		for y in [.103,.665,.814]:
			rod(Vector3(x,y,.27),Vector3(x,y+.049,.27),.022,Color.WHITE,IRON,16)
			rod(Vector3(x,y+.036,.27),Vector3(x,y+.042,.27),.023,LIGHT,COPPER,16)
			stud(Vector3(x,y+.018,.291),.42)
		rod(Vector3(x,.121,.189),Vector3(x,.24,.266),.008,SHADE,ZINC,12)

func fit(stock: Node3D,kind: String):
	# Keep the collision owner, rack transform and original handle target.
	# Replace the old deck, cylinders and bars as one matched assembly.
	chassis=stock
	for piece in stock.get_children():
		if piece is MeshInstance3D: piece.free()
	var width=.467 if kind=="gate" else .684
	skate(width)
	if kind!="clinic": bar()
	attach(stock,"TreadPlate")
	var running=get_script().new()
	running.tyre()
	var tyre_mesh=running.bake()
	var fixing=get_script().new()
	fixing.fork()
	var pivot_mesh=fixing.bake()
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var mount=MeshInstance3D.new(); mount.mesh=pivot_mesh
			mount.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mount.name="Swivel"; stock.add_child(mount,true)
			mount.position=Vector3(x*(width*.5-.065),RAD,z*.235)
			var tread=MeshInstance3D.new(); tread.mesh=tyre_mesh
			tread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tread.name="Tyre"; mount.add_child(tread)
			tread.position.z=.009
			tread.scale=Vector3.ONE*RAD/.049
			axles.append({"pin":mount,"tyre":tread,"last":Vector3.INF,"distance":0.})

func roll():
	if not is_instance_valid(chassis): return
	var inverse=chassis.global_basis.orthonormalized().inverse()
	for pair in axles:
		var next=pair.pin.global_position
		var difference=inverse*(next-pair.last)
		pair.last=next
		difference.y=0.
		var distance=difference.length()
		if not difference.is_finite() or distance>.9 or distance<.00005: continue
		# Follow the wheel's own path through a turn. Reversing the cart
		# unwinds the hubs instead of snapping all four forks half a turn.
		var angle=atan2(difference.x,difference.z)
		var heading=pair.pin.rotation.y
		if absf(angle_difference(heading,angle))>PI*.5: angle+=PI
		var steer=lerp_angle(heading,angle,1.-exp(-distance/.03))
		pair.pin.rotation.y=steer
		var length_rolled=difference.dot(pair.pin.basis.z)
		pair.tyre.rotate_object_local(Vector3.RIGHT,length_rolled/RAD)
		pair.distance+=length_rolled
		traveled+=absf(length_rolled)*.25

func treatment():
	for s in [-1.,1.]:
		var x=s*.204
		for edge in [-1.,1.]:
			var z=edge*.189
			rod(Vector3(x,.124,z),Vector3(x,.508,z),.013,Color.WHITE,ZINC,14)
			for y in [.165,.432]:
				rod(Vector3(x,y,z),Vector3(x,y+.041,z),.018,Color.WHITE,IRON)
				stud(Vector3(x,y+.018,z+edge*.016),.51,Basis(Vector3.RIGHT,edge*PI*.5))
		rod(Vector3(x,.238,-.19),Vector3(x,.238,.19),.008,Color.WHITE,ZINC)
		var hand=s*.245
		rod(Vector3(hand,.503,-.307),Vector3(hand,1.,-.307),.016,Color.WHITE,ZINC,18)
		for y in [.504,.888,.969]:
			rod(Vector3(hand,y,-.307),Vector3(hand,y+.05,-.307),.021,BLUE,IRON)
			stud(Vector3(hand,y+.029,-.326),.53,Basis(Vector3.RIGHT,-PI*.5))
		rod(Vector3(hand,.512,-.312),Vector3(hand,.512,-.147),.021,SHADE,ZINC,16)
		rod(Vector3(hand,.666,-.305),Vector3(x,.483,-.176),.009,Color.WHITE,IRON)
	soft(Vector3(0,.154,0),Vector3(.48,.056,.431),.019,BLUE,JADE)
	soft(Vector3(0,.182,0),Vector3(.45,.019,.408),.016,SHADE,RUBBER)
	soft(Vector3(0,.494,0),Vector3(.654,.043,.469),.036,Color.WHITE,ZINC)
	soft(Vector3(0,.516,0),Vector3(.653,.010,.468),.036,BLUE,JADE)
	for s in [-1.,1.]:
		for j in [-1.,1.]:
			soft(Vector3(s*.29,.5,j*.197),Vector3(.083,.046,.085),.031,BLUE,RUBBER)
	rod(Vector3(-.27,1.,-.307),Vector3(.27,1.,-.307),.016,Color.WHITE,ZINC,18)
	for x in [-.159,.159]:
		rod(Vector3(x-.076,1.,-.307),Vector3(x+.076,1.,-.307),.022,LIGHT,ORANGE,16)
		for i in range(-6,7):
			var cx=x+i*.009
			rod(Vector3(cx-.0012,1.,-.307),Vector3(cx+.0012,1.,-.307),.0228,Color("966f4b"),ORANGE,14)

func toggle():
	# Strap lever pivots and indicator glass remain independent.
	soft(Vector3(0,0,-.05),Vector3(.046,.013,.120),.008,Color.WHITE,ZINC)
	soft(Vector3(0,.006,-.086),Vector3(.062,.022,.047),.009,Color.WHITE,RUBBER)
	rod(Vector3(-.036,.005,0),Vector3(.036,.005,0),.009,Color.WHITE,COPPER,12)
	for x in [-.029,.029]:
		box(Vector3(x,0,-.051),Vector3(.008,.021,.096),Color.WHITE,ZINC)
		for z in [-.034,-.018]:
			stud(Vector3(x,.011,z),.29,Basis.IDENTITY)

func relief_stock():
	soft(Vector3(0,.304,-.030),Vector3(.407,.346,.472),.043,MOSS,JADE)
	for s in [-1.,1.]:
		for x in [-.178,.178]:
			soft(Vector3(x,.292,-.03+s*.197),Vector3(.068,.336,.077),.019,GREY,ZINC)
	for y in [.143,.451,.484]:
		soft(Vector3(0,y,-.03),Vector3(.433,.035,.502),.031,LIGHT,IRON)
		soft(Vector3(0,y+.014,-.03),Vector3(.431,.013,.502),.031,LIGHT,ZINC)
	soft(Vector3(0,.508,-.03),Vector3(.427,.024,.496),.032,BLUE,JADE)
	for x in [-.136,.136]:
		for z in [-.287,.224]:
			casting(Vector3(x,.326,z),Vector3(.036,.39,.012),.005,ORANGE)
		soft(Vector3(x,.52,-.031),Vector3(.036,.013,.526),.005,Color.WHITE,ORANGE)
		casting(Vector3(x,.397,.235),Vector3(.063,.103,.015),.009,ZINC)
		casting(Vector3(x,.394,.245),Vector3(.043,.075,.01),.007,RUBBER)
		rod(Vector3(x-.037,.424,.252),Vector3(x+.037,.424,.252),.009,Color.WHITE,COPPER,14)
		stud(Vector3(x,.382,.252),.42)
	for z in [-.273,.212]:
		casting(Vector3(0,.32,z),Vector3(.175,.181,.009),.024,IRON)
		for extent in [Vector3(.128,.038,.012),Vector3(.038,.128,.012)]: casting(Vector3(0,.32,z+signf(z)*.008),extent,.004,PAINT,LIGHT)
	for x in [-.19,.19]:
		rod(Vector3(x,.65,.27),Vector3(x,.861,.27),.023,Color.WHITE,ORANGE,16)
		rod(Vector3(x,.828,.27),Vector3(x,.881,.27),.032,LIGHT,ZINC,16)
	rod(Vector3(-.182,.853,.27),Vector3(.182,.853,.27),.030,LIGHT,IRON)
