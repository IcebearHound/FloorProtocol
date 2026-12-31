extends RefCounted
## Small fitted objects in metres. One indexed surface per finish per moving
## part (or room), rather than a node and draw call for every stitch or screw.
enum { PAINT, METAL, WOOD, CLOTH, GLAZE }
const OAK=preload("res://assets/library/residential_surfaces/Wood006_2K_Color.jpg")
const LINEN=preload("res://assets/library/residential_surfaces/Fabric028_2K_Color.jpg")
const Surfaces=preload("res://scripts/campaign/surface_finish.gd")
const BRASS=Color("ce9b58")
const INK=Color("292b2b")
const IVORY=Color("ede0c4")
var sections={}
var tool: SurfaceTool
var pose:=Transform3D.IDENTITY
var count:=0
var offsets={}

func use(finish: int):
	if tool: offsets[tool]=count
	if not sections.has(finish):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sections[finish]=st
	tool=sections[finish]
	count=offsets.get(tool,0)

func point(p: Vector3,n: Vector3,c: Color):
	tool.set_color(c)
	tool.set_normal((pose.basis*n).normalized())
	tool.add_vertex(pose*p)
	count+=1

func tri(a: int,b: int,c: int):
	tool.add_index(a); tool.add_index(b); tool.add_index(c)

func join(first: int,steps: int,closed=true):
	for i in (steps if closed else steps-1):
		var a=first+i
		var b=first+(i+1)%steps
		tri(a,b,b+steps); tri(a,b+steps,a+steps)

func cap(start: int,steps: int,top: bool):
	for i in range(1,steps-1):
		if top: tri(start,start+i,start+i+1)
		else: tri(start,start+i+1,start+i)

func box(at: Vector3,size: Vector3,c: Color,finish=PAINT,rot=Basis.IDENTITY):
	use(finish)
	var half:=size*.5
	for axis in 3:
		var u: Vector3=rot[(axis+1)%3]*half[(axis+1)%3]
		var v: Vector3=rot[(axis+2)%3]*half[(axis+2)%3]
		for side in [-1,1]:
			var n: Vector3=rot[axis]*side
			var center:=at+n*half[axis]
			var left:=center-u; var right:=center+u
			var edge: Vector3=v*side
			var k:=count
			point(left-edge,n,c); point(left+edge,n,c)
			point(right+edge,n,c); point(right-edge,n,c)
			tri(k,k+1,k+2); tri(k,k+2,k+3)

## Soft corners in plan, with a separate bevel catching the top and bottom light.
func soft(at: Vector3,size: Vector3,r: float,c: Color,finish=PAINT,rot=Basis.IDENTITY,bevel=.004):
	use(finish)
	var h=size*.5
	r=minf(r,minf(h.x,h.z)*.99)
	bevel=minf(bevel,minf(r*.87,h.y*.91))
	var core=Vector3(h.x-r,0,h.z-r)
	var dirs: Array[Vector3]=[]
	var origins: Array[Vector3]=[]
	for j in 4:
		var corner=Vector3(1 if j in [0,3] else -1,0,1 if j<2 else -1)*core
		for i in 5:
			var a=(j+i*.25)*PI*.5
			dirs.append(Vector3(cos(a),0,sin(a))); origins.append(corner)
	var start=count
	for t in [-PI*.5,-.55,0.,0.,.55,PI*.5]:
		var side=-1 if count<start+60 else 1
		var rise:=sin(t); var run:=cos(t)
		var up:=Vector3.UP*rise
		var height: Vector3=Vector3.UP*(side*(h.y-bevel)+bevel*rise)
		var width: float=r-bevel+bevel*run
		for i in 20:
			var p:=origins[i]+dirs[i]*width+height
			point(at+rot*p,rot*(dirs[i]*run+up),c)
		if count>start+20: join(count-40,20)
	cap(start,20,false); cap(count-20,20,true)

## Turn a radius/height profile around local Y; reverse the profile to
## return down the inside of a hollow vessel. Normals split at the rim.
func turn(at: Vector3,profile: Array,c: Color,finish=PAINT,steps=24,rot=Basis.IDENTITY):
	use(finish)
	var directions=[]
	for j in steps:
		var a=TAU*j/steps
		directions.append(Vector3(cos(a),0,sin(a)))
	for i in range(1,profile.size()):
		var a: Vector2=profile[i-1]; var b: Vector2=profile[i]
		var slope=(b-a).normalized()
		for pair in [a,b]:
			for d in directions:
				point(at+rot*(d*pair.x+Vector3.UP*pair.y),rot*(d*slope.y-Vector3.UP*slope.x),c)
		for j in steps:
			var k=count-steps*2+j; var l=count-steps*2+(j+1)%steps
			if a.x>0: tri(k,l,l+steps)
			if b.x>0: tri(k,l+steps,k+steps)

func rod(a: Vector3,b: Vector3,r: float,c: Color,finish=METAL,steps=10):
	use(finish)
	var along=(b-a).normalized()
	var u=along.cross(Vector3.UP if absf(along.y)<.95 else Vector3.RIGHT).normalized()
	var v=u.cross(along)
	var start=count
	var directions=[]
	for i in steps:
		var angle=TAU*i/steps
		directions.append(u*cos(angle)+v*sin(angle))
	for end in [a,b]:
		for d in directions: point(end+d*r,d,c)
	join(start,steps)
	# Duplicate the rim so handle ends and locks have a flat face.
	for end in [a,b]:
		for d in directions: point(end+d*r,along if end==b else -along,c)
		cap(count-steps,steps,end==b)

## A continuous round section for tension springs, utility hose and cables.
## Carry one radial vector along the tangent: no fixed-axis flip at vertical
## turns or hidden end caps at every bend. Points follow the centreline.
func sweep(path: PackedVector3Array,r: float,c: Color,finish=METAL,steps=8):
	if path.size()<2: return
	use(finish)
	var first=count
	var along=(path[1]-path[0]).normalized()
	var u=along.cross(Vector3.UP if absf(along.y)<.95 else Vector3.RIGHT).normalized()
	var ring=PackedVector2Array()
	for i in steps: ring.append(Vector2.from_angle(TAU*i/steps))
	for i in path.size():
		var tangent=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var v=u.cross(tangent).normalized()
		u=tangent.cross(v)
		for a in ring:
			var radial=u*a.x+v*a.y
			point(path[i]+radial*r,radial,c)
		if i: join(count-steps*2,steps)
	cap(first,steps,false)
	cap(count-steps,steps,true)

func tube(path: Array,r: float,c: Color,finish=METAL):
	for i in range(1,path.size()): rod(path[i-1],path[i],r,c,finish,8)

func surface(finish: int) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=[.7,.33,.59,.96,.28][finish]
	if finish==METAL: m.metallic=.72
	if finish in [WOOD,CLOTH]:
		m.uv1_triplanar=true
		m.uv1_scale=Vector3(.74,.74,.74) if finish==WOOD else Vector3.ONE*1.85
		m.albedo_texture=OAK if finish==WOOD else LINEN
		Surfaces.relief(m,Surfaces.OAK if finish==WOOD else Surfaces.WEAVE,.27 if finish==WOOD else .43)
		if finish==WOOD:
			m.roughness_texture=Surfaces.OAK_ROUGH
			m.roughness=1.
		m.metallic_specular=.32 if finish==WOOD else .16
		# Both scans are dark (walnut and unbleached sackcloth). Normalize
		# their base tint before dyeing with the per-vertex sRGB palette.
		m.albedo_color=Color(2.18,2.36,2.42) if finish==WOOD else Color(1.99,2.05,2.35)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if finish==CLOTH: m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

# Only triangle data crosses the worker boundary. Prepared packages already
# contain the immutable mesh, with surfaces in the same finish order.
func cut_pattern() -> Dictionary:
	var faces={}
	for finish in sections:
		faces[finish]=sections[finish].commit_to_arrays()
	return faces

func pattern_mesh(faces: Dictionary) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for finish in faces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,faces[finish])
		mesh.surface_set_material(mesh.get_surface_count()-1,surface(finish))
	return mesh

func bake() -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for finish in sections:
		var st=sections[finish]
		st.set_material(surface(finish)); st.commit(mesh)
	return mesh

func mount(parent: Node3D,key: String,layer=1,distance=18.) -> MeshInstance3D:
	return mount_mesh(parent,key,bake(),layer,distance)

func mount_mesh(parent: Node3D,key: String,mesh: ArrayMesh,layer=1,distance=18.) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=key; node.mesh=mesh; node.layers=layer
	node.visibility_range_end=distance
	parent.add_child(node)
	return node
