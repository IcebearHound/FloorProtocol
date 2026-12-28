extends SceneTree
## Boatman's service cap and his two winter gloves. Fit in mm around the
## actual Male_34 sleeve openings, in ticket, punch and head space.
const Form=preload("res://scripts/campaign/residential_mesh.gd")
const GILT=Color("d9a857")
const INK=Color("232729")
const NAVY=Color("214248")
const BAND=Color("973534")
const THREAD=Color("d0c697")
const KNIT=Color("bab097")
var b
var failures=0

func _initialize():
	call_deferred("bake")

func bake():
	b=Form.new(); headgear(); save("ferryman")
	b=Form.new(); support(); save("hold_ticket")
	b=Form.new(); punch(); save("hold_punch")
	quit(1 if failures else 0)

func save(label:String):
	var model=b.bake()
	var triangles=0
	for s in model.get_surface_count():
		triangles+=model.surface_get_array_index_len(s)/3
	var dest="res://assets/after_hours/"+label+".res"
	if ResourceSaver.save(model,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
		failures+=1
	print("TAILOR ",label," ",triangles," ",model.get_aabb())

func chain(points:Array,r:float,col:Color,finish=Form.METAL,n=8):
	var arc=PackedVector3Array()
	for q in points: arc.append(q*.001)
	b.sweep(arc,r*.001,col,finish,n)

# Sweep a varying elliptical cross section through a series of stations.
# Form the normal in the same frame as the seam. Taper at the fingertips.
func knit(path:Array,radii:Array,col:Color,n=16,finish=Form.CLOTH,flute=0.):
	b.use(finish)
	var first=b.count
	var u=Vector3.RIGHT
	var ring=[]
	for i in n: ring.append(Vector2.from_angle(i*TAU/n))
	for j in path.size():
		var last=maxi(0,j-1)
		var next=mini(path.size()-1,j+1)
		var chord=path[next]-path[last]
		var t=chord.normalized()
		var v=u.cross(t).normalized()
		u=t.cross(v)
		var slope=(radii[next]-radii[last])/maxf(chord.length(),.1)
		var span=radii[j]
		for i in n:
			var p=ring[i]
			var ridge=1.+flute*float(i%2)
			var pt=(u*p.x*span.x+v*p.y*span.y)*ridge
			var face=(u*p.x/span.x+v*p.y/span.y).normalized()
			var normal=(face-t*(slope.x*p.x*p.x+slope.y*p.y*p.y)).normalized()
			var shade=(.96+.04*cos(4.*PI*j/path.size()))*(1.-.087*float(flute>0. and i%2==0))
			b.point((path[j]+pt)*.001,normal,col.darkened(1.-shade))
		if j: b.join(b.count-2*n,n)
	b.cap(first,n,false)
	b.cap(b.count-n,n,true)

func cuff(at:Vector3,drift:Vector3,span:Vector2):
	var d=drift.normalized()
	for row in [[-23.,-17.,.96,KNIT],[-18.,-12.,1.,NAVY],[-13.,-9.,1.,THREAD],[-10.,-5.,1.,NAVY],[-6.,16.,1.,KNIT]]:
		var a=row[0]; var z=row[1]
		var size=span*row[2]
		knit([at+a*d,at+(a+1.4)*d,at+(z-1.)*d,at+z*d],[size*.96,size,size*.98,size*.955],row[3],52,Form.CLOTH,.016)

func finger(path:Array,width:float):
	var radius=[]
	for i in path.size():
		var size=width*[.91,1.02,.95,1.,.91,.86,.62,.22][i]
		radius.append(Vector2(size,size*1.03))
	knit(path,radius,KNIT,12)
	var seam=[]
	for i in range(1,6):
		var pt=path[i]
		pt.x+=radius[i].x*.98
		seam.append(pt)
	chain(seam,.68,THREAD,Form.CLOTH,6)

func support():
	var wrist=Vector3(-149,-122,-61)
	var toward=Vector3(.22,1.,.29)
	cuff(wrist,toward,Vector2(52.,41.))
	knit([wrist-toward*15.,wrist,wrist+toward*20.,Vector3(-128,-78,-39),Vector3(-122,-55,-32),Vector3(-113,-36,-29),Vector3(-108,-24,-27)],
		[Vector2(44,34),Vector2(49,34),Vector2(46,33),Vector2(47,30),Vector2(49,24),Vector2(43,19),Vector2(34,12)],KNIT,22)
	for i in 4:
		var x=-153.+i*22.
		var y=[4.,23.,34.,26.][i]
		var z=-12.8
		finger([Vector3(x-3,-56,-32),Vector3(x,-40,-27),Vector3(x+7,-24,-20),Vector3(x+11,-10,-15),
			Vector3(x+14,lerpf(-10,y,.42),z),Vector3(x+16,y-5.,z),Vector3(x+17,y,z),Vector3(x+18,y+3.,z)],10.5+i*.43)
	# The thumb comes round the bottom of the card, not through the print.
	finger([Vector3(-141,-92,-45),Vector3(-124,-81,-36),Vector3(-117,-83,-20),Vector3(-112,-84,3),Vector3(-101,-76,15),Vector3(-89,-59,13),Vector3(-82,-49,12),Vector3(-80,-44,12)],13.6)

func punch():
	var wrist=Vector3(286,-59,-85)
	var up=Vector3(-.36,1.,.38)
	cuff(wrist,up,Vector2(50.,38.))
	knit([wrist-up*18.,wrist,wrist+up*17.,Vector3(251,-23,-57),Vector3(231,-8,-49),Vector3(213,9,-48),Vector3(206,22,-39),Vector3(203,31,-35)],
		[Vector2(45,31),Vector2(46,34),Vector2(48,31),Vector2(51,26),Vector2(55,21),Vector2(51,17),Vector2(47,13),Vector2(32,9)],KNIT,24)
	# Four fingers hooked over the stationary forward grip. The free red
	# handle opens into the space between the thumb pad and the fingers.
	for i in 4:
		var x=167.+22.5*i
		var end=Vector3(x-2.,-7.-i*2.,[27.,35.,40.,38.][i])
		finger([Vector3(x+12.,2.,-49.),Vector3(x+6.,21.,-35.),Vector3(x,32.,-13.),Vector3(x-2.,32.,11.),
			Vector3(x-2.,21.,end.z-1.),end+Vector3.UP*9.,end,end+Vector3.DOWN*4.],11.4-i*.35)
	finger([Vector3(275,-36,-66),Vector3(252,-34,-51),Vector3(231,-41,-43),Vector3(213,-41,-39),Vector3(196,-31,-29),
		Vector3(183,-22,-20),Vector3(175,-19,-18),Vector3(170,-18,-17)],14.5)

# Elliptical sweatband, tilted up from the nape over the brow. All
# heights are measured in the head joint's frame, not along world Y.
const PITCH=.154
const EDGE=80
const BRASS=Color("bc9053")
const LEATHER=Color("282628")
const CLOTH=Color("254246")

# rx, rz, centre z, height above the sloped seat, amount of gather.
func crown_point(station: Array,a: float) -> Vector3:
	var p=Vector2.from_angle(a)
	var ease=.56*sin(11.*a+.42)+.36*sin(17.*a)+.26*sin(23.*a+.4)
	var gather=ease*station[4]*(1.-smoothstep(.62,1.,p.y))
	var press=smoothstep(168.,217.,station[3])
	var z=station[2]+p.y*((station[1]+gather)*lerpf(.979,1.,press))
	return Vector3(p.x*(station[0]+gather)*lerpf(.909,.952,press),station[3]+z*PITCH+.33*gather,z)

func cloth(profile: Array,colour: Color):
	b.use(Form.CLOTH)
	var start=b.count
	for j in profile.size():
		var station=profile[j]
		for i in EDGE:
			var a=TAU*i/EDGE
			var p=crown_point(station,a)
			var u=crown_point(station,a+.035)-crown_point(station,a-.035)
			var v=crown_point(profile[mini(j+1,profile.size()-1)],a)-crown_point(profile[maxi(0,j-1)],a)
			var shade=station[5]*(1.-.05*cos(6.*a)*station[4])
			b.point(.001*p,v.cross(u).normalized(),colour.darkened(1.-shade))
		if j: b.join(b.count-2*EDGE,EDGE)
	b.cap(start,EDGE,false)
	b.cap(b.count-EDGE,EDGE,true)

func piping(row: Array,r: float,colour: Color,finish=Form.METAL):
	var points=[]
	for i in EDGE+1: points.append(crown_point(row,i*TAU/EDGE))
	chain(points,r,colour,finish)

func headgear():
	# Tuck the lining inward over the hair, leave the ears outside.
	cloth([[79.,93.,3.,137.,0.,.44],[97.,104.,3.,137.3,0.,.66],[101.,106.,3.,139.,0.,.93],
		[102.,106.,3.,142.,0.,1.],[102.,106.,3.,145.,0.,.89]],LEATHER)
	cloth([[101.,106.,3.,142.,0.,.64],[103.,107.,3.,144.,0.,.76],[106.,109.,3.,150.,.24,1.],
		[107.,109.,3.,159.,.28,1.],[108.,110.,3.,169.,.2,.83],[107.,108.,3.,174.,0.,.49]],BAND)
	cloth([[107.,109.,3.,169.,0.,.55],[110.,112.,3.,174.,1.,.83],[111.,114.,3.,178.,1.7,.77],
		[117.,121.,5.,191.,2.3,.93],[122.,128.,7.,205.,1.8,1.],[124.,132.,8.,217.,.71,1.],
		[123.,131.,8.,222.,0.,.98],[120.,128.,8.,226.,0.,1.],[113.,122.,7.,229.,.18,.94],
		[96.,103.,5.,237.,.48,1.],[74.,82.,3.,244.,.31,.96],[48.,56.,1.,248.,.16,.96],
		[13.,16.,0.,250.,0.,1.]],CLOTH)
	piping([102.,106.,3.,143.,0.],1.55,BRASS)
	piping([108.,110.,3.,169.,.2],1.74,BRASS)
	piping([123.,131.,8.,222.,0.],2.1,LEATHER,Form.PAINT)
	piping([123.,131.,8.,223.6,0.],1.06,BRASS)
	peak()
	cord()
	emblem()

# Sweep an arched leather peak outward from the actual band. Roll the
# leading edge down and back; even seen from below there is no open cut.
func bill(k: float,u: float) -> Vector3:
	var a=k*1.105
	var t=1.-k*k
	var x=sin(a)*(88.+6.*u)
	var z=3.+cos(a)*(99.+u*(20.+42.*t))
	var y=141.+(z-3.)*PITCH-u*(4.+13.*t)-6.*u*u
	return Vector3(x,y,z)

func peak():
	b.use(Form.PAINT)
	var strips=48
	var rim=[]
	var seam=[]
	for j in 12:
		var bottom=j>=6
		var u=float(11-j if bottom else j)/5.
		for i in strips+1:
			var k=2.*i/strips-1.
			var p=bill(k,u)
			var n=(bill(k,u+.01)-bill(k,u-.01)).cross(bill(k+.01,u)-bill(k-.01,u)).normalized()
			if bottom:
				p.y-=4.
				n=-n
			b.point(p*.001,n,INK if not bottom else Color("161719"))
			if j==5:
				rim.append(p-Vector3.UP*2.)
				seam.append(bill(k,.906)+n*.33)
		if j: b.join(b.count-2*(strips+1),strips+1,false)
	chain(rim,2.3,Color("161a1c"),Form.PAINT)
	chain(seam,.58,Color("998265"),Form.CLOTH,6)

func cord():
	for n in [-1,0,1]:
		var strand=[]
		for i in 65:
			var k=(i-32.)/32.
			var a=k*1.274
			var p=crown_point([110.,113.,3.,149.+10.4*k*k+2.24*n,0.],PI*.5-a)
			p.y+=.65*sin(i*2.21+n)
			strand.append(p)
		chain(strand,1.67,BRASS if n else GILT)
	for side in [-1.,1.]:
		var v=Vector3(.96*side,0.,.28)
		var p=Vector3(.093*side,.164,.036)
		b.rod(p-.004*v,p+.005*v,.0084,LEATHER,Form.PAINT,22)
		b.rod(p+.003*v,p+.007*v,.0076,BRASS,Form.METAL,22)
		b.rod(p+.005*v,p+.008*v,.0048,GILT,Form.METAL,18)

# Emboss the anchor against the rake of the cap, not a vertical post
# in front of it. The wings turn around the sides of the crown.
func emblem():
	b.pose=Transform3D(Basis(Vector3.RIGHT,.413),Vector3(0,.216,.131))
	b.rod(Vector3(0,0,-.005),Vector3(0,0,.002),.020,BRASS,Form.METAL,40)
	b.rod(Vector3(0,0,.001),Vector3(0,0,.003),.016,BAND,Form.GLAZE,36)
	for side in [-1.,1.]:
		for j in 3:
			var line=[]
			for i in 9:
				var t=i/8.
				var x=side*lerpf(15.,48.-4.*j,t)
				var y=1.-j*4.5+t*t*(13.-j*2.3)
				line.append(Vector3(x,y,1.1-.004*x*x))
			chain(line,1.84,BRASS if j else GILT)
	chain([Vector3(-11.,-3.,4.),Vector3(-5.,-8.,4.),Vector3(0.,-9.,4.),Vector3(6.,-8.,4.),Vector3(11.,-3.,4.)],1.63,GILT)
	b.rod(Vector3(0,-.009,.004),Vector3(0,.008,.004),.0018,GILT)
	b.rod(Vector3(-.006,.003,.004),Vector3(.006,.003,.004),.00164,GILT)
	var ring=[]
	for i in 17:
		var a=i*PI/8.
		ring.append(Vector3(3.*cos(a),9.+3.*sin(a),4.))
	chain(ring,1.24,GILT)
	b.pose=Transform3D.IDENTITY
