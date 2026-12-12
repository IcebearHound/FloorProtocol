extends RefCounted
## Offline triangle clipping. Source assets remain untouched; UVs/normals are interpolated.
static func split_polygon(poly: Array, axis: int, bound: float, sign_: float) -> Array:
	var inside: Array = []
	var outside: Array = []
	for i: int in poly.size():
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i+1)%poly.size()]
		var da: float = (a.p[axis]-bound)*sign_
		var db: float = (b.p[axis]-bound)*sign_
		(inside if da>=0 else outside).append(a)
		if (da>=0)!=(db>=0):
			var t = da/(da-db)
			var v = {"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized(),"uv":a.uv.lerp(b.uv,t),"c":a.c.lerp(b.c,t)}
			inside.append(v)
			outside.append(v)
	return [inside,outside]

static func cut(builder: SceneTree, m: MeshInstance3D, box: AABB, keep_inside: bool = false, solid: bool = true) -> void:
	if not (m.global_transform*m.mesh.get_aabb()).intersects(box): return
	var baked = ArrayMesh.new()
	var changed = keep_inside
	var inverse = m.global_transform.affine_inverse()
	for surface: int in m.mesh.get_surface_count():
		var a = m.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for i: int in vertices.size(): indices.append(i)
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(m.get_active_material(surface))
		var count = 0
		for i: int in range(0,indices.size(),3):
			var poly: Array = []
			for j: int in 3:
				var k = indices[i+j]
				poly.append({"p":m.global_transform*vertices[k],"n":normals[k] if not normals.is_empty() else Vector3.UP,"uv":uv[k] if not uv.is_empty() else Vector2.ZERO,"c":colors[k] if not colors.is_empty() else Color.WHITE})
			var fragments: Array = []
			for axis: int in 3:
				for side: int in 2:
					if poly.size()<3: break
					var parts = split_polygon(poly,axis,box.position[axis] if side==0 else box.end[axis],1.0 if side==0 else -1.0)
					poly = parts[0]
					if parts[1].size()>=3: fragments.append(parts[1])
			if poly.size()>=3:
				var area = Vector3.ZERO
				for k: int in range(1,poly.size()-1): area += (poly[k].p-poly[0].p).cross(poly[k+1].p-poly[0].p)
				if area.length()>0.00000001: changed = true
			if keep_inside: fragments = [poly] if poly.size()>=3 else []
			for fragment: Array in fragments:
				for j: int in range(1,fragment.size()-1):
					for v: Dictionary in [fragment[0],fragment[j],fragment[j+1]]:
						st.set_normal(v.n)
						st.set_uv(v.uv)
						st.set_color(v.c)
						st.add_vertex(inverse*v.p)
						count += 1
		if count>0:
			st.generate_tangents()
			st.commit(baked)
	if not changed: return
	if baked.get_surface_count()==0:
		m.free()
		return
	for child: Node in m.get_children():
		if child is StaticBody3D: child.free()
	m.mesh = baked
	for i: int in baked.get_surface_count(): m.set_surface_override_material(i,null)
	m.set_meta("functional_opening",true)
	if solid: builder.collision_for(m)

static func cut_tree(builder: SceneTree, parent: Node3D, box: AABB) -> void:
	for m: MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
		if (m.global_transform*m.mesh.get_aabb()).intersects(box):
			var p: Node = m
			while p!=parent:
				if p is Node3D: p.scene_file_path = ""
				p = p.get_parent()
			cut(builder,m,box)
