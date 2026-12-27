extends "res://dev/lodge_joinery.gd"
## Boarding house: an open porch below the same clay-tile roof as the
## sleeping room. The left bay is a permanent, level walk-through.
const RUSSET=Color("95412b")
const OXBLOOD=Color("753228")
const WASH=Color("ffe6b7")
const BLUE=Color("397576")
const TERRA=[Color("bf5135"),Color("b54d32"),Color("c65a38"),Color("c95b3c"),Color("a8442c")]
const FRONT=2.09
const BACK=-3.56
const RIDGE=4.23
const EAVE=2.66
const WIDTH=2.28
const SPRING=2.755
const Pets=preload("res://scripts/campaign/companion_rules.gd")

func build(parent: Node3D):
	start(parent,"BoardingHouse",Lodges.BOARDING)
	mark("Staff",Vector3(.39,.018,.53))
	mark("Queue",Vector3(.39,.032,2.09))
	mark("Cat",Vector3(1.662,.982,1.05),-.37)
	mark("Kibble",Vector3(1.164,.027,2.37))
	mark("Water",Vector3(1.807,.027,2.37))
	mark("dog",Vector3(-.72,.046,3.52),.36)
	mark("hound",Vector3(1.37,.046,4.43),-.57)
	mark("shepherd",Vector3(-2.16,.046,4.36),-.42)
	mark("Interior",Vector3(-.85,.035,-1.61))
	floorboards(-WIDTH,WIDTH,BACK,1.98,ELM)
	shell()
	roof()
	crest()
	flush("Terracotta")
	counter()
	sleeping_bays()
	flush("Cabinets",43.)
	lead_hooks()
	larder()
	toy_basket()
	flush("KennelDetails",27.,false)
	fixture(Vector3(-.19,2.39,1.13),.383)
	fixture(Vector3(0,2.35,-1.8),.478)
	lamplight("PorchLight",Vector3(-.17,2.06,1.56),3.94)
	lamplight("RoomLight",Vector3(0,2.09,-1.76),3.3)
	flush("Enamel",45.)
	finish()

func shell():
	for side in [-1.,1.]:
		pose=Transform3D(Basis(UP,PI*.5*side),Vector3(side*WIDTH,0,BACK*.5))
		window_wall(-BACK+.1,SPRING,1.,1.86,1.20,WASH,RUSSET,3)
		for sign_ in [-1.,1.]:
			var center=sign_*1.222
			box(Vector3(center,1.59,.106),Vector3(.382,1.221,.058),BLUE,MILL)
			for i in 12:
				box(Vector3(center,1.087+.092*i,.141),Vector3(.307,.086,.025),Color("699a8e"),MILL,Basis(X,-.21))
			for y in [1.05,2.122]:
				box(Vector3(center, y,.147),Vector3(.364,.048,.021),SLATE,SEAM)
	pose=Transform3D(Basis(UP,PI),Vector3(0,0,BACK))
	window_wall(WIDTH*2.,SPRING,1.16,2.44,1.05,WASH,RUSSET)
	pose=Transform3D.IDENTITY
	# Casement behind the attendant faces the room, not an opaque backing.
	pose.origin.x=.91
	window_wall(2.74,SPRING,.90,1.98,1.34,WASH,RUSSET,3)
	pose.origin.x=-2.044
	box(Vector3(0,SPRING*.5,0),Vector3(.468,SPRING,.16),WASH,LIME)
	block(Vector3(0,SPRING*.5,0),Vector3(.465,SPRING,.18))
	pose=Transform3D.IDENTITY
	for x in [-1.819,-.463]: box(Vector3(x,1.21,0),Vector3(.075,2.42,.211),OXBLOOD,MILL)
	box(Vector3(-1.14,2.612,0),Vector3(1.37,.453,.189),WASH,LIME)
	box(Vector3(-1.14,2.365,.024),Vector3(1.53,.108,.242),OXBLOOD,MILL)
	box(Vector3(0,2.793,-.844),Vector3(4.59,.074,5.34),WASH,MILL)
	for side in [-1.,1.]:
		var x=side*2.15
		pier(x,PORCH,2.73,RUSSET)
		box(Vector3(x,2.63,.878),Vector3(.164,.174,2.177),OXBLOOD,MILL)
		brace(Vector3(x,2.062,PORCH),Vector3(x-side*.644,2.576,PORCH),.107,.10,RUSSET)
		# Low porch railing prevents a step into the planter or around the desk.
		for y in [.15,.757]: box(Vector3(x,y,.884),Vector3(.115,.087,1.73),ELM,MILL)
		for i in 9: box(Vector3(x,.454,.203+i*.168),Vector3(.047,.561,.048),RUSSET,MILL)
		block(Vector3(x,.415,.899),Vector3(.134,.83,1.798))
	box(Vector3(0,2.646,PORCH),Vector3(4.72,.201,.179),OXBLOOD,MILL)
	for z in [-2.996,-1.687,-.351,.702]:
		box(Vector3(0,2.713,z),Vector3(4.65,.128,.152),RUSSET,MILL)
	box(Vector3(-1.122,.023,.36),Vector3(1.04,.012,.617),Color("3f6863"),FIBRE)
	for z in [.124,.596]: box(Vector3(-1.122,.03,z),Vector3(1.012,.003,.02),COPING)
	for z in [FRONT-.133,BACK-.068]:
		# Closed pediments inside the two verge boards.
		use(LIME)
		for side in [-1.,1.]:
			var i=count
			point(Vector3(-2.36,2.744,z),Z*side,WASH)
			point(Vector3(0,4.165,z),Z*side,WASH)
			point(Vector3(2.36,2.744,z),Z*side,WASH)
			if side>0: tri(i,i+1,i+2)
			else: tri(i,i+2,i+1)
		var outward=1. if z>0 else -1.
		for side in [-1.,1.]:
			brace(Vector3(0,4.134,z+outward*.048),Vector3(2.368*side,2.713,z+outward*.048),.134,.111,RUSSET)
			brace(Vector3(1.31*side,3.371,z+outward*.048),Vector3(1.31*side,2.737,z+outward*.048),.084,.091,RUSSET)
		box(Vector3(0,2.773,z+outward*.05),Vector3(4.822,.141,.139),OXBLOOD,MILL)

# A hipped lip on each course, barrel covers on the seams and a separate
# round ridge. The fall is carried in each tile, not painted on the roof.
func roof():
	var back=BACK-.39
	var depth=FRONT-back
	var rake=atan2(RIDGE-EAVE,2.646)
	var length=Vector2(RIDGE-EAVE,2.646).length()
	var rows=11
	var run=length/rows
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Z,-rake*side),Vector3(0,RIDGE,0))
		box(Vector3(side*length*.5,-.079,FRONT-depth*.5),Vector3(length,.142,depth),OXBLOOD,MILL)
		block(Vector3(side*length*.5,-.079,FRONT-depth*.5),Vector3(length,.142,depth))
		for z in [back-.025,FRONT+.025]:
			box(Vector3(side*length*.5,-.053,z),Vector3(length+.17,.191,.082),OXBLOOD,MILL)
			box(Vector3(side*(length*.5+.069),-.095,z),Vector3(length+.044,.028,.092),CREAM,MILL)
		for j in rows:
			var x=side*run*(j+.5)
			var angle=Basis(Z,side*.047)
			for k in 19:
				var dz=depth/19.
				var z=back+(k+.5)*dz
				var color=TERRA[rng.randi_range(0,4)]
				box(Vector3(x,.019,z),Vector3(run-.001,.037,dz-.001),color,TILE,angle)
				# The round cap throws a real shadow even at a grazing angle.
				var mid=Vector3(x,.039,z-dz*.5)
				var half=angle*X*run*.511
				rod(mid-half,mid+half,.037,color.lightened(.065),TILE,8)
		for j in 10:
			box(Vector3(side*(length-.417),-.199,back+.275+.602*j),Vector3(.79,.107,.105),ELM,MILL)
		pose=Transform3D.IDENTITY
		var e=Vector3(side*2.666,2.522,0)
		rod(e+Z*back,e+Z*FRONT,.057,SLATE,SEAM,12)
		var drain=e+Z*(BACK-.18)
		sweep(PackedVector3Array([drain,drain-UP*.155,drain+Vector3(-.26*side,-.402,0),drain+Vector3(-.26*side,-2.33,0),drain+Vector3(-.26*side,-2.40,-.077)]),.048,SLATE,SEAM,12)
		for y in [.28,1.95]: rod(Vector3(side*2.4,y,BACK-.18),Vector3(side*2.4,y+.042,BACK-.18),.056,COPING,SEAM,10)
	for i in 16:
		var p=Vector3(0,RIDGE+.04,back+i*depth/16.)
		rod(p,p+Z*(depth/16.-.001),.109,TERRA[i%3],TILE,16)
		rod(p,p+Z*.036,.12,TERRA[3],TILE,16)
	# A rain cap and two courses of coping.
	box(Vector3(-1.446,3.673,-2.441),Vector3(.525,1.509,.569),Color.WHITE,BRICK)
	for y in [4.306,4.447]: box(Vector3(-1.446,y,-2.441),Vector3(.601,.068,.654),COPING,LIME)
	turn(Vector3(-1.446,4.48,-2.441),[Vector2(.147,0),Vector2(.147,.11),Vector2(.161,.13),Vector2(.161,.17),Vector2(.056,.19)],OXBLOOD,TILE,16)
	rod(Vector3(-1.446,4.666,-2.441),Vector3(-1.446,4.715,-2.441),.053,SLATE,SEAM)
	turn(Vector3(-1.446,4.70,-2.441),[Vector2(.21,0),Vector2(.21,.033),Vector2(0,.112)],SLATE,SEAM,16)

func counter():
	desk(.253,1.57,1.163,BLUE)
	casting(Vector3(.27,.625,1.505),Vector3(.645,.17,.028),.023,RUBBED,OXBLOOD)
	letters("KeeperName",Vector3(.27,.625,1.522),"寄养员  阿岚",.094)
	# Collar bell by the book.
	var at=Vector3(.794,.948,1.236)
	turn(at,[Vector2(.063,0),Vector2(.061,.012),Vector2(.055,.022),Vector2(.049,.051),Vector2(.032,.066),Vector2(.009,.071),Vector2(.009,.085),Vector2(.019,.088),Vector2(0,.093)],SUN,RUBBED,20)
	kennel(Vector3(1.616,.024,.982),1.)
	block(Vector3(1.611,.478,.932),Vector3(1.079,.939,1.5))
	soft(Vector3(1.617,.94,.987),Vector3(1.066,.074,1.332),.051,HONEY,MILL)
	# Enamel bowls stay in the yard. The existing job supplies the removable
	# contents 77 mm above each foot, as well as the two interaction areas.
	soft(Vector3(1.50,.012,2.37),Vector3(1.291,.025,.546),.104,Color("386c66"),RUBBED)
	for key in ["Kibble","Water"]:
		var bowl=house.get_node(key).position
		rod(bowl-UP*.002,bowl,.236,Color("b6b589"),RUBBED,28)
		turn(bowl,[Vector2(.21,0),Vector2(.217,.012),Vector2(.2,.035),Vector2(.192,.1),Vector2(.205,.118),Vector2(.186,.121),Vector2(.161,.083),Vector2(.158,.044),Vector2(.143,.026),Vector2(0,.026)],RUSSET if key=="Kibble" else BLUE,RUBBED,32)
		turn(bowl,[Vector2(.194,.098),Vector2(.21,.112),Vector2(.21,.12),Vector2(.201,.128),Vector2(.18,.125),Vector2(.166,.095)],CREAM,RUBBED,32)
		rod(bowl+UP*.004,bowl+UP*.017,.219,SLATE,RUBBED,32)

func kennel(at: Vector3,s: float):
	var before=pose
	pose=before*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),at)
	box(Vector3(0,.048,0),Vector3(1.012,.09,1.291),OIL,MILL)
	box(Vector3(0,.41,-.573),Vector3(.956,.69,.082),OXBLOOD,MILL)
	for side in [-1,1]:
		box(Vector3(.461*side,.463,0),Vector3(.086,.812,1.2),RUSSET,MILL)
		planks(.066,.838,.35*side-.131,.35*side+.131,.59,HONEY)
	box(Vector3(0,.738,0),Vector3(.89,.23,1.161),OXBLOOD,MILL)
	# Bell-shaped arch with a contrasting bentwood lip.
	var curve=PackedVector3Array([Vector3(-.245,.093,.621)])
	for i in 19:
		var a=PI*i/18.
		var p=Vector3(-cos(a)*.245,.403+sin(a)*.244,.621)
		if i>0:
			var q=curve[-1]
			quad(q,Vector3(q.x,.844,q.z),Vector3(p.x,.844,p.z),p,HONEY,MILL)
		curve.append(p)
	curve.append(Vector3(.245,.093,.621))
	sweep(curve,.032,CREAM,RUBBED,10)
	soft(Vector3(0,.139,.081),Vector3(.783,.124,.954),.117,BLUE,FIBRE,Basis.IDENTITY,.045)
	soft(Vector3(0,.746,.634),Vector3(.27,.019,.071),.034,CREAM,RUBBED,FACE)
	for side in [-1.,1.]:
		for y in [-.027,.027]:
			rod(Vector3(side*.139,.746+y,.624),Vector3(side*.139,.746+y,.648),.041,CREAM,RUBBED,12)
	pose=before

func sleeping_bays():
	for i in 3:
		var at=Vector3(-.511+1.034*i,.018,-2.714)
		kennel(at,.96)
		letters("Nameplate"+str(i),at+Vector3(0,.716,.626),Pets.NAMES[Pets.KINDS[i]],.058,Color("352218"))
	block(Vector3(.524,.469,-2.81),Vector3(3.14,.939,1.329))
	box(Vector3(.526,.888,-2.748),Vector3(3.181,.096,1.345),ELM,MILL)
	# Washable bench pad next to the doorway.
	box(Vector3(-1.898,.239,-1.629),Vector3(.563,.437,1.99),BLUE,MILL)
	soft(Vector3(-1.891,.492,-1.629),Vector3(.607,.118,2.047),.091,Color("db994d"),FIBRE,Basis.IDENTITY,.028)
	block(Vector3(-1.898,.243,-1.629),Vector3(.57,.50,2.))
	for i in 3:
		soft(Vector3(-1.877,.58,-2.24+i*.56),Vector3(.512,.209,.465),.072,CREAM if i!=1 else RUSSET,FIBRE,Basis(Z,.13),.059)
	for y in [.378,1.51,1.953]: box(Vector3(1.845,y,-.989),Vector3(.621,.057,1.74),ELM,MILL)
	for z in [-.132,-1.845]: box(Vector3(1.845,1.01,z),Vector3(.636,1.942,.065),RUSSET,MILL)
	block(Vector3(1.876,1.,-.989),Vector3(.69,2.,1.8))

func toy_basket():
	var basket=Vector3(-1.574,.018,-3.017)
	turn(basket,[Vector2(.249,0),Vector2(.29,.397),Vector2(.285,.41),Vector2(.258,.409),Vector2(.226,.285),Vector2(0,.285)],HONEY,FIBRE,20)
	for i in 7:
		var y=.026+.061*i
		var r=.262+.006*i
		turn(basket,[Vector2(r-.012,y),Vector2(r,y+.011),Vector2(r,y+.027),Vector2(r-.01,y+.044)],ELM,MILL,20)
	for i in 4:
		var center=basket+Vector3(.135*cos(i*PI*.5),.402,.135*sin(i*PI*.5))
		if i==3: center=basket+UP*.518
		var profile=[]
		for j in 9: profile.append(Vector2(sin(j*PI/8.),-cos(j*PI/8.))*.104)
		turn(center,profile,[SUN,BLUE,RUSSET,Color("bed475")][i],FIBRE,14)
		turn(center,[Vector2(.103,-.017),Vector2(.106,-.01),Vector2(.106,.01),Vector2(.103,.017)],CREAM,FIBRE,14)
	block(basket+UP*.23,Vector3(.58,.46,.58))

func lead_hooks():
	# Three coiled leads, with brass snap hooks.
	pose=Transform3D(Basis(UP,PI*.5),Vector3(-2.02,0,.862))
	for x in [-.594,.594]:
		box(Vector3(x,1.673,-.087),Vector3(.082,1.884,.136),RUSSET,MILL)
		rod(Vector3(x,1.95,.019),Vector3(x,1.95,.037),.021,SUN,RUBBED,10)
	box(Vector3(0,1.946,0),Vector3(1.459,.172,.051),OXBLOOD,MILL)
	for i in 3:
		var x=(i-1)*.415
		var color=[BLUE,RUSSET,Color("e8ae50")][i]
		var hook=Vector3(x,1.963,.024)
		rod(hook,hook+Z*.141,.018,SLATE,RUBBED,12)
		rod(hook+Z*.14,hook+Z*.14+UP*.071,.016,SUN,RUBBED,12)
		for j in 2:
			var rope=PackedVector3Array()
			for k in 29:
				var a=TAU*k/28.
				rope.append(hook+Vector3((.089+j*.021)*sin(a),.028-(.37-j*.056)*(1.-cos(a)),.041+j*.043-.033*sin(a)))
			sweep(rope,.0166,color,PAINT)
		var end=hook+Vector3(-.09,-.807,.034)
		rod(hook-X*.089-UP*.367+Z*.072,end,.013,color,PAINT)
		rod(end,end-UP*.089,.018,SUN,RUBBED)
	pose=Transform3D.IDENTITY

func larder():
	for level in 2:
		for i in 6:
			var at=Vector3(1.728,1.539+level*.443,-1.633+i*.252)
			var dye=[BLUE,RUSSET,Color("c48d3e")][(i+level)%3]
			turn(at,[Vector2(.082,0),Vector2(.1,.022),Vector2(.1,.219),Vector2(.094,.226),Vector2(.094,.251),Vector2(0,.251)],dye,RUBBED,14)
			turn(at,[Vector2(.101,.071),Vector2(.101,.181)],CREAM,PAINT,14)
			# An ink paw on the paper band, facing out of the shelf.
			for dot in [Vector2(0,.116),Vector2(-.025,.141),Vector2(0,.15),Vector2(.025,.141)]:
				var p=at+Vector3(-.093,dot.y,dot.x)
				rod(p,p-X*.011,.018 if dot.y<.12 else .009,dye,PAINT,8)
			rod(at+UP*.251,at+UP*.273,.101,SLATE,RUBBED,14)
	for i in 3:
		var at=Vector3(1.81,.404,-1.56+i*.568)
		soft(at+UP*.283,Vector3(.429,.568,.487),.097,WASH,FIBRE,Basis.IDENTITY,.061)
		soft(at+UP*.572,Vector3(.094,.123,.431),.046,BLUE,FIBRE)
		for y in [.137,.408]:
			box(at+Vector3(-.216,y,0),Vector3(.008,.037,.356),RUSSET)
	for i in 4:
		var base=Vector3(-.587+i*.621,.94,-2.736)
		for j in range(2+i%3):
			soft(base+UP*(.046+j*.092),Vector3(.508,.09,.489),.061,BLUE if (i+j)%2 else CREAM,FIBRE,Basis(UP,i*.051-.066),.032)

func crest():
	tablet(Vector3(0,2.792,2.072),2.236,OXBLOOD,"宠 物 寄 养")
	var center=Vector3(0,3.481,1.985)
	rod(center-Z*.052,center+Z*.088,.394,RUSSET,MILL,48)
	rod(center+Z*.082,center+Z*.114,.354,SUN,RUBBED,48)
	rod(center+Z*.111,center+Z*.128,.333,OXBLOOD,RUBBED,48)
	for spec in [[0.,-.071,.15,.112,0.],[-.109,-.129,.077,.079,0.],[.109,-.129,.077,.079,0.],[-.201,.06,.053,.078,.58],[.201,.06,.053,.078,-.58],[-.076,.154,.057,.086,.22],[.076,.154,.057,.086,-.22]]:
		pose=Transform3D(Basis(Z,spec[4])*Basis.from_scale(Vector3(spec[2],spec[3],1.)),center+Vector3(spec[0],spec[1],.124))
		rod(Vector3.ZERO,Z*(.035 if spec[0]==0. else .028),1.,CREAM,RUBBED,20)
	pose=Transform3D.IDENTITY
