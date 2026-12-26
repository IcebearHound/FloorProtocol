extends "res://scripts/campaign/casting_surface.gd"
## The regulator stays in the kitchen. The captive plug travels from its
## reel to the pack, so the outlet and cable share the same physical datum.
const DIAL=Vector3(-.072,-.017,.042)
const PIVOT=DIAL+Vector3(0,-.027,.015)
const DRUM=Vector3(.078,-.026,.042)
const FAIRLEAD=DRUM+Vector3.BACK*.100
const SWING=1.04
const RED=Color("b22d18")

func panel():
	casting(Vector3(0,-.047,.012),Vector3(.34,.205,.034),.023,JADE,SHADE)
	casting(Vector3(0,-.047,.029),Vector3(.332,.198,.013),.021,RUBBER)
	casting(Vector3(0,-.047,.037),Vector3(.328,.194,.012),.020,IRON)
	for side in [-1,1]:
		for y in [.034,-.127]: stud(Vector3(.146*side,y,.043),.49)
	# Cream ceramic scale, printed overload sector, dark inset and brass bezel.
	var lip=[Vector2(.069,-.005),Vector2(.071,.006),Vector2(.068,.019),Vector2(.065,.022),Vector2(.059,.022),Vector2(.058,.010),Vector2(.061,.005)]
	turn(DIAL,lip,Color.WHITE,RUBBER,44,FACE)
	turn(DIAL,[Vector2(.069,.014),Vector2(.069,.019),Vector2(.067,.022),Vector2(.064,.023),Vector2(.062,.023)],LIGHT,COPPER,44,FACE)
	turn(DIAL,[Vector2(.061,.001),Vector2(.061,.010),Vector2(0,.010)],IVORY,PAINT,44,FACE)
	for i in 21:
		var arc=Basis(Vector3.BACK,SWING*(1.-i*.1))
		var major=i%5==0
		var tick=Vector3(.004 if major else .002,.014 if major else .007,.0006)
		box(PIVOT+arc*Vector3(0,.070-tick.y*.5,-.0046),tick,RED if i>=17 else INK,PAINT,arc)
	casting(Vector3(-.065,-.111,.048),Vector3(.137,.038,.014),.008,RUBBER)
	for i in 5:
		casting(cell(i),Vector3(.021,.022,.003),.003,ZINC,SHADE)
	# A fixed charging lead strain relief with two grip flats and a cable return.
	turn(DRUM,[Vector2(.066,0),Vector2(.066,.009),Vector2(.062,.015),Vector2(.048,.016),Vector2(.048,.027),Vector2(.041,.034),Vector2(0,.034)],Color.WHITE,JADE,36,FACE)
	turn(DRUM,[Vector2(.047,.023),Vector2(.05,.027),Vector2(.05,.035),Vector2(.041,.041),Vector2(.029,.041)],Color.WHITE,COPPER,10,FACE)
	turn(DRUM,[Vector2(.034,.035),Vector2(.036,.042),Vector2(.026,.054),Vector2(.016,.061),Vector2(.012,.098),Vector2(.010,.101),Vector2(0,.101)],Color.WHITE,RUBBER,24,FACE)
	for i in 5:
		var z=.06+i*.007
		var r=.020-.001*i
		turn(DRUM,[Vector2(r-.004,z),Vector2(r,z+.001),Vector2(r,z+.004),Vector2(r-.004,z+.005)],Color.WHITE,RUBBER,20,FACE)
	for side in [-1,1]:
		stud(DRUM+Vector3(side*.055,0,.013),.5)
		casting(Vector3(.078+side*.045,-.110,.045),Vector3(.015,.027,.01),.005,COPPER)
	casting(Vector3(.078,-.110,.046),Vector3(.086,.028,.011),.004,JADE,SHADE)

static func cell(i: int) -> Vector3:
	return Vector3(-.065+.025*(i-2),-.111,.056)

func needle():
	box(Vector3(0,.025,0),Vector3(.004,.082,.002),RED,PAINT)
	rod(Vector3.ZERO,Vector3.BACK*.005,.009,INK,GLAZE,18)
	rod(Vector3.BACK*.005,Vector3.BACK*.007,.005,LIGHT,COPPER,16)

func pins():
	# Axially sprung contacts; the orange collar can rotate independently.
	for x in [-.011,.011]:
		turn(Vector3(x,0,0),[Vector2(0,-.019),Vector2(.004,-.019),Vector2(.005,-.016),Vector2(.005,.003)],Color.WHITE,COPPER,16,FACE)

func plug():
	turn(Vector3.ZERO,[Vector2(0,-.002),Vector2(.023,-.002),Vector2(.027,-.001),Vector2(.027,.004),Vector2(.036,.006),Vector2(.036,.018),Vector2(.031,.022)],Color.WHITE,ZINC,28,FACE)
	turn(Vector3.ZERO,[Vector2(.029,.019),Vector2(.033,.021),Vector2(.033,.037),Vector2(.026,.042),Vector2(.021,.044),Vector2(.021,.15),Vector2(.016,.154)],Color.WHITE,ORANGE,28,FACE)
	for i in 14:
		var spin=Basis(Vector3.BACK,TAU*i/14)
		box(spin*Vector3(0,.034,.028),Vector3(.005,.005,.013),BELT if i==0 else LIGHT,ORANGE,spin)
	turn(Vector3.ZERO,[Vector2(.026,.041),Vector2(.027,.046),Vector2(.027,.074),Vector2(.028,.078),Vector2(.028,.191),Vector2(.029,.195),Vector2(.029,.20),Vector2(.021,.205),Vector2(.016,.229),Vector2(.012,.245),Vector2(0,.245)],Color.WHITE,RUBBER,24,FACE)
	for i in 14:
		var z=.078+i*.008
		turn(Vector3.ZERO,[Vector2(.028,z),Vector2(.029,z+.001),Vector2(.029,z+.004),Vector2(.028,z+.005)],SHADE,RUBBER,20,FACE)
	for i in 5:
		var z=.207+i*.007
		var r=.023-.0015*i
		turn(Vector3.ZERO,[Vector2(r-.005,z),Vector2(r,z+.001),Vector2(r,z+.004),Vector2(r-.005,z+.005)],Color.WHITE,RUBBER,20,FACE)
	casting(Vector3(0,.029,.048),Vector3(.018,.010,.023),.004,ORANGE)
	box(Vector3(0,.034,.047),Vector3(.012,.002,.004),IVORY,PAINT)
