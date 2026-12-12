extends RefCounted
## Clip the original slab at the actual central frame boundaries, preserving UVs.
static func clip(polygon: Array,z: float,keep_above: bool) -> Array:
	var result=[]
	for i in polygon.size():
		var a=polygon[i]; var b=polygon[(i+1)%polygon.size()]
		var ai=a.p.z>=z if keep_above else a.p.z<=z
		var bi=b.p.z>=z if keep_above else b.p.z<=z
		if ai: result.append(a)
		if ai!=bi:
			var t=(z-a.p.z)/(b.p.z-a.p.z)
			result.append({"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized(),"uv":a.uv.lerp(b.uv,t)})
	return result

static func parts(source: Mesh,transform: Transform3D,frame: AABB) -> Array:
	var arrays=source.surface_get_arrays(0); var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		for i in vertices.size(): indices.append(i)
	var bounds=transform*source.get_aabb()
	var cuts=[bounds.position.z-.001,frame.position.z,frame.end.z,bounds.end.z+.001]
	var result=[]
	for segment in 3:
		var points=PackedVector3Array(); var normals=PackedVector3Array(); var uv=PackedVector2Array()
		for face in range(0,indices.size(),3):
			var polygon=[]
			for k in 3:
				var i=indices[face+k]
				polygon.append({"p":transform*vertices[i],"n":(transform.basis*arrays[Mesh.ARRAY_NORMAL][i]).normalized(),"uv":arrays[Mesh.ARRAY_TEX_UV][i] if arrays[Mesh.ARRAY_TEX_UV]!=null else Vector2.ZERO})
			polygon=clip(clip(polygon,cuts[segment],true),cuts[segment+1],false)
			for i in range(1,polygon.size()-1):
				for vertex in [polygon[0],polygon[i],polygon[i+1]]: points.append(vertex.p); normals.append(vertex.n); uv.append(vertex.uv)
		var mesh=ArrayMesh.new(); var subset=[]; subset.resize(Mesh.ARRAY_MAX)
		subset[Mesh.ARRAY_VERTEX]=points; subset[Mesh.ARRAY_NORMAL]=normals; subset[Mesh.ARRAY_TEX_UV]=uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset); mesh.surface_set_material(0,source.surface_get_material(0)); result.append(mesh)
	return result
