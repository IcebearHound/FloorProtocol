extends "res://scripts/campaign/casting_surface.gd"
## Close-up field tools in the original authored frames. World, hands, cart
## and pack inspector share the same castings and the original contact points.
const OIL=Color("37484a")
const DULL=Color("b6c3be")
const STAIN=Color("8c3822")
const THREAD=Color("e7bb70")
const WEB=Color("c1ad6b")
const TAR=Color("272721")
static var castings={}

static func dress(key: String,model: Node3D):
	if not castings.has(key):
		var toolset=new()
		match key:
			"pliers": toolset.snips()
			"power_tester": toolset.multimeter()
			"door_wedge": toolset.shoe()
			"fixed_strap":
				toolset.tie_down()
				var loose=new(); loose.tail()
				castings["free_end"]=loose.bake()
		castings[key]=toolset.bake()
	if key=="power_tester":
		for part in ["MeterCase","BlackLead","RedLead","SelectorDial"]: model.get_node(part).free()
	elif key=="pliers":
		for part in ["Jaw1","Jaw-1","Grip1","Grip-1"]: model.get_node(part).free()
	elif key=="fixed_strap":
		for part in model.get_children():
			if part is MeshInstance3D: part.free()
	var relief=MeshInstance3D.new()
	relief.name="FoldedWovenBand" if key=="fixed_strap" else "Detail"
	if key=="fixed_strap":
		var end=MeshInstance3D.new(); end.name="ShortFreeEnd"
		end.mesh=castings.free_end; model.add_child(end)
	relief.mesh=castings[key]
	model.add_child(relief)

# Edge piping and fabric share a cross section. No gaps between boxes when
# turning through a tight radius, even underneath the captive locking roller.
func band(points: Array):
	var shape=[Vector2(.027,0),Vector2(.026,.0021),Vector2(.022,.0022),Vector2(.021,.0021),
		Vector2(-.021,.0021),Vector2(-.022,.0022),Vector2(-.026,.0021),Vector2(-.027,0),
		Vector2(-.026,-.0021),Vector2(-.022,-.0022),Vector2(-.021,-.0021),
		Vector2(.021,-.0021),Vector2(.022,-.0022),Vector2(.026,-.0021)]
	use(CLOTH)
	var start=count
	for i in points.size():
		var delta: Vector2=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var up=Vector3(-delta.y,delta.x,0)
		var center=Vector3(points[i].x,points[i].y,0)
		for p in shape:
			var tint=Color("484735") if p.y==0. else THREAD if absf(p.x)>.0215 else WEB
			var n=Vector3.BACK*signf(p.x) if p.y==0. else up*signf(p.y)
			point(center+up*p.y+Vector3.BACK*p.x,n,tint)
		if i: join(count-2*shape.size(),shape.size())
	cap(start,shape.size(),false); cap(count-shape.size(),shape.size(),true)

func tie_down():
	var coil=[]
	for i in 145:
		var distance=float(i)/144.
		var a=TAU*distance*3.
		var radius=.016*distance
		coil.append(Vector2((.104+radius)*sin(a),(.022+radius)*cos(a)))
	# Wrap around the pin, turn back over the seam.
	coil.append_array([Vector2(.053,.038),Vector2(.076,.037),Vector2(.091,.035),
		Vector2(.098,.037),Vector2(.102,.042),Vector2(.102,.048),
		Vector2(.098,.053),Vector2(.089,.055),Vector2(.072,.051),
		Vector2(.048,.046),Vector2(-.011,.044)])
	band(coil)
	for x in [-.005,.006,.017,.028,.039]:
		box(Vector3(x,.047,0),Vector3(.0011,.0007,.044),STAIN)
	for d in [-1.,1.]:
		var z=d*.034
		soft(Vector3(.101,.046,z),Vector3(.063,.006,.031),.008,DULL,ZINC,FACE)
		for x in [.079,.097,.12]:
			rod(Vector3(x,.046,z),Vector3(x,.046,z+d*.006),.0057,Color.WHITE,COPPER,10)
		rod(Vector3(.101,.056,z),Vector3(.133,.073,z),.0046,DULL,ZINC,8)
	for x in [.078,.093,.12]:
		rod(Vector3(x,.046,-.034),Vector3(x,.046,.034),.007 if x==.093 else .005,Color.WHITE,ZINC,14)
	soft(Vector3(.122,.068,0),Vector3(.032,.006,.071),.008,Color.WHITE,ORANGE,Basis(Vector3.BACK,.48),.002)
	for i in 7:
		box(Vector3(.132,.072,.008*(i-3)),Vector3(.008,.007,.003),TAR,PAINT,Basis(Vector3.BACK,.48))

func tail():
	# Loose end returns through the second slot and below the roll.
	band([Vector2(.105,.036),Vector2(.111,.039),Vector2(.113,.046),Vector2(.119,.054),
		Vector2(.127,.051),Vector2(.133,.044),Vector2(.13,.026),Vector2(.126,.008),
		Vector2(.12,-.011),Vector2(.103,-.026),Vector2(.075,-.037),Vector2(.043,-.043),
		Vector2(.007,-.045),Vector2(-.036,-.047)])
	soft(Vector3(-.033,-.047,0),Vector3(.013,.006,.055),.004,TAR)

func snips():
	# Forged needle nose, milled cutter notches and two-colour dipped grips.
	var pivot=Vector3(0,.015,0)
	for side in [-1.,1.]:
		var angle=.095*side
		var axis=Basis(Vector3.UP,angle)
		soft(pivot+Vector3(side*.009,0,-.026),Vector3(.014,.02,.041),.005,Color.WHITE,IRON,axis)
		soft(pivot+Vector3(side*.007,0,-.053),Vector3(.009,.016,.052),.004,Color.WHITE,ZINC,axis,.002)
		soft(pivot+Vector3(side*.011,.0085,-.033),Vector3(.009,.002,.031),.004,DULL,ZINC,axis)
		for i in 8:
			var at=pivot+Vector3(side*(.0009+i*.00025),0,-.075+i*.00355)
			box(at,Vector3(.003,.014,.0017),DULL,ZINC,Basis(Vector3.UP,.29*side))
		# Crossing, shouldered pivot. The two arms seat at different heights.
		var pitch=.24*side
		axis=Basis(Vector3.UP,pitch)
		var base=pivot+Vector3(.009*side,0,0)
		soft(base+axis.z*.02+Vector3.UP*side*.0022,Vector3(.016,.015,.055),.006,Color.WHITE,ZINC,axis)
		var handle=base+axis.z*.076
		soft(handle,Vector3(.024,.022,.094),.011,Color.WHITE,ORANGE,axis,.008)
		soft(handle-axis.z*.036,Vector3(.033,.024,.012),.005,STAIN,PAINT,axis)
		soft(handle-axis.z*.034,Vector3(.034,.025,.005),.002,THREAD,PAINT,axis)
		soft(handle+axis.z*.006,Vector3(.018,.023,.069),.009,Color.WHITE,RUBBER,axis,.004)
		for i in 8:
			var rib=handle+axis.z*(.0078*i-.020)
			box(rib,Vector3(.014,.025,.0025),Color("566869"),PAINT,Basis(Vector3.UP,side*.52))
		soft(handle+axis.z*.039,Vector3(.023,.023,.016),.008,TAR,PAINT,axis)
		var mark=handle+axis.z*.037
		rod(mark-Vector3.UP*.012,mark+Vector3.UP*.012,.004,Color.WHITE,COPPER,12)
		rod(mark-Vector3.UP*.0125,mark+Vector3.UP*.0125,.0029,TAR,PAINT,10)
	turn(pivot,[Vector2(0,-.011),Vector2(.014,-.011),Vector2(.017,-.009),Vector2(.017,.008),Vector2(.015,.011),Vector2(0,.011)],DULL,ZINC)
	rod(pivot-Vector3.UP*.012,pivot+Vector3.UP*.012,.0105,Color.WHITE,IRON,22)
	rod(pivot-Vector3.UP*.013,pivot+Vector3.UP*.013,.0071,Color.WHITE,COPPER,6)
	box(pivot+Vector3.UP*.013,Vector3(.009,.0008,.0011),OIL,PAINT,Basis(Vector3.UP,.4))
	tube([Vector3(-.019,.015,.056),Vector3(.005,.015,.04),Vector3(.018,.015,.044)],.0012,DULL,ZINC)

func shoe():
	# The rubber core keeps its original taper and contact. A moulded lip
	# runs around the heel and a separate metal eye carries the pull loop.
	var rot=Basis(Vector3.RIGHT,-atan2(.032,.14))
	var center=Vector3(0,.016,0)
	# End the 5 mm top skin at the first tread, before its underside
	# crosses the sole. The heel remains 72.5 mm along the slope.
	soft(center+rot.z*.0065,Vector3(.053,.005,.132),.006,Color.WHITE,RUBBER,rot,.002)
	soft(Vector3(0,.002,0),Vector3(.053,.004,.142),.004,Color.WHITE,RUBBER)
	soft(Vector3(0,.015,.0665),Vector3(.053,.026,.009),.003,Color.WHITE,RUBBER)
	for i in 13:
		var origin=center+rot.z*(i*.0097-.057)+rot.y*.003
		for side in [-1.,1.]:
			var bar=rot*Basis(Vector3.UP,.29*side)
			soft(origin+rot*Vector3(.0104*side,0,0),Vector3(.024,.003,.0048),.002,Color.WHITE,RUBBER if i<10 else ORANGE,bar)
	for d in [-1.,1.]:
		rod(Vector3(d*.023,.006,-.033),Vector3(d*.023,.006,.062),.0026,Color.WHITE,RUBBER)
		rod(Vector3(d*.025,.014,.053),Vector3(d*.027,.014,.053),.0064,Color.WHITE,ZINC,12)
		rod(Vector3(d*.022,.014,.053),Vector3(d*.022,.014,.079),.0029,DULL,ZINC)
	rod(Vector3(-.022,.014,.079),Vector3(.022,.014,.079),.0034,Color.WHITE,ZINC,14)
	rod(Vector3(-.013,.014,.079),Vector3(.013,.014,.079),.004,Color.WHITE,ORANGE)

func multimeter():
	# Keep the supplied LCD face at 84 mm and the two real ends of the
	# test leads. At the alley cabinet the moving slide supplies live digits
	# 1.8 mm above the face, and connects each lead to its own sliding shoe.
	var body=Vector3(0,.04,0)
	soft(body,Vector3(.12,.079,.2),.017,Color.WHITE,ORANGE,Basis.IDENTITY,.009)
	soft(body+Vector3.DOWN*.006,Vector3(.121,.006,.201),.017,Color.WHITE,RUBBER)
	soft(body+Vector3.UP*.036,Vector3(.107,.013,.169),.012,Color("ffd36a"),PAINT)
	soft(Vector3(0,.079,-.038),Vector3(.091,.008,.068),.007,Color.WHITE,RUBBER)
	soft(Vector3(0,.079,-.038),Vector3(.082,.009,.058),.005,DULL,ZINC)
	soft(Vector3(0,.084,-.038),Vector3(.077,.0009,.052),.003,Color("708679"),GLAZE)
	for side in [-1.,1.]:
		for z in [-.083,.083]:
			var foot=body+Vector3(.049*side,0,z)
			soft(foot,Vector3(.029,.084,.043),.011,Color.WHITE,RUBBER,Basis.IDENTITY,.008)
			var rivet=foot+Vector3.UP*.041
			rod(rivet,rivet+Vector3.UP*.002,.004,DULL,ZINC,12)
			box(rivet+Vector3.UP*.002,Vector3(.004,.001,.00095),OIL)
		for i in range(-4,5):
			soft(body+Vector3(.059*side,.002,.0125*i),Vector3(.009,.06,.007),.003,Color.WHITE,RUBBER)
		var red=side>0.
		var color=Color("c13f1b") if red else Color("333537")
		var socket=Vector3(side*.032,.082,.069)
		rod(socket,socket+Vector3.UP*.004,.011,Color.WHITE,RUBBER,16)
		rod(socket,socket+Vector3.UP*.008,.008,color,PAINT,12)
		var cable=[socket+Vector3.UP*.008,socket+Vector3(.001*side,.016,0),
			Vector3(.035*side,.099,.081),Vector3(.04*side,.095,.107),Vector3(.055*side,.076,.14),
			Vector3(.078*side,.041,.166),Vector3(.08*side,.022,.188)]
		rod(cable[0],cable[2],.0054,color,PAINT)
		tube(cable,.0033,color,PAINT)
		var tip=Vector3(.08*side,.009,.21 if red else .22)
		var unit=(tip-cable[-1]).normalized()
		rod(cable[-1]-unit*.009,tip-unit*.007,.0052,color,PAINT)
		rod(cable[-1]-unit*.006,cable[-1]-unit*.003,.0071,Color.WHITE,RUBBER)
		rod(tip-unit*.008,tip,.0032,Color.WHITE,COPPER,12)
	# Switch bezel, detents and a small index tab.
	var dial=Vector3(0,.082,.03)
	rod(dial,dial+Vector3.UP*.006,.0238,Color.WHITE,RUBBER,28)
	for i in 17:
		var rot=Basis(Vector3.UP,(i-8)*.29)
		box(dial-rot.z*.029,Vector3(.0025,.002,.005),STAIN if i<5 else OIL,PAINT,rot)
		box(dial-rot.z*.0225,Vector3(.002,.013,.003),DULL,ZINC,rot)
	rod(dial,dial+Vector3.UP*.011,.021,Color.WHITE,IRON,24)
	var rot=Basis(Vector3.UP,-.58)
	soft(dial+Vector3.UP*.012,Vector3(.012,.011,.043),.005,Color.WHITE,RUBBER,rot)
	box(dial+Vector3.UP*.0175-rot.z*.011,Vector3(.004,.001,.015),THREAD,PAINT,rot)
	# On the back the battery door is still visible when the player rotates it.
	soft(Vector3(0,0,.025),Vector3(.081,.006,.11),.008,Color.WHITE,IRON)
	for x in [-.03,.03]: rod(Vector3(x,-.004,.058),Vector3(x,.001,.058),.004,DULL,ZINC)
