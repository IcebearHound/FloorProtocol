extends RefCounted
## Small hard-surface props share millimetre coordinates and one indexed mesh.
var tool=SurfaceTool.new()

func _init():
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.57; mat.metallic=.15
	tool.set_material(mat)
	tool.index()
	return tool.commit()

func face(a: Vector3,b: Vector3,c: Vector3,outward: Vector3,color: Color):
	var normal=(c-a).cross(b-a).normalized()
	var correct=normal.dot(outward)>0.
	tool.set_color(color.srgb_to_linear())
	tool.set_normal(normal if correct else -normal)
	for v in [a,b,c] if correct else [a,c,b]: tool.add_vertex(v*.001)

# Plan coordinates in millimetres, faces perpendicular to local Y.
func slab(path: PackedVector2Array,low: float,high: float,color: Color):
	var center=Vector2.ZERO
	for point in path: center+=point
	center/=path.size()
	var indices=Geometry2D.triangulate_polygon(path)
	for i in range(0,indices.size(),3):
		var a=path[indices[i]]; var b=path[indices[i+1]]; var c=path[indices[i+2]]
		for y in [low,high]:
			face(Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(c.x,y,c.y),Vector3.UP if y==high else Vector3.DOWN,color)
	for i in path.size():
		var a=path[i-1]; var b=path[i]
		var edge=(a+b)*.5-center
		var normal=Vector3(edge.x,0,edge.y)
		var l=Vector3(a.x,low,a.y); var r=Vector3(b.x,low,b.y)
		var rise=Vector3.UP*(high-low)
		face(l,r,l+rise,normal,color)
		face(r,r+rise,l+rise,normal,color)

func strip(a: Vector2,b: Vector2,width: float,low: float,high: float,color: Color):
	var w=(a-b).orthogonal().normalized()*(width*.5)
	slab([a-w,b-w,b+w,a+w],low,high,color)

func disc(pos: Vector2,radius: float,low: float,high: float,color: Color,steps=16):
	var path=PackedVector2Array()
	for i in steps: path.append(pos+Vector2.RIGHT.rotated(TAU*i/steps)*radius)
	slab(path,low,high,color)
