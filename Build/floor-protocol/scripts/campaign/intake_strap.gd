extends "res://scripts/campaign/casting_surface.gd"
## The same cobalt vinyl, split pins and return springs survive the
## examination, dinner and the comparison through the bedroom slot.
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const TAB=Color("1d4696")
const HEM=Color("82adee")
const PRINT=Color("f6ecd5")
const BLACKENED=Color("242e30")
const DYE=Color("b5261a")
const RADIUS=.032
const HALF_WIDTH=.015
static var vinyl_mesh: ArrayMesh
static var badge_mesh: ArrayMesh
var vinyl: MeshInstance3D
var badge: MeshInstance3D

func install(root: Node3D,serial: String) -> Digits:
	if not vinyl_mesh:
		bracelet()
		vinyl_mesh=bake()
		var label=new()
		label.window()
		badge_mesh=label.bake()
	vinyl=MeshInstance3D.new(); vinyl.name="Vinyl"; vinyl.mesh=vinyl_mesh
	badge=MeshInstance3D.new(); badge.name="Window"; badge.mesh=badge_mesh
	for part in [vinyl,badge]:
		root.add_child(part)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	resize(Vector2(RADIUS,RADIUS))
	Print.inset(badge,Vector3(-.002,.001,.00515),Vector2(.052,.019),true)
	return Digits.put(badge,Vector3(-.002,.001,.00555),serial,.0132,Color("092654"),.048)

# Only stretch the soft loop. The die, snap and six scan cells share a
# rigid saddle even on a narrow, oval wrist.
func resize(radii: Vector2):
	vinyl.scale=Vector3(radii.x/RADIUS,1.,radii.y/RADIUS)
	badge.position.z=radii.y+.002

static func setback(length: float) -> float:
	# Clear the crease, leaving bare skin before the 94 mm dressing.
	return clampf(dressing_center(length)-.047-HALF_WIDTH-.006,.031,.043)

static func dressing_center(length: float) -> float:
	return clampf(length*.48,.104,.135)

func bracelet():
	var profile=[Vector2(.033,-HALF_WIDTH),Vector2(.035,-HALF_WIDTH),
		Vector2(.036,-.013),Vector2(.034,.013),Vector2(.033,HALF_WIDTH),
		Vector2(.031,HALF_WIDTH),Vector2(.033,-HALF_WIDTH)]
	turn(Vector3.ZERO,profile,TAB,GLAZE,40)
	for side in [-1.,1.]:
		var r=.035-.00085*side
		turn(Vector3.UP*.011*side,[Vector2(r-.0002,-.00065),Vector2(r+.00045,-.0004),Vector2(r+.00045,.0004),Vector2(r-.0002,.00065)],HEM,GLAZE,40)
	for i in 6:
		var rot=Basis(Vector3.UP,-1.32-i*.296)
		var at=rot*Vector3(0,0,.035)
		turn(at,[Vector2(.003,0),Vector2(.0025,.0006),Vector2(.0018,.0006)],HEM,GLAZE,12,rot*FACE)
		turn(at,[Vector2(.002,.0004),Vector2(0.,.0004)],INK,GLAZE,12,rot*FACE)

func window():
	# The short curved returns join the vinyl on either side of the label.
	for side in [-1.,1.]:
		var rot=Basis(Vector3.UP,.72*side)
		soft(Vector3(.024*side,0,-.007),Vector3(.023,.004,.026),.004,TAB,GLAZE,rot*FACE)
	casting(Vector3.ZERO,Vector3(.071,.030,.006),.006,GLAZE,TAB)
	casting(Vector3(0,0,.003),Vector3(.069,.028,.002),.005,GLAZE,HEM)
	casting(Vector3(0,0,.004),Vector3(.067,.026,.0019),.004,PAINT,PRINT)
	casting(Vector3(-.030,0,.005),Vector3(.005,.023,.0008),.002,PAINT,DYE)
	for y in [-.008,.008]:
		var pin=Vector3(-.030,y,.0054)
		turn(pin,[Vector2(.002,0),Vector2(.0017,.001),Vector2(0.,.001)],BRASS,METAL,12,FACE)
		box(pin+Vector3(0,0,.0011),Vector3(.002,.00045,.0001),INK,PAINT,Basis(Vector3.BACK,.6))
	for i in 10:
		box(Vector3(-.023+.004*i,-.0106,.00507),Vector3(.002,.0008,.00016),TAB)
	turn(Vector3(.029,0,.005),[Vector2(.003,0),Vector2(.0025,.0008),Vector2(0,.0008)],BRASS,METAL,16,FACE)

func clip():
	soft(Vector3(0,.007,0),Vector3(.026,.004,.025),.004,SHADE,ZINC)
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Vector3.RIGHT,-side*.28),Vector3(0,-.004,.011*side))
		casting(Vector3.ZERO,Vector3(.023,.024,.0037),.003,IRON,SHADE)
		casting(Vector3(0,-.006,.003*side),Vector3(.021,.008,.0027),.0014,ORANGE)
		for x in [-.008,.008]:
			rod(Vector3(x,.003,.002*side),Vector3(x,.015,.006*side),.00125,BRASS,METAL,8)
		rod(Vector3(-.008,.015,.006*side),Vector3(.008,.015,.006*side),.00125,BRASS,METAL,8)
	pose=Transform3D.IDENTITY
	turn(Vector3(0,.011,0),[Vector2(.0047,-.012),Vector2(.0047,.012)],BLACKENED,GLAZE,16,AXLE)
	for j in 7:
		var spindle=Vector3(-.0084+.0028*j,.011,0)
		turn(spindle,[Vector2(.0045,-.0012),Vector2(.0053,-.001),Vector2(.0053,.0008),Vector2(.0045,.0011)],BRASS,METAL,12,AXLE)
