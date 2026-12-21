extends "res://scripts/campaign/casting_surface.gd"
## One pressed die shared by the 21 winding links, one fixed casting for
## the car. Keep needle, light, depth, ratchet, grip and warning on their
## original moving parents.
static var curl: ArrayMesh
const SMOKE=Color("465453")
const BLUE=Color("739799")
const BLACK=Color("30393a")

static func hardware(pivot: Node3D,i: int):
	if not curl:
		var section=new()
		section.hem()
		curl=section.bake()
	var lap=MeshInstance3D.new()
	lap.name="OverlappingHem"; lap.mesh=curl
	lap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(lap)
	if i not in [1,11,14,15]: return
	var b=new()
	if i==11: b.pull()
	elif i==14:
		b.casting(Vector3(0,0,.021),Vector3(.638,.079,.006),.009,b.RUBBER)
		for x in [-.298,.298]: b.stud(Vector3(x,0,.024),.49)
	else: b.stripe()
	b.attach(pivot,"Escutcheon")

func hem():
	# Lapped lower edge with one rolled bead, two shoulders and a soft v
	# on the back. Offset to clear the 33 mm source slat, front and rear.
	for side in [-1,1]:
		var dz=side*.018
		var v=Vector3(0,-.04,dz)
		rod(v-Vector3.RIGHT*.429,v+Vector3.RIGHT*.429,.0054,BLACK,IRON,10)
		v=Vector3(0,.017,dz)
		rod(v-Vector3.RIGHT*.404,v+Vector3.RIGHT*.404,.0024,BLUE,IRON,8)
		for x in [-.387,.387]:
			var p=Vector3(x,-.008,dz)
			rod(p,p+Vector3.BACK*.004*side,.0066,SMOKE,IRON,10)
			rod(p+Vector3.BACK*.004*side,p+Vector3.BACK*.005*side,.0046,LIGHT,IRON,8)

func stripe():
	casting(Vector3(0,0,.021),Vector3(.848,.08,.006),.003,RUBBER)
	for n in 10:
		box(Vector3((n-4.5)*.082,0,.024),Vector3(.039,.07,.002),BELT,PAINT,Basis(Vector3.BACK,-.48))

func pull():
	casting(Vector3(0,0,.022),Vector3(.382,.08,.006),.011,ZINC)
	casting(Vector3(0,0,.025),Vector3(.351,.067,.006),.01,RUBBER)
	for side in [-1,1]:
		var at=Vector3(.147*side,0,.028)
		casting(at+Vector3.BACK*.008,Vector3(.036,.060,.021),.008,ZINC)
		stud(at+Vector3.BACK*.018,.45)
	turn(Vector3(0,0,.043),[Vector2(.009,-.143),Vector2(.012,-.128),Vector2(.012,.128),Vector2(.009,.143)],Color.WHITE,ORANGE,24,AXLE)
	for i in 19:
		var x=.012*(i-9)
		turn(Vector3(x,0,.043),[Vector2(.011,-.0015),Vector2(.0125,-.001),Vector2(.0125,.001),Vector2(.011,.0015)],BELT if i not in [1,17] else BLACK,PAINT,16,AXLE)

func portal():
	for side in [-1,1]:
		var x=.44*side
		casting(Vector3(x,.984,.014),Vector3(.043,1.962,.024),.007,ZINC)
		casting(Vector3(x,.984,.028),Vector3(.019,1.935,.011),.005,RUBBER)
		for n in 6:
			var tip=Vector3(x,.089+n*.355,.034)
			stud(tip,.71)
			soft(tip-Vector3.BACK*.003,Vector3(.026,.006,.043),.006,SHADE,ZINC,FACE,.001)
		casting(Vector3(x,2.112,-.004),Vector3(.064,.231,.041),.009,IRON)
		for h in [2.035,2.19]: stud(Vector3(x,h,.017),.9)
	casting(Vector3(0,2.103,-.008),Vector3(.813,.204,.026),.012,IRON)
	casting(Vector3(0,2.117,.004),Vector3(.604,.077,.014),.012,RUBBER)
	for i in 27:
		casting(Vector3((i-13)*.021,2.117,.010),Vector3(.011,.058,.011),.005,ZINC)
	rod(Vector3(-.419,1.991,.003),Vector3(.419,1.991,.003),.010,Color.WHITE,ZINC,22)

func surround():
	# Perforated, seam-welded inner liner. Both walls in one static mesh.
	for side in 2:
		pose=Transform3D(Basis(Vector3.UP,-PI*.5*side),Vector3(0,1.14,-.415) if not side else Vector3(.404,1.14,0))
		casting(Vector3.ZERO,Vector3(.866,2.18,.012),.016,IRON,SMOKE)
		for x in [-.393,-.143,.143,.393]:
			casting(Vector3(x,0,.013),Vector3(.022,2.18,.022),.007,ZINC)
			casting(Vector3(x,0,.024),Vector3(.008,2.12,.004),.003,RUBBER)
			for p in 7: stud(Vector3(x,-.97+.31*p,.025),.47)
		for y in [-.66,.26,.81]:
			casting(Vector3(0,y,.014),Vector3(.86,.052,.023),.007,RUBBER)
			rod(Vector3(-.416,y+.022,.027),Vector3(.416,y+.022,.027),.004,Color.WHITE,ZINC,12)
		for group in 3:
			for j in 7:
				casting(Vector3((group-1)*.265,.48+.036*j,.005),Vector3(.161,.021,.014),.009,RUBBER)
				casting(Vector3((group-1)*.265,.485+.036*j,.01),Vector3(.165,.014,.01),.005,IRON)
		for n in 5:
			box(Vector3((-.241 if not side else .241)+.033*n-.066,.26,.029),Vector3(.018,.046,.002),BELT,PAINT,Basis(Vector3.BACK,-.46))
		# Screw-in cable gland and an orange conduit down to the panel.
		var x=-.292 if not side else .292
		rod(Vector3(x,-.63,.034),Vector3(x,.242,.034),.012,Color.WHITE,ORANGE,14)
		for k in 3:
			var at=Vector3(x,-.564+.359*k,.034)
			turn(at,[Vector2(.016,-.012),Vector2(.019,-.01),Vector2(.019,.01),Vector2(.016,.012)],Color.WHITE,ZINC,8)
			casting(at-Vector3.BACK*.014,Vector3(.073,.02,.032),.004,IRON)
			for u in [-.027,.027]:
				stud(at+Vector3.RIGHT*u,.45)
	pose=Transform3D(Basis(Vector3.UP,-PI*.25),Vector3(.362,1.16,-.362))
	casting(Vector3.ZERO,Vector3(.127,2.15,.054),.012,ZINC)
	casting(Vector3(0,.389,.037),Vector3(.092,.346,.033),.015,RUBBER)
	for x in [-.036,.036]:
		rod(Vector3(x,.225,.068),Vector3(x,.553,.068),.003,Color.WHITE,ZINC,10)
	for n in 6:
		rod(Vector3(-.036,.251+.055*n,.068),Vector3(.036,.251+.055*n,.068),.003,Color.WHITE,ZINC,10)
	for y in [.216,.56]:
		casting(Vector3(0,y,.047),Vector3(.107,.037,.079),.012,IRON)
		for x in [-.036,.036]: stud(Vector3(x,y,.086),.67)

func depth():
	# All Z measurements refer to the original gauge deck. The shaft
	# in this casting is concentric with the live handwheel.
	casting(Vector3(0,0,-.105),Vector3(.422,.341,.172),.033,IRON)
	casting(Vector3(0,0,-.033),Vector3(.468,.401,.038),.026,RUBBER)
	casting(Vector3(0,0,-.014),Vector3(.482,.419,.036),.028,ZINC)
	casting(Vector3(0,0,.005),Vector3(.473,.410,.016),.024,JADE)
	for x in [-.219,.219]:
		for y in [-.186,.186]: stud(Vector3(x,y,.013),.74)
	casting(Vector3(.089,.148,.014),Vector3(.222,.074,.012),.01,COPPER)
	casting(Vector3(.089,.148,.018),Vector3(.212,.065,.008),.009,RUBBER)
	for x in [.002,.176]: stud(Vector3(x,.149,.022),.46)
	for i in 7:
		casting(Vector3(.026+.021*i,-.185,.013),Vector3(.013,.017,.003),.004,RUBBER)
	var face=Vector3(-.122,0,.015)
	casting(face,Vector3(.17,.382,.021),.015,ZINC)
	casting(face+Vector3.BACK*.011,Vector3(.159,.37,.011),.012,RUBBER)
	casting(face+Vector3(.038,0,.018),Vector3(.05,.346,.009),.005,PAINT,IVORY)
	for k in 41:
		var bold=k%10==0
		var span=.038 if bold else .021 if k%2==0 else .011
		box(face+Vector3(.017+span/2.,.163-k*.00815,.023),Vector3(span,.003 if bold else .0016,.002),INK,GLAZE)
	for y in [-.0815,0.,.0815]: casting(face+Vector3(-.019,y,.017),Vector3(.053,.002,.002),.0007,ZINC)
	for x in [-.071,.071]:
		for y in [-.176,.176]: stud(face+Vector3(x,y,.016),.39)
