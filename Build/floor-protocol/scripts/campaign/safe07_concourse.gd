extends "res://scripts/campaign/safe07_joinery.gd"
## Ground floor: west receiving lock, registered baggage, triage, night
## kitchen and the service lift. The passage behind both booths is public.
const LIFT=Vector3(4.42,0,7.72)
const LOBBY=Vector3(LIFT.x,0,5.5)
const SPAWN=Vector3(-7.83,0,10.12)
const Shell=preload("res://scripts/campaign/safe07_structure.gd")

# Old saves may be in the middle of now sealed workrooms. A physical
# capsule check alone cannot distinguish these from public lanes.
static func safe_return(at: Vector3) -> Vector3:
	if not at.is_finite() or not Shell.on_slab(at): return SPAWN
	var x=absf(at.x)
	if x>=3.55 and x<=10.89 and at.z>=.33 and at.z<=3.364:
		return Vector3(at.x,0,-.95 if at.z<1.8 else 5.25)
	if at.x> -3.55 and at.x<4. and at.z<=-4.934: return Vector3(0,0,-3.15)
	if at.x< -15.38 and at.z>=3.4: return Vector3(-12.235,0,5.25)
	if at.z>=7.32 and at.x>=-1.57 and at.x<1.59: return Vector3(0,0,5.5)
	if at.z>=7.72 and at.x>=1.59 and at.x<=7.27:
		var car=at-LIFT
		if absf(car.x)>1.63 or car.z>3.27: return LOBBY
	return at

static func install(map: Node3D):
	var plant=Node3D.new(); plant.name="TransferHall"; map.add_child(plant)
	# The sun room, window heads and lightboxes share a single diffuser.
	# Keep white areas below clipping so the ink survives distance mipmaps.
	var diffuser=new().surface(STRIP)
	diffuser.emission_energy_multiplier=.31
	var materials={STRIP:diffuser}
	for key in ["Registry","Triage","Kitchen","Vestibule","Watch"]:
		var b=new()
		b.begin(plant,key,materials)
		match key:
			"Registry": b.service(-1)
			"Triage": b.service(1)
			"Kitchen": b.kitchen()
			"Vestibule": b.receiving()
			"Watch": b.control()
		b.finish()
	preload("res://scripts/campaign/safe07_living.gd").install(plant,materials)
	preload("res://scripts/campaign/safe07_public.gd").install(plant,materials)
	# Retain the edited bodies and the original delivery and care planes.
	for node in map.get_children():
		if node.get_meta("asset_key","")=="haunted/workbench":
			node.get_node("workbench").hide()

func service(side: int):
	var doctor=side>0
	var x=7.*side
	var accent=Color("2b5491") if doctor else Color("744733")
	# A full return on the ward side. The change-of-shift board remains
	# visible through the centre pane from the night corridor.
	screen(Vector3(7.22*side,0,.33),PI,7.34,false,false)
	screen(Vector3(3.55*side,0,1.847),-side*PI*.5,3.034,false,doctor)
	screen(Vector3(10.89*side,0,2.452),side*PI*.5,1.824,false,doctor)
	staff_door(Vector3(10.89*side,0,.935),side*PI*.5,1.21,"仅限医护" if doctor else "凭证进入")
	screen(Vector3(9.495*side,0,3.364),0.,2.79,false,doctor)
	screen(Vector3(4.725*side,0,3.364),0.,2.35)
	locate(Vector3(x,0,3.364))
	# Across the middle: solid sill, elbow-height opening and steel head.
	# Nothing crosses the doctor's arm, stamp, chart or terminal.
	box(Vector3(0,.463,-.19),Vector3(2.144,.906,.742),OXIDE,GLAZED)
	box(Vector3(0,.069,.199),Vector3(2.142,.135,.108),RUBBER)
	for sign_x in [-1,1]:
		box(Vector3(1.044*sign_x,.493,.01),Vector3(.107,.922,.558),MOSS,GLAZED)
		box(Vector3(1.071*sign_x,1.59,0),Vector3(.073,3.18,.173),OXIDE,BRUSH)
		box(Vector3(1.068*sign_x,1.595,.093),Vector3(.023,3.19,.019),GOLD,METAL)
		box(Vector3(1.034*sign_x,.952,.021),Vector3(.117,.056,.466),ALLOY,BRUSH)
	box(Vector3(0,2.911,0),Vector3(2.2,.578,.157),MILK,GLAZED)
	box(Vector3(0,2.282,0),Vector3(2.202,.044,.211),OXIDE,GLAZED)
	box(Vector3(0,2.858,.082),Vector3(1.65,.178,.018),OXIDE,GLAZED)
	for j in 18: box(Vector3((j-8.5)*.087,2.855,.102),Vector3(.014,.176,.026),ALLOY,BRUSH)
	solid(Vector3(0,.458,-.322),Vector3(2.2,.916,1.092),"counter")
	solid(Vector3(0,2.53,0),Vector3(2.2,1.34,.12),"")
	# Return ledges belong to the applicants, not the workplace.
	for s in [-1,1]:
		var ledge=Vector3(s*2.19,.959,.215)
		box(ledge,Vector3(2.125,.062,.316),MILK,GLAZED)
		box(ledge+Vector3(0,-.013,.162),Vector3(2.129,.038,.019),accent,GLAZED)
		for dx in [-.796,.796]:
			rod(ledge+Vector3(dx,-.026,.104),ledge+Vector3(dx,-.34,-.146),.021,ALLOY,BRUSH)
		solid(ledge,Vector3(2.125,.07,.316),"counter")
	var side_title="处 置 室" if doctor else "行 李 寄 存"
	box(Vector3(-side*2.239,2.398,.045),Vector3(1.488,.196,.064),OXIDE,GLAZED)
	enamel(Vector3(-side*2.239,2.398,.082),1.472,.187,side_title)
	# Inside, flanking back counters leave the live staff pose a 2 m aisle.
	locate(Vector3(x,0,.421))
	box_light(Vector3(-side*1.72,2.79,1.11),1.61)
	task_light(room,Vector3(x-side*1.72,2.703,1.58),3.3,.89,not doctor)
	counter(Vector3(-side*2.04,0,.334),2.53,.87,.643,SAGE)
	if doctor:
		clinic()
	else:
		registry()

func registry():
	for tier in 3:
		var height=.894+.404*tier
		box(Vector3(2.057,height-.012,.271),Vector3(2.506,.029,.505),MILK,GLAZED)
		for i in 4:
			var p=Vector3(1.159+.587*i,height,.253)
			if i==1 and tier==1:
				files(p-Vector3(.232,0,0),6,1)
			elif i!=3 or tier!=2:
				crate(p,[CLAY,KRAFT,COBALT,NAVY][(i+tier)%4])
			box(p+Vector3(0,.027,.295),Vector3(.131,.073,.018),OXIDE,GLAZED)
			token(p+Vector3(0,.027,.307),.123,.067,(2-tier)*4+i)
	for x in [.82,3.28]: box(Vector3(x,1.565,.288),Vector3(.045,1.425,.563),OXIDE,GLAZED)
	box(Vector3(2.054,2.265,.271),Vector3(2.506,.052,.576),MILK,GLAZED)
	# Tags hanging from brass hooks under the actual transfer code.
	locate(Vector3(-8.786,1.55,.498))
	box(Vector3.ZERO,Vector3(1.378,1.465,.127),Color("654735"),WOOD)
	for i in 12:
		var v=Vector3((i%4-1.5)*.305,.282-floorf(i/4.)*.373,.084)
		rod(v,v+Vector3.BACK*.086,.013,GOLD,METAL)
		if i!=6: box(v+Vector3(0,-.139,.057),Vector3(.146,.246,.018),MILK if i%3 else GOLD)
		else: box(v+Vector3(0,-.139,.057),Vector3(.146,.246,.018),CLAY)
		token(v+Vector3(0,-.139,.071),.138,.084,i)
	enamel(Vector3(0,.515,.069),1.278,.163,"B交接存根")
	locate(Vector3(-10.798,0,2.423),PI*.5)
	counter(Vector3(0,0,.316),1.647,.88,.602)
	files(Vector3(-.741,.882,.242),8,3)
	book(Vector3(.24,.882,.348),CLAY,.08,1.4)
	mug(Vector3(.624,.882,.2),MILK)
	box_light(Vector3(-.1,2.81,.885),1.38)
	task_light(room,Vector3(-9.735,2.716,2.182),3.5,.74)

func sink(p: Vector3):
	# The taps, riser and drain are mounted in one continuous splashback.
	box(p+Vector3(0,.118,-.271),Vector3(1.05,.302,.056),MILK,GLAZED)
	turn(p,[Vector2(.176,0),Vector2(.214,.067),Vector2(.214,.082),Vector2(.19,.082),Vector2(.157,.031),Vector2(.083,.014),Vector2(0,.011)],ALLOY,BRUSH,32,Basis.IDENTITY.scaled(Vector3(1.935,1.,1.)))
	rod(p+Vector3.UP*.012,p+Vector3.UP*.016,.041,OXIDE,GLAZED)
	sweep(PackedVector3Array([p+Vector3(.26,.042,-.231),p+Vector3(.26,.318,-.231),p+Vector3(.241,.354,-.215),p+Vector3(.19,.364,-.17),p+Vector3(.093,.36,-.056),p+Vector3(.08,.331,-.046),p+Vector3(.08,.298,-.046)]),.019,ALLOY,BRUSH)
	for dx in [-.34,.34]:
		rod(p+Vector3(dx,.05,-.231),p+Vector3(dx,.19,-.231),.025,ALLOY,BRUSH)
		box(p+Vector3(dx,.19,-.212),Vector3(.097,.025,.04),CLAY if dx>0 else COBALT)

func clinic():
	sink(Vector3(-2.366,.874,.342))
	for i in 4: flask(Vector3(-1.62+i*.149,.874,.252),OXIDE if i%2 else CLAY,1.21,i==2)
	# A padded examination couch, stainless frame and screened head end.
	locate(Vector3(9.39,0,1.819),PI*.5)
	soft(Vector3(0,.546,0),Vector3(2.06,.08,.867),.104,ALLOY,BRUSH)
	soft(Vector3(0,.649,0),Vector3(2.012,.139,.856),.079,Color("c5d1e5"),CLOTH,Basis.IDENTITY,.039)
	soft(Vector3(.724,.744,0),Vector3(.527,.11,.678),.097,MILK,CLOTH,Basis(Vector3.BACK,.134),.038)
	for dx in [-.838,.838]:
		for dz in [-.326,.326]:
			rod(Vector3(dx,.047,dz),Vector3(dx,.532,dz),.031,ALLOY,BRUSH)
			rod(Vector3(dx,.006,dz),Vector3(dx,.089,dz),.042,OXIDE)
	for dz in [-.326,.326]: rod(Vector3(-.838,.246,dz),Vector3(.838,.246,dz),.021,ALLOY,BRUSH)
	locate(Vector3(8.731,0,1.01))
	rod(Vector3(0,2.638,-.48),Vector3(0,2.638,2.23),.022,ALLOY,BRUSH)
	for z in [-.398,2.123]: rod(Vector3(0,2.638,z),Vector3(0,3.184,z),.016,ALLOY,BRUSH)
	for i in 13:
		var z=.86+i*.094
		var rot=Basis(Vector3.UP,.71 if i%2 else -.71)
		box(Vector3(0,1.433,z),Vector3(.011,2.156,.133),Color("aec2e1"),CLOTH,rot)
		box(Vector3(0,1.97,z),Vector3(.018,.056,.134),OXIDE,CLOTH,rot)
		rod(Vector3(0,2.503,z),Vector3(0,2.64,z),.007,ALLOY,BRUSH)
	locate(Vector3(8.12,1.80,.491))
	box(Vector3.ZERO,Vector3(.98,1.401,.161),MILK,GLAZED)
	for axis in [Vector3(.35,.107,.021),Vector3(.107,.35,.023)]: box(Vector3(0,.224,.089),axis,CLARET)
	for i in 3: box(Vector3(0,-.29-i*.046,.09),Vector3(.534,.016,.015),MOSS)
	box_light(Vector3(1.62,1.032,1.137),1.46)
	task_light(room,Vector3(9.71,2.742,1.55),3.1,.89,false)

func kitchen():
	# Behind the continuous hot pass: wash, preparation and a hood over
	# the pans. A second table on the visitor side leaves the centre free.
	screen(Vector3(-2.261,0,-4.934),0.,2.433)
	screen(Vector3(1.855,0,-4.934),0.,1.614)
	staff_door(Vector3(3.29,0,-4.934),0.,1.256,"后   厨")
	locate(Vector3(0,0,-4.934))
	for side in [-1,1]: box(Vector3(1.015*side,.489,.014),Vector3(.081,.969,1.1),ALLOY,BRUSH)
	box(Vector3(0,.469,0),Vector3(2.03,.924,1.063),OXIDE,BRUSH)
	box(Vector3(0,2.768,0),Vector3(2.148,.863,.205),ALLOY,BRUSH)
	box(Vector3(0,2.356,-.217),Vector3(2.373,.167,.884),OXIDE,GLAZED)
	box(Vector3(0,2.26,-.207),Vector3(1.82,.032,.331),MILK,STRIP)
	for j in 19: box(Vector3((j-9)*.105,2.764,.116),Vector3(.047,.374,.038),OXIDE,BRUSH)
	solid(Vector3(0,.455,0),Vector3(2.14,.91,1.026),"counter")
	solid(Vector3(0,2.763,0),Vector3(2.15,.87,.21),"")
	# The paper decision and its close-up are made in the central opening.
	for side in [-1,1]:
		var x=1.853 if side>0 else -2.252
		var length=1.57 if side>0 else 2.399
		counter(Vector3(x,0,-.481),length,.936,.69)
		for z in [-.77,-.216]:
			box(Vector3(x,.942,z),Vector3(length-.06,.058,.023),ALLOY,BRUSH)
	locate(Vector3(2.217,0,-7.823))
	counter(Vector3(0,0,.353),3.213,.87,.704,SAGE)
	sink(Vector3(.82,.87,.338))
	for j in 3:
		for i in 4: soft(Vector3(-1.268+j*.459,.882+i*.036,.352),Vector3(.394,.039,.463),.048,[KRAFT,MOSS,MILK][j],GLAZED)
	locate(Vector3(-2.02,0,-7.823))
	counter(Vector3(0,0,.353),2.794,.872,.704)
	for x in [-.834,0.,.834]:
		var base=Vector3(x,.87,.399)
		turn(base,[Vector2(.16,0),Vector2(.185,.266),Vector2(.196,.271),Vector2(.196,.292),Vector2(0,.318)],ALLOY,BRUSH,24)
		soft(base+Vector3.UP*.342,Vector3(.123,.043,.042),.018,OXIDE)
	# Fixed table by the west wall. Do not obstruct the bed/canteen doorway.
	locate(Vector3(-2.212,0,-3.154))
	soft(Vector3(0,.767,0),Vector3(2.221,.072,.778),.072,Color("bd915e"),WOOD)
	for side in [-1,1]:
		var z=side*.637
		soft(Vector3(0,.432,z),Vector3(2.106,.07,.328),.045,MOSS,GLAZED)
		for end in [-.872,.872]:
			rod(Vector3(end,.024,z),Vector3(end,.424,z),.038,ALLOY,BRUSH)
			rod(Vector3(end,.022,.204*side),Vector3(end,.737,.204*side),.038,ALLOY,BRUSH)
			rod(Vector3(end,.054,z),Vector3(end,.054,.204*side),.026,ALLOY,BRUSH)
	solid(Vector3(0,.403,0),Vector3(2.218,.806,1.617),"seat")
	tray(Vector3(-.592,.812,.012),.484,.337,COBALT)
	mug(Vector3(-.199,.808,-.076),MILK)
	box_light(Vector3(0,2.823,0),1.36)
	task_light(room,Vector3(-2.5,2.73,-3.151),3.4,.72)

func receiving():
	# Arrival is now in a recessed queue hall, with a clear cross aisle for
	# the entire party (including the eight-player spawn footprint).
	seats(Vector3(-10.483,0,9.488),PI*.5,6)
	seats(Vector3(-2.301,0,9.291),-PI*.5,6)
	locate(Vector3(-7.,0,11.794),PI)
	for side in [-1,1]:
		var x=side*.63
		box(Vector3(x,1.32,0),Vector3(1.254,2.64,.163),OXIDE,SHEET)
		for y in [.59,1.725]:
			box(Vector3(x,y,.084),Vector3(1.026,.861,.026),ALLOY,BRUSH)
			box(Vector3(x,y,.103),Vector3(.98,.813,.025),MOSS if y<1. else RUBBER,GLAZED)
		for j in 10: box(Vector3(x,1.43+j*.067,.133),Vector3(.957,.022,.022),SAGE,BRUSH)
		box(Vector3(x,.239,.135),Vector3(.961,.262,.033),ALLOY,BRUSH)
		box(Vector3(x,1.129,.144),Vector3(1.12,.123,.064),CLARET,GLAZED)
		rod(Vector3(side*1.316,.01,.02),Vector3(side*1.316,2.633,.02),.074,ALLOY,BRUSH)
	solid(Vector3(0,1.323,0),Vector3(2.73,2.646,.226))
	plaque(Vector3(0,2.8,.037),2.719,"07接驳站/单向入区",.332)
	for x in [-6.91,-3.43]:
		locate(Vector3(x,0,9.276))
		box_light(Vector3(0,2.87,.018),2.61)
		task_light(room,Vector3(x,2.789,9.232),4.,1.03)
	# Sitting opposite one another instead of a row of wall-mounted cupboards.
	seats(Vector3(9.253,0,7.364),PI,4)
	locate(Vector3(-7,0,6.58))
	for dx in [-2.38,2.38]:
		rod(Vector3(dx,2.75,0),Vector3(dx,3.179,0),.021,ALLOY,BRUSH)
	box(Vector3(0,2.697,0),Vector3(5.41,.417,.15),OXIDE,GLAZED)
	box(Vector3(0,2.514,0),Vector3(5.402,.026,.169),GOLD,BRUSH)
	enamel(Vector3(-1.346,2.712,.08),2.665,.347,"↑01行李登记")
	enamel(Vector3(1.346,2.712,.08),2.665,.347,"02医务处置→")
	enamel(Vector3(0,2.712,-.08),3.065,.347,"接驳候车/单向入区",PI)
	for side in [-1,1]:
		for y in [2.682,2.742]:
			box(Vector3(side*2.105,y,-.079),Vector3(.96,.018,.011),GOLD,BRUSH)
	for side in [-1,1]:
		box(Vector3(1.32*side,.004,2.427),Vector3(.06,.007,4.662),MOSS)
	locate(Vector3(-13.405,0,1.487),PI*.5)
	box(Vector3(0,1.74,0),Vector3(2.429,1.381,.082),OXIDE,GLAZED)
	for i in 3:
		var x=(i-1)*.774
		box(Vector3(x,1.749,.055),Vector3(.733,1.214,.026),MILK)
		# Left luggage, night access and the breakfast counterfoil.
		var crop=Press.tile([0,560,1122,1681],[0,935],i)
		Press.face(room,pose*Vector3(x,1.749,.072),Vector2(.726,1.206),"notices",crop,pose.basis,.3)

func control():
	# The receiver cabinet is recessed into a staffed line room. An open
	# side window lets you trace the cable all the way to the switchboard.
	screen(Vector3(-1.57,0,8.473),-PI*.5,2.387)
	staff_door(Vector3(-1.57,0,10.257),-PI*.5,1.182,"机 线 室")
	screen(Vector3(-1.57,0,11.363),-PI*.5,1.03,true)
	locate(Vector3(0,0,7.514),PI)
	solid(Vector3(0,1.6,.03),Vector3(3.173,3.2,.396))
	box(Vector3(0,1.6,.023),Vector3(3.141,3.2,.382),OXIDE,GLAZED)
	box(Vector3(0,.34,.311),Vector3(2.441,.677,.587),MOSS,SHEET)
	box(Vector3(0,.662,.343),Vector3(2.501,.066,.654),ALLOY,BRUSH)
	for s in [-1,1]:
		box(Vector3(1.287*s,1.6,.258),Vector3(.21,3.2,.184),SAGE,GLAZED)
		box(Vector3(1.287*s,1.6,.358),Vector3(.038,3.2,.029),ALLOY,BRUSH)
	for i in 14: box(Vector3(-.978+i*.15,.315,.613),Vector3(.064,.38,.027),OXIDE)
	plaque(Vector3(0,2.53,.312),2.232,"07值守直线",.327)
	box_light(Vector3(0,2.886,.548),2.175)
	locate(Vector3(.95,0,9.966),-PI*.5)
	counter(Vector3(0,0,.06),3.66,.867,.702)
	for i in 4:
		var x=i*.867-1.313
		box(Vector3(x,1.62,0),Vector3(.845,1.487,.324),OXIDE,BRUSH)
		for j in 6:
			for k in 4:
				var at=Vector3(x+(k-1.5)*.187,1.119+j*.176,.183)
				box(at,Vector3(.136,.046,.039),GOLD if (j+k*i)%5 else CLAY,GLAZED)
		tube([Vector3(x,.91,-.206),Vector3(x,2.736,-.206),Vector3(x,3.174,-.38)],.047,RUBBER,PAINT)
	box_light(Vector3(0,2.81,1.34),1.59)
	task_light(room,Vector3(-.483,2.711,9.7),3.4,.76,false)
	# Two full-height piers at the actual 2.76 m wide lift throat.
	for side in [-1,1]:
		locate(LIFT,PI)
		var pier=Vector3(side*2.11,1.6,-.323)
		box(pier,Vector3(1.45,3.2,.512),OXIDE,GLAZED)
		solid(pier,Vector3(1.45,3.2,.512))
		box(Vector3(side*2.829,1.6,-2.293),Vector3(.155,3.2,3.735),SAGE,GLAZED)
		solid(Vector3(side*2.829,1.6,-2.293),Vector3(.155,3.2,3.735))
	box(Vector3(0,2.978,-.322),Vector3(5.657,.464,.493),MOSS,GLAZED)
	locate(Vector3(4.42,0,6.137))
	box_light(Vector3(0,2.896,0),2.827)
	task_light(room,Vector3(4.42,2.73,6.137),4.1,1.15,false)
	locate(Vector3(8.98,0,5.331))
	box_light(Vector3(0,2.909,0),1.927)
	task_light(room,Vector3(8.98,2.788,5.331),3.7,.93,false)
