extends "res://dev/rain_atelier.gd"
## Both hands are built around the object they actually grasp. The little
## finger ends first. A brass ring pivots inside the other fist so the bell
## can hang under gravity even as the arm comes up to listen.
const SKIN=Color("8e7767")
const DARK=Color("584238")
const NAIL=Color("685949")
const LEATHER=Color("493d35")
const SILK_EDGE=Color("877254")
const BOOT=[
	[.225,.069,.075,-.009],[.193,.073,.075,-.009],[.145,.068,.071,-.008],
	[.112,.075,.08,-.006],[.088,.068,.074,-.008],[.049,.074,.078,-.006],
	[.019,.076,.085,.0],[-.012,.078,.104,.015],[-.037,.084,.155,.057],
	[-.059,.086,.167,.069],[-.077,.083,.171,.069]]
const LEGGING=[
	[.067,.074,.077,0.],[.011,.084,.085,.0],[-.143,.083,.086,.002],
	[-.28,.081,.082,.006],[-.393,.08,.084,.0],[-.464,.079,.073,.0],[-.51,.062,.056,.0]]
const GAITER=[
	[.07,.061,.07,0.],[.018,.088,.098,.007],[-.06,.088,.092,-.004],
	[-.127,.086,.084,-.008],[-.215,.076,.07,.0],[-.267,.054,.062,.0],[-.39,.046,.057,.0]]

func hand(left: bool):
	var h=Rig.LOOP if left else Rig.HANDLE
	var side=-1. if left else 1.
	# A narrow wrist inside the sleeve, palm over the back of the shaft.
	var knuckle=h-Vector3(side*.032,0,.003)
	var wrist=Vector3(.008,-.011,0) if left else Vector3(-.009,-.006,-.029)
	strand([wrist-Vector3(0,-.037,.025),wrist,wrist.lerp(knuckle,.58),knuckle],
		[.031,.032,.035,.034],SKIN,HIDE,13,.84)
	for j in 5:
		var offset=wrist.lerp(knuckle,j*.123)
		var direction=(wrist-knuckle).normalized()
		var up=direction.cross(Vector3.RIGHT).normalized()
		var edge=direction.cross(up)
		var wrap=PackedVector3Array()
		for k in 19:
			var a=k*TAU/18.
			wrap.append(offset+up*(.032*sin(a))+edge*(.031*cos(a))+direction*(.008*cos(a+2.*j)))
		sweep(wrap,.0045,tint(FLAX,.44+.09*cos(j)),CLOTH,6)
	seed_bead(knuckle,Vector3(.026,.052,.034),SKIN,HIDE,15)
	for i in 4:
		var y=.035-i*.022
		var r=.0121-.00078*i
		var shift=.004*cos(1.8*i)
		var q=h+Vector3(-side*.036,y,.012+shift)
		var p=h+Vector3(-side*.023,y+.003,.027)
		var joint=h+Vector3(side*(.011-.003*i),y,.031+shift)
		var curl=h+Vector3(side*.028,y-.002,.014+shift)
		var tip=h+Vector3(side*.027,y-.003,-.006+maxf(0.,i-1.)*.008)
		var path=curve([q,p,joint,curl,tip],3)
		var widths=PackedFloat32Array()
		for j in path.size(): widths.append(r*(.9+.153*cos((j-3.)*1.98)-.23*smoothstep(7.,13.,j)))
		strand(path,widths,tint(SKIN,.95-.036*i),HIDE,9)
		seed_bead(tip,Vector3.ONE*r*.71,SKIN,HIDE,8)
		seed_bead(tip+Vector3(side*r*.72,.0,.001),Vector3(.002,.006,.008),NAIL,PAINT,8)
		for j in [3,6]:
			var a=path[j]
			var d=Vector3(.0,.006,.0)
			var n=(path[j+1]-path[j-1]).normalized().cross(Vector3.UP)*r*side
			sweep([a-d+n*.93,a+n*1.06,a+d+n*.94],.00065,DARK,HIDE,4)
	var thumb=curve([knuckle+Vector3(0,.026,-.023),h+Vector3(-side*.008,.044,-.031),
		h+Vector3(side*.021,.047,-.019),h+Vector3(.038*side,.033,.013),h+Vector3(.026*side,.018,.034)],2)
	strand(thumb,[.021,.021,.019,.017,.015,.015,.014,.013,.009],SKIN,HIDE,10)
	seed_bead(thumb[-1]+Vector3(.005*side,.002,.003),Vector3(.008,.009,.004),NAIL,PAINT)
	# The same dark cord used for the door receipt, twisted at the wrist.
	var knot=knuckle-Vector3(.025*side,.003,0)
	for j in 2:
		var a=knot+Vector3(0,.003*j,0)
		sweep(curve([a+Vector3(.013*side,-.039,.01),a,a+Vector3(.002*side,.026,.017),a+Vector3(.024*side,.045,.015)]),.0022,OXBLOOD,CLOTH,6)
	if left:
		# A narrow oval bail. Its lowest point is the bell's pivot.
		var loop=PackedVector3Array()
		for j in 41:
			var a=j*TAU/40.
			loop.append(h+Vector3(.021+.023*cos(a),.067*sin(a),-.007-.007*cos(a)))
		sweep(loop,.0081,COPPER,METAL,9)
		rod(h-Vector3.UP*.047,h+Vector3.UP*.047,.017,LEATHER,HIDE,12)

func leg(shin: bool):
	panel(CLOTH,28,23,func(u,v):
		var y=lerpf(.066,-.39 if shin else -.51,v)
		var a=u*TAU
		var p=line(GAITER if shin else LEGGING,y)
		var fold=.005*sin(y*85.+3.*sin(a))+.004*sin(a*11.+y*13.)
		var at=Vector3((p.x+fold)*sin(a),y,(p.y+fold)*cos(a)+p.z)
		return [at,Vector2.ZERO,tint(Color("363236"),.86+.14*fold/.009)]
	)

func shoe(a: float,y: float) -> Vector3:
	var p=line(BOOT,y)
	var toe=smoothstep(.03,-.047,y)
	var x=sin(a)*p.x
	var z=cos(a)*p.y+p.z
	var seam=.0038*sin(y*121.+2.*cos(a*3.))+.0023*cos(97.*y+a)
	x*=1.+toe*.17*cos(a)
	if y>-.043:
		x+=seam*sin(a)
		z+=seam*cos(a)
	else: y+=.013*pow(maxf(cos(a),0.),4.)
	return Vector3(x,y,z)

func boot():
	panel(WEFT,40,36,func(u,v):
		var y=lerpf(.224,-.077,v)
		var a=u*TAU
		var p=shoe(a,y)
		return [p,swatch(u,v,true,true),tint(Color.WHITE,.875-.104*sin(y*136.+sin(a*2.)))]
	)
	panel(PAINT,40,6,func(u,v):
		var a=u*TAU
		var p=shoe(a,-.077)
		p.y=lerpf(p.y+.004,-.108+.011*pow(maxf(cos(a),0.),4.),v)
		p+=axis(a)*(.003+.003*sin(v*PI))
		return [p,Vector2.ZERO,tint(Color("261f1e"),.94+.17*cos(11.*v))]
	)
	cap(count-41,40,true)
	for y in [.188,.171,.055,-.072]:
		var path=PackedVector3Array()
		for i in 43:
			var a=TAU*i/42.
			path.append(shoe(a,y)+axis(a)*.003)
		sweep(path,.0035 if y<.1 else .005,SILK_EDGE if y==.171 else DARK,HIDE,5)
	for j in 5:
		var y=.147-j*.039
		for s in [-1.,1.]:
			var eye=shoe(s*.39,y)+Vector3(0,0,.004)
			seed_bead(eye,Vector3(.005,.004,.004),COPPER,METAL,7)
			sweep(curve([eye,shoe(0,y-.014)+Vector3(0,0,.008),shoe(-s*.39,y-.035)]),.0028,COAL,CLOTH,5)

func bamboo():
	rod(Vector3(0,.088,0),Vector3(0,.975,0),.012,Color("bc875b"),WOOD,16)
	turn(Vector3.ZERO,[Vector2(0,-.194),Vector2(.016,-.194),Vector2(.02,-.189),
		Vector2(.021,-.174),Vector2(.016,-.162),Vector2(.016,.101),Vector2(.022,.106),
		Vector2(.022,.121),Vector2(.013,.129)],LEATHER,HIDE,20)
	for y in [-.189,-.157,.105,.118,.282,.479,.658,.817,.899]:
		var r=.014 if y>.18 else .021
		turn(Vector3.UP*y,[Vector2(.011,0),Vector2(r,.001),Vector2(r,.006),Vector2(.011,.008)],GILT,METAL,18)
	var wrap=PackedVector3Array()
	for i in 239:
		var a=i*.59
		wrap.append(axis(a)*.016+Vector3.UP*(.095-.242*i/238.))
	sweep(wrap,.0025,OXBLOOD,CLOTH,5)
	turn(Vector3.UP*.879,[Vector2(.014,.0),Vector2(.026,.005),Vector2(.035,.021),
		Vector2(.031,.035),Vector2(.017,.042),Vector2(.013,.109),Vector2(.0,.129)],COPPER,METAL,26)
	for j in 14:
		var a=TAU*j/14.
		seed_bead(axis(a)*.023+Vector3.UP*.916,Vector3(.007,.009,.019),GILT,METAL,8,Basis(Vector3.UP,a))

func strap():
	pose.origin=Vector3.UP*.184
	var strap=curve([Vector3(0,-.184,0),Vector3(.021,-.212,0),Vector3(.024,-.261,.009),
		Vector3(0,-.315,0),Vector3(-.021,-.259,-.011),Vector3(-.016,-.204,0),Vector3(0,-.184,0)],5)
	sweep(strap,.004,OXBLOOD,CLOTH)
	seed_bead(shaft(-.316),Vector3(.011,.016,.011),GILT)

static func shaft(y: float) -> Vector3:
	return Vector3.UP*y

func bell():
	# Returned inner wall with rolled lip, raised lotus petals, clapper
	# and a fraying tassel. Local zero is the pivot, not the shell centre.
	var loop=PackedVector3Array()
	for i in 26:
		var a=TAU*i/25.
		loop.append(Vector3(.0,.013*sin(a)-.007,.014*cos(a)))
	sweep(loop,.0036,GILT,METAL)
	turn(Vector3.DOWN*.025,[Vector2(.007,-.012),Vector2(.016,-.017),Vector2(.037,-.025),
		Vector2(.047,-.036),Vector2(.052,-.069),Vector2(.061,-.108),Vector2(.075,-.121),
		Vector2(.081,-.119),Vector2(.081,-.112),Vector2(.072,-.103)],COPPER,METAL,46)
	var profile=[[-.025,.009,0,0],[-.027,.018,0,0],[-.037,.024,0,0],[-.045,.044,0,0],
		[-.063,.055,0,0],[-.097,.061,0,0],[-.128,.072,0,0],[-.138,.081,0,0]]
	panel(CAST,80,27,func(u,v):
		var y=lerpf(-.025,-.138,v)
		return [shaft(y)+axis(u*TAU)*line(profile,y).x,swatch(4.*u,v,false,true),Color.WHITE]
	)
	for k in 12:
		var a=TAU*k/12.
		var p=curve([axis(a-.245)*.047+shaft(-.049),axis(a-.118)*.059+shaft(-.085),axis(a)*.068+shaft(-.113),axis(a+.118)*.059+shaft(-.085),axis(a+.245)*.047+shaft(-.049)],4)
		sweep(p,.00168,GREEN,METAL,5)
		seed_bead(axis(a)*.059+shaft(-.079),Vector3.ONE*.003,COPPER,METAL,7)
	for band in [Vector2(.057,-.066),Vector2(.071,-.123),Vector2(.079,-.136)]:
		var p=PackedVector3Array()
		for j in 41: p.append(axis(TAU*j/40.)*band.x+shaft(band.y))
		sweep(p,.0029,COPPER,METAL,7)
	rod(shaft(-.039),shaft(-.149),.0045,GREEN)
	seed_bead(shaft(-.149),Vector3(.017,.022,.017),COPPER,METAL,14)
	for k in 17:
		var a=k*2.4
		var p=shaft(-.16)
		var tip=shaft(-.306+.023*sin(k*4.))+axis(a)*(.024+.009*cos(9.*a))
		strand([p,shaft(-.189)+axis(a)*.006,p.lerp(tip,.47)+axis(a)*.008,tip],
			[.0025,.003,.0028,.00041],OXBLOOD if k%3 else KNOT,CLOTH,5)
	seed_bead(shaft(-.184),Vector3(.012,.011,.012),GILT)

# One independently folding surface. UV holds the spoke index and distance
# along it. The round sections use the same deformation as the oiled paper.
func canopy():
	use(PAINT)
	for k in 24:
		var first=count
		for j in 19:
			var t=j/18.
			for i in 9:
				var u=k+i/8.
				var d=axis(u*TAU/24.)
				tool.set_uv(Vector2(u,t))
				point(d*(.016+.719*t)-shaft(.235*t*t),Vector3.UP,Color.BLACK)
			if j: join(first+(j-1)*9,9,false)
		for brace in [false,true]:
			var length=4 if brace else 16
			var sides=6
			var base=count
			for j in length+1:
				for i in sides:
					var a=TAU*i/sides
					var radial=Vector3(cos(a),sin(a),0)
					tool.set_uv(Vector2(k,j/float(length)))
					point(radial*(.0036 if brace else .0048),radial,Color(1.,1. if brace else 0.,0.))
				if j: join(base+(j-1)*sides,sides)
			cap(base,sides,false); cap(count-sides,sides,true)
	var mesh=bake()
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/rain_paper.gdshader")
	m.set_shader_parameter("paper",preload("res://assets/fieldwork/rain_plum.png"))
	mesh.surface_set_material(0,m)
	return mesh
