extends "res://scripts/campaign/casting_surface.gd"
## The same cobalt vinyl, split pins and return springs survive the
## examination, dinner and the comparison through the bedroom slot.
const TAB=Color("1d4696")
const HEM=Color("82adee")
const PRINT=Color("f6ecd5")
const BLACKENED=Color("242e30")
const DYE=Color("b5261a")

func bracelet():
	# The plastic is narrower at the wrist. Roll both edges and turn
	# back inside rather than closing the ring through the patient's arm.
	var profile=[Vector2(.038,-.023),Vector2(.045,-.023),Vector2(.047,-.022),
		Vector2(.048,-.020),Vector2(.045,.018),Vector2(.044,.021),
		Vector2(.042,.022),Vector2(.036,.022),Vector2(.038,-.023)]
	turn(Vector3.ZERO,profile,TAB,GLAZE,48)
	for side in [-1.,1.]:
		var r=.0469-.0013*side
		var mid=Vector3.UP*.0157*side
		turn(mid,[Vector2(r-.0003,-.001),Vector2(r+.0006,-.0006),Vector2(r+.0006,.0005),Vector2(r-.0003,.001)],HEM,GLAZE,48)
	# Perforations and eyelets follow the taper on the reverse.
	for i in 7:
		var rot=Basis(Vector3.UP,-1.19-i*.269)
		var at=rot*Vector3(0,0,.04655)
		turn(at,[Vector2(.004,0),Vector2(.0039,.0006),Vector2(.0029,.001),Vector2(.0024,.0006)],HEM,GLAZE,14,rot*FACE)
		turn(at,[Vector2(.0027,.0005),Vector2(0.,.0005)],INK,GLAZE,14,rot*FACE)
	casting(Vector3(0,0,.039),Vector3(.106,.047,.015),.012,GLAZE,TAB)
	casting(Vector3(.0,0,.046),Vector3(.103,.045,.009),.009,GLAZE,HEM)
	casting(Vector3(.0,.0002,.050),Vector3(.099,.041,.004),.008,PAINT,PRINT)
	casting(Vector3(-.038,0,.052),Vector3(.010,.039,.0011),.004,PAINT,DYE)
	for y in [-.014,.014]:
		var pin=Vector3(-.038,y,.052)
		turn(pin,[Vector2(.0039,0),Vector2(.0037,.0016),Vector2(.0026,.0022),Vector2(0.,.0022)],BRASS,METAL,16,FACE)
		box(pin+Vector3(0,0,.00224),Vector3(.0033,.0006,.0001),INK,PAINT,Basis(Vector3.BACK,.6))
	for i in 9:
		box(Vector3(-.027+.004*i,-.018,.05211),Vector3(.002,.00093,.00016),TAB)
	# Brass keeper and a translucent rolled lip under the number window.
	for edge in [-1.,1.]:
		rod(Vector3(-.032,edge*.019,.052),Vector3(.039,edge*.019,.052),.00063,BRASS,METAL,8)
	for end in [-1.,1.]:
		var hinge=Vector3(.046,.0125*end,.035)
		turn(hinge,[Vector2(.0031,0),Vector2(.0034,.0015),Vector2(.0022,.0021),Vector2(0,.0021)],BRASS,METAL,14,FACE)

func clip():
	soft(Vector3(0,.007,0),Vector3(.026,.004,.025),.004,SHADE,ZINC)
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Vector3.RIGHT,-side*.28),Vector3(0,-.004,.011*side))
		casting(Vector3.ZERO,Vector3(.023,.024,.0037),.003,IRON,SHADE)
		casting(Vector3(0,-.006,.003*side),Vector3(.021,.008,.0027),.0014,ORANGE)
		for x in [-.008,.008]:
			rod(Vector3(x,.003,.002*side),Vector3(x,.015,.006*side),.00125,BRASS,METAL,8)
		rod(Vector3(-.008,.015,.006*side),Vector3(.008,.015,.006*side),.00125,BRASS,METAL,8)
	pose=Transform3D.IDENTITY
	turn(Vector3(0,.011,0),[Vector2(.0047,-.012),Vector2(.0047,.012)],BLACKENED,GLAZE,16,AXLE)
	for j in 7:
		var spindle=Vector3(-.0084+.0028*j,.011,0)
		turn(spindle,[Vector2(.0045,-.0012),Vector2(.0053,-.001),Vector2(.0053,.0008),Vector2(.0045,.0011)],BRASS,METAL,12,AXLE)
