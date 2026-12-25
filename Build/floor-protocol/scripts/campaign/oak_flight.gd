extends "res://scripts/campaign/casting_surface.gd"
## The landing was cut down to 650 mm for the escape jump. The shoulder,
## crest and return below are measured in the resulting HouseA coordinates,
## not in the untrimmed A02 model. All collision stays on the source.
const COCOA=Color("b88459")
const HONEY=Color("e6b786")
const WHORL=Color("855436")
const DENT=Color("5b3824")
const EYE=Color("e6c588")
const OILED=Color("e2cca3")
# Source meshes and the compact street pages need not round vertices
# alike. Read the outer edge of each riser from the actual resident mesh.
# The first level is the underside; the two landings have different runs.
static func lips(home: Node3D,stairs: MeshInstance3D,outward: int) -> PackedVector3Array:
	var frame=home.global_transform.affine_inverse()*stairs.global_transform
	var heights={}
	for i in stairs.mesh.get_surface_count():
		for vertex in stairs.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var at=frame*vertex
			var mm=roundi(at.y*1000.)
			if not heights.has(mm) or at.x*outward>heights[mm].x*outward:
				heights[mm]=at
	var order=heights.keys()
	order.sort()
	var result=PackedVector3Array()
	for level in order.slice(1):
		var at=heights[level]
		result.append(Vector3(at.x,at.y,.143 if outward>0 else 1.491))
	return result

func spindle(at: Vector3):
	# Shoulders stay square at the mortises. The shaft swells at the
	# lower third; its two narrow shadow lines are actual grooves.
	for y in [.045,.466]:
		soft(at+Vector3.UP*y,Vector3(.06,.094,.06),.004,COCOA,WOOD)
		soft(at+Vector3.UP*(y+.029 if y<.25 else y-.029),Vector3(.065,.012,.065),.004,WHORL,WOOD)
	turn(at,[Vector2(.029,.088),Vector2(.031,.098),Vector2(.025,.105),
		Vector2(.018,.109),Vector2(.023,.128),Vector2(.029,.154),
		Vector2(.03,.175),Vector2(.024,.199),Vector2(.018,.221),
		Vector2(.017,.238),Vector2(.021,.244),Vector2(.021,.248),
		Vector2(.016,.252),Vector2(.014,.338),Vector2(.014,.365),
		Vector2(.019,.386),Vector2(.024,.392),Vector2(.022,.398),
		Vector2(.022,.405),Vector2(.028,.414),Vector2(.029,.426)],HONEY,WOOD,12)
	turn(at,[Vector2(.029,.09),Vector2(.033,.093),Vector2(.033,.101),Vector2(.029,.102)],OILED,COPPER,16)

func cap_rail(at: Vector3,width: float,rot: Basis):
	# Shallow ovolo, with a darker inlaid bead below the palm.
	soft(at+Vector3.UP*3.803,Vector3(width,.032,.102),.008,COCOA,WOOD,rot)
	soft(at+Vector3.UP*3.822,Vector3(width,.012,.088),.005,DENT,WOOD,rot)
	soft(at+Vector3.UP*4.304,Vector3(width,.02,.075),.006,WHORL,WOOD,rot)
	soft(at+Vector3.UP*4.317,Vector3(width,.012,.094),.005,COCOA,WOOD,rot)
	soft(at+Vector3.UP*4.338,Vector3(width,.034,.102),.016,HONEY,WOOD,rot,.014)
	for side in [-1,1]:
		var bead=at+rot*Vector3(0,4.322,.047*side)
		var end=rot*Vector3(width*.5-.008,0,0)
		rod(bead-end,bead+end,.0033,OILED,COPPER,8)

func landing():
	for i in 6: spindle(Vector3(-.4745+i*.2656,3.811,-.563))
	for i in 4: spindle(Vector3(1.146,3.811,-.2445+i*.26565))
	var pivot=Vector3(1.146,3.782,-.572)
	soft(pivot+Vector3.UP*.29,Vector3(.112,.58,.112),.009,COCOA,WOOD)
	for y in [.055,.495]:
		soft(pivot+Vector3.UP*y,Vector3(.128,.081,.128),.01,HONEY,WOOD)
		for delta in [-.028,.028]:
			soft(pivot+Vector3.UP*(y+delta),Vector3(.131,.009,.131),.009,OILED,COPPER)
	for side in [-1.,1.]:
		for axis in [Basis.IDENTITY,Basis(Vector3.UP,PI*.5)]:
			soft(pivot+Vector3.UP*.275+axis*Vector3(0,0,.056*side),
				Vector3(.069,.004,.307),.022,WHORL,WOOD,axis*FACE)
			soft(pivot+Vector3.UP*.275+axis*Vector3(0,0,.058*side),
				Vector3(.055,.003,.293),.019,HONEY,WOOD,axis*FACE)
	for row in [[.571,.014,.136],[.589,.022,.153],[.613,.03,.16],[.633,.014,.138]]:
		soft(pivot+Vector3.UP*row[0],Vector3(row[2],row[1],row[2]),.013,COCOA,WOOD,Basis.IDENTITY,.007)
	# The cabochon ends at 4.432, the original height of the post.
	turn(pivot,[Vector2(.048,.639),Vector2(.048,.641),Vector2(.044,.645),Vector2(.036,.646),
		Vector2(.034,.649),Vector2(.026,.65),Vector2(0,.65)],OILED,COPPER,32)
	cap_rail(Vector3(.185,0,-.567),1.828,Basis.IDENTITY)
	cap_rail(Vector3(1.146,0,.117),1.35,Basis(Vector3.UP,PI*.5))
	# Three-sided cap over the solid return. No extra height at the jump.
	var base=Vector3(-.084,4.432,.8366)
	soft(base-Vector3.UP*.023,Vector3(2.616,.046,.168),.013,HONEY,WOOD,Basis.IDENTITY,.009)
	for end in [-1.,1.]:
		soft(base-Vector3.UP*.061+Vector3.BACK*.071*end,Vector3(2.596,.036,.023),.005,COCOA,WOOD)
		soft(base-Vector3.UP*.083+Vector3.BACK*.073*end,Vector3(2.59,.009,.023),.004,WHORL,WOOD)

func nosing(at: Vector3,width: float,down: int):
	var outward=Vector3.RIGHT*down
	var side=Vector3.BACK
	# The profile follows the visible open tread, including the return
	# behind the lip. No decal over the open string or the half landing.
	soft(at-outward*.019-Vector3.UP*.008,Vector3(.06,.022,width),.009,HONEY,WOOD,Basis.IDENTITY,.005)
	box(at-outward*.022+Vector3.UP*.004,Vector3(.018,.003,width-.018),OILED,COPPER)
	for d in [.018,.026]:
		box(at-outward*d+Vector3.UP*.00555,Vector3(.0027,.0006,width-.034),WHORL,RUBBER)
	rod(at+outward*.009-side*width*.5-Vector3.UP*.016,at+outward*.009+side*width*.5-Vector3.UP*.016,.0045,COCOA,WOOD,10)
	for sign_z in [-1.,1.]:
		var p=at+side*(width*.5-.029)*sign_z-outward*.022+Vector3.UP*.0055
		rod(p,p+Vector3.UP*.002,.006,EYE,METAL,10)
		box(p+Vector3.UP*.002,Vector3(.008,.0007,.0018),WHORL,PAINT,Basis(Vector3.UP,.4*sign_z))

func flights(home: Node3D,visual: Node3D):
	for lip in lips(home,visual.get_node("Ladders"),1): nosing(lip,1.228,1)
	for lip in lips(home,visual.get_node("Ladders_01"),-1): nosing(lip,1.151,-1)

	# The diagonal rail is structural. Add the same worn bead and top
	# rounding, plus ferrules around the original low-poly spindles.
	var rot=Basis(Vector3.BACK,-atan(.7011))
	var along=Vector3(-.006,2.4,-.577)
	soft(along+rot.y*.032,Vector3(2.54,.034,.124),.016,HONEY,WOOD,rot,.012)
	soft(along-rot.y*.029,Vector3(2.54,.022,.118),.01,WHORL,WOOD,rot)
	for i in 11:
		var shoe=Vector3(-.897+i*.1757,2.158-i*.1252,-.577)
		for y in [.094,.768]:
			turn(shoe+Vector3.UP*y,[Vector2(.036,-.014),Vector2(.043,-.011),
				Vector2(.043,.008),Vector2(.039,.013)],OILED,COPPER,12)
		turn(shoe,[Vector2(.034,.096),Vector2(.04,.133),Vector2(.037,.144),
			Vector2(.031,.158),Vector2(.018,.195)],COCOA,WOOD,12)

static func fit(home: Node3D,visual: Node3D,layer: int):
	if home.has_node("LandingRail"):return
	var original=visual.get_node("railing_ladders_01")
	# Swap only the L-shaped balustrade. SharedHome still owns navigation,
	# collision and the surveyed height of both faces.
	var collar=new()
	collar.landing()
	collar.mount(home,"LandingRail",layer,0.)
	original.hide()
	var stairs=new()
	stairs.flights(home,visual)
	stairs.mount(home,"StairEdges",layer,20.)
