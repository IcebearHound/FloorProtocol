extends RefCounted
## The district's indexed disc gets a raised, hand-shaped crust. Other
## authored pies still use geometric clipping with the original UVs.
## The three bite meshes remove food geometry instead of shrinking a prop.
const BITTEN=[0.,.074,.138]
const Oven=preload("res://scripts/campaign/baked_pie.gd")
static func build(source: Node3D,bite: int=0,segment: int=0) -> Node3D:
	return cut(source.duplicate() as Node3D,source.scene_file_path,bite,segment)

# For an owned instance, the caller can skip duplicating the serving scene.
static func cut(root: Node3D,source_path: String,bite: int,segment: int) -> Node3D:
	if source_path=="res://assets/five-day/pizza.glb" and root.has_node("IndexedPizza"):
		root.get_node("IndexedPizza").mesh=Oven.portion(segment,BITTEN[bite])
		root.set_meta("pie_segment",segment)
		return root
	for node in root.find_children("*","MeshInstance3D",true,false):
		var result=ArrayMesh.new()
		for surface in node.mesh.get_surface_count():
			if node.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var arrays=node.mesh.surface_get_arrays(surface)
			var vertices=arrays[Mesh.ARRAY_VERTEX]; var normals=arrays[Mesh.ARRAY_NORMAL]; var uvs=arrays[Mesh.ARRAY_TEX_UV]; var indices=arrays[Mesh.ARRAY_INDEX]
			if indices==null or indices.is_empty():
				indices=PackedInt32Array()
				for i in vertices.size(): indices.append(i)
			var out_vertices=PackedVector3Array(); var out_normals=PackedVector3Array(); var out_uvs=PackedVector2Array()
			for triangle in int(indices.size()/3):
				var polygon=[]
				for corner in 3:
					var index=int(indices[triangle*3+corner])
					polygon.append({"at":vertices[index],"normal":normals[index] if normals!=null and normals.size()>index else Vector3.UP,"uv":uvs[index] if uvs!=null and uvs.size()>index else Vector2.ZERO})
				# A 45 degree piece pointing along the original +X radial axis.
				polygon=clip(polygon,Vector3(-.414214,0,1),0)
				polygon=clip(polygon,Vector3(-.414214,0,-1),0)
				if bite>0: polygon=clip(polygon,Vector3.LEFT,-BITTEN[bite])
				for fan in range(1,polygon.size()-1):
					for vertex in [polygon[0],polygon[fan],polygon[fan+1]]:
						out_vertices.append(vertex.at); out_normals.append(vertex.normal.normalized()); out_uvs.append(vertex.uv)
			if out_vertices.is_empty(): continue
			var output=[]; output.resize(Mesh.ARRAY_MAX); output[Mesh.ARRAY_VERTEX]=out_vertices; output[Mesh.ARRAY_NORMAL]=out_normals; output[Mesh.ARRAY_TEX_UV]=out_uvs
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output)
			result.surface_set_material(result.get_surface_count()-1,node.get_active_material(surface))
		node.mesh=result
	return root

static func clip(polygon: Array,normal: Vector3,limit: float) -> Array:
	var output=[]
	if polygon.is_empty(): return output
	var previous=polygon[-1]; var previous_distance=normal.dot(previous.at)-limit
	for current in polygon:
		var distance=normal.dot(current.at)-limit
		if (distance<=0)!=(previous_distance<=0):
			var amount=previous_distance/(previous_distance-distance)
			output.append({"at":previous.at.lerp(current.at,amount),"normal":previous.normal.lerp(current.normal,amount),"uv":previous.uv.lerp(current.uv,amount)})
		if distance<=0: output.append(current)
		previous=current; previous_distance=distance
	return output
