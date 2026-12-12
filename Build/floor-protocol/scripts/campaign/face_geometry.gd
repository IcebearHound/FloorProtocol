extends RefCounted
## Every original lip vertex is affine in the expression amount. Normals stay
## perpendicular to the same plane, so one GPU blend shape is exact.
static func arrays(expression: String,value: float) -> Array:
	var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width=.027+.005*value; var lift=.010*value if expression=="smile" else .003; var gap=.001 if expression=="smile" else .008*value
	for edge in [-1,1]:
		for i in 10:
			for uv in [Vector2(float(i)/10,-1),Vector2(float(i+1)/10,-1),Vector2(float(i+1)/10,1),Vector2(float(i)/10,-1),Vector2(float(i+1)/10,1),Vector2(float(i)/10,1)]:
				var x=(uv.x*2-1)*width; var y=lift*pow(absf(x/width),2)+edge*gap+uv.y*.0025
				tool.add_vertex(Vector3(x,y,.004))
	tool.generate_normals()
	return tool.commit_to_arrays()
static func build(expression: String) -> ArrayMesh:
	var mesh=ArrayMesh.new(); mesh.add_blend_shape("Expression")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays(expression,0.0),[arrays(expression,1.0)])
	return mesh
