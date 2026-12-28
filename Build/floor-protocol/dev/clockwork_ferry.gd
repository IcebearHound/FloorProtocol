extends "res://scripts/campaign/residential_mesh.gd"
## A clockwork replica of the side-wheeler engraved on the fare.
## Bow left in model space; all moving pieces have their own axle.
const GREEN=Color("164041")
const TAR=Color("112327")
const RED=Color("b83c28")
const GOLD=Color("ebbd72")
const RAIL=Color("994e31")
const TEAK=Color("ae673e")
const CREAM=Color("fff0d4")
const ANVIL=Color("3c3430")
const RIM=Color("ede4c8")
const FACE=Basis(Vector3.RIGHT,-PI*.5)
const OUTLINE=[
	Vector2(-.318,0),Vector2(-.268,-.044),Vector2(-.221,-.067),
	Vector2(-.142,-.081),Vector2(.202,-.081),Vector2(.249,-.076),Vector2(.265,-.062),
	Vector2(.274,-.04),Vector2(.276,0),Vector2(.274,.04),Vector2(.265,.062),
	Vector2(.249,.076),Vector2(.202,.081),Vector2(-.142,.081),
	Vector2(-.221,.067),Vector2(-.268,.044)]
const BANDS=[
	[.017,.713,.66,TAR],[.026,.837,.817,RED],[.047,.936,.97,RED],
	[.051,.94,.98,CREAM],[.082,1.,1.,GREEN],[.087,1.01,1.03,BRASS],
	[.101,1.,1.,GREEN],[.104,1.01,1.02,CREAM],[.109,1.01,1.02,RED]]
const PIVOT=Vector3(.083,.084,-.09)

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish==PAINT:
		mat.roughness=.44
		mat.metallic=.18
	if finish==METAL: mat.metallic=.57
	return mat

func hull():
	use(PAINT)
	var n=OUTLINE.size()
	# Split the rings at every change of paint. Flare bow and stern.
	for level in range(1,BANDS.size()):
		for j in 2:
			var section=BANDS[level-1+j]
			for i in n:
				var here=OUTLINE[i]
				var taper=OUTLINE[(i+1)%n]-OUTLINE[i-1]
				var lift=maxf(0.,-here.x-.14)
				var slope=.015 if level>=4 else .38
				var normal=Vector3(taper.y,-slope*taper.length(),-taper.x).normalized()
				var pos=Vector3(here.x*section[1],section[0]+lift*lift*.41,here.y*section[2])
				point(pos,normal,BANDS[level][3])
			if level==1 and j==0: cap(count-n,n,false)
		join(count-n*2,n)
	var first=count
	for v in OUTLINE:
		point(Vector3(v.x*1.01,.109+pow(maxf(0.,-v.x-.14),2)*.41,v.y*1.02),Vector3.UP,TEAK)
	cap(first,n,true)
	for x in [-.166,.159]:
		for side in [-1,1]:
			rod(Vector3(x,.026,0),Vector3(x,.026,side*.057),.007,ANVIL,METAL)
			rod(Vector3(x,.026,side*.035),Vector3(x,.026,side*.059),.026,TAR,PAINT,14)
			rod(Vector3(x,.026,side*.059),Vector3(x,.026,side*.061),.011,BRASS,METAL)
	for side in [-1,1]:
		for i in 8:
			var x=-.194+i*.046
			if x> -.019: x+=.1
			var rim=Vector3(x,.067,side*(.078 if i else .072))
			var end=Vector3(0,0,side*.009)
			rod(rim-end,rim+end,.009,GOLD,METAL)
			rod(rim+end,rim+end*1.06,.006,TAR)
	# A short comb on the forecastle, behind the flagstock.
	for side in [-1,1]:
		var last=Vector3(-.288,.154,0)
		for i in 4:
			var pin=Vector3(-.254+.038*i,.15-.003*i,(.039+.012*i)*side)
			rod(pin-Vector3.UP*.039,pin,.0026,GOLD)
			rod(last,pin,.0027,CREAM,PAINT)
			last=pin

func house():
	box(Vector3(.015,.139,0),Vector3(.403,.061,.126),RIM)
	box(Vector3(.015,.149,0),Vector3(.405,.031,.129),TAR)
	box(Vector3(.015,.12,0),Vector3(.41,.007,.133),RED)
	for i in 13: box(Vector3(-.187+.03366*i,.146,0),Vector3(.0064,.039,.134),CREAM)
	soft(Vector3(.01,.174,0),Vector3(.473,.018,.161),.03,CREAM)
	box(Vector3(.009,.181,0),Vector3(.425,.005,.161),GREEN)
	# Three empty hatches. The knock raises their occupants.
	soft(Vector3(.014,.201,.016),Vector3(.369,.055,.071),.012,GREEN)
	soft(Vector3(.012,.188,-.028),Vector3(.382,.021,.094),.009,RIM)
	for i in range(-1,2):
		box(Vector3(-.014+i*.09,.199,-.043),Vector3(.054,.002,.048),TAR)
	for side in [-1,1]:
		for j in range(9):
			var pin=Vector3(-.18+j*.049,.182,side*.072)
			rod(pin,pin+Vector3.UP*.034,.0017,GOLD,METAL,6)
		for h in [.206,.217]:
			rod(Vector3(-.186,h,.072*side),Vector3(.218,h,.072*side),.0022,GOLD,METAL,8)
	box(Vector3(.011,.246,.018),Vector3(.392,.011,.108),RIM)
	box(Vector3(.011,.253,.018),Vector3(.389,.005,.109),RED)
	for x in [-.172,.19]:
		rod(Vector3(x,.206,-.027),Vector3(x,.247,-.027),.004,CREAM,PAINT,8)
	# Black and vermilion funnel as printed on the ticket.
	var at=Vector3(.066,.256,.019)
	turn(at,[Vector2(.041,0),Vector2(.029,.008),Vector2(.025,.065),
		Vector2(.031,.067),Vector2(.03,.074),Vector2(.022,.075),
		Vector2(.021,.059),Vector2(0,.059)],TAR,PAINT,18)
	turn(at,[Vector2(.029,.022),Vector2(.028,.045)],RED,PAINT,18)
	turn(at,[Vector2(.029,.045),Vector2(.028,.048)],BRASS,METAL,18)
	# The small forward pilot house, not the ticket slot.
	var wheelhouse=Vector3(-.114,.277,.017)
	box(wheelhouse,Vector3(.088,.043,.089),RIM)
	box(wheelhouse+Vector3.UP*.005,Vector3(.089,.021,.09),GREEN)
	for v in [-.039,-.014,.014,.039]:
		box(wheelhouse+Vector3(v,.005,0),Vector3(.005,.022,.093),CREAM)
	soft(wheelhouse+Vector3.UP*.026,Vector3(.102,.011,.105),.014,GREEN)
	rod(Vector3(-.288,.115,0),Vector3(-.288,.247,0),.003,GOLD,METAL)
	box(Vector3(-.268,.226,-.002),Vector3(.041,.027,.002),RED,PAINT,Basis(Vector3.UP,.094))
	# The roller on the near side and an eyelet to wind it.
	box(Vector3(-.094,.117,-.082),Vector3(.185,.02,.028),Color("b17336"),METAL)
	box(Vector3(-.094,.125,-.091),Vector3(.171,.012,.012),TAR)
	var axle=Vector3(.199,.206,-.047)
	rod(axle,axle+Vector3(0,0,-.062),.007,BRASS)
	for side in [-1,1]:
		var path=PackedVector3Array()
		for j in 15:
			path.append(axle+Vector3(side*.015+.014*cos(TAU*j/14.),.022*sin(TAU*j/14.),-.058))
		sweep(path,.003,GOLD,METAL,6)

func paddle():
	rod(Vector3(0,0,.018),Vector3(0,0,-.005),.073,TAR,PAINT,22)
	for j in 16:
		var turn_at=Basis(Vector3.BACK,j*TAU/16.)
		box(turn_at*Vector3(.034,0,-.01),Vector3(.071,.006,.012),CREAM,PAINT,turn_at)
	turn(Vector3.ZERO,[Vector2(.074,0.),Vector2(.074,.016),Vector2(.069,.017),Vector2(.068,0.)],RED,PAINT,32,FACE)
	turn(Vector3.ZERO,[Vector2(.015,0),Vector2(.018,.017),Vector2(.008,.024),Vector2(0,.024)],GOLD,METAL,14,FACE)

func sitter():
	# A turned peg with a painted coat, white face and a conductor's hat.
	turn(Vector3.ZERO,[Vector2(.021,-.025),Vector2(.019,.014),
		Vector2(.015,.023),Vector2(.007,.026),Vector2(0,.026)],RED,PAINT,10)
	turn(Vector3.ZERO,[Vector2(.008,.025),Vector2(.014,.03),Vector2(.015,.041),
		Vector2(.011,.05),Vector2(0,.051)],CREAM,PAINT,12)
	turn(Vector3.ZERO,[Vector2(.021,.042),Vector2(.02,.045),
		Vector2(.015,.046),Vector2(.014,.05),Vector2(0,.05)],TAR,PAINT,12)
	for side in [-1,1]:
		rod(Vector3(.006*side,.036,-.01),Vector3(.006*side,.036,-.015),.0024,TAR,PAINT,6)

func build(key:String):
	match key:
		"packet":
			hull()
			house()
		"paddle": paddle()
		"passage": sitter()
	return bake()
