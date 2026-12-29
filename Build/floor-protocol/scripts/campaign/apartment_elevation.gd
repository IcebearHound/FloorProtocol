extends "res://scripts/campaign/residential_mesh.gd"
## Work from the actual cut apertures. +Z points out of the building,
## Y=0 is the centre of a 1.30 x 2.04 m opening, not the finished sill.
const Tiling=preload("res://scripts/campaign/apartment_tiling.gd")
const SHELL=preload("res://shaders/apartment_elevation.gdshader")
const GLASS=preload("res://shaders/apartment_pane.gdshader")
const DISTANCE=preload("res://shaders/apartment_distance.gdshader")
const LEADER=.356
const GLASS_DEPTH=.24
const COPING=28.85
const JASPER=Color("435e59")
const PEWTER=Color("8e9993")
const SLIP=Color("c2bba7")
const EDGE=Color("dccfb4")

static func coat(block: Node3D):
	var skin=block.get_node("../A01/flat_Lshape_large_alt")
	var wall=ShaderMaterial.new()
	wall.shader=SHELL
	wall.set_shader_parameter("block_from_skin",block.global_transform.affine_inverse()*skin.global_transform)
	wall.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	wall.set_shader_parameter("zinc",Tiling.OXIDE)
	skin.material_override=wall
	block.set_meta("rain_finishes",[wall])
	# A warm top arris and shaded underside on each projecting floor line.
	# Mitre the lengths at the two inner returns as well as the outer corners.
	var stone=new()
	stone.use(PAINT)
	var outline=Tiling.CORNERS
	for i in outline.size():
		var a: Vector2=outline[i]
		var b: Vector2=outline[(i+1)%outline.size()]
		var u=(b-a).normalized()
		var prev=(a-outline[i-1]).normalized()
		var next=(outline[(i+2)%outline.size()]-b).normalized()
		var right=Vector3(u.x,0,u.y)
		stone.pose=Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),Vector3(a.x,0,a.y))
		for level in Tiling.Plan.FLOORS:
			var y=3.743+level*Tiling.Plan.STOREY
			stone.stringer(a.distance_to(b),-prev.cross(u),-u.cross(next),y)
	var courses=block.get_node_or_null("Sills")
	if not courses:
		courses=MeshInstance3D.new()
		courses.name="Sills"
		block.add_child(courses)
	courses.mesh=stone.bake()
	courses.material_override=null
	courses.visibility_range_end=74.
	courses.visibility_range_end_margin=3.
	courses.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,back: Color):
	var normal=(c-a).cross(b-a).normalized()
	var first=count
	point(a,normal,tint); point(b,normal,tint)
	point(c,normal,back); point(d,normal,back)
	tri(first,first+1,first+2); tri(first,first+2,first+3)

func stringer(width: float,left: float,right: float,y: float):
	var sections_y=[Vector2(-.057,-.006),Vector2(-.057,.077),Vector2(.025,.077),Vector2(.052,.052),Vector2(.052,-.006)]
	var shades=[Color("696459"),Color("a29c8e"),SLIP,EDGE,PEWTER]
	for i in range(1,sections_y.size()):
		var p: Vector2=sections_y[i-1]
		var q: Vector2=sections_y[i]
		face(Vector3(width+right*p.y,y+p.x,p.y),Vector3(-left*p.y,y+p.x,p.y),
			Vector3(-left*q.y,y+q.x,q.y),Vector3(width+right*q.y,y+q.x,q.y),shades[i-1],shades[i])

# The inner return ends on the existing recessed steel frame. Only the two
# cheeks and the head run round the corner: the cast sill drains outwards.
static func arch(w: float,h: float,z: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-w,-1.018,z),Vector3(-w,h,z),Vector3(w,h,z),Vector3(w,-1.018,z)])

# For the smaller on-screen profile join two stations directly: retain
# the front and the full depth, omitting the narrow intermediate bevels.
static func span_arch(indices: PackedInt32Array,start: int,finish: int):
	for i in 3:
		var a=start+4*i
		var b=finish+4*i
		indices.append_array(PackedInt32Array([a,a+1,b+2,a,b+2,b+3]))

func surround() -> ArrayMesh:
	use(PAINT)
	var outside=arch(.714,1.087,-.008)
	var stations=[]
	for row in [[.714,1.087,.027,SLIP,SLIP],[.682,1.055,.048,EDGE,EDGE],
			[.644,1.016,.048,SLIP,SLIP],[.642,1.014,-.159,SLIP,Color("817e71")],
			[.642,1.014,-.196,JASPER,PEWTER],[.602,.979,-.196,PEWTER,JASPER],
			[.602,.979,-.234,INK,INK]]:
		var inner=arch(row[0],row[1],row[2])
		stations.append(count)
		for i in 3: face(outside[i],outside[i+1],inner[i+1],inner[i],row[3],row[4])
		outside=inner
	# Rebate, inclined stone stool and a rolled drip. The bottom light's
	# old rail is 550 mm above the sill; neither rail crosses the glass.
	var stool=count
	box(Vector3(0,-1.06,-.009),Vector3(1.49,.083,.41),SLIP,PAINT,Basis(Vector3.RIGHT,.055))
	box(Vector3(0,-1.091,.194),Vector3(1.494,.062,.034),EDGE)
	var rail=count
	box(Vector3(0,-.47,-.211),Vector3(1.214,.045,.035),JASPER)
	box(Vector3(.238,.254,-.212),Vector3(.046,1.409,.042),PEWTER)
	box(Vector3(.238,-.479,-.19),Vector3(.06,.054,.018),JASPER)
	# Same vertex stream for both distances. Keep the top, soffit and
	# front of the stone and the street-facing sides of the steel rails.
	var simple=PackedInt32Array()
	span_arch(simple,stations[0],stations[2])
	span_arch(simple,stations[3],stations[6])
	for k in [stool+8,stool+12,stool+20,rail+20,rail+44]:
		simple.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tool.commit_to_arrays(),[],{.052:simple})
	mesh.surface_set_material(0,surface(PAINT))
	return mesh

static func batch(host: Node3D,title: String,mesh: Mesh,material: Material,items: Array,depth: float,limit: float,layer: int) -> MultiMeshInstance3D:
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_custom_data=true
	multi.mesh=mesh
	multi.instance_count=items.size()
	for i in items.size():
		var xf: Transform3D=items[i][0]
		xf.origin-=xf.basis.z*depth
		multi.set_instance_transform(i,xf)
		multi.set_instance_custom_data(i,Color(items[i][1],0,0))
	var node=MultiMeshInstance3D.new()
	node.name=title
	node.layers=layer
	node.multimesh=multi
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.visibility_range_end=limit
	node.visibility_range_end_margin=2.
	node.set_meta("optical_only",true)
	host.add_child(node)
	return node

static func glazing(block: Node3D):
	if block.has_node("Casements"): return
	var inverse=block.global_transform.affine_inverse()
	var planes={}
	var frames=[]
	var originals=[]
	for level in Tiling.Plan.FLOORS:
		var floor_node=block.get_node("Floor"+str(level+1))
		for wall in floor_node.get_children():
			if not wall.has_meta("apartment_perimeter"): continue
			for pane in wall.get_children():
				if not pane.has_meta("apartment_window") or not pane.mesh is QuadMesh: continue
				var xf: Transform3D=inverse*pane.global_transform
				xf.origin-=xf.basis.z*GLASS_DEPTH
				xf.basis=Basis(-xf.basis.x,xf.basis.y,-xf.basis.z)
				var seed=posmod(roundi(xf.origin.dot(Vector3(71,29,59))),101)*.01
				var item=[xf,seed]
				# Distinct sorting bounds for the two occupied floors. Never
				# merge glass on opposite sides, or across an L return.
				var key=[Vector3i(xf.basis.z.round()),roundi(xf.origin.dot(xf.basis.z)),level<2,pane.layers]
				if not planes.has(key): planes[key]=[]
				planes[key].append(item)
				frames.append(item)
				originals.append(pane)
	if frames.is_empty(): return
	var layers: int=originals[0].layers
	var near_glass=ShaderMaterial.new()
	near_glass.shader=GLASS
	near_glass.set_shader_parameter("zinc",Tiling.OXIDE)
	var distant=ShaderMaterial.new()
	distant.shader=DISTANCE
	var sheet=originals[0].mesh
	var sheets=Node3D.new()
	sheets.name="Casements"
	block.add_child(sheets)
	var rim=new()
	batch(sheets,"Reveals",rim.surround(),null,frames,0.,81.,layers)
	var far_panes=batch(sheets,"Distance",sheet,distant,frames,GLASS_DEPTH+.016,360.,layers)
	far_panes.visibility_range_begin=26.
	far_panes.visibility_range_begin_margin=1.
	var i=0
	for key in planes:
		batch(sheets,"Glass%d"%i,sheet,near_glass,planes[key],GLASS_DEPTH,89.,key[3])
		i+=1
	block.get_meta("rain_finishes").append_array([near_glass,distant])
	# Keep the surveyed transforms, colliders and metadata in place. Only
	# the identical visual quads now come from the coplanar batches.
	for source in originals: source.hide()

# A folded zinc hood on a few of the occupied bays. The bracing bears on
# the two piers, never on the open pane, the entrance or the east stairs.
func hood(at: Vector3,angle: float,finish: Color):
	pose=Transform3D(Basis(Vector3.UP,angle),at)
	var pitch=Basis(Vector3.RIGHT,.236)
	var ridge=Vector3(0,3.44,.357)
	box(ridge,Vector3(1.898,.041,.774),finish,PAINT,pitch)
	box(Vector3(0,3.503,.021),Vector3(1.918,.133,.056),PEWTER)
	for i in range(-3,4):
		box(ridge+pitch*Vector3(i*.306,.029,0),Vector3(.024,.022,.777),PEWTER,PAINT,pitch)
	box(Vector3(0,3.314,.727),Vector3(1.925,.102,.055),JASPER)
	box(Vector3(0,3.269,.755),Vector3(1.946,.021,.021),PEWTER)
	for s in [-1.,1.]:
		var foot=Vector3(.825*s,2.903,.03)
		box(foot+Vector3.UP*.259,Vector3(.074,.656,.063),JASPER)
		box(ridge+pitch*Vector3(.825*s,-.057,0),Vector3(.054,.076,.76),JASPER,PAINT,pitch)
		rod(foot,Vector3(.825*s,3.303,.629),.027,PEWTER,PAINT,6)

static func shades(block: Node3D):
	var rack=new()
	for x in [-9.,-6.]: rack.hood(Vector3(x,4.,13.5),0.,JASPER)
	for z in [-3.,0.,9.]: rack.hood(Vector3(-10.5,4.,z),-PI/2,Color("7b928c"))
	rack.hood(Vector3(10.5,4.,6.),PI/2,Color("7c6753"))
	var hoods=rack.mount(block,"RainHoods",1,96.)
	hoods.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hoods.visibility_range_end_margin=3.
	hoods.set_meta("optical_only",true)

static func skyline(block: Node3D):
	var b=new()
	var outline=Tiling.CORNERS
	for i in outline.size():
		var a: Vector2=outline[i]
		var end: Vector2=outline[(i+1)%outline.size()]
		var u=(end-a).normalized()
		var right=Vector3(u.x,0,u.y)
		b.pose=Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),Vector3(a.x,COPING,a.y))
		var span=a.distance_to(end)
		# Alternating through lengths and butted ends keep the cap flush.
		var run=span+(.36 if i%2==0 else -.36)
		var origin=Vector3(span*.5,0,0)
		if i==3: origin.x+=.18; run+=.36
		if i==4: origin.x+=.18; run-=.36
		b.box(origin,Vector3(run,.136,.36),SLIP)
		b.box(Vector3(span*.5,-.173,.045),Vector3(span,.161,.125),JASPER)
		b.box(Vector3(LEADER,-.341,.134),Vector3(.332,.248,.292),PEWTER)
		b.box(Vector3(LEADER,-.235,.143),Vector3(.368,.066,.32),JASPER)
	# The lift overrun lands on the roof slab, one metre below the coping.
	var lift=Tiling.Plan.LIFT_VOID
	b.pose=Transform3D(Basis.IDENTITY,Vector3(lift.get_center().x,COPING-1.,lift.get_center().y))
	b.overrun(lift.size)
	b.pose=Transform3D.IDENTITY
	for rear in [Vector3(-7.42,COPING-1.,8.9),Vector3(7.48,COPING-1.,-10.3)]:
		for i in 2:
			var at=rear+Vector3.RIGHT*i*1.09
			b.box(at+Vector3.UP*.76,Vector3(.83,1.58,.81),Color("987560"))
			b.box(at+Vector3.UP*1.59,Vector3(.74,.182,.74),INK)
			b.box(at+Vector3.UP*1.737,Vector3(.976,.142,.96),SLIP)
	var roof=b.mount(block,"LiftOverrun",1,360.)
	roof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.set_meta("optical_only",true)

func overrun(span: Vector2):
	box(Vector3.UP*1.706,Vector3(span.x,3.452,span.y),SLIP)
	box(Vector3.UP*3.402,Vector3(span.x+.226,.19,span.y+.235),JASPER)
	box(Vector3.UP*3.562,Vector3(span.x+.611,.167,span.y+.617),PEWTER)
	box(Vector3.UP*3.68,Vector3(span.x+.56,.095,span.y+.57),INK)
	for s in [-1.,1.]:
		var at=Vector3(.589*s,2.438,s*(span.y*.5+.036))
		box(at,Vector3(2.793,1.104,.091),INK)
		for j in 6:
			box(at+Vector3(0,.437-.17*j,s*.093),Vector3(2.795,.076,.14),JASPER,PAINT,Basis(Vector3.RIGHT,.42*s))
		box(at+Vector3(0,-.604,.072*s),Vector3(3.07,.123,.241),EDGE)
		box(Vector3(s*span.x*.5,2.203,0),Vector3(.152,1.472,.947),JASPER)
	# A single stayed aerial, asymmetric against the neighbouring stacks.
	var foot=Vector3(-1.635,3.716,.395)
	box(foot,Vector3(.426,.377,.422),JASPER)
	rod(foot,foot+Vector3.UP*3.65,.061,PEWTER,PAINT,8)
	for s in [-1.,1.]:
		rod(foot+Vector3(1.373,0,1.081*s),foot+Vector3.UP*2.121,.024,PEWTER,PAINT,6)
	box(foot+Vector3.UP*3.43,Vector3(2.902,.086,.097),INK)
	for i in 5:
		box(foot+Vector3(-1.337+i*.652,3.497,0),Vector3(.065,.072,1.617-.265*i),PEWTER)
