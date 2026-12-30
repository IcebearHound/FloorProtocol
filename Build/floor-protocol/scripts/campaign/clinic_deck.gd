extends "res://scripts/campaign/residential_mesh.gd"
## Shell and walking surfaces share the as-built section in survey.tres.
## Replace the old stair *bodies* during assembly, before navigation or
## thermal capture. Later the finishing pass closes the remaining tile gaps.
const SURVEY=preload("res://assets/clinic_2013/survey.tres")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const FINISH=preload("res://shaders/clinic_terrazzo.gdshader")
const SURFACE=Color.WHITE
const GROUND=["Floor_tile_1","Floor_tile_2","Ceiling_Tile"]
const GALLERY=[Vector3(.8,.2,8.4),Vector3(4.,.2,2.),Vector3(2.4,.2,1.2),
	Vector3(.07,1.02,7.2),Vector3(.09,.065,7.2)]
# Clear only the old gallery, opening and straight flights. The facade
# bands, left, right and front structural slabs are separate, still in use.
static func reframe(upper: Node3D):
	var core: Dictionary=SURVEY.get_meta("core")
	var start: float=core.front
	var bend: float=core.turn
	var back: float=core.rear
	var edge: float=core.half
	var mid: float=core.rise*core.count
	for i in 2:
		var stair=upper.get_node("Stair"+str(i+1))
		var storey=upper.get_node("Floor"+str(i+2))
		for child in stair.get_children(): child.free()
		for child in storey.get_children():
			if not child is MeshInstance3D or not child.mesh is BoxMesh: continue
			for size in GALLERY:
				if child.mesh.size.is_equal_approx(size):
					child.free()
					break
		var floor_body=structure(storey,"LandingSlabs")
		slab(floor_body,"Front",Vector3(0,-.16,start*.5),Vector3(edge*2,.32,-start))
		slab(floor_body,"Rear",Vector3(0,-.16,(back-10.)*.5),Vector3(edge*2,.32,back+10.))
		var flight=structure(stair,"Turnback")
		# Treads use two half goings at the ends, so the largest vertical
		# difference from a smooth ramp is half a rise. The wedge has no
		# upright leading face and terminates flush at BOTH landings.
		slope(flight,"Rise",-edge+.05,-.069,Vector2(start,0),Vector2(bend,mid),.201)
		slope(flight,"Return",.069,edge-.05,Vector2(bend,mid),Vector2(start,mid*2.),.201)
		slab(flight,"Turn",Vector3(0,mid-.101,(back+bend)*.5),Vector3(edge*2.,.202,bend-back))
		# A save made on the old right gallery must never resume behind
		# the sealed fire cabinet, on the old lobby slab under the return.
		if i==0:
			slab(flight,"ClosedBase",Vector3(edge*.5,(mid-.23)*.5,(start+bend)*.5),Vector3(edge,mid-.23,start-bend))
		# Guard follows each tread line. A single floor-to-ceiling box here
		# would block sight rays through the balusters on the opposite run.
		slope(flight,"RiseRail",-.155,-.069,Vector2(start,1.09),Vector2(bend,mid+1.09),1.15)
		slope(flight,"ReturnRail",.069,.155,Vector2(bend,mid+1.09),Vector2(start,mid*2.+1.09),1.15)
		slab(flight,"BendPost",Vector3(0,mid+.545,bend-.08),Vector3(.31,1.09,.22))
		for s in [-1.,1.]:
			var x: float=s*(edge-.133)
			var a=Vector2(start,.996 if s<0 else mid*2.+.996)
			slope(flight,"WallGrip",x-.088,x+.088,a,Vector2(bend,mid+.996),.117)
			slab(flight,"SideGrip",Vector3(x,mid+.946,(back+bend)*.5),Vector3(.175,.1,bend-back))
		slab(flight,"BackGrip",Vector3(0,mid+.946,back+.158),Vector3(edge*2.-.25,.1,.123))

static func structure(parent: Node3D,key: String) -> StaticBody3D:
	var body=StaticBody3D.new()
	body.name=key
	body.collision_mask=0
	parent.add_child(body)
	return body

static func attach_body(body: StaticBody3D,key: String,shape: Shape3D,centre: Vector3):
	var collider=CollisionShape3D.new()
	collider.name=key
	collider.shape=shape
	collider.position=centre
	body.add_child(collider,true)

static func slab(body: StaticBody3D,key: String,centre: Vector3,size: Vector3):
	var shape=BoxShape3D.new()
	shape.size=size
	attach_body(body,key,shape,centre)

static func slope(body: StaticBody3D,key: String,left: float,right: float,a: Vector2,b: Vector2,depth: float):
	var vertices=PackedVector3Array()
	var centre=Vector3((left+right)*.5,(a.y+b.y-depth)*.5,(a.x+b.x)*.5)
	for x in [left,right]:
		for edge in [a,b]:
			var top=Vector3(x,edge.y,edge.x)-centre
			vertices.append(top)
			vertices.append(top-Vector3.UP*depth)
	var shape=ConvexPolygonShape3D.new()
	shape.margin=.002
	shape.points=vertices
	attach_body(body,key,shape,centre)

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
	var core: Dictionary=SURVEY.get_meta("core")
	for side in 2:
		var y=2.5*side
		hall.flat(-12.,12.,0.,10.,y,side==1)
		hall.flat(-12.,-core.half,-10.,0.,y,side==1)
		hall.flat(core.half,12.,-10.,0.,y,side==1)
		hall.infill(core,y,side==1)
	# Even the narrow joint below the first pair of handrails is opaque.
	hall.flat(-core.half,core.half,core.rear,core.front,-.031)
	refits.append(hall.dress(house,"ClinicFloor",coat))
	for tile in house.get_children():
		if tile.get_meta("source_node","") in GROUND: tile.hide()
	var stair=new()
	stair.use(PAINT)
	for level in 2:
		var floor_node=upper.get_node("Floor"+str(level+2))
		stair.pose=floor_node.transform
		stair.infill(core,0.,false)
		if level==0: stair.infill(core,2.5,true)
		stair.reveal(core.half,core.front)
		# Keep the four floor and ceiling MultiMeshes. Their slab edges
		# meet the gallery exactly; the material uses one common datum.
		for key in ["Floor_tile_1Batch","Ceiling_TileBatch"]:
			finish(floor_node.get_node(key),coat)
	refits.append(stair.dress(upper,"ClinicSteps",coat))
	map.set_meta("thermal_refits",refits)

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

func infill(core: Dictionary,y: float,below: bool):
	flat(-core.half,core.half,-10.,core.rear,y,below)
	flat(-core.half,core.half,core.front,0.,y,below)

func reveal(half: float,z: float):
	# Close the drop from the FFL to the ceiling below without putting a
	# beam across the last step. The two sides are full-height wall returns.
	patch(Vector3(-half,0,z),Vector3(-half,-.7,z),Vector3(half,-.7,z),Vector3(half,0,z),SURFACE)
