extends "res://scripts/campaign/residential_mesh.gd"
## Floors, ceilings and both flights of B01. The 3.20 m rise, landings,
## collision boxes and stair opening belong to hospital_upper, not the trim.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const FINISH=preload("res://shaders/clinic_terrazzo.gdshader")
const STOREY=3.2
const RISE=.16
const RUN=.34
const WIDTH=1.2
const START=-1.2
const END=-8.
const SURFACE=Color.WHITE
const TREAD=Color("abb7ab",.22)
const RISER=Color("899d97",.38)
const SKIRT=Color("55736e",.38)
const NOSING=Color("ebd9a7",.78)
const STEEL=Color("aab2aa",0)
const COLLAR=Color("515f60",0)
const GRIP=Color("d1c9ad",0)
const SCREEN=[Color("64889a",.57),Color("7e9686",.57)]
const GROUND=["Floor_tile_1","Floor_tile_2","Ceiling_Tile"]
const GALLERY=[Vector3(.8,.2,8.4),Vector3(4.,.2,2.),Vector3(2.4,.2,1.2),
	Vector3(.07,1.02,7.2),Vector3(.09,.065,7.2)]
const FLIGHT=[Vector3(2.4,.2,.345),Vector3(2.36,.008,.04),Vector3(.055,.96,.055),
	Vector3(.07,.07,7.515318),Vector3(2.4,.18,7.515318)]

static func apply(map: Node3D,house: Node3D):
	if not house.has_node("WardWalls") or house.has_node("ClinicFloor"): return
	var upper=house.get_node("HospitalUpper")
	var coat=ShaderMaterial.new()
	coat.shader=FINISH
	coat.set_shader_parameter("contact",preload("res://assets/clinic_2013/contact.png"))
	coat.set_shader_parameter("origin_m",house.global_position)
	coat.set_shader_parameter("to_clinic",house.global_basis.inverse())
	coat.set_shader_parameter("aggregate",preload("res://assets/fieldwork/huaiyin_aggregate.png"))
	coat.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	var refits=map.get_meta("thermal_refits",[])
	var hall=new()
	hall.use(PAINT)
	hall.flat(-12.,12.,-10.,10.,0.)
	# Preserve the ten missing ceiling tiles all the way to the rear wall.
	hall.flat(-12.,12.,0.,10.,2.5,true)
	hall.flat(-12.,-2.,-10.,0.,2.5,true)
	hall.flat(2.,12.,-10.,0.,2.5,true)
	refits.append(hall.dress(house,"ClinicFloor",coat))
	for tile in house.get_children():
		if tile.get_meta("source_node","") in GROUND: tile.hide()
	var stair=new()
	stair.use(PAINT)
	for level in 2:
		var flight=upper.get_node("Stair"+str(level+1))
		var floor_node=upper.get_node("Floor"+str(level+2))
		stair.pose=flight.transform
		stair.steps(absf(flight.get_node("Handrail").position.x))
		stair.pose=floor_node.transform
		stair.landing(level)
		# Keep the four floor and ceiling MultiMeshes. Their slab edges
		# meet the gallery exactly; the material uses one common datum.
		for key in ["Floor_tile_1Batch","Ceiling_TileBatch"]:
			finish(floor_node.get_node(key),coat)
		retire(floor_node,GALLERY)
		retire(flight,FLIGHT)
	refits.append(stair.dress(upper,"ClinicSteps",coat))
	map.set_meta("thermal_refits",refits)

static func retire(root: Node3D,sizes: Array):
	# Several copies have generated names. Match their physical profile,
	# leaving sensors, the invisible supporting slabs and all bodies alone.
	for piece in root.get_children():
		if not piece is MeshInstance3D or not piece.mesh is BoxMesh: continue
		for size in sizes:
			if piece.mesh.size.is_equal_approx(size):
				piece.hide()
				break

static func finish(node: GeometryInstance3D,coat: Material):
	Street.landmark(node)
	node.material_override=coat
	node.visibility_range_end=74.
	node.visibility_range_end_margin=3.

func dress(parent: Node3D,key: String,coat: Material) -> MeshInstance3D:
	var node=mount(parent,key,1,74.)
	finish(node,coat)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return node

func patch(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color):
	var n=(c-a).cross(b-a).normalized()
	var k=count
	for v in [a,b,c,d]: point(v,n,tone)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func flat(x0: float,x1: float,z0: float,z1: float,y: float,below: bool=false):
	var a=z0 if below else z1
	var b=z1 if below else z0
	patch(Vector3(x0,y,a),Vector3(x0,y,b),Vector3(x1,y,b),Vector3(x1,y,a),SURFACE)

func landing(level: int):
	# Previously the two strips extended to -8.40, coplanar with 40 cm
	# of rear landing. Each edge here is shared exactly once. The middle
	# remains an open 2.40 x 6.80 m well, including the top floor.
	for side in 2:
		var y=-.2*side
		flat(-2.,2.,-10.,END,y,side==1)
		flat(-2.,-WIDTH,END,START,y,side==1)
		flat(WIDTH,2.,END,START,y,side==1)
		flat(-2.,2.,START,0.,y,side==1)
	for s in [-1.,1.]:
		var x=WIDTH*s
		var near=END if s>0. else START
		var far=START if s>0. else END
		patch(Vector3(x,-.2,near),Vector3(x,0,near),Vector3(x,0,far),Vector3(x,-.2,far),SKIRT)
		# Panel, lower shoe and radiused grip follow the solid guard.
		box(Vector3(1.25*s,.51,-4.8),Vector3(.07,1.02,7.2),SCREEN[level])
		box(Vector3(1.25*s,.069,-4.8),Vector3(.086,.14,7.2),COLLAR)
		box(Vector3(1.25*s,1.018,-4.8),Vector3(.083,.027,7.2),STEEL)
		rod(Vector3(1.25*s,1.05,-8.4),Vector3(1.25*s,1.05,START),.037,GRIP,PAINT,10)
		for z in [-8.365,-6.6,-4.8,-3.,-1.235]:
			box(Vector3(1.25*s,.57,z),Vector3(.078,.881,.033),STEEL)
	ribbon(Vector2(0.,START),Vector2(-.2,START),SKIRT)

# Follow the section in walking order. Upper faces are exposed through
# the full run, with no stacked tread, slip strip or underside rectangles.
func ribbon(a: Vector2,b: Vector2,tone: Color):
	patch(Vector3(-WIDTH,a.x,a.y),Vector3(-WIDTH,b.x,b.y),
		Vector3(WIDTH,b.x,b.y),Vector3(WIDTH,a.x,a.y),tone)

func steps(rail_x: float):
	for i in 20:
		var top=(i+1)*RISE
		var z=START-i*RUN
		var back=START-(i+1)*RUN
		var chamfer=Vector2(top-.012,z)
		var nose=Vector2(top,z-.012)
		var stripe=Vector2(top,z-.052)
		ribbon(Vector2(i*RISE,z),chamfer,RISER)
		ribbon(chamfer,nose,COLLAR)
		ribbon(nose,stripe,NOSING)
		ribbon(stripe,Vector2(top,back),TREAD)
		for s in [-1.,1.]:
			var first=count
			var section=[Vector2(i*RISE-.2,z),chamfer,nose,Vector2(top,back),Vector2(top-.2,back)]
			if s<0.: section.reverse()
			for p in section: point(Vector3(WIDTH*s,p.x,p.y),Vector3.RIGHT*s,SKIRT)
			for j in range(1,4): tri(first,first+j,first+j+1)
	ribbon(Vector2(STOREY-.2,END),Vector2(-.2,START),RISER)
	for s in [-1.,1.]:
		var x=rail_x*s
		var first=Vector3(x,.98,START)
		var last=Vector3(x,STOREY+.98,END)
		rod(first,last,.035,GRIP,PAINT,10)
		for i in range(0,21,4):
			var foot=Vector3(x,i*RISE,START-i*RUN)
			rod(foot,foot+Vector3.UP*.962,.027,STEEL,PAINT,8)
			var collar=foot+Vector3.UP*(RISE if i<20 else 0.)
			rod(collar,collar+Vector3.UP*.027,.038,COLLAR,PAINT,8)
