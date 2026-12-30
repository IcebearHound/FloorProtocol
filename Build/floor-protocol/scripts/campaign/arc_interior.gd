extends "res://scripts/campaign/arc_fit.gd"
## A straight, unobstructed sightline from the automatic doors to the
## advisor. Paint library on the left; signing lounge on the right.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const SKY=preload("res://assets/dealership/first_light.webp")
const HOST=Vector3(0,.026,-4.54)
const DESK_Z=-3.61

func fit(hall: Node3D,power: Light3D,stairs: bool):
	var walls=fixed(hall,"Fixtures")
	reception(hall,power)
	cabinet(hall,walls)
	lounge(hall,walls)
	print_box(hall,"Lake",SKY,Vector3(6.58,2.5,-6.79),6.53,0.,power)
	if not Catalog.stock(1,hall.inventory).is_empty() and not Catalog.stock(2,hall.inventory).is_empty():
		plaque(hall,"Levels",Vector3(10.635,2.031,-2.532),1.18,26.,-PI*.5)
		plaque(hall,"Levels",Vector3(-10.041,2.234,7.529),1.051,49.)
	var ad_wall=-8.596 if stairs else -10.54
	print_box(hall,"Roadster",Catalog.photo("motorcycle"),Vector3(ad_wall,2.24,-3.13 if stairs else -3.68),3.02 if stairs else 4.53,PI/2,power)
	for s in [-1,1]:
		if stairs and s<0:
			print_box(hall,"AdEast",Catalog.photo("elva"),Vector3(ad_wall,2.357,1.741),5.613,PI/2,power)
			continue
		print_box(hall,"AdWest" if s>0 else "AdEast",Catalog.photo("jade" if s>0 else "elva"),Vector3(s*10.54,2.29,2.25),5.96,-s*PI/2,power)
		for z in [-5.9,5.87]:
			var foot=Vector3(s*9.68,.025,z)
			tree(foot,1.19)
			block(walls,foot+Vector3.UP*.55,Vector3(.69,1.1,.69))
		for z in [-4.8,-1.25,2.3,5.85]:
			for x in [1.6,9.35]:
				var lamp=Vector3(x*s,4.447,z)
				rod(lamp,lamp+Vector3.UP*.04,.138,GRAPHITE,PAINT,20)
				rod(lamp-Vector3.UP*.009,lamp,.09,FOG,OPAL,20)
		box(Vector3(1.6*s,4.47,.46),Vector3(.028,.036,11.91),CHAMPAGNE,METAL)
		box(Vector3(1.726*s,4.465,.46),Vector3(.041,.035,11.91),FOG,OPAL)
	# Wide wash over the two rear bays and a gentler light down the aisle.
	downlight(hall,"MotorLight",Vector3(-6.1,4.22,-2.9),4.2,7.,48.,Color("fff3dd"))
	downlight(hall,"TeaLight",Vector3(6.46,4.11,-3.9),3.2,7.,51.,Color("ffe4c1"))
	downlight(hall,"WalkLight",Vector3(0,4.17,2.1),2.4,7.8,55.,Color("fff8ed"))
	for side in [-1,1]:
		bounce(hall,Vector3(5.074*side,2.814,-4.923),1.68,6.52)
		bounce(hall,Vector3(6.817*side,3.354,3.12),.98,6.74)
	finish_group(hall,"GalleryFit",power,46.)

func reception(hall: Node3D,power: Light3D):
	# The fluting returns around a deep green, backlit brand panel.
	for i in range(-26,27):
		box(Vector3(.116*i,2.25,-6.927),Vector3(.061,4.45,.163),WALNUT,WOOD)
	soft(Vector3(0,2.305,-6.83),Vector3(4.62,.093,2.636),.21,CHAMPAGNE,METAL,FACE)
	soft(Vector3(0,2.305,-6.755),Vector3(4.584,.111,2.61),.205,EVERGREEN,PAINT,FACE)
	plaque(hall,"Arc",Vector3(0,2.427,-6.681),4.45)
	for s in [-1,1]:
		var tip=Vector3(s*2.12,2.33,DESK_Z+.13)
		rod(tip,tip+Vector3.UP*2.15,.012,GRAPHITE)
		turn(tip,[Vector2(.141,-.03),Vector2(.142,.216),Vector2(.117,.323),Vector2(.042,.372),Vector2(.024,.407)],CHAMPAGNE,METAL,32)
		turn(tip,[Vector2(0,-.061),Vector2(.112,-.061),Vector2(.141,-.03)],FOG,OPAL,32)
		var base=Vector3(s*2.834,.025,-4.614)
		tree(base,.91)
	# Rounded stone, the room number etched into a brass ribbon and a key
	# tray. Keep the terminal to one side so faces can meet across the desk.
	locate(Vector3(0,0,DESK_Z))
	soft(Vector3(0,.106,0),Vector3(4.01,.16,.75),.37,GRAPHITE)
	soft(Vector3(0,.16,0),Vector3(4.06,.039,.775),.386,FOG,OPAL)
	soft(Vector3(0,.583,0),Vector3(4.223,.832,.934),.461,FOG,STONE,Basis.IDENTITY,.023)
	soft(Vector3(0,.962,0),Vector3(4.25,.032,.957),.465,CHAMPAGNE,METAL)
	soft(Vector3(0,1.,0),Vector3(4.316,.061,1.019),.498,ASH,STONE)
	soft(Vector3(0,.584,.468),Vector3(2.39,.014,.482),.18,EVERGREEN,PAINT,FACE)
	plaque(hall,"DeskTitle",pose*Vector3(0,.592,.484),2.25,20.)
	clipboard(Vector3(.033,1.031,.169),.06)
	tray(Vector3(-.454,1.031,.121),.406,.256,EVERGREEN)
	for i in [-1,1]:
		var at=Vector3(-.454+.088*i,1.051,.116)
		var twist=Basis(Vector3.UP,.23*i)
		soft(at+Vector3.UP*.011,Vector3(.063,.022,.115),.03,CHAMPAGNE,METAL,twist)
		soft(at+Vector3.UP*.016,Vector3(.054,.025,.108),.026,GRAPHITE,GLAZE,twist)
		for j in [-1,1]: box(at+twist*Vector3(0,.03,j*.016),Vector3(.022,.002,.005),CHAMPAGNE,METAL,twist)
	soft(Vector3(.884,1.046,-.17),Vector3(.304,.03,.195),.026,GRAPHITE,METAL)
	rod(Vector3(.884,1.053,-.175),Vector3(.884,1.327,-.154),.035,STEEL)
	var angle=Basis(Vector3.RIGHT,.164)*FACE
	soft(Vector3(.884,1.342,-.161),Vector3(.578,.042,.38),.017,GRAPHITE,PAINT,angle)
	signature(Vector3(.884,1.344,-.125),.17,PAINT)
	box(Vector3(-.986,1.098,.205),Vector3(.747,.122,.033),EVERGREEN)
	box(Vector3(-.986,1.034,.211),Vector3(.76,.016,.133),CHAMPAGNE,METAL)
	plaque(hall,"Nameplate",pose*Vector3(-.986,1.098,.228),.74,9.)
	bouquet(Vector3(-1.669,1.031,-.041))
	files(Vector3(1.551,1.031,-.023),4,8)
	pose=Transform3D.IDENTITY
	var desk=fixed(hall,"WelcomeDesk",Catalog.DESK)
	block(desk,Vector3(0,.53,DESK_Z),Vector3(4.214,1.037,.981))
	block(desk,HOST+Vector3.UP*.85,Vector3(.601,1.72,.508))
	for s in [-1,1]: block(desk,Vector3(s*2.834,.477,-4.614),Vector3(.529,.95,.53))
	var area=target(hall,Catalog.DESK,"弧光 4S 店",Vector3(0,1.13,DESK_Z-.323),Vector3(4.37,1.69,1.717))
	# Street navigation ends on the public apron, not behind the counter.
	area.set_meta("approach",Vector3(0,0,9.32))
	power.rotation.x=-1.08

func cabinet(hall: Node3D,walls: StaticBody3D):
	# A paint-and-trim reference wall. Each swatch has a curved shoulder;
	# the samples are physical objects, not additional buttons.
	box(Vector3(-6.635,2.31,-6.927),Vector3(6.22,4.36,.138),LACQUER)
	plaque(hall,"Colour",Vector3(-6.63,3.552,-6.831),2.38,23.)
	for x in range(-4,5):
		var tint=Color(["ebece6","baa885","e97825","932e32","23847b","325979","5c6567","464144","181b21"][x+4])
		var at=Vector3(-6.62+.554*x,2.475,-6.825)
		soft(at,Vector3(.414,.077,.835),.189,GRAPHITE,PAINT,FACE)
		soft(at+Vector3(0,0,.07),Vector3(.388,.15,.801),.182,tint,GLAZE,FACE,.07)
		box(at+Vector3(0,-.584,.018),Vector3(.39,.233,.027),tint.darkened(.35),CLOTH)
	for x in range(-3,4):
		var at=Vector3(-6.62+.774*x,.52,-6.587)
		box(at,Vector3(.762,.986,.63),WALNUT,WOOD)
		box(at+Vector3(0,.409,.326),Vector3(.356,.026,.022),CHAMPAGNE,METAL)
	soft(Vector3(-6.62,1.046,-6.59),Vector3(5.51,.073,.74),.06,FOG,STONE)
	block(walls,Vector3(-6.62,.586,-6.59),Vector3(5.51,1.165,.749))
	box(Vector3(-6.62,3.977,-6.77),Vector3(5.58,.044,.132),FOG,OPAL)
	pot(Vector3(-4.345,1.083,-6.605),ASH)
	files(Vector3(-8.68,1.082,-6.54),6,19)
	book(Vector3(-5.832,1.084,-6.57),EVERGREEN,.13,1.45)

func lounge(hall: Node3D,walls: StaticBody3D):
	var centre=Vector3(6.54,.026,-4.39)
	locate(centre)
	soft(Vector3(0,.006,0),Vector3(4.93,.012,3.83),.54,Color("ac9481"),CLOTH)
	soft(Vector3(0,.014,0),Vector3(4.75,.006,3.65),.472,Color("d3c9b6"),CLOTH)
	soft(Vector3(0,.095,-1.34),Vector3(3.38,.16,.946),.262,GRAPHITE)
	soft(Vector3(0,.215,-1.34),Vector3(3.499,.216,1.),.299,LACQUER,CLOTH,Basis.IDENTITY,.052)
	soft(Vector3(0,.584,-1.745),Vector3(3.469,.748,.327),.158,EVERGREEN,CLOTH,Basis(Vector3.RIGHT,-.105),.086)
	for i in [-1,0,1]:
		soft(Vector3(i*1.004,.374,-1.25),Vector3(.997,.203,.831),.108,LACQUER,CLOTH,Basis.IDENTITY,.058)
	block(walls,centre+Vector3(0,.43,-1.34),Vector3(3.493,.858,1.076))
	for s in [-1,1]:
		soft(Vector3(1.607*s,.448,-1.313),Vector3(.273,.456,.88),.124,EVERGREEN,CLOTH,Basis.IDENTITY,.07)
		cushion(Vector3(1.164*s,.662,-1.367),MINK if s>0 else IVORY,-.258*s)
		var foot=Vector3(1.428*s,0,.932)
		var seat=Basis(Vector3.UP,-2.48*s)
		turn(foot,[Vector2(.319,.016),Vector2(.288,.057),Vector2(.097,.063),Vector2(.084,.279)],CHAMPAGNE,METAL)
		soft(foot+Vector3.UP*.36,Vector3(.898,.239,.823),.382,CLAY,CLOTH,seat,.084)
		soft(foot+seat*Vector3(0,.634,-.315),Vector3(.866,.602,.257),.117,CLAY,CLOTH,seat,.081)
		block(walls,centre+foot+Vector3.UP*.393,Vector3(.873,.786,.757),-2.48*s)
	soft(Vector3(0,.198,-.007),Vector3(1.098,.356,.532),.259,WALNUT,WOOD)
	soft(Vector3(0,.4,0),Vector3(1.966,.094,.916),.416,FOG,STONE,Basis.IDENTITY,.022)
	block(walls,centre+Vector3.UP*.22,Vector3(1.923,.445,.86))
	book(Vector3(-.41,.448,.064),EVERGREEN,.124,1.5)
	tray(Vector3(.317,.447,0),.715,.382,MINK)
	mug(Vector3(.145,.465,.051),ASH,.39)
	mug(Vector3(.448,.465,-.075),STEEL,-2.7)
	flask(Vector3(.537,.465,.096),EVERGREEN,1.23)
	halo(Vector3(0,3.3,0),Vector2(1.142,.743),1.178)
	pose=Transform3D.IDENTITY
	plaque(hall,"TeaBar",Vector3(6.56,4.019,-6.901),2.78,20.)
