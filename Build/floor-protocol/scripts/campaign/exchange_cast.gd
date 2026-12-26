extends "res://scripts/campaign/casting_surface.gd"
## Machined parts are in metres. The ink, wheel and receiver move about
## different centres; the ten cut-outs really expose the fixed stator.
const RESIN=11
const PAPER=12
const PLATE=13
const INSET=14
const OXIDE=Color("744027")
const BLACK=Color("241e1d")
const EDGE=Color("ebc784")
const DIAL=Transform3D(Basis(Vector3.RIGHT,.435),Vector3(0,.071,.034))
const RING=.056
const STEP=PI/6.
const FIRST=.305
const STOP=-.465
const GUARD=STOP-.285
const SET=Vector3(0,.153,-.078)
const PLUG=Vector3(-.103,.021,.037)
const JACK=Vector3(-.15,-.047,.019)
const PATINA=preload("res://assets/switchboard/bakelite.png")
const EXTENSION=preload("res://assets/switchboard/extension07.png")

func surface(finish: int) -> StandardMaterial3D:
	if finish<RESIN: return super.surface(finish)
	var m=StandardMaterial3D.new()
	if finish==PAPER:
		m.albedo_texture=EXTENSION
		m.albedo_color=Color(.79,.77,.76)
		m.roughness=.42
		m.metallic_specular=.28
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return m
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	if finish==PLATE:
		coat(m,ZINC)
		m.albedo_color=Color(.96,.87,.79)
		m.uv1_scale=Vector3.ONE*3.4
		m.roughness=.29; m.metallic=.65
	elif finish==INSET:
		m.roughness=.46
	else:
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*4.6
		m.albedo_texture=PATINA
		m.albedo_color=Color("9fa9b7")
		m.roughness=.28; m.metallic_specular=.55
		m.clearcoat_enabled=true; m.clearcoat=.36; m.clearcoat_roughness=.29
	return m

static func direction(i: int) -> Vector3:
	var a=FIRST+STEP*i
	return Vector3(cos(a),0,-sin(a))

static func travel(i: int) -> float:
	return FIRST-STOP+STEP*i

func finger_plate():
	# Parameterize a sector by its boundary, then shrink it around the
	# finger centre. That gives one continuous rim with no covered discs.
	use(PLATE)
	const N=8
	for i in 12:
		var at=direction(i)*RING
		var outside=PackedVector3Array()
		var rays=PackedVector3Array()
		for side in 4:
			for n in N:
				var a=float(n)/N
				var u=[a,1.,1.-a,0.][side]
				var r=lerpf(.041,.071,[1.,1.-a,0.,a][side])
				var p=direction(i).rotated(Vector3.UP,(.5-u)*STEP)*r
				outside.append(p); rays.append((p-at).normalized())
		var start=count
		for p in outside: point(p+Vector3.UP*.005,Vector3.UP,LIGHT)
		if i>=10:
			cap(start,4*N,true)
			continue
		for shape in [Vector3(.0123,.005,0),Vector3(.0115,.00465,.52),Vector3(.011,.0038,1),Vector3(.011,.0013,1)]:
			for ray in rays:
				var normal=Vector3.UP.lerp(-ray,shape.z).normalized()
				point(at+ray*shape.x+Vector3.UP*shape.y,normal,LIGHT if shape.y>.0039 else SHADE)
			join(count-8*N,4*N)
	turn(Vector3.ZERO,[Vector2(.071,.001),Vector2(.0715,.004),Vector2(.071,.005)],LIGHT,PLATE,96)
	turn(Vector3.ZERO,[Vector2(.041,.005),Vector2(.0405,.004),Vector2(.0405,.001)],LIGHT,PLATE,96)
	for i in [10,11]:
		var p=direction(i)*.055
		screw(p+Vector3.UP*.005,.003,i*.83)

func screw(at: Vector3,r: float,a: float):
	turn(at,[Vector2(r,0),Vector2(r*.93,.00075),Vector2(r*.7,.0012),Vector2(0,.00122)],LIGHT,PLATE,20)
	box(at+Vector3.UP*.00122,Vector3(r*1.73,.0001,r*.34),BLACK,INSET,Basis(Vector3.UP,a))

func paper():
	# The punched paper is a separate, flat insert; no text baked on the wheel.
	use(PAPER)
	var start=count
	for i in 80:
		var a=TAU*i/80.
		var uv=Vector2.from_angle(a)
		tool.set_uv(Vector2(.5,.5)+uv*.5)
		point(Vector3(uv.x*.032,.00785,uv.y*.032),Vector3.UP,Color.WHITE)
	cap(start,80,true)

func dial():
	pose=DIAL
	turn(Vector3.ZERO,[Vector2(.092,-.011),Vector2(.092,-.004),Vector2(.090,-.001),Vector2(.087,.0003),Vector2(0,.0003)],LIGHT,RESIN,96)
	turn(Vector3.ZERO,[Vector2(.090,-.001),Vector2(.089,.0008),Vector2(.086,.001),Vector2(.085,.0003)],LIGHT,COPPER,96)
	# A continuous dark backing, not ten coplanar discs. The rim
	# stays porcelain when the metal plate slides over the stator.
	turn(Vector3.ZERO,[Vector2(.086,.0003),Vector2(.085,.00065),Vector2(.069,.00065),Vector2(.068,.00034)],Color("ead6ad"),INSET,96)
	turn(Vector3.ZERO,[Vector2(.068,.00034),Vector2(.066,.00086),Vector2(.043,.00086),Vector2(.039,.00057)],Color("342621"),INSET,96)
	for i in 10:
		var a=FIRST+(i-.5)*STEP
		box(Vector3(cos(a)*.079,.0007,-sin(a)*.079),Vector3(.009,.0001,.00045),Color("a78461"),INSET,Basis(Vector3.UP,a))
	turn(Vector3.ZERO,[Vector2(.0405,.0008),Vector2(.0405,.006),Vector2(.039,.007),Vector2(0,.007)],LIGHT,RESIN,96)
	turn(Vector3.ZERO,[Vector2(.038,.007),Vector2(.037,.008),Vector2(.035,.008),Vector2(.034,.0074),Vector2(.033,.0081),Vector2(.032,.0079)],LIGHT,COPPER,96)
	paper()
	# Bent spring-steel finger stop, not part of the rotating plate.
	var a=GUARD
	var rot=Basis(Vector3.UP,a)
	var back=rot*Vector3(.084,.007,0)
	soft(back,Vector3(.022,.013,.018),.004,LIGHT,PLATE,rot,.0015)
	soft(rot*Vector3(.068,.013,0),Vector3(.049,.003,.013),.004,LIGHT,PLATE,rot,.0012)
	soft(rot*Vector3(.051,.016,.001),Vector3(.016,.007,.013),.004,LIGHT,PLATE,rot,.002)
	screw(back+Vector3.UP*.0075,.003,-.4)
	pose=Transform3D.IDENTITY

func casing():
	# A single tapered casting, from the rubber shoe to the sloping deck.
	soft(Vector3(0,.006,0),Vector3(.210,.012,.234),.037,Color("7b706b"),RUBBER,Basis.IDENTITY,.003)
	var band=[
		[.106,.116,.003,.009,0.,.033,-.65],
		[.108,.118,.003,.012,0.,.035,0.],
		[.108,.118,.003,.019,0.,.035,0.],
		[.105,.115,.003,.022,0.,.033,.5],
		[.104,.114,.002,.023,0.,.032,0.],
		[.102,.113,.001,.029,0.,.031,.22],
		[.098,.114,-.002,.078,.435,.031,.22],
		[.096,.113,-.002,.082,.435,.031,.61],
		[.092,.109,-.002,.084,.435,.029,1.15],
		[.087,.105,-.002,.085,.435,.028,PI*.5]]
	use(RESIN)
	for row in band:
		var slope=Basis(Vector3.RIGHT,row[4])
		for i in 4:
			var c=Vector3((row[0]-row[5])*(1 if i in [0,3] else -1),0,(row[1]-row[5])*(1 if i<2 else -1))
			for j in 9:
				var a=(i+j*.125)*PI*.5
				var n=Vector3(cos(a),0,sin(a))
				var p=Vector3(0,row[3],row[2])+slope*(c+n*row[5])
				point(p,slope*(n*cos(row[6])+Vector3.UP*sin(row[6])),LIGHT)
		if row!=band.front(): join(count-72,36)
	cap(count-36,36,true)
	soft(Vector3(0,.109,-.078),Vector3(.169,.031,.064),.023,LIGHT,RESIN,Basis.IDENTITY,.009)
	for sign_x in [-1,1]:
		var x=sign_x*.058
		soft(Vector3(x,.122,-.078),Vector3(.025,.023,.058),.011,LIGHT,RESIN)
		for j in [-1,1]:
			var cradle=Vector3(x,.137,-.078+.027*j)
			soft(cradle,Vector3(.021,.035,.013),.006,LIGHT,RESIN,Basis(Vector3.RIGHT,j*.23),.004)
			soft(cradle+Vector3(0,.013,.002*j),Vector3(.014,.008,.012),.005,SHADE,RUBBER)
		var p=Vector3(.076*sign_x,.126,-.081)
		screw(p,.0035,.7*sign_x)
	for i in 6:
		var at=Vector3(-.047+i*.018,.023,.119)
		soft(at,Vector3(.012,.002,.002),.001,BLACK,INSET)
	# Strain relief and lead-out to the wall.
	rod(PLUG+Vector3.RIGHT*.007,PLUG-Vector3.RIGHT*.012,.006,SHADE,RUBBER,18)
	rod(PLUG-Vector3.RIGHT*.001,PLUG-Vector3.RIGHT*.004,.0065,LIGHT,COPPER,18)
	var line=PackedVector3Array()
	var start=Vector3(.045,.031,-.101)
	for i in 29:
		var t=i/28.
		line.append(start.bezier_interpolate(Vector3(.045,.01,-.195),Vector3(.127,.003,-.139),Vector3(.106,.003,-.168),t))
	sweep(line,.0023,SHADE,RUBBER)
	var ring=line[-1]
	turn(ring,[Vector2(.010,-.004),Vector2(.009,0),Vector2(.004,0),Vector2(.002,-.001)],SHADE,PLATE,24)
	rod(ring,ring+Vector3.DOWN*.012,.0025,SHADE,RUBBER,10)
	dial()

func plungers():
	for side in [-1,1]:
		var at=Vector3(side*.039,.124,-.078)
		turn(at,[Vector2(.006,-.014),Vector2(.006,.009),Vector2(.005,.01),Vector2(0,.01)],LIGHT,PLATE,24)

func receiver():
	# The grip arches into both ear cups. The two ferrules are intentionally
	# different: one end holds a small diaphragm, the other a flared mouth.
	use(RESIN)
	var first=count
	for i in 27:
		var t=i/13.-1.
		var arc=pow(absf(t),2.6)
		var at=Vector3(t*.11,.006-.026*arc,0)
		var slant=Basis(Vector3.FORWARD,signf(t)*arc*.53)
		for j in 24:
			var a=TAU*j/24.
			var d=Vector3(0,cos(a),sin(a))
			var cross_section=Vector3(0,signf(d.y)*pow(absf(d.y),.70)*(.0165+.004*arc),signf(d.z)*pow(absf(d.z),.7)*(.021+.009*arc))
			point(at+slant*cross_section,slant*d,LIGHT)
		if count>first+24: join(count-48,24)
	for side in [-1,1]:
		var tilt=Basis(Vector3.FORWARD,.23*side)
		pose=Transform3D(tilt,Vector3(side*.12,-.024,0))
		var r=.042 if side==-1 else .0445
		turn(Vector3.ZERO,[Vector2(0,-.034),Vector2(r-.002,-.034),Vector2(r,-.031),Vector2(r,-.024),Vector2(r-.001,-.022),Vector2(r-.002,-.018),Vector2(.035,-.005),Vector2(.0325,.010),Vector2(.032,.018),Vector2(.030,.024),Vector2(.026,.029),Vector2(.018,.032),Vector2(0,.0338)],LIGHT,RESIN,48)
		turn(Vector3.ZERO,[Vector2(r,-.023),Vector2(r+.00025,-.021),Vector2(r-.0015,-.020)],LIGHT,COPPER,48)
		for j in 48:
			var a=TAU*j/48.
			var p=Vector3(cos(a)*r,-.027,sin(a)*r)
			box(p,Vector3(.00095,.005,.0016),Color("c6b8a4"),RESIN,Basis(Vector3.UP,-a))
		for band in 3:
			var n=[1,8,15][band]
			for j in n:
				var a=TAU*j/n
				var p=Vector3(cos(a)*.009*band,-.034,sin(a)*.009*band)
				rod(p,p+Vector3.DOWN*.0003,.0021,Color("090706"),INSET,10)
	pose=Transform3D.IDENTITY
	rod(JACK+Vector3(.018,.007,-.01),JACK,.0054,SHADE,RUBBER,16)
