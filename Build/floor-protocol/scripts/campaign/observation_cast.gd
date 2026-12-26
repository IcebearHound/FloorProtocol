extends "res://scripts/campaign/casting_surface.gd"
## Original B01 footprint. X runs across the keys, +Z towards the operator.
## Everything above the black seam is built in one tilted service plane.
const ABS_IVORY=22
const EAR=23
const SHELL=preload("res://assets/visiting_hours/ivory.png")
const BED=Transform3D(Basis(Vector3.RIGHT,.105),Vector3(0,.045,0))
const CAP=Vector3(.034,.011,.044)
const TYPE=Color("263534")
const CREAM=Color("efe3c8")
const PANEL=Color("728078")

static func station(number: int) -> Vector3:
	return Vector3(.033+(number-5.5)*.0395,.009,.024)

func surface(finish: int) -> StandardMaterial3D:
	if finish not in [ABS_IVORY,EAR]: return super.surface(finish)
	var m=super.surface(GLAZE)
	m.albedo_texture=SHELL
	m.albedo_color=Color(.718,.738,.763) if finish==ABS_IVORY else Color(.817,.811,.783)
	m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*4.75
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.34 if finish==EAR else .45
	m.metallic_specular=.34
	return m

func housing():
	for x in [-.103,.103]:
		for z in [-.08,.08]:
			soft(Vector3(x,.0023,z),Vector3(.024,.0046,.021),.006,Color.WHITE,RUBBER)
	soft(Vector3(0,.0163,0),Vector3(.247,.0248,.200),.016,SHADE,ABS_IVORY,Basis.IDENTITY,.005)
	pose=BED
	soft(Vector3(0,-.026,0),Vector3(.254,.003,.207),.017,Color.WHITE,RUBBER)
	soft(Vector3(0,-.013,0),Vector3(.258,.026,.212),.018,Color.WHITE,ABS_IVORY,Basis.IDENTITY,.006)
	# Raised cheeks and rubber cup wells under the handset.
	soft(Vector3(-.089,0,0),Vector3(.071,.002,.188),.025,SHADE,ABS_IVORY)
	for s in [-1,1]:
		var post=Vector3(-.089,.002,s*.061)
		soft(post,Vector3(.067,.006,.068),.025,Color.WHITE,RUBBER)
		for side in [-1,1]:
			soft(post+Vector3(side*.03,.006,-.022*s),Vector3(.009,.019,.027),.004,Color.WHITE,ABS_IVORY)
	# The angled nameplate and speaker share the front moulding.
	var plate=Vector3(-.001,.001,-.059)
	soft(plate,Vector3(.092,.003,.040),.004,SHADE,ZINC)
	soft(plate+Vector3.UP*.0018,Vector3(.088,.001,.036),.003,Color.WHITE,JADE)
	for side in [-1,1]: stud(plate+Vector3(side*.039,.0022,0),.21,Basis.IDENTITY)
	for n in 11:
		var z=(n-5)*.006
		var width=2.*sqrt(.034*.034-z*z)
		var at=Vector3(.081,.0001,z-.058)
		soft(at,Vector3(width,.0008,.0035),.0016,SHADE,ABS_IVORY)
		soft(at+Vector3.UP*.00037,Vector3(width-.001,.0005,.0027),.0012,Color.WHITE,RUBBER)
	# A recessed four-channel bank and a single clear slip holder.
	soft(Vector3(.033,.0002,.018),Vector3(.165,.003,.072),.006,PANEL,ZINC)
	soft(Vector3(.033,.0015,.018),Vector3(.163,.0018,.070),.005,Color.WHITE,RUBBER)
	soft(Vector3(.033,.001,.065),Vector3(.164,.003,.026),.003,Color.WHITE,ZINC)
	soft(Vector3(.033,.0024,.065),Vector3(.160,.001,.022),.002,SHADE,RUBBER)
	for n in range(4,8):
		var x=station(n).x
		soft(Vector3(x,.0026,.024),Vector3(.037,.003,.05),.004,Color.WHITE,IRON)
		soft(Vector3(x,.0041,.024),Vector3(.035,.0014,.048),.004,SHADE,RUBBER)
		soft(Vector3(x,.0029,-.008),Vector3(.029,.002,.010),.003,PANEL,ZINC)
		soft(Vector3(x,.003,.065),Vector3(.038,.0008,.020),.001,CREAM,PAINT)
	# The last insert has been scraped through to the backing. Different
	# lengths and torn fibre tips rather than a regular hatch pattern.
	for i in 18:
		var side=1. if i%2==0 else -1.
		var x=station(7).x+.011*sin(i*2.3)
		var z=.065+.004*cos(i*.44)
		var a=Vector3(x,.00346+i*.000009,z)
		var b=Vector3(x-side*(.013+.004*sin(i*3.2)),a.y,z-.005*side)
		b.x=clampf(b.x,station(7).x-.017,station(7).x+.017)
		var band=Vector3(0,0,.00025+.0007*absf(sin(i*5.4)))
		use(PAINT)
		var tone=[Color("767263"),Color("443e34"),Color("a28d6b"),Color("fff4d7")][i%4]
		for v in [a-band,a+band,b]: point(v,Vector3.UP,tone)
		if side>0: tri(count-3,count-2,count-1)
		else: tri(count-3,count-1,count-2)
	speaker_symbol(Vector3(.096,.00035,.09))
	receiver()
	pose=Transform3D.IDENTITY
	flex()

func speaker_symbol(at: Vector3):
	box(at-Vector3.RIGHT*.005,Vector3(.003,.0005,.005),TYPE)
	for j in 5:
		box(at+Vector3.RIGHT*(.001*j-.003),Vector3(.001,.0005,.005+j*.0015),TYPE)
	for r in [.005,.008]:
		var line=PackedVector3Array()
		for i in 9:
			var a=(i*.25-1.)*.72
			line.append(at+Vector3(cos(a)*r,0,sin(a)*r))
		sweep(line,.00056,TYPE,PAINT,6)

func receiver():
	# A tapered rounded grip, flaring into both bells. Mould seams and a
	# strain relief terminate at the lower mouth end, not at the cradle.
	pose=BED*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(-.089,.031,0))
	use(EAR)
	const N=36
	var rows=[[-.075,.017,.006,.002],[-.063,.025,.010,.005],[-.050,.023,.010,.006],[-.038,.018,.011,.009],[-.025,.014,.010,.011],[0.,.013,.01,.012],[.029,.014,.010,.011],[.042,.019,.011,.008],[.055,.024,.01,.006],[.067,.024,.01,.005],[.076,.017,.007,.002]]
	for i in rows.size():
		var row=rows[i]
		var a=rows[maxi(0,i-1)]; var b=rows[mini(i+1,rows.size()-1)]
		for k in N:
			var angle=TAU*k/N
			var x=signf(cos(angle))*pow(absf(cos(angle)),.68)
			var z=signf(sin(angle))*pow(absf(sin(angle)),.68)
			var along=Vector3(x*(b[1]-a[1]),b[0]-a[0],b[3]-a[3]+z*(b[2]-a[2]))
			var normal=Vector3(x/row[1],0,z/row[2]).slide(along.normalized()).normalized()
			point(Vector3(x*row[1],row[0],row[3]+z*row[2]),normal,Color.WHITE)
		if i: join(count-N*2,N)
	cap(count-N*rows.size(),N,false); cap(count-N,N,true)
	for side in [-1,1]:
		var base=Vector3(0,side*.063,0)
		var r=.031 if side>0 else .029
		bell(base,r)
	for i in 4:
		var at=Vector3(0,-.090-.003*i,-.006)
		rod(at,at+Vector3.DOWN*.003,.0055-i*.00058,Color.WHITE,RUBBER,14)

func bell(base: Vector3,r: float):
	# Separate the hard moulding seam from the single continuous crown.
	turn(base,[Vector2(0,-.026),Vector2(r-.003,-.026),Vector2(r,-.022),Vector2(r,-.016),Vector2(r-.001,-.015),Vector2(r-.001,-.014),Vector2(r,-.013)],Color("c2bba9"),EAR,52,FACE)
	turn(base,[Vector2(r,-.0158),Vector2(r,-.0142)],PANEL,ZINC,52,FACE)
	const N=52
	const S=11
	use(EAR)
	# A nearly vertical skirt and a smooth elliptical shoulder; use the
	# analytical normals even where the two pieces touch the moulded grip.
	for j in S+2:
		var a=maxi(0,j-1)*PI*.5/S
		var x=0. if j==S+1 else r*cos(a)
		var y=-.013 if j==0 else .0005+.0155*sin(a)
		var shade=Color("b6ac99").lerp(Color.WHITE,smoothstep(-.013,.005,y))
		for k in N:
			var dir=Vector3(cos(TAU*k/N),0,sin(TAU*k/N))
			var n=(dir*.0155*cos(a)+Vector3.UP*r*sin(a)).normalized()
			point(base+FACE*(dir*x+Vector3.UP*y),FACE*n,shade)
		if j==S+1:
			var last=count-2*N
			for i in N: tri(last+i,last+(i+1)%N,last+i+N)
		elif j: join(count-2*N,N)

func flex():
	var socket=Vector3(-.121,.017,-.067)
	rod(socket,socket-Vector3.RIGHT*.013,.006,Color.WHITE,RUBBER,12)
	var path=PackedVector3Array()
	var start=BED*Vector3(-.089,.025,.102)
	for i in 17:
		path.append(start.bezier_interpolate(Vector3(-.088,.054,.153),Vector3(-.140,.010,.137),Vector3(-.143,.0085,.103),i/17.))
	for i in 281:
		var t=i/280.
		var a=t*TAU*22
		var radius=.0067*smoothstep(0.,.06,t)*smoothstep(0.,.06,1.-t)
		var center=Vector3(-.143-.018*sin(t*PI),.0085+.004*t,.103-t*.180)
		path.append(center+Vector3(cos(a),sin(a),0)*radius)
	var joint=path[-1]
	for i in range(1,9):
		path.append(joint.bezier_interpolate(Vector3(-.141,.013,-.084),Vector3(-.141,.017,-.067),socket-Vector3.RIGHT*.013,i/8.))
	sweep(path,.00155,Color.WHITE,RUBBER,7)

func cap_body():
	soft(Vector3.ZERO,CAP,.004,Color.WHITE,JADE,Basis.IDENTITY,.0021)
	soft(Vector3(0,.0053,.018),Vector3(.025,.0007,.0015),.0007,SHADE,ZINC)

func lens():
	soft(Vector3.ZERO,Vector3(.024,.0035,.0065),.0025,Color.WHITE,GLAZE)
