extends "res://dev/lodge_planting.gd"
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
const VERGE=BACK-.39
const DEPTH=FRONT-VERGE
const OVERHANG=2.646
const RAKE=atan2(RIDGE-EAVE,OVERHANG)
const SLOPE=sqrt((RIDGE-EAVE)*(RIDGE-EAVE)+OVERHANG*OVERHANG)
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
	apron(-2.29,2.29,1.999,2.97,Color("c99a79"),Color("a35d42"))
	flush("Terracotta")
	pantiles()
	flush("Pantiles",46.)
	counter()
	sleeping_bays()
	flush("Cabinets",43.)
	window_box()
	basket(Vector3(-2.149,1.777,2.153),Vector3(-2.149,2.566,2.153),4,1)
	rod(Vector3(-2.149,2.562,PORCH),Vector3(-2.149,2.562,2.192),.027,SLATE,SEAM,8)
	lead_hooks()
	larder()
	toy_basket()
	pinboard()
	doormat()
	comfy_beds()
	flush("KennelDetails",27.,false)
	fixture(Vector3(.197,2.397,1.766),.23)
	fixture(Vector3(0,2.35,-1.8),.478)
	lamplight("PorchLight",Vector3(.213,2.024,2.108),4.16)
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
	soft(Vector3(-1.122,.023,.36),Vector3(1.04,.012,.617),.034,Color("3f6863"),FIBRE)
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

# Keep the roof, eaves and ridge in the silhouette at all distances.
# Beyond the near batch, a continuous clay face replaces 418 individual tiles.
func roof():
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Z,-RAKE*side),Vector3(0,RIDGE,0))
		var at=Vector3(side*SLOPE*.5,-.079,FRONT-DEPTH*.5)
		box(at,Vector3(SLOPE,.142,DEPTH),OXBLOOD,MILL)
		block(at,Vector3(SLOPE,.142,DEPTH))
		var lo=minf(0.,side*SLOPE)
		var hi=maxf(0.,side*SLOPE)
		quad(Vector3(lo,0,VERGE),Vector3(hi,0,VERGE),Vector3(hi,0,FRONT),Vector3(lo,0,FRONT),TERRA[1],TILE)
		for z in [VERGE-.025,FRONT+.025]:
			box(Vector3(side*SLOPE*.5,-.053,z),Vector3(SLOPE+.17,.191,.082),OXBLOOD,MILL)
			box(Vector3(side*(SLOPE*.5+.069),-.095,z),Vector3(SLOPE+.044,.028,.092),CREAM,MILL)
		for j in 10:
			box(Vector3(side*(SLOPE-.417),-.199,VERGE+.275+.602*j),Vector3(.79,.107,.105),ELM,MILL)
		pose=Transform3D.IDENTITY
		var e=Vector3(side*2.666,2.522,0)
		rod(e+Z*VERGE,e+Z*FRONT,.057,SLATE,SEAM,12)
		var drain=e+Z*(BACK-.18)
		sweep(PackedVector3Array([drain,drain-UP*.155,drain+Vector3(-.26*side,-.402,0),drain+Vector3(-.26*side,-2.33,0),drain+Vector3(-.26*side,-2.40,-.077)]),.048,SLATE,SEAM,12)
		for y in [.28,1.95]: rod(Vector3(side*2.4,y,BACK-.18),Vector3(side*2.4,y+.042,BACK-.18),.056,COPING,SEAM,10)
	for i in 16:
		var p=Vector3(0,RIDGE+.04,VERGE+i*DEPTH/16.)
		rod(p,p+Z*(DEPTH/16.-.001),.109,TERRA[i%3],TILE,16)
		rod(p,p+Z*.036,.12,TERRA[3],TILE,16)
	# A rain cap and two courses of coping.
	box(Vector3(-1.446,3.673,-2.441),Vector3(.525,1.509,.569),Color.WHITE,BRICK)
	for y in [4.306,4.447]: box(Vector3(-1.446,y,-2.441),Vector3(.601,.068,.654),COPING,LIME)
	turn(Vector3(-1.446,4.48,-2.441),[Vector2(.147,0),Vector2(.147,.11),Vector2(.161,.13),Vector2(.161,.17),Vector2(.056,.19)],OXBLOOD,TILE,16)
	rod(Vector3(-1.446,4.666,-2.441),Vector3(-1.446,4.715,-2.441),.053,SLATE,SEAM)
	turn(Vector3(-1.446,4.70,-2.441),[Vector2(.21,0),Vector2(.21,.033),Vector2(0,.112)],SLATE,SEAM,16)

func pantiles():
	var run=SLOPE/11.
	var pitch=DEPTH/19.
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Z,-RAKE*side),Vector3(0,RIDGE,0))
		var angle=Basis(Z,side*.047)
		var half=angle*X*run*.501
		var span=Z*pitch*.5
		for j in 11:
			for k in 19:
				var at=Vector3(side*run*(j+.5),.0375,VERGE+(k+.5)*pitch)
				var color=TERRA[rng.randi_range(0,4)]
				# Only the face, exposed lip and upper barrel are visible.
				quad(at-half-span,at+half-span,at+half+span,at-half+span,color,TILE)
				var lip=at+half*side
				var w=span*side
				quad(lip+w,lip-w,lip-w-UP*.04,lip+w-UP*.04,color.darkened(.1),TILE)
				var first=count
				for end in [at-span-half,at-span+half]:
					for i in 5:
						var a=PI*i/4.
						var radial=Z*cos(a)+angle.y*sin(a)
						point(end+radial*.037,radial,color.lightened(.065))
				join(first,5,false)
				cap(first,5,false)
				cap(first+5,5,true)
	pose=Transform3D.IDENTITY

func counter():
	desk(.253,1.57,1.163,BLUE)
	casting(Vector3(.253,.66,1.469),Vector3(.682,.173,.026),.022,RUBBED,BRASS)
	casting(Vector3(.253,.66,1.484),Vector3(.657,.147,.01),.018,RUBBED,OXBLOOD)
	letters("KeeperName",Vector3(.253,.66,1.495),"寄养员  阿岚",.094)
	# A brass service bell with a dark foot and a separate plunger.
	var at=Vector3(.765,.961,1.236)
	contact(at-UP*.014,.129,.112)
	turn(at,[Vector2(.078,-.014),Vector2(.078,-.008),Vector2(.068,0),Vector2(0,0)],SLATE,RUBBED,20)
	turn(at,[Vector2(.063,0),Vector2(.061,.012),Vector2(.055,.022),Vector2(.049,.051),Vector2(.032,.066),Vector2(.009,.071),Vector2(.009,.085),Vector2(.019,.088),Vector2(0,.093)],SUN,RUBBED,20)
	kennel(Vector3(1.616,.024,.982),1.)
	letters("PorchPlate",Vector3(1.616,.77,1.631),"小憩",.061,Color("1b100c"))
	block(Vector3(1.611,.478,.932),Vector3(1.079,.939,1.5))
	soft(Vector3(1.617,.94,.987),Vector3(1.066,.074,1.332),.051,HONEY,MILL)
	soft(Vector3(1.654,.98,1.092),Vector3(.729,.009,.797),.061,BLUE,FIBRE)
	contact(Vector3(1.662,.9845,1.05),.166,.244)
	for side in [-1.,1.]:
		box(Vector3(1.654+side*.302,.985,1.092),Vector3(.016,.003,.718),COPING,FIBRE)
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
		letters("Nameplate"+str(i),at+Vector3(0,.716,.626),Pets.NAMES[Pets.KINDS[i]],.061,Color("1b100c"))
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

func doormat():
	for z in [.121,.599]:
		for i in 2: box(Vector3(-1.122,.031,z+i*.027),Vector3(.962,.003,.017 if i==0 else .006),COPING)
	print_paw(Vector3(-1.122,.033,.405),.293,CREAM,FACE.inverse())
	for i in 6:
		var x=-1.21+sin(i*1.417)*.128+i*.027
		var z=.831+i*.348
		var at=Vector3(x,.021 if z<1.98 else .013,z)
		# Washed-out tracks pointing back into the sleeping room.
		var tint=Color("aa7449") if z<1.98 else Color("945c42")
		print_paw(at,.108,tint,Basis(UP,(i%2-.5)*.349)*FACE.inverse())

# The box hangs from the sill on the alley side, inside the wall's
# navigation margin. Never stand a planter in the through route.
func window_box():
	pose=Transform3D(Basis(UP,-PI*.5),Vector3(-WIDTH,.774,-1.78))
	for x in [-.626,.626]:
		rod(Vector3(x,-.218,.09),Vector3(x,-.01,.287),.024,SLATE,SEAM)
		box(Vector3(x,-.018,.196),Vector3(.043,.038,.254),SLATE,SEAM)
	box(Vector3(0,.078,.197),Vector3(1.788,.163,.207),BLUE,MILL)
	box(Vector3(0,.161,.2),Vector3(1.84,.029,.224),HONEY,MILL)
	box(Vector3(0,.179,.2),Vector3(1.76,.009,.198),OIL,CLAY)
	for i in 9:
		var base=Vector3(-.77+.193*i,.184,.214)
		for j in 7:
			leaf(base,2.41*j+i,.117,.022+.021*j,.041,LEAVES[(i+j)%4])
		for j in 3:
			var d=Vector3(sin(i+j*2.21),0,.75+.223*j)
			var tip=base+UP*rng.randf_range(.179,.321)+d*.067
			rod(base,tip,.003,LEAVES[1],LEAF,4)
			daisy(tip,(d+UP*.48).normalized(),.052,BLOOM[[3,0,2][i%3]])
		if i%3==0:
			var point_=base+Vector3(0,.009,.114)
			rod(base,point_,.006,LEAVES[1],LEAF,5)
			rod(point_,point_-UP*.267,.006,LEAVES[1],LEAF,5)
			for j in 5: leaf(point_-UP*(.052*j),.64+(j%2)*1.908,.088,-.07,.043,LEAVES[j%3])
	pose=Transform3D.IDENTITY

func pinboard():
	# Four pins per portrait would look too precise: one pin, three
	# different angles. The captions change when the household adopts.
	for i in 3:
		var kind=Pets.KINDS[i]
		pose=Transform3D(Basis(Z,[.049,-.042,.058][i]),Vector3(.253+(i-1)*.394,.345,1.477))
		box(Vector3.ZERO,Vector3(.312,.338,.021),CREAM,PAINT)
		box(Vector3(0,.037,.011),Vector3(.288,.222,.005),[Color("9cbdb2"),Color("edb27f"),Color("8fc0bf")][i],PAINT)
		box(Vector3(0,-.114,.012),Vector3(.288,.079,.007),Color("24433d"),PAINT)
		var face=Vector3(0,.036,.015)
		var fur=[Color("45404a"),Color("fff1d8"),Color("d08b49")][i]
		var ear=Color("453134") if i else Color("26212a")
		for s in [-1.,1.]:
			if i==2:
				var tip=face+Vector3(.094*s,.108,.001)
				var a=tip+Vector3(.009*s,-.078,0)
				var b=tip+Vector3(-.051*s,-.1,0)
				var c=tip+Vector3(-.059*s,-.046,0)
				if s>0: quad(tip,a,b,c,ear,PAINT)
				else: quad(tip,c,b,a,ear,PAINT)
			else: oval(face+Vector3(s*.078,.006,0),.032,.071,ear,.354*s)
		oval(face+Z*.002,.081,.081,fur,0.,20)
		if i==1: oval(face+Vector3(-.034,.011,.003),.034,.053,ear,-.45)
		if i==2: oval(face+Vector3(0,.036,.003),.034,.047,ear)
		for s in [-1.,1.]:
			var eye=face+Vector3(s*.035,.006,.004)
			oval(eye,.011,.014,INK)
			oval(eye+Vector3(-.003,.004,.001),.005,.005,CREAM,0.,8)
			if i==0: oval(eye+Vector3(-.004*s,.029,.001),.012,.005,Color("a27956"),.37*s,8)
			oval(face+Vector3(s*.021,-.039,.004),.03,.025,Color("ae9071") if not i else WASH)
		oval(face+Vector3(0,-.026,.006),.019,.014,INK)
		oval(face+Vector3(0,-.067,.005),.012,.016,Color("d45843"))
		box(Vector3(0,-.052,.014),Vector3(.105,.015,.005),RUSSET)
		oval(Vector3(0,-.058,.018),.01,.01,SUN)
		rod(Vector3(0,.153,.015),Vector3(0,.153,.032),.013,RUSSET,RUBBED,8)
		letters("Record_"+kind,Vector3(0,-.114,.019),Pets.NAMES[kind],.055).visibility_range_end=8.
	pose=Transform3D.IDENTITY

func comfy_beds():
	# Distinct blankets and a favourite toy at the foot of each bed.
	for i in 3:
		var dye=[Color("da8748"),Color("81aba5"),Color("dbbea1")][i]
		var center=Vector3(-.511+i*1.034,.242,-2.559)
		soft(center,Vector3(.539,.127,.346),.085,dye,FIBRE,Basis(UP,(i-1)*.11),.046)
		var spot=center+Vector3(.055*(-1 if i%2 else 1),.062,.041)
		contact(spot,.096,.096)
		if i==1:
			turn(spot,[Vector2(.086,0),Vector2(.119,.009),Vector2(.121,.039),Vector2(.088,.047),Vector2(.086,0)],RUSSET,FIBRE,20)
		else:
			var ball=spot+UP*.077
			var curve=[]
			for j in 9: curve.append(Vector2(sin(j*PI/8.),-cos(j*PI/8.))*.081)
			turn(ball,curve,SUN if i==0 else RUSSET,FIBRE,14)
			turn(ball,[Vector2(.082,-.011),Vector2(.082,.011)],CREAM,FIBRE,14,Basis(Z,-.69))
	# The well-used reading bench has a striped throw and stitched paws.
	for i in 3:
		var rot=Basis(Z,.13)
		var center=Vector3(-1.877,.58,-2.24+i*.56)
		print_paw(center+rot*UP*.107,.186,CREAM if i==1 else RUSSET,rot*Basis(UP,-PI*.5)*FACE.inverse())
	soft(Vector3(-1.731,.554,-1.671),Vector3(.36,.013,.5),.022,BLUE,FIBRE)
	box(Vector3(-1.559,.414,-1.671),Vector3(.016,.28,.50),BLUE,FIBRE)
	for j in 2:
		for i in 2:
			var z=-1.859+j*.33+i*.041
			box(Vector3(-1.549,.414,z),Vector3(.006,.277,.02),CREAM,FIBRE)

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
		print_paw(at+Vector3(-.217,.282,0),.187,BLUE,Basis(UP,-PI*.5))
	for i in 3:
		var base=Vector3(-.587+i*.621,.94,-2.736)
		for j in range(2+i%3):
			soft(base+UP*(.046+j*.092),Vector3(.508,.09,.489),.061,BLUE if (i+j)%2 else CREAM,FIBRE,Basis(UP,i*.051-.066),.032)
	# Rolled towels with a fabric band sit next to the folded linen.
	for i in 3:
		var mid=Vector3(1.325+[.12,-.12,0.][i],1.047+(.199 if i==2 else 0.),-2.734)
		var dye=CREAM if i==2 else BLUE
		turn(mid,[Vector2(0,-.217),Vector2(.102,-.217),Vector2(.114,-.202),Vector2(.114,.202),Vector2(.102,.217),Vector2(0,.217)],dye,FIBRE,16,FACE)
		turn(mid,[Vector2(.115,-.059),Vector2(.115,.059)],HONEY,FIBRE,16,FACE)
		var spiral=PackedVector3Array()
		for j in 43:
			var a=TAU*j/16.
			spiral.append(mid+Vector3(cos(a),sin(a),0)*(.009+j*.0022)+Z*.217)
		sweep(spiral,.0045,dye.darkened(.32),FIBRE,5)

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
