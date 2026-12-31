extends "res://scripts/campaign/casting_surface.gd"
## Reusable fittings in local space. The air cart sits outside the east
## railing, never in the pedestrian exit or the shutter driver's reach.
const RED=Color("c43828")
const BLUE=Color("355782")
const WASH=Color("efe5ce")
const BLACK=Color("2d2c2c")
const PUSH_RAIL=Vector3(0,.94,.458)
const RAIL_RADIUS=.026
const CAP_HEIGHT=.278
const CAP_RADIUS=.036

static func load_base(row: int) -> Vector3:
	return Vector3(0,.476,-.265+.433*row)

static func bottle(i: int,j: int) -> Vector3:
	return Vector3((i-1.5)*.122,.035,(j-1)*.115)

static func near_cap(i: int) -> Vector3:
	return load_base(1)+bottle(i,2)+Vector3.UP*CAP_HEIGHT

func air_cart():
	# Racked casings, support angles and timber feet.
	for side in [-1,1]:
		var x=.381*side
		for z in [-.962,.963]:
			box(Vector3(x,.679,z),Vector3(.042,1.357,.046),BLUE)
			box(Vector3(x,.043,z),Vector3(.127,.086,.139),BLACK)
		for y in [.11,.863,1.341]:
			box(Vector3(x,y,0),Vector3(.054,.052,1.971),BLUE)
		for z in [-.962,.963]:
			rod(Vector3(-.394,.884,z),Vector3(.394,.884,z),.025,SHADE,ZINC)
	for i in 7:
		var hub=Vector3(0,.433,-.691+.229*i)
		turn(hub,[Vector2(.185,-.101),Vector2(.255,-.11),Vector2(.319,-.089),
			Vector2(.337,-.061),Vector2(.337,.068),Vector2(.306,.092),
			Vector2(.235,.106),Vector2(.187,.096),Vector2(.185,-.101)],Color.WHITE,RUBBER,24,FACE)
		for dz in [-.04,.036]:
			turn(hub,[Vector2(.338,dz),Vector2(.338,dz+.013)],BLACK,PAINT,22,FACE)
		if i%3==2: box(hub+Vector3(.327,0,0),Vector3(.029,.193,.109),WASH)
	# Pressure vessel, motor, regulator and dial.
	rod(Vector3(.064,1.098,-.689),Vector3(.064,1.098,.677),.211,RED,PAINT,24)
	for z in [-.635,.628]:
		turn(Vector3(.064,1.098,z),[Vector2(0,-.159),Vector2(.159,-.086),Vector2(.212,-.024),Vector2(.212,.024),Vector2(.161,.086),Vector2(0,.159)],RED,PAINT,20,FACE)
		box(Vector3(.064,.904,z),Vector3(.361,.079,.08),BLACK)
	for i in 6:
		box(Vector3(.06,1.373,-.502+i*.046),Vector3(.234,.187,.026),SHADE,ZINC)
	box(Vector3(.06,1.318,.25),Vector3(.216,.134,.258),BLACK)
	rod(Vector3(.081,1.33,.317),Vector3(.081,1.556,.317),.021,LIGHT,COPPER)
	rod(Vector3(.068,1.536,.323),Vector3(.068,1.536,.373),.092,BLACK,PAINT,16)
	rod(Vector3(.068,1.536,.373),Vector3(.068,1.536,.381),.074,WASH,PAINT,16)
	rod(Vector3(.068,1.536,.385),Vector3(.022,1.57,.385),.006,RED,PAINT)
	for y in [.766,1.032]:
		rod(Vector3(-.293,y,.992),Vector3(-.293,y,1.16),.023,BLACK)
	var wire=PackedVector3Array()
	for i in 129:
		var t=TAU*i/16.
		wire.append(Vector3(-.241+.22*cos(t),.841+.287*sin(t),1.057+.097*i/128.))
	sweep(wire,.015,BELT,PAINT,6)
	tube([wire[-1],Vector3(.026,.526,1.12),Vector3(.219,.484,1.096),Vector3(.297,.633,1.025)],.017,BELT,PAINT)
	casting(Vector3(0,1.45,.985),Vector3(.84,.346,.059),.022,PAINT,BLUE)

func protect():
	for z in [-2.296,2.296]:
		for x in [-.749,.749]:
			var foot=Vector3(x,0,z)
			rod(foot,foot+Vector3.UP*.066,.127,BLACK,PAINT,12)
			rod(foot+Vector3.UP*.047,foot+Vector3.UP*.812,.071,RED,PAINT,14)
			for level in [.139,.56,.69]:
				rod(foot+Vector3.UP*level,foot+Vector3.UP*(level+.076),.072,WASH,PAINT,14)
			rod(foot+Vector3.UP*.811,foot+Vector3.UP*.835,.078,BLACK,PAINT,12)
	# Wash tub with a long-handled squeegee, sand tub and cloth.
	var base=Vector3(.067,0,.569)
	turn(base,[Vector2(.147,0),Vector2(.196,.379),Vector2(.207,.379),Vector2(.207,.408),Vector2(.174,.407),Vector2(.156,.143),Vector2(0,.141)],BLUE,PAINT,16)
	rod(base+Vector3.UP*.16,base+Vector3.UP*.334,.178,Color("536678"),GLAZE,16)
	var head=base+Vector3(.156,1.007,.064)
	rod(base+Vector3.UP*.203,head,.019,LIGHT,ZINC)
	box(head,Vector3(.341,.074,.08),RED)
	box(head+Vector3.UP*.044,Vector3(.378,.023,.071),BLACK)
	soft(Vector3(0,.277,-.681),Vector3(.579,.55,.451),.047,RED)
	soft(Vector3(0,.581,-.681),Vector3(.602,.066,.47),.041,INK)
	box(Vector3(-.17,.616,-.65),Vector3(.225,.042,.387),Color("cc9e60"),CLOTH)
	box(Vector3(-.291,.503,-.65),Vector3(.036,.228,.393),Color("c69256"),CLOTH)
	for j in 2:
		var at=Vector3(.152,.614,-.566-.206*j)
		rod(at,at+Vector3.UP*.462,.075,RED,PAINT,14)
		rod(at+Vector3.UP*.123,at+Vector3.UP*.304,.076,WASH,PAINT,14)
		rod(at+Vector3.UP*.46,at+Vector3.UP*.518,.034,BLACK)
		box(at+Vector3(.03,.531,0),Vector3(.172,.031,.039),INK)
		tube([at+Vector3.UP*.486,at+Vector3(-.104,.518,0),at+Vector3(-.113,.362,0)],.013,INK)

func crate(at: Vector3,full: bool):
	var colour=BLUE if full else RED
	box(at+Vector3.UP*.019,Vector3(.568,.038,.404),colour)
	for x in [-.267,.267]:
		for z in [-.189,.189]:
			box(at+Vector3(x,.151,z),Vector3(.034,.28,.029),colour)
		for y in [.086,.184,.267]:
			box(at+Vector3(x,y,0),Vector3(.031,.047,.394),colour)
	for z in [-.191,.191]:
		for y in [.077,.155,.239]:
			box(at+Vector3(0,y,z),Vector3(.558,.061,.023),colour)
		for x in [-.151,.15]:
			box(at+Vector3(x,.151,z),Vector3(.017,.28,.023),colour)
	if not full: return
	for i in 4:
		for j in 3:
			if i==3 and j==1: continue
			var base=at+bottle(i,j)
			turn(base,[Vector2(.047,0),Vector2(.052,.184),Vector2(.032,.212),Vector2(.032,.269)],WASH,GLAZE,10)
			rod(base+Vector3.UP*.258,base+Vector3.UP*CAP_HEIGHT,CAP_RADIUS,RED,PAINT,10)
			rod(base+Vector3.UP*.091,base+Vector3.UP*.149,.053,BLUE,PAINT,10)

func road_atlas():
	# Three folded panels; cover on the back, a ring road, sidings and
	# the river on the side the motorist is studying.
	for i in 3:
		var at=Vector3((i-1)*.132,0,0)
		var turn_page=Basis(Vector3.UP,.195 if i==1 else -.195)
		box(at,Vector3(.135,.269,.004),WASH,PAINT,turn_page)
		for j in 3:
			box(at+turn_page*Vector3(0,.084-j*.079,-.003),Vector3(.133,.006,.001),RED if j==2 else Color("c9a968"),PAINT,turn_page)
			box(at+turn_page*Vector3(-.044+j*.044,0,-.004),Vector3(.006,.224,.001),Color("bab6a4"),PAINT,turn_page*Basis(Vector3.BACK,.13))
		if i==2:
			box(at+turn_page*Vector3(0,.038,.003),Vector3(.13,.184,.001),RED,PAINT,turn_page)
			box(at+turn_page*Vector3(0,-.075,.003),Vector3(.13,.021,.001),BLUE,PAINT,turn_page)
		else:
			for j in 12:
				box(at+turn_page*Vector3(-.008,.09-.017*j,.003),Vector3(.108 if j%4 else .066,.006,.001),BLUE if j%4 else RED,PAINT,turn_page)
	tube([Vector3(-.186,.116,-.021),Vector3(-.12,.026,-.017),Vector3(.013,.034,-.012),Vector3(.145,-.121,-.02)],.006,BLUE,PAINT)

func trolley():
	soft(Vector3(0,.152,0),Vector3(.704,.069,1.023),.069,BLUE)
	for s in [-1,1]:
		for z in [-.328,.327]:
			var foot=Vector3(s*.254,.064,z)
			rod(foot-Vector3.RIGHT*.031,foot+Vector3.RIGHT*.027,.064,BLACK,PAINT,12)
			rod(foot,foot+Vector3.UP*.082,.023,SHADE,ZINC)
	tube([Vector3(-.264,.159,.457),Vector3(-.264,.938,.457),Vector3(.264,.938,.457),Vector3(.264,.159,.457)],.023,SHADE,ZINC)
	rod(PUSH_RAIL-Vector3.RIGHT*.246,PUSH_RAIL+Vector3.RIGHT*.246,RAIL_RADIUS,INK)
	for row in 2:
		crate(load_base(row)-Vector3.UP*.29,false)
		crate(load_base(row),true)

func bollard(at: Vector3):
	soft(at+Vector3.UP*.024,Vector3(.43,.048,.43),.043,INK)
	turn(at,[Vector2(.174,.04),Vector2(.159,.092),Vector2(.048,.63),Vector2(.033,.634),Vector2(.033,.522)],RED,PAINT,18)
	for s in 2:
		var y=.239+.143*s
		var radius=.162-(y-.09)*.206
		turn(at,[Vector2(radius,y),Vector2(radius-.016,y+.08)],WASH,PAINT,18)
