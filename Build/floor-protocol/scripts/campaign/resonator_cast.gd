extends "res://scripts/campaign/casting_surface.gd"
## Spun brass, twelve flutes and a turned-over lip. Both sides of the
## bell have thickness, and the return is darker than the polished rim.
const THROAT=Color("453a38")
const OXIDE=Color("739083")
const BAND=Color("daad66")
const SHEATH=Color("2c2323")
const CORK=Color("934836")
const LATHE=[
	Vector2(.025,-.057),Vector2(.032,-.022),Vector2(.042,.007),Vector2(.057,.032),
	Vector2(.078,.053),Vector2(.097,.067),Vector2(.124,.078),Vector2(.129,.082),
	Vector2(.128,.088),Vector2(.124,.091),Vector2(.119,.087),Vector2(.118,.082),
	Vector2(.098,.074),Vector2(.075,.059),Vector2(.053,.036),Vector2(.036,.009),Vector2(.029,-.009)
]

static func bell() -> ArrayMesh:
	const N=48
	var b=new()
	b.turn(Vector3.ZERO,[Vector2(0.,-.096),Vector2(.027,-.092),Vector2(.039,-.079),
		Vector2(.038,-.058),Vector2(.044,-.056),Vector2(.042,-.047),Vector2(.022,-.038)],OXIDE,ZINC,16,FACE)
	b.turn(Vector3.ZERO,[Vector2(.032,.014),Vector2(.024,-.014),Vector2(0.,-.014)],THROAT,ZINC,18,FACE)
	b.use(COPPER)
	for k in LATHE.size():
		var v: Vector2=LATHE[k]
		var tangent=(LATHE[mini(k+1,LATHE.size()-1)]-LATHE[maxi(k-1,0)]).normalized()
		var rolled=k>=6 and k<=11
		var fluted=smoothstep(.026,.087,v.x)*(1.-smoothstep(.09,.124,v.x))
		for j in N:
			var a=TAU*j/N
			var ray=Vector3(cos(a),-sin(a),0.)
			var fold=cos(12.*a)
			var emboss=fold*fluted*.0027
			var p=ray*(v.x+emboss)+Vector3.BACK*(v.y-.54*emboss)
			var n=ray*tangent.y-Vector3.BACK*tangent.x
			n+=Vector3(-sin(a),-cos(a),0.)*sin(12.*a)*fluted*.26
			var fade=(.82+.18*smoothstep(-.02,.072,v.y))*(.95+.047*sin(5.*a+14.*v.y)+.072*fold*fluted)
			var hue=Color(1.,1.,1.) if rolled else Color(fade,fade*.967,fade*.88)
			if k>11: hue=hue.darkened(.31*(1.-smoothstep(.0,.085,v.y)))
			b.point(p,n.normalized(),hue)
		if k: b.join(b.count-2*N,N)
	# The copper seams turn back into short uneven black filaments.
	for i in 12:
		var r=Basis(Vector3.BACK,i*PI/6.)
		b.sweep([r*Vector3(.032,0,-.023),r*Vector3(.059,0,.032),
			r*Vector3(.082,0,.051),r*Vector3(.122,.0,.077)],.0021,THROAT,ZINC,5)
		var length=.033+.039*absf(sin(i*23.74))
		var bend=.009*sin(i*5.85)
		b.sweep([r*Vector3(.124,0,.085),r*Vector3(.126,.003,.101),
			r*Vector3(.114,bend,.087+length*.72),r*Vector3(.092,bend*2.,.084+length)],.00136,SHEATH,ZINC,4)
	return b.bake()

static func drum() -> ArrayMesh:
	var b=new()
	b.turn(Vector3.ZERO,[Vector2(.027,-.009),Vector2(.032,.003),Vector2(.048,.023),
		Vector2(.046,.036),Vector2(.038,.041),Vector2(.031,.039),Vector2(.024,.027),
		Vector2(0.,.02)],CORK,ZINC,20,FACE)
	b.turn(Vector3.ZERO,[Vector2(.025,.025),Vector2(.027,.031),Vector2(.024,.035),
		Vector2(.018,.036),Vector2(.012,.041),Vector2(0.,.041)],BAND,ZINC,18,FACE)
	for i in 7:
		var q=Vector3.ZERO if i==0 else Vector3(.013,0,0).rotated(Vector3.BACK,TAU*i/6.)
		b.rod(q+Vector3.BACK*.034,q+Vector3.BACK*(.042 if i==0 else .041),.0036,Color("1b1617"),ZINC,6)
	return b.bake()

static func flex() -> ArrayMesh:
	var b=new()
	var profile=[Vector2(.026,0.)]
	for j in 8:
		var t=j*.125
		profile.append(Vector2(.032,t+.043))
		profile.append(Vector2(.032,t+.074))
		profile.append(Vector2(.023,t+.125))
	b.turn(Vector3.ZERO,profile,SHEATH,ZINC,10,FACE)
	var path=PackedVector3Array()
	for i in 61:
		var t=i/60.
		path.append(Vector3(.032*cos(TAU*6.*t),.032*sin(TAU*6.*t),t))
	b.sweep(path,.0045,BAND,ZINC,5)
	return b.bake()

func socket(frame: Transform3D,reach: Vector2):
	pose=frame
	# The back of the flange penetrates both the plaster and the tile.
	turn(Vector3.ZERO,[Vector2(.07,.002),Vector2(.078,.016),Vector2(.075,.023),Vector2(.057,.025),
		Vector2(.049,.037),Vector2(.047,.04),Vector2(.034,.044),Vector2(0.,.044)],OXIDE,ZINC,16,FACE)
	turn(Vector3.ZERO,[Vector2(.06,.023),Vector2(.058,.027),Vector2(.052,.028)],BAND,ZINC,16,FACE)
	for s in [-1.,1.]:
		var at=Vector3(s*.064,0.,.022)
		rod(at,at+Vector3.BACK*.006,.007,BAND,ZINC,6)
	var path=PackedVector3Array()
	for j in 9:
		var t=j/8.
		path.append(Vector3(reach.x*smoothstep(.0,.42,t)+.023*sin(PI*t),reach.y*t,.03+.009*sin(PI*t)))
	sweep(path,.0065,SHEATH,ZINC,6)
	if reach.y>.35:
		var clip=path[5]
		box(clip-Vector3.BACK*.013,Vector3(.028,.034,.038),OXIDE,ZINC)
		box(clip+Vector3.BACK*.007,Vector3(.026,.017,.008),BAND,ZINC)
	pose=Transform3D.IDENTITY
