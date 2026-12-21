extends "res://scripts/campaign/casting_surface.gd"
## Impact guard for both real beacon lenses. The red element is always
## the signal shader; this passive cage never has a powered material.
const SHELL=Color("dee2db")
const SCUFF=Color("979999")

func shield():
	# Double skirt and rubber seal. Keep the 180 x 210 mm signal envelope.
	turn(Vector3.ZERO,[Vector2(.089,.0),Vector2(.09,.001),Vector2(.09,.008),Vector2(.089,.01)],Color.WHITE,RUBBER,48)
	turn(Vector3.ZERO,[Vector2(.0891,.034),Vector2(.08985,.035),Vector2(.08985,.04),Vector2(.085,.042),Vector2(.084,.043)],SHELL,ZINC,48)
	turn(Vector3.ZERO,[Vector2(.084,.052),Vector2(.086,.055),Vector2(.085,.06),Vector2(.081,.065),Vector2(.077,.067),Vector2(.072,.067)],SHELL,IRON,48)
	turn(Vector3.ZERO,[Vector2(.079,.065),Vector2(.079,.069),Vector2(.075,.07),Vector2(.074,.069)],SHELL,COPPER,48)
	for i in 18:
		var a=i*TAU/18.
		var frame=Basis(Vector3.UP,a)
		for dy in [-.003,.003]:
			# Conform to the tapered skirt. A chord with flat ends protrudes
			# through a 90 mm gauge even when its centre is flush.
			use(RUBBER)
			var start=count
			for h in [-.0016,.0016]:
				for j in 5:
					var dir=frame.z.rotated(Vector3.UP,.127-j*.0635)
					point(dir*.08991+Vector3.UP*(.022+dy+h),dir,Color.WHITE)
			join(start,5,false)
		if i%3==0:
			var rise=frame.z*.081
			stud(rise+Vector3.UP*.063,.442,Basis.IDENTITY)
			stud(frame.z*.0854+Vector3.UP*.047,.388,frame*FACE)
	for i in 6:
		var a=(i+.5)*TAU/6.
		var n=Vector3.RIGHT.rotated(Vector3.UP,a)
		var path=[n*.081+Vector3.UP*.062,n*.081+Vector3.UP*.081,n*.073+Vector3.UP*.178,n*.071+Vector3.UP*.195,n*.065+Vector3.UP*.199]
		tube(path,.0025,SHELL,ZINC)
	for row in [[.082,.093],[.074,.174],[.07,.196]]:
		var path=[]
		for i in 49: path.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/48.)*row[0]+Vector3.UP*row[1])
		tube(path,.002,SHELL,ZINC)
	turn(Vector3.ZERO,[Vector2(.065,.19),Vector2(.068,.194),Vector2(.068,.199),Vector2(.064,.202),Vector2(.053,.203)],SHELL,IRON,48)
	for i in 8:
		var v=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)
		stud(v*.061+Vector3.UP*.202,.366,Basis.IDENTITY)

func mast(height: float):
	var floor=Vector3.DOWN*height
	turn(floor,[Vector2(.114,.011),Vector2(.109,.018),Vector2(.074,.02),Vector2(.055,.031),Vector2(.039,.066),Vector2(.023,.068)],SHELL,IRON,40)
	turn(floor,[Vector2(.035,.056),Vector2(.037,.057),Vector2(.037,.07),Vector2(.026,.074),Vector2(.02,.074)],SHELL,ZINC,28)
	for n in 6:
		var v=Vector3.RIGHT.rotated(Vector3.UP,n*TAU/6.)
		stud(floor+v*.091+Vector3.UP*.019,.66,Basis.IDENTITY)
	var foot=height*.4
	turn(Vector3.DOWN*foot,[Vector2(.017,-.03),Vector2(.028,-.025),Vector2(.028,.025),Vector2(.018,.028)],SCUFF,ZINC,24)
	for shift in [-.01,.01]: rod(Vector3(0,-foot+shift-.005,0),Vector3(0,-foot+shift+.005,0),.029,BELT,PAINT,24)
	var rail=Vector3.DOWN*.016
	turn(rail,[Vector2(.024,-.09),Vector2(.028,-.078),Vector2(.035,-.041),Vector2(.073,-.012),Vector2(.079,0),Vector2(.066,.012)],SHELL,IRON,28)
	for side in [-1.,1.]:
		rod(Vector3(0,-.099,0),Vector3(side*.072,-.022,0),.009,SHELL,ZINC)
