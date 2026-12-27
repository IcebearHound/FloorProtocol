extends RefCounted
## Offline tailoring in millimetres. For each tack on the front of a
## garment interpolate its original bind weights; don't guess a chest bone.
## A rigid object gets a single tack. Soft straps follow the whole torso.
const CELL=24.
const FRONT=Vector3.BACK
const UP=Vector3.UP
const SIDE=Vector3.RIGHT
const LOOM=preload("res://shaders/trade_thread.gdshader")

var tool=SurfaceTool.new()
var inv: Transform3D
var normal_space: Basis
var grid={}
var sample_cache={}
var points: PackedVector3Array
var weights: PackedFloat32Array
var joints: PackedInt32Array
var stride=0
var pin={}
var frame=Transform3D.IDENTITY
var uncovered=0

func prepare(body: MeshInstance3D):
	var rig=body.get_node(body.skeleton)
	var bone=body.skin.get_bind_bone(0)
	if bone<0: bone=rig.find_bone(body.skin.get_bind_name(0))
	var rest=rig.global_transform*rig.get_bone_global_rest(bone)*body.skin.get_bind_pose(0)
	inv=rest.affine_inverse()
	normal_space=rest.basis.transposed()
	var a=body.mesh.surface_get_arrays(0)
	points=rest*a[Mesh.ARRAY_VERTEX]
	joints=a[Mesh.ARRAY_BONES]
	weights=a[Mesh.ARRAY_WEIGHTS]
	stride=joints.size()/points.size()
	var idx=a[Mesh.ARRAY_INDEX]
	for i in points.size(): points[i]*=1000.
	for i in range(0,idx.size(),3):
		var face=Vector3i(idx[i],idx[i+1],idx[i+2])
		var p=points[face.x]; var q=points[face.y]; var r=points[face.z]
		var lo=(p.min(q).min(r)/CELL).floor()
		var hi=(p.max(q).max(r)/CELL).floor()
		if lo.y>66 or hi.y<33 or lo.x>9 or hi.x< -9: continue
		for x in range(int(lo.x),int(hi.x)+1):
			for y in range(int(lo.y),int(hi.y)+1):
				var k=Vector2i(x,y)
				if not grid.has(k): grid[k]=[]
				grid[k].append(face)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=ShaderMaterial.new()
	mat.shader=LOOM
	tool.set_material(mat)

func sample(x: float,y: float,rear: bool=false) -> Dictionary:
	var key=Vector3(x,y,-1. if rear else 1.)
	if sample_cache.has(key): return sample_cache[key]
	var cell=Vector2i((Vector2(x,y)/CELL).floor())
	var high=-INF
	var face=Vector3i.ZERO
	var uvw=Vector3.ZERO
	for tri in grid.get(cell,[]):
		var a=points[tri.x]; var ab=points[tri.y]-a; var ac=points[tri.z]-a
		var area=ab.x*ac.y-ac.x*ab.y
		if absf(area)<.001: continue
		var v=((x-a.x)*ac.y-(y-a.y)*ac.x)/area
		var w=((y-a.y)*ab.x-(x-a.x)*ab.y)/area
		if v<-.0001 or w<-.0001 or v+w>1.0001: continue
		var z=(a.z+ab.z*v+ac.z*w)*key.z
		if z<=high: continue
		high=z; face=tri; uvw=Vector3(1.-v-w,v,w).max(Vector3.ZERO)
	if high==-INF:
		uncovered+=1
		if uncovered<6: push_error("Off garment: "+str(key))
		return sample(0.,1200.)
	var mix={}
	for j in 3:
		for k in stride:
			var index=face[j]*stride+k
			var weight=weights[index]*uvw[j]
			if weight<=.00001: continue
			var bind=joints[index]
			mix[bind]=mix.get(bind,0.)+weight
	var ranked=mix.keys()
	ranked.sort_custom(func(a,b):return mix[a]>mix[b])
	var ids=PackedInt32Array([0,0,0,0])
	var wts=PackedFloat32Array([0,0,0,0])
	var total=0.
	for i in mini(4,ranked.size()):
		ids[i]=ranked[i]; wts[i]=mix[ids[i]]; total+=wts[i]
	for i in 4: wts[i]/=total
	var hit={"depth":high*key.z,"ids":ids,"wts":wts}
	sample_cache[key]=hit
	return hit

func on(x: float,y: float,lift: float=0.,rear: bool=false) -> Vector3:
	return Vector3(x,y,sample(x,y,rear).depth+(-lift if rear else lift))

func tack(p: Vector3,basis: Basis=Basis.IDENTITY):
	frame=Transform3D(basis,p)
	pin=sample(p.x,p.y,p.z<0.)

func unpin():
	frame=Transform3D.IDENTITY; pin={}

func vertex(p: Vector3,n: Vector3,tint: Color):
	var q=frame*p
	# A flared side gusset follows the torso, never the moving elbow.
	var skin=pin if not pin.is_empty() else sample(clampf(q.x,-115.,115.),minf(1502.,q.y),q.z<0.)
	tool.set_bones(skin.ids)
	tool.set_weights(skin.wts)
	tool.set_color(tint)
	tool.set_normal((normal_space*frame.basis*n).normalized())
	tool.set_uv(Vector2(q.x+.32*q.z,q.y+.46*q.z))
	tool.add_vertex(inv*(q*.001))

func face(a: Vector3,b: Vector3,c: Vector3,outer: Vector3,tint: Color):
	var normal=(c-a).cross(b-a)
	if normal.length_squared()<.000001: return
	normal=normal.normalized()
	if outer.dot(normal)<0:
		normal=-normal
		var tmp=b; b=c; c=tmp
	vertex(a,normal,tint); vertex(b,normal,tint); vertex(c,normal,tint)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,outer: Vector3,tint: Color):
	face(a,b,c,outer,tint); face(c,d,a,outer,tint)

# Alpha is the surface family, not opacity.
func cloth(hex: String) -> Color: return Color(Color(hex),.09)
func rubber(hex: String) -> Color: return Color(Color(hex),.36)
func metal(hex: String) -> Color: return Color(Color(hex),.65)
func glaze(hex: String) -> Color: return Color(Color(hex),.91)
func shade(tint: Color,factor: float) -> Color: return Color(tint.r*factor,tint.g*factor,tint.b*factor,tint.a)

func tube(path: Array,radius: float,tint: Color,sides: int=7):
	var last=[]
	var left=Vector3.RIGHT
	for i in path.size():
		var along=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(left.dot(along))>.985: left=Vector3.UP if absf(along.y)<.9 else FRONT
		left=left.slide(along).normalized()
		var up=along.cross(left)
		var ring=[]
		for j in sides:
			var a=TAU*j/sides
			ring.append(path[i]+radius*(left*cos(a)+up*sin(a)))
		for j in sides:
			var k=(j+1)%sides
			if i==0: face(path[i],ring[j],ring[k],-along,tint)
			else: quad(last[j],last[k],ring[k],ring[j],ring[j]-path[i],tint)
			if i==path.size()-1: face(path[i],ring[j],ring[k],along,tint)
		last=ring

func disc(p: Vector3,r: float,depth: float,tint: Color,sides: int=20):
	tube([p-FRONT*depth*.5,p+FRONT*depth*.5],r,tint,sides)

func tile(p: Vector3,size: Vector3,tint: Color,rounding: float=1.,angle: float=0.):
	var x=size.x*.5; var y=size.y*.5
	var r=minf(rounding,minf(x,y)*.96)
	var path=[Vector3(-x+r,y,0),Vector3(x-r,y,0),Vector3(x,y-r,0),Vector3(x,-y+r,0),
		Vector3(x-r,-y,0),Vector3(-x+r,-y,0),Vector3(-x,-y+r,0),Vector3(-x,y-r,0)]
	var delta=FRONT*size.z*.5
	for i in path.size():
		var a=p+path[i].rotated(FRONT,angle); var b=p+path[i-1].rotated(FRONT,angle)
		face(p+delta,a+delta,b+delta,FRONT,tint)
		face(p-delta,a-delta,b-delta,-FRONT,tint)
		quad(a-delta,b-delta,b+delta,a+delta,a+b-p*2.,shade(tint,.82))

func panel(rows: Array,tint: Color,rear: bool=false):
	var out=-FRONT if rear else FRONT
	for j in range(1,rows.size()):
		var a=rows[j-1]; var b=rows[j]
		for i in range(1,a.size()):
			quad(a[i-1],a[i],b[i],b[i-1],out,tint)

func ribbon(path: Array,width: float,lift: float,tint: Color,rear: bool=false):
	var rows=[]
	for i in path.size():
		var p=path[i]
		var cross_axis=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized().orthogonal()*width*.5
		var strip=[]
		for a in [-1.,0.,1.]:
			var at=p+cross_axis*a
			strip.append(on(at.x,at.y,lift+.8*(1.-a*a),rear))
		rows.append(strip)
	panel(rows,tint,rear)

func finish(role: String) -> ArrayMesh:
	tool.index()
	var mesh=tool.commit()
	mesh.surface_set_name(0,"trade_"+role)
	return mesh
