extends "res://dev/cast/stitch.gd"
## A white coat from the pavement, not the nurse on duty. A single
## unbroken tube, with a chest piece where the ear tips should be.
var teal=rubber("12545b")
var gasket=rubber("24323a")
var silver=metal("c1d1d1")
var dark=metal("608287")
var ivory=glaze("f6edd5")
var red=glaze("ab3223")

func bell(side: float,at: Vector3) -> Vector3:
	tack(at,Basis(UP,side*.24)*Basis(SIDE,.18 if side>0. else -.08)*Basis(FRONT,.087*side))
	# Crimp, swivel stem and stepped diaphragm. Keep each bell rigid.
	var stem=Vector3(0,0,-3)
	tube([stem,stem+UP*36.],5.4,dark,9)
	tube([stem+UP*29.,stem+UP*42.],7.8,teal,10)
	tube([stem+UP*35.,stem+UP*38.],8.2,silver,10)
	disc(stem,18.,17.,dark,20)
	disc(FRONT*2.,26.,9.,silver,24)
	disc(FRONT*6.,27.,5.5,gasket,28)
	disc(FRONT*9.,24.,3.,silver,28)
	disc(FRONT*11.,21.,1.,ivory,26)
	disc(FRONT*11.7,9.,.6,dark,14)
	disc(FRONT*12.2,7.,.6,silver,14)
	for i in 3:
		var v=UP.rotated(FRONT,i*TAU/3.)
		disc(FRONT*12.9+v*3.8,1.3,.7,gasket,6)
	var ferrule=frame*(stem+UP*38.)
	unpin()
	return ferrule

func coat_pin():
	# Red enamel over a double fold of tape. The two metal clips
	# photographed below the badge both have the same worn notch.
	var badge=on(48.,1361.,9.)
	tack(badge,Basis(UP,.087)*Basis(FRONT,-.061))
	tile(Vector3.ZERO,Vector3(47,20,6),dark,6.)
	tile(FRONT*3.1,Vector3(42,16,3),red,4.)
	tile(Vector3(-10,0,5),Vector3(11,3,1),ivory)
	tile(Vector3(-10,0,5),Vector3(3,11,1),ivory)
	for y in [-3,2]:
		tile(Vector3(7,y,5),Vector3(14,1.4,1),ivory)
	for s in [-1.,1.]:
		var p=Vector3(9*s,-19,1)
		tile(p,Vector3(12,18,3),cloth("5493a2"))
		tile(p-UP*8.,Vector3(15,10,6),silver,1.5)
		tile(p-UP*9.+FRONT*3.,Vector3(6,2,1),dark)
	unpin()

func cut():
	coat_pin()
	# Trace the tubing up from the first bell over the collar to
	# the second, without a free cap or a detached prop at the nape.
	var tails=[]
	for side in [-1.,1.]:
		var bottom=1191. if side<0. else 1275.
		var peg=on(85.*side,bottom,17.)
		var start=bell(side,peg)
		var path=[start]
		for i in range(1,21):
			var t=i/20.
			var x=side*(82.+10.*sin(t*PI*.92)+4.*sin(t*PI*1.8))
			var next=on(x,lerpf(bottom+39.,1478.,t),12.+3.*cos(5.*t))
			next.z=lerpf(start.z,next.z,smoothstep(0.,.21,t))
			path.append(next)
		# Shoulder profile, measured on each side of the original 23 rig.
		# A semicircle sinks under this high collar during a stride.
		for point in [Vector2(68,1490),Vector2(58,1505),Vector2(47,1522),Vector2(37,1539),
				Vector2(25,1555),Vector2(12,1567),Vector2(-5,1574),Vector2(-23,1577),
				Vector2(-43,1575),Vector2(-58,1572),Vector2(-72,1565),Vector2(-84,1550),
				Vector2(-96,1531),Vector2(-105,1513),Vector2(-112,1496)]:
			path.append(Vector3(side*84.,point.y,point.x))
		path.append(on(side*83.,1478.,12.,true))
		tails.append(path)
	var pipe=tails[0]
	for i in range(1,17):
		var t=i/17.
		var y=1478.+34.*sin(PI*t)
		pipe.append(on(83.*(t*2.-1.),y,11.,true))
	tails[1].reverse()
	pipe.append_array(tails[1])
	tube(pipe,6.8,teal,9)
