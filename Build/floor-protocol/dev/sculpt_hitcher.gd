extends "res://dev/sculpt_airless.gd"
## The keratin shroud, soaked sutures and the iris under the gag are
## separate from the passenger's motion. Only the baked library ships.
const MILK=Color("d7cebb")
const STITCH=Color("582325")

func stitch_face():
	var grid=[]
	var colors=[]
	for j in 68:
		var v=j/67.
		var lat=lerpf(-1.562,1.565,v)
		var y=sin(lat)*.171
		var row=[]
		var dyes=[]
		for i in 104:
			var a=i*TAU/104.
			var x=cos(a)*cos(lat)*.121*(.77+.23*smoothstep(-.11,.031,y))
			var front=smoothstep(.06,.72,sin(a))
			var z=sin(a)*cos(lat)*.132-.014
			var u=absf(x)-.053
			var eye=y-.031+.24*u
			var fold=bell(u,eye,.033,.019)
			var brow=bell(u,eye-.029,.051,.019)
			var bridge=bell(x,y-.018,.015,.059)
			var hook=bell(x,y+.014,.013,.016)
			var cheek=bell(u-.01,eye+.037,.03,.032)
			var nostril=bell(absf(x)-.017,y+.018,.007,.009)
			var split=bell(x,y+.071,.032,.052)
			var rim=bell(x,y+.076,.05,.077)
			z+=front*(.022*cheek+.023*brow-.048*fold+.038*bridge+.011*nostril+.037*hook+.031*rim-.095*split)
			var pigment=MILK.lerp(Color("9d7c70"),.17+.1*sin(x*119.+y*122.))
			pigment=pigment.lerp(Color("40282b"),clampf(front*(fold*1.48+.75*nostril+.57*rim),0.,1.))
			pigment=pigment.lerp(VOID,clampf(split*front*2.31,0.,1.))
			var crack=absf(x+.042+.005*sin(y*136.)+.011*sin(y*32.))
			pigment=pigment.lerp(STITCH,clampf(.63*front*(1.-smoothstep(.001,.004,crack)),0.,1.))
			row.append(Vector3(x,y,z))
			dyes.append(pigment)
		grid.append(row)
		colors.append(dyes)
	skin(grid,colors,SKIN)
	for sign_x in [-1,1]:
		egg(Vector3(sign_x*.111,-.003,.003),Vector3(.017,.032,.02),WAX,SKIN)
		egg(Vector3(sign_x*.124,-.004,.012),Vector3(.006,.024,.013),STITCH,SKIN)
		# Rows of thread gathered on the brow and cheekbone.
		for i in 9:
			var x=.021+.008*i
			var h=.038-(x-.02)*.28
			var z=.128-.72*(x-.02)
			var path=PackedVector3Array()
			for k in 6:
				var t=k*.2
				path.append(Vector3(sign_x*(x+.004*t),h+lerpf(-.021,.015,t),z+.006*cos(t*PI)+.012*sin(t*PI)))
			sweep(path,.00172 if i%2==1 else .00239,STITCH,LASH,6)
		# Irregular cords of wet hair bend behind the collar.
		for i in 29:
			var a=i*.091
			var path=PackedVector3Array()
			for k in 15:
				var v=k/14.
				var u=sin(v*2.18)
				var r=minf(1.,u*1.62)
				var z=(.093-.199*a*.61)*r
				var x=(.099+.036*sin(a*1.29))*r
				path.append(Vector3(sign_x*(x+.008*sin(v*16.+i*8.)),.179-.38*v*v-.16*v*i/29.,z-.041+.014*cos(v*13.7+i)))
			sweep(path,.0031+.002*(i%3),Color("1b1418") if i%5 else Color("462525"),LASH,6)
	# An annular wet labium with a real aperture, not a painted eye decal.
	var lid=PackedVector3Array()
	for k in 53:
		var a=TAU*k/52.
		lid.append(Vector3(.04*cos(a),-.073+.055*sin(a),.108+.017*sin(a)+.003*cos(5.*a)))
	sweep(lid,.009,WOUND,LASH,8)
	for i in 9:
		var angle=PI+.15+i*.356
		var at=Vector3(.036*cos(angle),-.074+.049*sin(angle),.109+.016*sin(angle))
		turn(at,[Vector2(.004,0),Vector2(.005,.002),Vector2(.0035,.012),Vector2(.0001,.017)],BONE,GLAZE,7,Basis(Vector3.BACK,angle+1.51))

func marble():
	egg(Vector3.ZERO,Vector3(.039,.048,.036),Color("f0e1b7"),GLAZE,Basis.IDENTITY,26)
	egg(Vector3(0,0,.032),Vector3(.021,.022,.006),Color("644634"),LASH)
	egg(Vector3(0,0,.037),Vector3(.013,.014,.004),VOID,LASH)
	egg(Vector3(.006,.007,.04),Vector3.ONE*.0026,Color("ffd792"),EYE)

func carapace():
	egg(Vector3(0,-.11,0),Vector3(.159,.298,.129),Color("1c171b"),SCRIM,Basis.IDENTITY,24)
	for s in [-1,1]:
		for j in 8:
			var k=j/7.
			var path=PackedVector3Array()
			for t in 16:
				var a=t*.192
				path.append(Vector3(s*(.169-k*.061)*sin(a),.083-k*.377+.048*sin(a),(.119+.016*sin(k*PI))*cos(a)))
			sweep(path,.027-.009*k,Color("563034") if j%2 else Color("33242a"),LASH,9)
		for i in 9:
			var path=PackedVector3Array()
			for j in 16:
				var t=j/15.
				path.append(Vector3(s*(.08+.045*sin(3.*t+i)+.012*cos(i-t*19.)),.018-.64*t-.24*t*(i%4)*.33,.043+.073*cos(t*4.+i*9.)))
			sweep(path,.010-i*.0007,Color("28191c"),LASH,5)
	for j in 16:
		egg(Vector3(0,.13-j*.028,.126),Vector3(.024,.017,.013),Color("a08577") if j%3 else STITCH,SKIN,Basis.IDENTITY,8)

func make(part: String) -> ArrayMesh:
	match part:
		"mask": stitch_face()
		"marble": marble()
		"case": carapace()
	return bake()
