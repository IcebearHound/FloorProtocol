extends "res://scripts/campaign/casting_surface.gd"
## The brass thimble is the end of the live retracting cable. The striker
## pulls the rigid cheek out of true; the grip origin remains under the palm.
const ANCHOR=Vector3(0,.255,0)
const CROWN=Vector3(0,2.4,1.)
const STRAW=Color("ffc361")

func grip():
	# The return over the back of the grip uses steel bar on both sides:
	# room for the viewer's knuckles between the ferrule and the stamp.
	rod(Vector3(-.118,0,0),Vector3(.118,0,0),.017,Color.WHITE,ZINC,24)
	turn(Vector3.ZERO,[Vector2(.023,-.091),Vector2(.029,-.087),Vector2(.029,-.081),
		Vector2(.026,-.077),Vector2(.025,.077),Vector2(.029,.081),Vector2(.029,.087),
		Vector2(.023,.091)],Color.WHITE,RUBBER,28,AXLE)
	for i in range(-6,7):
		var x=.011*i
		turn(Vector3.ZERO,[Vector2(.024,x-.003),Vector2(.026,x-.002),
			Vector2(.027,x+.001),Vector2(.024,x+.004)],Color("c7c5b3"),RUBBER,24,AXLE)
	for side in [-1.,1.]:
		var x=side*.112
		var up=Vector3(x,0,0)
		soft(up,Vector3(.042,.046,.046),.02,Color.WHITE,ORANGE)
		rod(up,up+Vector3.UP*.092,.016,Color.WHITE,ORANGE,20)
		rod(up+Vector3.UP*.087,Vector3(.068*side,.157,0),.016,Color.WHITE,ORANGE,20)
		casting(up+Vector3.UP*.089,Vector3(.034,.032,.031),.015,ORANGE)
		rod(up+Vector3.BACK*.016,up+Vector3.BACK*.023,.012,Color.WHITE,ZINC,24)
		stud(up+Vector3.BACK*.023,.67)
		rod(Vector3(.098*side,.121,0),Vector3(0,.206,0),.009,Color.WHITE,ZINC,20)
	var at=Vector3(0,.149,.01)
	casting(at,Vector3(.196,.083,.035),.018,ORANGE)
	casting(at+Vector3.BACK*.017,Vector3(.181,.068,.005),.012,ZINC)
	casting(at+Vector3.BACK*.0195,Vector3(.17,.059,.004),.009,IRON)
	for x in [-.074,.074]:
		stud(at+Vector3(x,0,.021),.41)
	turn(Vector3(0,.183,0),[Vector2(.022,0),Vector2(.025,.004),Vector2(.024,.018),
		Vector2(.021,.022),Vector2(.015,.022),Vector2(.014,.063),Vector2(.012,.072)],Color.WHITE,COPPER,18)
	for i in 3:
		var p=Vector3(0,.214+i*.011,0)
		rod(p,p+Vector3.UP*.005,.017,Color.WHITE,ZINC,22)

func cable():
	# Three laid strands. Uniform Y scaling shortens the free section as
	# the drum winds up, without thinning its 18 mm cross-section.
	rod(Vector3.DOWN*.5,Vector3.UP*.5,.008,Color.WHITE,ORANGE,16)
	for strand in 3:
		use(PAINT)
		var n=6
		for j in 129:
			var t=j/128.
			var angle=t*TAU*16.+TAU*strand/3.
			var out=Vector3(cos(angle),0,sin(angle))
			var seam=Vector3(0,t-.5,0)+out*.0061
			for step in n:
				var side=out.rotated(Vector3.UP,-TAU*step/n)
				point(seam+side*.0045,side,[STRAW,Color("83634d"),Color("ffc852")][strand])
			if j: join(count-n*2,n)

func winch():
	# Drive housing, spindle covers, guard, down-facing bell and strain relief.
	var block=Vector3(0,2.47,1.)
	casting(block,Vector3(.247,.188,.207),.049,IRON)
	for side in [-1.,1.]:
		var shoulder=block+Vector3(.113*side,0,0)
		rod(shoulder,shoulder+Vector3.RIGHT*.043*side,.076,Color.WHITE,ZINC,24)
		rod(shoulder+Vector3.RIGHT*.041*side,shoulder+Vector3.RIGHT*.052*side,.059,Color.WHITE,JADE,24)
		rod(shoulder+Vector3.RIGHT*.051*side,shoulder+Vector3.RIGHT*.065*side,.021,Color.WHITE,ZINC,6)
		for z in [-.064,.064]:
			var start=Vector3(.101*side,2.498,1+z)
			rod(start,Vector3(.028*side,2.554,.58+z),.017,SHADE,ZINC,14)
	soft(block+Vector3.UP*.094,Vector3(.343,.023,.247),.03,Color.WHITE,JADE)
	casting(block+Vector3.BACK*.103,Vector3(.224,.118,.025),.033,ORANGE)
	casting(block+Vector3.BACK*.117,Vector3(.192,.096,.011),.022,IRON)
	turn(CROWN,[Vector2(.031,-.061),Vector2(.034,-.053),Vector2(.033,-.037),
		Vector2(.055,-.027),Vector2(.056,-.014),Vector2(.073,-.008)],Color.WHITE,ZINC,24)
	rod(CROWN+Vector3.DOWN*.062,CROWN,.018,IVORY,RUBBER,22)
