extends "res://scripts/campaign/casting_surface.gd"
## Freestanding fixtures fit around the original cabinet fronts. The stove
## occupies the existing notch; none of the drawer or fridge pivots move.
const TOP=1.481
const RANGE=Vector3(5.465,.478,-4.914)
const FACE_ROOM=Basis(Vector3.UP,-PI*.5)
const OVENSIDE=Vector3(5.391,TOP,-3.212)
const TIMER=Vector3(.193,.211,.201)
const NAVY=Color("24333c")
const JET=Color("25282a")
const HONEY=Color("e6c083")
const LIME=Color("b5c08c")
const OXIDE=Color("a34428")
const CREAM=Color("ddd6c6")
const AQUA=Color("517978")
const STEEL=Color("adb7ba")

static func install(home: Node3D,visual: Node3D,layer: int):
	for key in ["Stove","Microwave_02","Microwave_door_02","Cooking_pot","Cooking_pot_02","Coffee_maker","Coffee_maker_cup","Pot_lid","Pot_lid_02","Radio_01_001","Toaster_02","Sarten_01","tumbler"]:
		visual.get_node(key).hide()
	var b=new()
	b.pose=Transform3D(FACE_ROOM,RANGE)
	b.oven()
	b.hobs()
	b.stockpot()
	b.skillet()
	b.warmer()
	b.coffee()
	b.toaster()
	b.counter_timer()
	b.mount(home,"Breakfast",layer,16.)

static func minute_dial(memory):
	# A second clock to check against the time of the incoming text.
	# Stay on the house circuit, separate from the battery in the handset.
	var time=memory.letters(memory,OVENSIDE+FACE_ROOM*TIMER,"08:00",.023,Color("8cddae"),memory.DIGITS)
	time.name="KitchenMinute"
	time.basis=FACE_ROOM
	time.shaded=false
	return time

func letterbox(at: Vector3,w: float,h: float):
	casting(at,Vector3(w,h,.009),.014,PAINT,JET)
	casting(at+Vector3.BACK*.004,Vector3(w-.014,h-.016,.006),.009,GLAZE,Color("14191b"))

func oven():
	soft(Vector3(0,.501,0),Vector3(.775,.951,.661),.022,CREAM,PAINT)
	casting(Vector3(0,.129,.344),Vector3(.753,.146,.042),.012,ZINC)
	casting(Vector3(0,.132,.358),Vector3(.739,.125,.024),.009,GLAZE,CREAM)
	for x in [-.309,.309]:
		rod(Vector3(x,.004,.236),Vector3(x,.044,.236),.031,JET,PAINT)
		rod(Vector3(x,.004,-.236),Vector3(x,.044,-.236),.031,JET,PAINT)
		rod(Vector3(.67*x,.16,.375),Vector3(.67*x,.16,.383),.007,BRASS,METAL)
	for s in [-1,1]:
		box(Vector3(.38*s,.58,.332),Vector3(.009,.814,.009),STEEL,METAL)
	casting(Vector3(0,.523,.343),Vector3(.748,.613,.048),.023,GLAZE,IVORY)
	casting(Vector3(0,.514,.366),Vector3(.684,.459,.019),.022,METAL,STEEL)
	letterbox(Vector3(0,.513,.381),.673,.451)
	casting(Vector3(0,.508,.389),Vector3(.59,.331,.004),.021,PAINT,Color("20262a"))
	for i in 6:
		var y=.369+i*.054
		var tone=Color("303439") if i%2 else Color("252b2f")
		for side in [-1,1]:
			box(Vector3(.261*side,y,.3916),Vector3(.066,.006,.001),tone)
		if i==2 or i==4:
			box(Vector3(0,y,.3918),Vector3(.556,.006,.001),tone)
	for i in 19: box(Vector3(.029*(i-9),.254,.369),Vector3(.017,.008,.003),JET)
	# Hollow bow handle and the two hinges on the outside of the leaf.
	for s in [-1,1]:
		casting(Vector3(.282*s,.782,.395),Vector3(.064,.048,.094),.018,METAL,STEEL)
		casting(Vector3(.31*s,.224,.374),Vector3(.053,.026,.032),.005,METAL,STEEL)
	rod(Vector3(-.316,.782,.442),Vector3(.316,.782,.442),.021,LIGHT,ZINC,20)
	casting(Vector3(0,.917,.346),Vector3(.755,.161,.051),.014,GLAZE,IVORY)
	for i in 5:
		var point=Vector3(.144*(i-2),.909,.373)
		turn(point,[Vector2(.052,-.003),Vector2(.052,.005),Vector2(.05,.009),Vector2(0,.009)],STEEL,METAL,28,FACE)
		turn(point,[Vector2(.041,.008),Vector2(.04,.027),Vector2(.034,.041),Vector2(0,.041)],NAVY,GLAZE,28,FACE)
		casting(point+Vector3.BACK*.039,Vector3(.021,.077,.035),.009,PAINT,NAVY)
		box(point+Vector3(0,.028,.057),Vector3(.004,.013,.002),HONEY)
		for j in range(-5,6):
			var rot=Basis(Vector3.BACK,j*.444)
			box(point+rot.y*.062,Vector3(.003,.009 if j%5==0 else .005,.002),OXIDE if j==0 else JET,PAINT,rot)

func hobs():
	soft(Vector3(0,.993,0),Vector3(.782,.036,.689),.017,STEEL,METAL)
	soft(Vector3(0,1.011,0),Vector3(.749,.009,.638),.016,JET,GLAZE)
	for s in [-1,1]:
		for z in [-1,1]:
			var at=Vector3(.183*s,1.014,.154*z)
			turn(at,[Vector2(.104,0),Vector2(.104,.006),Vector2(.088,.011),Vector2(.064,.01),Vector2(.06,.019),Vector2(0,.019)],STEEL,METAL,28)
			turn(at,[Vector2(.056,.018),Vector2(.057,.027),Vector2(.049,.03),Vector2(0,.03)],NAVY,PAINT,24)
			for i in 4:
				var axis=Basis(Vector3.UP,i*PI*.5)
				box(at+axis.x*.116+Vector3.UP*.023,Vector3(.099,.041,.012),Color("414448"),PAINT,axis)
		casting(Vector3(.172*s,1.03,-.319),Vector3(.367,.108,.042),.008,METAL,STEEL)

func stockpot():
	var at=Vector3(-.183,1.0575,.154)
	turn(at,[Vector2(0,0),Vector2(.105,0),Vector2(.129,.011),Vector2(.138,.026),Vector2(.138,.133),Vector2(.139,.155),Vector2(.135,.16),Vector2(.132,.157)],AQUA,GLAZE,36)
	turn(at,[Vector2(.14,.038),Vector2(.14,.051)],IVORY,GLAZE,36)
	turn(at,[Vector2(.141,.144),Vector2(.141,.152),Vector2(.136,.16),Vector2(.123,.16)],STEEL,METAL,36)
	for side in [-1,1]:
		var bend=PackedVector3Array()
		for i in 12:
			var a=PI*i/11.
			bend.append(at+Vector3((.128+.056*sin(a))*side,.104+.017*sin(a),.054*cos(a)))
		sweep(bend,.012,STEEL,METAL)
		for z in [-.053,.053]:
			rod(at+Vector3(.113*side,.104,z),at+Vector3(.137*side,.104,z),.018,Color.WHITE,ZINC)
	turn(at,[Vector2(.144,.154),Vector2(.144,.162),Vector2(.128,.167),Vector2(.087,.184),Vector2(.031,.188),Vector2(0,.188)],CREAM,GLAZE,36)
	turn(at,[Vector2(.026,.188),Vector2(.015,.196),Vector2(.028,.207),Vector2(.029,.217),Vector2(.023,.223),Vector2(0,.223)],JET,GLAZE,24)
	turn(at+Vector3(.083,0,.042),[Vector2(.009,.177),Vector2(.008,.186),Vector2(.005,.186)],STEEL,METAL,16)

func skillet():
	var at=Vector3(.183,1.0575,.154)
	turn(at,[Vector2(0,0),Vector2(.096,0),Vector2(.121,.014),Vector2(.141,.067),Vector2(.141,.072)],OXIDE,GLAZE,36)
	turn(at,[Vector2(.142,.068),Vector2(.142,.074),Vector2(.136,.074),Vector2(.136,.067)],STEEL,METAL,36)
	turn(at,[Vector2(.137,.068),Vector2(.112,.022),Vector2(.094,.013),Vector2(0,.013)],NAVY,PAINT,36)
	var origin=pose
	pose=origin*Transform3D(Basis(Vector3.UP,-.51)*Basis(Vector3.BACK,.19),at)
	soft(Vector3(.151,.014,0),Vector3(.064,.021,.052),.007,STEEL,METAL)
	soft(Vector3(.262,.016,0),Vector3(.181,.034,.056),.021,Color("c58958"),WOOD)
	rod(Vector3(.318,.008,0),Vector3(.318,.0337,0),.012,BRASS,METAL,16)
	rod(Vector3(.318,.033,0),Vector3(.318,.0345,0),.007,NAVY,PAINT,12)
	pose=origin

func warmer():
	pose=Transform3D(FACE_ROOM,OVENSIDE)
	for s in [-1,1]:
		for z in [-1,1]:
			rod(Vector3(.229*s,0,.143*z),Vector3(.229*s,.015,.143*z),.017,JET,PAINT)
	soft(Vector3(0,.153,0),Vector3(.541,.284,.367),.021,AQUA,GLAZE,Basis.IDENTITY,.014)
	casting(Vector3(0,.154,.183),Vector3(.533,.279,.021),.013,METAL,STEEL)
	casting(Vector3(-.068,.154,.196),Vector3(.387,.269,.02),.016,GLAZE,NAVY)
	letterbox(Vector3(-.09,.154,.207),.297,.212)
	# Inside the perforated shield the reflection fades at the sides.
	for i in range(-17,18):
		box(Vector3(-.09+i*.0077,.154,.2146),Vector3(.002,.184,.0007),Color("373e43"))
	for i in 23:
		box(Vector3(-.09,.07+i*.0076,.215),Vector3(.272,.0018,.0006),Color("353940"))
	for y in [.065,.244]:
		rod(Vector3(.088,y,.195),Vector3(.088,y,.243),.012,STEEL,METAL,14)
	rod(Vector3(.088,.057,.243),Vector3(.088,.252,.243),.012,CREAM,GLAZE,16)
	for x in [-1,1]:
		for i in 10:
			box(Vector3(.2709*x,.23,-.124+.014*i),Vector3(.001,.063,.006),NAVY)
	casting(Vector3(.193,.211,.195),Vector3(.112,.049,.008),.006,GLAZE,JET)
	for i in 5: box(Vector3(.155+.019*i,.26,.194),Vector3(.011,.003,.003),NAVY)
	for x in [-1,0,1]:
		casting(Vector3(.193+.036*x,.166,.196),Vector3(.032,.016,.008),.004,PAINT,OXIDE if x>0 else IVORY)
	var at=Vector3(.193,.106,.197)
	turn(at,[Vector2(.041,0),Vector2(.041,.01),Vector2(.036,.012),Vector2(.036,.033),Vector2(.032,.037),Vector2(0,.037)],LIGHT,ZINC,36,FACE)
	for i in 26:
		var rot=Basis(Vector3.BACK,i*TAU/26.)
		box(at+rot.y*.036+Vector3.BACK*.023,Vector3(.003,.002,.014),NAVY,PAINT,rot)
	box(at+Vector3(.0,.023,.038),Vector3(.002,.016,.001),OXIDE)
	casting(Vector3(.193,.045,.198),Vector3(.108,.021,.009),.005,PAINT,NAVY)
	casting(Vector3(.193,.045,.203),Vector3(.103,.018,.007),.005,GLAZE,IVORY)

func coffee():
	pose=Transform3D(FACE_ROOM,Vector3(5.546,TOP,-5.62))
	soft(Vector3(0,.023,0),Vector3(.274,.046,.357),.033,NAVY,GLAZE)
	soft(Vector3(0,.049,.086),Vector3(.252,.009,.163),.019,STEEL,METAL)
	for i in 13:
		box(Vector3(i*.0175-.105,.054,.084),Vector3(.004,.001,.137),JET)
	soft(Vector3(0,.204,-.114),Vector3(.253,.366,.125),.028,AQUA,GLAZE)
	soft(Vector3(0,.315,-.01),Vector3(.271,.139,.329),.027,AQUA,GLAZE,Basis.IDENTITY,.023)
	casting(Vector3(0,.312,.152),Vector3(.258,.111,.01),.016,METAL,STEEL)
	turn(Vector3(0,.381,-.071),[Vector2(.084,0),Vector2(.091,.015),Vector2(.094,.02),Vector2(.093,.035),Vector2(.055,.037),Vector2(.052,.046),Vector2(.02,.054),Vector2(0,.054)],NAVY,GLAZE,36)
	for i in 17: box(Vector3((i-8)*.012,.385,.076),Vector3(.004,.002,.097),JET)
	# Bourdon gauge at rest on its left stop, flanked by enamel keys.
	var arc=Vector3(0,.315,.159)
	turn(arc,[Vector2(.043,-.006),Vector2(.043,.01),Vector2(.039,.014),Vector2(.035,.011)],HONEY,METAL,28,FACE)
	rod(arc,arc+Vector3.BACK*.011,.036,IVORY,GLAZE,24)
	for i in range(-5,6):
		var rot=Basis(Vector3.BACK,i*.401)
		box(arc+rot.y*.029+Vector3.BACK*.0119,Vector3(.002,.005,.001),OXIDE if i< -2 else NAVY,PAINT,rot)
	rod(arc+Vector3.BACK*.012,arc+Vector3(-.024,-.011,.0125),.0014,OXIDE,PAINT)
	for side in [-1,1]:
		var point=arc+Vector3(.088*side,0,0)
		rod(point-Vector3.BACK*.005,point+Vector3.BACK*.004,.021,NAVY,GLAZE,20)
		rod(point+Vector3.BACK*.003,point+Vector3.BACK*.007,.016,OXIDE if side>0 else IVORY,GLAZE,20)
	var group=Vector3(0,.245,.071)
	turn(group,[Vector2(.056,-.046),Vector2(.058,-.04),Vector2(.059,-.01),Vector2(.061,0)],LIGHT,ZINC,28)
	turn(group,[Vector2(.032,-.055),Vector2(.05,-.05),Vector2(.055,-.046)],STEEL,METAL,24)
	rod(group+Vector3.DOWN*.056,group+Vector3.DOWN*.076,.009,STEEL,METAL)
	var lever=Vector3(-.114,-.015,.116)
	rod(group+Vector3.DOWN*.038,group+lever+Vector3.DOWN*.038,.011,STEEL,METAL)
	rod(group+.61*lever+Vector3.DOWN*.038,group+1.41*lever+Vector3.DOWN*.038,.018,JET,GLAZE,16)
	var cup=Vector3(0,.055,.071)
	turn(cup,[Vector2(.033,0),Vector2(.044,.011),Vector2(.052,.04),Vector2(.053,.09),Vector2(.049,.09),Vector2(.047,.035),Vector2(.03,.012),Vector2(0,.01)],IVORY,GLAZE,26)
	var handle=PackedVector3Array()
	for i in 11:
		var t=i*PI/10.
		handle.append(cup+Vector3(.046+.036*sin(t),.053+.027*cos(t),0))
	sweep(handle,.006,IVORY,GLAZE)
	sweep(PackedVector3Array([Vector3(.117,.244,.026),Vector3(.117,.206,.026),Vector3(.163,.178,.05),Vector3(.171,.173,.128),Vector3(.171,.093,.128)]),.006,STEEL)

func toaster():
	pose=Transform3D(FACE_ROOM,Vector3(5.46,TOP,-4.039))
	soft(Vector3(0,.02,0),Vector3(.245,.04,.159),.024,NAVY)
	soft(Vector3(0,.095,0),Vector3(.252,.157,.166),.031,CREAM,GLAZE,Basis.IDENTITY,.025)
	soft(Vector3(0,.169,0),Vector3(.235,.019,.151),.022,LIGHT,ZINC)
	for z in [-.031,.031]:
		soft(Vector3(-.011,.179,z),Vector3(.174,.003,.036),.008,JET)
		for x in [-.053,.032]:
			box(Vector3(x,.181,z),Vector3(.001,.001,.037),STEEL,METAL)
	casting(Vector3(.082,.103,.082),Vector3(.012,.073,.008),.004,PAINT,NAVY)
	casting(Vector3(.082,.134,.09),Vector3(.043,.012,.031),.004,GLAZE,OXIDE)
	turn(Vector3(-.048,.091,.085),[Vector2(.029,-.004),Vector2(.029,.013),Vector2(.026,.016),Vector2(0,.016)],NAVY,GLAZE,22,FACE)
	box(Vector3(-.048,.107,.101),Vector3(.003,.017,.001),IVORY)

func counter_timer():
	pose=Transform3D(Basis(Vector3.UP,-2.17),Vector3(3.58,TOP,-3.158))
	turn(Vector3.ZERO,[Vector2(0,0),Vector2(.074,0),Vector2(.083,.013),Vector2(.083,.039),Vector2(.078,.043)],AQUA,GLAZE,36)
	turn(Vector3.ZERO,[Vector2(.078,.041),Vector2(.078,.056),Vector2(.082,.057)],CREAM,GLAZE,36)
	turn(Vector3.ZERO,[Vector2(.082,.055),Vector2(.084,.066),Vector2(.079,.089),Vector2(.07,.105),Vector2(.054,.117),Vector2(0,.12)],OXIDE,GLAZE,36)
	for i in 60:
		var rot=Basis(Vector3.UP,i*TAU/60.)
		box(rot*Vector3(0,.049,.078),Vector3(.0018,.012 if i%5==0 else .006,.0018),NAVY,PAINT,rot)
	soft(Vector3(0,.121,0),Vector3(.024,.028,.113),.01,OXIDE,GLAZE)
	soft(Vector3(0,.129,.044),Vector3(.009,.014,.018),.004,CREAM)
	box(Vector3(0,.068,.084),Vector3(.007,.009,.001),IVORY)
