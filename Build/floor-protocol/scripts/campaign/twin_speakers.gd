extends "res://scripts/campaign/casting_surface.gd"
## The radio, its hotspot and all four programmes are positioned before the
## joinery. Build back down from that top and the feet of the existing deck.
const WALNUT=Color("965d39")
const VENEER=Color("b88356")
const TEA=Color("714126")
const BLACK=Color("201a17")
const CANE=Color("d1af73")

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish in [WOOD,CLOTH,COPPER,RUBBER]:
		mat.uv1_world_triplanar=true
		if finish==WOOD:mat.roughness=.43
	return mat

func foot(top: Vector3,base: Vector3):
	var h=top.distance_to(base)
	var tilt=Basis(Quaternion(Vector3.UP,(top-base).normalized()))
	turn(base,[Vector2(.019,0),Vector2(.02,.052),Vector2(.036,h-.041),
		Vector2(.037,h-.032),Vector2(.036,h),Vector2(0,h)],WALNUT,WOOD,16,tilt)
	turn(base,[Vector2(.022,.003),Vector2(.023,.007),Vector2(.023,.048),
		Vector2(.022,.051),Vector2(.019,.051)],CANE,COPPER,16,tilt)
	turn(base,[Vector2(.033,h-.039),Vector2(.039,h-.038),Vector2(.039,h-.026),
		Vector2(.035,h-.024)],TEA,WOOD,16,tilt)

func speaker(x: float,h: float):
	var at=Vector3(x,h,.241)
	# A dark upholstered grille behind eleven individual ash louvres.
	soft(at,Vector3(.221,.048,.302),.014,BLACK,WOOD,FACE)
	soft(at+Vector3.BACK*.024,Vector3(.214,.007,.293),.011,CANE,COPPER,FACE)
	soft(at+Vector3.BACK*.026,Vector3(.208,.008,.287),.009,Color("493328"),CLOTH,FACE)
	for i in 11:
		var lip=at+Vector3(.0187*(i-5),0,.031)
		soft(lip,Vector3(.010,.285,.014),.004,VENEER if i%3 else WALNUT,WOOD,Basis.IDENTITY,.002)
	for side in [-1.,1.]:
		soft(at+Vector3(.115*side,0,0),Vector3(.016,.328,.067),.004,TEA,WOOD)
	var badge=at+Vector3(0,-.094,.04)
	soft(badge,Vector3(.072,.006,.017),.004,CANE,COPPER,FACE)
	for dx in [-1,1]:
		box(badge+Vector3(.007*dx,0,.003),Vector3(.017,.002,.0015),TEA,PAINT,Basis(Vector3.BACK,-.43*dx))

func casings(h: float):
	# Stacked sleeved VHS tapes, not more actionable storage.
	for i in 3:
		var rot=Basis(Vector3.UP,.054*sin(2.4*i))
		var at=Vector3(-.207+.009*i,h+.016+i*.032,.114+.007*cos(i*4.))
		var dye=[Color("39444b"),Color("96794e"),Color("81382a")][i]
		soft(at,Vector3(.202,.031,.119),.006,dye,PAINT,rot,.002)
		soft(at+rot*Vector3(-.006,0,.06),Vector3(.158,.0015,.02),.002,IVORY,PAINT,rot*FACE)
		for j in 3:
			var tag=at+rot*Vector3(.081+.005*j,0,.06)
			box(tag,Vector3(.0025,.029,.0015),CANE,PAINT,rot)
		for j in 4:
			var line=at+rot*Vector3(.047-.012*j,.003,.061)
			box(line,Vector3(.009,.003,.0008),dye,PAINT,rot)
		box(at+rot*Vector3(-.073,0,.061),Vector3(.014,.018,.001),dye,PAINT,rot)

func build(height: float,shelf: float):
	var mid=(height+shelf-.043)*.5
	for side in [-1.,1.]:
		for sign_z in [-1.,1.]:
			foot(Vector3(.467*side,shelf-.025,.155*sign_z),Vector3(.538*side,.443,.211*sign_z))
	soft(Vector3(0,shelf-.019,0),Vector3(1.238,.038,.523),.016,WALNUT,WOOD,Basis.IDENTITY,.009)
	soft(Vector3(0,height-.022,0),Vector3(1.266,.044,.548),.017,VENEER,WOOD,Basis.IDENTITY,.011)
	soft(Vector3(0,height-.052,0),Vector3(1.248,.018,.535),.012,TEA,WOOD)
	for y in [shelf-.019,height-.029]:
		rod(Vector3(-.612,y,.259 if y<shelf else .272),Vector3(.612,y,.259 if y<shelf else .272),.003,CANE,COPPER,8)
	for side in [-1.,1.]:
		soft(Vector3(.595*side,mid,0),Vector3(.046,.324,.518),.011,WALNUT,WOOD)
		soft(Vector3(.35*side,mid,0),Vector3(.022,.326,.519),.007,TEA,WOOD)
		speaker(.473*side,mid)
	box(Vector3(0,mid,-.251),Vector3(1.175,.323,.02),BLACK,WOOD)
	var ledge=shelf+.159
	soft(Vector3(0,ledge,0),Vector3(.686,.021,.476),.006,TEA,WOOD)
	box(Vector3(0,ledge,.239),Vector3(.679,.009,.003),VENEER,WOOD)
	casings(ledge+.0105)
	# Vents and the return wire disappear into the shadow behind the player.
	for i in 13:
		box(Vector3(.164+i*.012,ledge+.069,-.24),Vector3(.005,.077,.003),INK,PAINT)
	sweep(PackedVector3Array([Vector3(.215,shelf+.05,-.139),Vector3(.284,shelf+.04,-.146),
		Vector3(.312,shelf+.061,-.195),Vector3(.321,shelf+.099,-.241)]),.005,INK,RUBBER)

static func install(home: Node3D,visual: Node3D):
	var old=visual.get_node("Table_35")
	var local=home.global_transform.affine_inverse()*old.global_transform
	var bounds=local*old.mesh.get_aabb()
	var center=bounds.get_center(); center.y=0.
	var b=new()
	b.pose=local.affine_inverse()*Transform3D(Basis(Vector3.UP,-PI/2),center)
	b.build(bounds.end.y,home.get_node("HeadUnit").position.y)
	for i in old.mesh.get_surface_count(): old.set_surface_override_material(i,null)
	old.mesh=b.bake()
	old.set_meta("home_receiver_mesh",old.mesh)
