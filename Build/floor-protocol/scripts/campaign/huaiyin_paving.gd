extends RefCounted
## One set of map-space triangles for the pavement, its support and route heights.
## x increases east, z south. Keep the vertical curb normals separate from
## the walking face; blend only the diagonal of a twisted paving panel.
const WALK=.15
const BASE=-.16
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
var faces=PackedVector3Array()
var corner_normals={}

func triangle(a: Vector3,b: Vector3,c: Vector3):
	faces.append_array(PackedVector3Array([a,b,c]))

func quad(nw: Vector3,ne: Vector3,se: Vector3,sw: Vector3):
	var first=faces.size()
	faces.append_array(PackedVector3Array([nw,ne,se,nw,se,sw]))
	if absf(nw.y+se.y-ne.y-sw.y)<.00001: return
	# Follow the two edge tangents, not the triangulation. A ruled ramp
	# then catches a continuous strip of light instead of a sawtooth.
	var north=ne-nw; var south=se-sw; var west=sw-nw; var east=se-ne
	var a=west.cross(north).normalized(); var b=east.cross(north).normalized()
	var c=east.cross(south).normalized(); var d=west.cross(south).normalized()
	if minf(minf(a.y,b.y),minf(c.y,d.y))<.9: return
	corner_normals[first]=a; corner_normals[first+1]=b; corner_normals[first+2]=c
	corner_normals[first+3]=a; corner_normals[first+4]=c; corner_normals[first+5]=d

func along_z(x0: float,x1: float,z0: float,z1: float,north: float,south: float):
	quad(Vector3(x0,north,z0),Vector3(x1,north,z0),Vector3(x1,south,z1),Vector3(x0,south,z1))

func along_x(x0: float,x1: float,z0: float,z1: float,west: float,east: float):
	quad(Vector3(x0,west,z0),Vector3(x1,east,z0),Vector3(x1,east,z1),Vector3(x0,west,z1))

func patch(x0: float,x1: float,z0: float,z1: float,nw: float,ne: float,se: float,sw: float):
	quad(Vector3(x0,nw,z0),Vector3(x1,ne,z0),Vector3(x1,se,z1),Vector3(x0,sw,z1))

# Between two independently pitched walks a single diagonal makes a ridge.
# Sample both edges at the same stations, sharing the intervening crossfalls.
func ribbon(nw: Vector3,ne: Vector3,se: Vector3,sw: Vector3,steps: int):
	var a=nw; var b=ne
	for i in steps:
		var t=float(i+1)/steps
		var c=ne.lerp(se,t); var d=nw.lerp(sw,t)
		quad(a,b,c,d)
		a=d; b=c

func skirt(a: Vector3,b: Vector3):
	var low_a=Vector3(a.x,BASE,a.z)
	var low_b=Vector3(b.x,BASE,b.z)
	if a.y>BASE+.001: triangle(a,low_a,b)
	if b.y>BASE+.001: triangle(low_a,low_b,b)

func uv_at(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)*.5

func surface_mesh() -> ArrayMesh:
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,faces.size(),3):
		var normal=(faces[i+2]-faces[i]).cross(faces[i+1]-faces[i]).normalized()
		for j in range(i,i+3):
			st.set_normal(corner_normals.get(j,normal)); st.set_uv(uv_at(faces[j])); st.add_vertex(faces[j])
	return st.commit()

func build(parent: Node3D,label: String,material: Material,convex: bool=false):
	var node=MeshInstance3D.new(); node.name=label; node.mesh=surface_mesh(); node.material_override=material
	parent.add_child(node)
	support(node,convex)
	return node

func support(node: Node3D,convex: bool=false):
	var body=StaticBody3D.new(); node.add_child(body)
	var collision=CollisionShape3D.new()
	if convex:
		var solid=ConvexPolygonShape3D.new(); solid.points=faces; collision.shape=solid
	else:
		var surface=ConcavePolygonShape3D.new(); surface.set_faces(faces); collision.shape=surface
	body.add_child(collision)

# The straight runs in the imported map are already in metre coordinates.
# Keep their paths, body and visibility settings; never edit a shared shape.
func refit(node: MeshInstance3D):
	node.mesh=surface_mesh()
	var surface=ConcavePolygonShape3D.new(); surface.set_faces(faces)
	node.get_node("AssetCollision").get_child(0).shape=surface

# Imported walks have separate, sometimes simplified collision triangles. Move
# only the surveyed boundary on each copy; keep the manhole and subway cutouts.
static func align_edges(map: Node3D,paving: MeshInstance3D,x_edges: Dictionary,z_edges: Dictionary):
	var arrays=paving.mesh.surface_get_arrays(0)
	arrays[Mesh.ARRAY_VERTEX]=snap_edges(Frame.relative(map,paving),arrays[Mesh.ARRAY_VERTEX],x_edges,z_edges)
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,paving.mesh.surface_get_material(0))
	paving.mesh=mesh
	align_support(map,paving,x_edges,z_edges)

static func align_support(map: Node3D,paving: MeshInstance3D,x_edges: Dictionary,z_edges: Dictionary):
	# Metro cutters replace the imported body with a differently named solid.
	for child in paving.find_children("*","CollisionShape3D",true,false):
		var shape=child.shape.duplicate()
		shape.set_faces(snap_edges(Frame.relative(map,child),shape.get_faces(),x_edges,z_edges))
		child.shape=shape

# Even when two vertices coincide in the source mesh, separately quantised
# collision bodies can miss a ray right on the seam. Lap just the outside
# edges by half a millimetre. Never grow the visible tile or close a cutout.
static func lap_support(map: Node3D,paving: MeshInstance3D,panels: Array=[]):
	const LAP=.0005
	if panels.is_empty():
		var box=Frame.relative(map,paving)*paving.get_aabb()
		panels=[Rect2(box.position.x,box.position.z,box.size.x,box.size.z)]
	var xs={}; var zs={}
	for rect in panels:
		xs[rect.position.x]=rect.position.x-LAP; xs[rect.end.x]=rect.end.x+LAP
		zs[rect.position.y]=rect.position.y-LAP; zs[rect.end.y]=rect.end.y+LAP
	align_support(map,paving,xs,zs)

static func snap_edges(pose: Transform3D,points: PackedVector3Array,x_edges: Dictionary,z_edges: Dictionary) -> PackedVector3Array:
	var inverse=pose.affine_inverse()
	for i in points.size():
		var at=pose*points[i]
		for x in x_edges:
			if absf(at.x-x)<.025: at.x=x_edges[x]
		for z in z_edges:
			if absf(at.z-z)<.025: at.z=z_edges[z]
		points[i]=inverse*at
	return points

# The old quarter turns ended on angled cross-sections, leaving triangular
# openings at both straight runs. Use the actual ends as tangents. A square
# landward edge lets a forecourt meet both walks without covering the road.
static func turn(horizontal: AABB,vertical: AABB,walk,gutter):
	var west=horizontal.get_center().x<vertical.get_center().x
	var north=vertical.get_center().z<horizontal.get_center().z
	var street=Vector3(vertical.end.x if west else vertical.position.x,0,horizontal.end.z if north else horizontal.position.z)
	var back=Vector3(vertical.position.x if west else vertical.end.x,WALK,horizontal.position.z if north else horizontal.end.z)
	var center=Vector3(horizontal.end.x if west else horizontal.position.x,WALK,vertical.end.z if north else vertical.position.z)
	var arc=[Vector3(center.x,WALK,back.z)]
	for i in 7:
		var angle=PI*.5*i/6.
		arc.append(center-Vector3((center.x-street.x)*sin(angle),0,(center.z-street.z)*cos(angle)))
	arc.append(Vector3(back.x,WALK,center.z))
	if west==north: arc.reverse()
	for i in arc.size()-1:
		var a: Vector3=arc[i]; var b: Vector3=arc[i+1]
		walk.triangle(back,a,b)
		if i>0 and i<arc.size()-2:
			walk.skirt(a,b)
			gutter.triangle(street,Vector3(b.x,0,b.z),Vector3(a.x,0,a.z))
	walk.skirt(back,arc.front())
	walk.skirt(arc.back(),back)
