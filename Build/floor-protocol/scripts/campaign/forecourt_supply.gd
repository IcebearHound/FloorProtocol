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
	# One casting for both islands. Keep the existing barriers and service
	# envelope; all contact faces start at the surveyed concrete, y = 0.
	for z in [-2.296,2.296]:
		for x in [-.749,.749]:
			var foot=Vector3(x,0,z)
			rod(foot,foot+Vector3.UP*.025,.127,BLACK,GLAZE,12)
			turn(foot,[Vector2(.125,.023),Vector2(.12,.04),Vector2(.084,.04),Vector2(.078,.082),Vector2(.068,.084)],SHADE,ZINC,12)
			for dx in [-.101,.101]:
				var stud_at=foot+Vector3(dx,.039,0)
				rod(stud_at,stud_at+Vector3.UP*.016,.014,IVORY,ZINC,6)
			rod(foot+Vector3.UP*.08,foot+Vector3.UP*.812,.071,RED,IRON,12)
			for level in [.139,.56,.69]:
				rod(foot+Vector3.UP*level,foot+Vector3.UP*(level+.076),.072,WASH,GLAZE,12)
			rod(foot+Vector3.UP*.811,foot+Vector3.UP*.835,.078,BLACK,GLAZE,12)
	wash_kit()
	sand_locker()

func wash_kit():
	# Rolled lip, replaceable foot and a bail hanging outside the taper.
	var base=Vector3(.067,0,.569)
	rod(base,base+Vector3.UP*.037,.157,INK,GLAZE,16)
	turn(base,[Vector2(.151,.035),Vector2(.161,.056),Vector2(.196,.379),Vector2(.206,.38),
		Vector2(.207,.403),Vector2(.199,.409),Vector2(.174,.407),Vector2(.156,.143),Vector2(0,.141)],Color("47729c"),IRON,16)
	# Only the meniscus is visible. The old cylindrical fill cut a stripe
	# through the narrower lower wall.
	rod(base+Vector3.UP*.309,base+Vector3.UP*.312,.17,Color("30404c"),GLAZE,16)
	for end in [-1.,1.]:
		var pivot=base+Vector3(0,.345,.185*end)
		rod(pivot,pivot+Vector3.BACK*.026*end,.024,SHADE,ZINC,8)
	var wire=PackedVector3Array()
	for i in 13:
		var a=PI*i/12.
		wire.append(base+Vector3(-.19*sin(a),.345-.168*sin(a),.207*cos(a)))
	sweep(wire,.005,IVORY,ZINC,6)
	rod(base+Vector3(-.19,.177,-.044),base+Vector3(-.19,.177,.044),.013,BLACK,GLAZE,8)
	# Rest the handle on the bottom and against the inner rim, not
	# vertically balanced in the centre of the water.
	var heel=base+Vector3(.015,.143,.105)
	var blade=base+Vector3(.05,1.007,.263)
	rod(heel,blade,.015,IVORY,ZINC,10)
	rod(blade.lerp(heel,.105),blade,.024,BLACK,GLAZE,8)
	box(blade,Vector3(.341,.049,.058),RED,IRON)
	box(blade+Vector3.UP*.032,Vector3(.368,.021,.046),SHADE,ZINC)
	box(blade+Vector3.UP*.05,Vector3(.376,.019,.019),BLACK,GLAZE)

func sand_locker():
	# Folded steel plinth, recessed pulls and two locating cups on the lid.
	var base=Vector3(0,0,-.681)
	soft(base+Vector3.UP*.028,Vector3(.595,.056,.464),.037,Color("553e36"),ZINC)
	soft(base+Vector3.UP*.302,Vector3(.579,.506,.451),.037,RED,IRON)
	soft(base+Vector3.UP*.581,Vector3(.602,.066,.47),.041,INK,IRON)
	for side in [-1.,1.]:
		var at=base+Vector3(.29*side,.314,0)
		for y in [-.182,-.143]:
			box(at+Vector3(0,y,0),Vector3(.012,.014,.342),Color("a42820"),IRON)
		box(at+Vector3(0,.029,0),Vector3(.012,.071,.173),Color("671f18"),IRON)
		for z in [-.069,.069]:
			box(at+Vector3(.01*side,.034,z),Vector3(.024,.027,.017),SHADE,ZINC)
		box(at+Vector3(.018*side,.034,0),Vector3(.01,.021,.149),IVORY,ZINC)
	box(Vector3(-.17,.625,-.65),Vector3(.225,.025,.387),Color("cc9e60"),CLOTH)
	box(Vector3(-.291,.513,-.65),Vector3(.036,.248,.393),Color("c69256"),CLOTH)
	for j in 2:
		var at=Vector3(.152,.614,-.566-.206*j)
		rod(at,at+Vector3.UP*.035,.088,BLACK,GLAZE,12)
		turn(at,[Vector2(.074,.032),Vector2(.075,.39),Vector2(.071,.416),Vector2(.053,.44),Vector2(.027,.451)],RED,IRON,14)
		rod(at+Vector3.UP*.164,at+Vector3.UP*.26,.076,WASH,GLAZE,14)
		rod(at+Vector3.UP*.443,at+Vector3.UP*.501,.028,BRASS,ZINC,10)
		box(at+Vector3(.035,.502,0),Vector3(.166,.018,.032),INK,GLAZE)
		box(at+Vector3(.032,.523,0),Vector3(.146,.015,.026),RED,IRON,Basis(Vector3.BACK,.153))
		sweep(PackedVector3Array([at+Vector3.UP*.479,at+Vector3(-.069,.49,0),at+Vector3(-.099,.462,0),
			at+Vector3(-.108,.414,0),at+Vector3(-.108,.263,0)]),.011,BLACK,GLAZE,6)
		rod(at+Vector3(-.108,.265,0),at+Vector3(-.108,.205,0),.018,INK,GLAZE,8)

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

# Four empties and three full crates, but only two dies. Merge with the
# existing finishes on each load; no per-crate nodes, surfaces or proxies.
func stack(at: Vector3,die: ArrayMesh):
	for i in die.get_surface_count():
		use(PAINT if i==0 else GLAZE)
		tool.append_from(die,i,Transform3D(Basis.IDENTITY,at))
		count+=die.surface_get_array_len(i)

func trolley(empty: ArrayMesh,full: ArrayMesh):
	soft(Vector3(0,.152,0),Vector3(.704,.069,1.023),.069,BLUE)
	for s in [-1,1]:
		for z in [-.328,.327]:
			var foot=Vector3(s*.254,.064,z)
			rod(foot-Vector3.RIGHT*.031,foot+Vector3.RIGHT*.027,.064,BLACK,PAINT,12)
			rod(foot,foot+Vector3.UP*.082,.023,SHADE,ZINC)
	tube([Vector3(-.264,.159,.457),Vector3(-.264,.938,.457),Vector3(.264,.938,.457),Vector3(.264,.159,.457)],.023,SHADE,ZINC)
	rod(PUSH_RAIL-Vector3.RIGHT*.246,PUSH_RAIL+Vector3.RIGHT*.246,RAIL_RADIUS,INK)
	for row in 2:
		stack(load_base(row)-Vector3.UP*.29,empty)
		stack(load_base(row),full)

func bollard(at: Vector3):
	soft(at+Vector3.UP*.024,Vector3(.43,.048,.43),.043,INK)
	turn(at,[Vector2(.174,.04),Vector2(.159,.092),Vector2(.048,.63),Vector2(.033,.634),Vector2(.033,.522)],RED,PAINT,18)
	for s in 2:
		var y=.239+.143*s
		var radius=.162-(y-.09)*.206
		turn(at,[Vector2(radius,y),Vector2(radius-.016,y+.08)],WASH,PAINT,18)
