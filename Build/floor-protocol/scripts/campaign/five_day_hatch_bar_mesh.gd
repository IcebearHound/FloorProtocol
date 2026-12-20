extends RefCounted
## Instance-local deformation of the indexed pipe, retaining its material/UVs.
## The original has only end rings; subdivide longitudinal triangles once.
const MAX_BEND=.14
var surfaces=[]
var half_length=.55
var last_bend=-1.0
func build(source: Node3D) -> Node3D:
	var rod=Node3D.new(); rod.name="FinalHatchBar"
	var box=preload("res://scripts/asset_library.gd").new().bounds(source)
	rod.add_child(source); source.position-=box.get_center()
	rod.scale=Vector3(.065/maxf(.01,box.size.x),1.1/maxf(.01,box.size.y),.065/maxf(.01,box.size.z))
	rod.set_meta("asset_source","urban/pipe")
	surfaces=[]; last_bend=-1
	for node in rod.find_children("*","MeshInstance3D",true,false):
		var transform=relative_transform(node,rod)
		var original=node.mesh; var rows=[]
		for index in original.get_surface_count():
			var arrays=original.surface_get_arrays(index)
			var vertices=arrays[Mesh.ARRAY_VERTEX]; var ids=arrays[Mesh.ARRAY_INDEX]
			var count=ids.size() if ids!=null and not ids.is_empty() else vertices.size()
			var expanded=[]
			for i in range(0,count,3):
				var triangle=[]
				for j in 3: triangle.append(vertex(arrays,int(ids[i+j]) if ids!=null and not ids.is_empty() else i+j))
				split(triangle,transform,rod.scale.y,expanded)
			rows.append({"vertices":expanded,"material":original.surface_get_material(index)})
		# Deflection is exactly linear in load for each vertex. Both poses
		# share topology, UVs and the original material. Morph the instance
		# instead of rebuilding and uploading the pipe on every movement.
		var mesh=ArrayMesh.new()
		mesh.add_blend_shape("Bow")
		mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for row in rows:
			var rest=section(row,transform,rod.scale,0.)
			var bowed=section(row,transform,rod.scale,MAX_BEND)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rest,[bowed])
			mesh.surface_set_material(mesh.get_surface_count()-1,row.material)
		node.mesh=mesh
		surfaces.append({"node":node,"transform":transform,"scale":rod.scale})
	apply(0)
	return rod
func relative_transform(node: Node3D,rod: Node3D) -> Transform3D:
	var result=node.transform; var parent=node.get_parent()
	while parent!=rod:
		result=parent.transform*result; parent=parent.get_parent()
	return result
func vertex(arrays: Array,index: int) -> Dictionary:
	var row={"p":arrays[Mesh.ARRAY_VERTEX][index]}
	for pair in [["n",Mesh.ARRAY_NORMAL],["uv",Mesh.ARRAY_TEX_UV],["uv2",Mesh.ARRAY_TEX_UV2],["color",Mesh.ARRAY_COLOR]]:
		if arrays[pair[1]]!=null and not arrays[pair[1]].is_empty(): row[pair[0]]=arrays[pair[1]][index]
	var tangents=arrays[Mesh.ARRAY_TANGENT]
	if tangents!=null and not tangents.is_empty(): row.tangent=Vector4(tangents[index*4],tangents[index*4+1],tangents[index*4+2],tangents[index*4+3])
	return row
func midpoint(a: Dictionary,b: Dictionary) -> Dictionary:
	var row={}
	for key in a: row[key]=a[key].lerp(b[key],.5)
	if row.has("n"): row.n=row.n.normalized()
	return row
func split(triangle: Array,transform: Transform3D,scale_y: float,result: Array):
	var spans=[]
	for i in 3: spans.append(absf((transform*triangle[i].p).y-(transform*triangle[(i+1)%3].p).y)*scale_y)
	var span=spans.max()
	if span<=1.1/12.0:
		result.append_array(triangle); return
	var edge=spans.find(span); var a=triangle[edge]; var b=triangle[(edge+1)%3]; var other=triangle[(edge+2)%3]; var middle=midpoint(a,b)
	split([a,middle,other],transform,scale_y,result); split([middle,b,other],transform,scale_y,result)
func section(row,transform: Transform3D,scale: Vector3,bend: float) -> Array:
	var inverse=transform.affine_inverse()
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array()
	var sample=row.vertices[0]
	for pair in [["n",Mesh.ARRAY_NORMAL],["uv",Mesh.ARRAY_TEX_UV],["uv2",Mesh.ARRAY_TEX_UV2],["color",Mesh.ARRAY_COLOR],["tangent",Mesh.ARRAY_TANGENT]]:
		if not sample.has(pair[0]) or (bend>0. and pair[0] not in ["n","tangent"]): continue
		match pair[0]:
			"n": arrays[pair[1]]=PackedVector3Array()
			"uv","uv2": arrays[pair[1]]=PackedVector2Array()
			"color": arrays[pair[1]]=PackedColorArray()
			"tangent": arrays[pair[1]]=PackedFloat32Array()
	for item in row.vertices:
		var point: Vector3=transform*item.p
		var t=clampf(point.y*scale.y/half_length,-1,1)
		# A smooth bow with zero displacement and slope at both supports.
		point.x+=bend*(1-t*t)*(1-t*t)/scale.x
		arrays[Mesh.ARRAY_VERTEX].append(inverse*point)
		var slope=-4*bend*t*(1-t*t)*scale.y/(half_length*scale.x)
		if item.has("n"):
			var normal: Vector3=transform.basis.inverse().transposed()*item.n
			normal.y-=slope*normal.x
			arrays[Mesh.ARRAY_NORMAL].append((transform.basis.transposed()*normal).normalized())
		for pair in [["uv",Mesh.ARRAY_TEX_UV],["uv2",Mesh.ARRAY_TEX_UV2],["color",Mesh.ARRAY_COLOR]]:
			if bend<=0. and item.has(pair[0]): arrays[pair[1]].append(item[pair[0]])
		if item.has("tangent"):
			var tangent: Vector3=transform.basis*Vector3(item.tangent.x,item.tangent.y,item.tangent.z)
			tangent.x+=slope*tangent.y; tangent=(inverse.basis*tangent).normalized()
			arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,item.tangent.w]))
	return arrays

func apply(bend: float):
	bend=clampf(bend,0.,MAX_BEND)
	if absf(bend-last_bend)<.00025: return
	last_bend=bend
	for surface in surfaces:
		surface.node.set_blend_shape_value(0,bend/MAX_BEND)
