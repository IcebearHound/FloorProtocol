extends "res://dev/registry_fascia.gd"
## Keys, clock escapement and a green hood over the night register. No
## fittings in the eye-line between the visitor and the dialogue camera.
const BASE=Color("604f43")
const TRIM=Color("d1ad6e")
const CHAR=Color("353832")
const SEA=Color("3e7061")
const GLAZED=Color("295949")
const COAT=Color("988670")
const RACK=Vector3(-4.278,1.356,2.15)
# Original desk die (registration.res) has its own local datum.
# The field timer now hangs from a separate socket in the intake bay.
const CLOCK=Vector3(-2.183,2.206,2.19)
const DESK=Vector3(-4.79,1.371,6.214)
const BELL=Vector3(-3.476,1.37,6.35)
const SHADE_GLASS=13

func surface(finish: int) -> StandardMaterial3D:
	if finish!=SHADE_GLASS: return super.surface(finish)
	var sheet=super.surface(GLAZE)
	sheet.cull_mode=BaseMaterial3D.CULL_DISABLED
	sheet.roughness=.163
	sheet.emission_enabled=true
	sheet.emission=Color("1e7948")
	sheet.emission_energy_multiplier=.547
	return sheet

func bridge():
	pose=Transform3D(Basis.IDENTITY,DESK)
	var base=[Vector2(.148,0),Vector2(.148,.013),Vector2(.141,.022),Vector2(.112,.029),Vector2(.104,.045),Vector2(.079,.056),Vector2(.05,.061),Vector2(.047,.088),Vector2(0,.09)]
	turn(Vector3.ZERO,base,Color.WHITE,COPPER,32)
	rod(Vector3.UP*.08,Vector3.UP*.307,.018,TRIM,COPPER,20)
	for y in [.089,.119,.286,.31]:
		rod(Vector3.UP*y,Vector3.UP*(y+.012),.026,Color.WHITE,COPPER,24)
	for side in [-1.,1.]:
		var arc=PackedVector3Array()
		for i in 13:
			var a=(i/12.)*PI*.5
			arc.append(Vector3(side*.235*sin(a),.455-.15*cos(a),0))
		sweep(arc,.00965,Color.WHITE,COPPER,12)
		var c=Vector3(side*.227,.451,0)
		rod(c-Vector3.RIGHT*.037,c+Vector3.RIGHT*.036,.023,Color.WHITE,COPPER,20)
		rod(c-Vector3.RIGHT*.034,c+Vector3.RIGHT*.034,.015,TRIM,COPPER,16)
	rod(Vector3(-.172,.413,.037),Vector3(.172,.413,.037),.029,MILK,OPAL,16)
	# Curved opaline glass. Outer and inner join along a rolled lip.
	# Top arc is uninterrupted; the opening actually faces the writing mat.
	var strip=PackedVector3Array()
	for i in 27:
		var a=lerpf(-1.583,1.89,i/26.)
		strip.append(Vector3(0,.427+.111*cos(a),.109*sin(a)))
	var count_x=6
	use(SHADE_GLASS)
	for i in strip.size():
		var p=strip[i]
		var n=(p-Vector3.UP*.427).normalized()
		for k in count_x:
			var end=absf(k-2.5)
			point(p+n*(.014 if end>2.41 else .024)+Vector3.RIGHT*[-.21,-.198,-.168,.168,.198,.21][k],n,GLAZED.lightened(.12) if end>2.41 else SEA)
		if i: join(count-count_x*2,count_x,false)
	for i in [0,strip.size()-1]:
		var p=strip[i]
		var n=(p-Vector3.UP*.427).normalized()
		rod(p+n*.021-Vector3.RIGHT*.201,p+n*.021+Vector3.RIGHT*.201,.0065,Color.WHITE,COPPER,14)
	for side in [-1.,1.]:
		var edge=PackedVector3Array()
		for p in strip:
			var n=(p-Vector3.UP*.427).normalized()
			edge.append(p+n*.014+Vector3.RIGHT*.21*side)
		use(SHADE_GLASS)
		var first=count
		var normal=Vector3.RIGHT*side
		point(Vector3(.21*side,.427,0),normal,SEA)
		for p in edge: point(p,normal,SEA)
		for i in range(1,edge.size()):
			if side==1.: tri(first,first+i+1,first+i)
			else: tri(first,first+i,first+i+1)
		sweep(edge,.006,TRIM,COPPER,9)
	for i in 24:
		var p=Vector3(.177,.407-i*.0078,.034)
		rod(p,p+Vector3.DOWN*.006,.0033,Color.WHITE,COPPER,6)
	rod(Vector3(.177,.225,.034),Vector3(.177,.205,.034),.009,TRIM,COPPER,12)
	var cord=PackedVector3Array([Vector3(0,.011,-.133),Vector3(-.025,.009,-.23),Vector3(-.11,.009,-.453),Vector3(-.138,.009,-.724),Vector3(-.14,.0,-.751),Vector3(-.142,-.231,-.756),Vector3(-.138,-1.18,-.721)])
	sweep(cord,.006,CHAR,ZINC,8)
	pose=Transform3D.IDENTITY

func board():
	pose=Transform3D(Basis.IDENTITY,RACK)
	box(Vector3.ZERO,Vector3(1.37,1.094,.096),BASE,WOOD)
	box(Vector3(0,0,.058),Vector3(1.299,1.009,.04),CHAR,ZINC)
	for i in 4:
		var y=-.48+i*.319
		box(Vector3(0,y,.122),Vector3(1.354,.024,.127),COAT,WOOD)
		for j in 7:
			var x=-.633+j*.211
			if i==0:
				box(Vector3(x,.0,.125),Vector3(.019,1.093,.13),BASE,WOOD)
			if i==3 or j==6: continue
			var hook=Vector3(x+.108,y+.265,.119)
			rod(hook-Vector3.BACK*.05,hook+Vector3.BACK*.039,.008,TRIM,COPPER,8)
			var pick=(2-i)*6+j
			if pick in [0,5,6,8,11,16]: continue
			var tilt=(.33 if (pick%5)==0 else -.094 if pick%3==0 else .107)
			var disk=Basis(Vector3.BACK,tilt)
			var center=hook-disk.y*.127
			rod(hook,center,.004,TRIM,COPPER,8)
			rod(center+disk.y*.055,center-disk.y*.088,.011,Color.WHITE,COPPER,10)
			box(center-disk.y*.079+disk.x*.012,Vector3(.035,.029,.014),TRIM,COPPER,disk)
			box(center+Vector3.BACK*.017,Vector3(.094,.123,.013),CRIMSON if pick==14 else JADELITE if pick%2==1 else CERAMIC,ZINC,disk)
			rod(center+Vector3.BACK*.024+disk.y*.045,center+Vector3.BACK*.031+disk.y*.045,.007,TRIM,COPPER,7)
			box(center+Vector3.BACK*.024,Vector3(.071,.027,.003),MILK,ZINC,disk)
			for mx in [-.017,.007,.021]:
				box(center+Vector3.BACK*.027+disk.x*mx,Vector3(.006,.018,.003),CHAR,ZINC,disk)
	# Fit an enamel backing to the original 夜间来访登记 lettering.
	pose=Transform3D(Basis.IDENTITY,Vector3(-4.042,2.349,2.127))
	casting(Vector3.ZERO,Vector3(2.116,.418,.073),.029,ZINC,SEA)
	for s in [-1.,1.]:
		box(Vector3(0,.181*s,.038),Vector3(2.061,.007,.006),TRIM,COPPER)
		box(Vector3(1.03*s,0,.038),Vector3(.008,.361,.006),TRIM,COPPER)
		rod(Vector3(.85*s,.206,-.016),Vector3(.85*s,.854,-.016),.025,CHAR,ZINC)
	pose=Transform3D.IDENTITY

func face():
	pose=Transform3D(Basis.IDENTITY,CLOCK)
	turn(Vector3.ZERO,[Vector2(.313,-.1),Vector2(.323,-.09),Vector2(.323,.061),Vector2(.316,.077),Vector2(.294,.081),Vector2(.289,.057),Vector2(0,.057)],CHAR,ZINC,60,FACE)
	rod(Vector3.BACK*.057,Vector3.BACK*.062,.289,IVORY,PAINT,60)
	for i in 60:
		var dial=Basis(Vector3.BACK,-i*TAU/60.)
		box(dial.y*.263+Vector3.BACK*.065,Vector3(.006,.047 if i%5==0 else .023,.003),CHAR,ZINC,dial)
	for i in 6:
		var n=(Basis(Vector3.BACK,-i*TAU/6.)*Vector3.UP)*.197
		metal_text(n+Vector3.BACK*.067,"%02d"%(i*5 if i else 30),.061,.047,.003,INK,Narrow)
	metal_text(Vector3(0,-.093,.067),"剩余分钟",.19,.033,.003,CRIMSON,Sans)
	pose=Transform3D.IDENTITY

func push():
	pose=Transform3D(Basis.IDENTITY,BELL)
	turn(Vector3.ZERO,[Vector2(.094,0),Vector2(.102,.009),Vector2(.099,.023),Vector2(.082,.029),Vector2(0,.029)],CHAR,ZINC,40)
	turn(Vector3.ZERO,[Vector2(.087,.036),Vector2(.089,.043),Vector2(.083,.051),Vector2(.08,.066),Vector2(.071,.081),Vector2(.058,.094),Vector2(.041,.105),Vector2(.021,.112),Vector2(0,.113)],Color.WHITE,COPPER,48)
	rod(Vector3.UP*.111,Vector3.UP*.129,.015,TRIM,COPPER,24)
	pose=Transform3D.IDENTITY

func whole():
	bridge()
	face()
	board()
	push()
	return bake()
