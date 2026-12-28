extends RefCounted
## Only the old v6 lawn/paving module: nine coplanar metre squares and
## four straight skirts. Its material samples world XZ, never a UV seam.
## Keep one top, four sides and the open underside for every actual site.
const COAT=preload("res://huaiyin_v6/map/ground_surface.gdshader")
const SITE=AABB(Vector3(-1.5,-.15,-1.5),Vector3(3.,.15,3.))
const NORMALS=[Vector3.UP,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]

static func matches(source: ArrayMesh) -> bool:
	if source.get_surface_count()!=1 or source.surface_get_array_index_len(0)!=126: return false
	var bounds=source.get_aabb()
	if bounds.position.distance_to(SITE.position)>.00001 or bounds.size.distance_to(SITE.size)>.00001: return false
	var points=source.get_faces()
	var areas=[0.,0.,0.,0.,0.]
	for i in range(0,points.size(),3):
		var a=points[i]
		var cross=(points[i+2]-a).cross(points[i+1]-a)
		var height=cross.length()
		if height<.0001: return false
		var axis=0
		if cross.y<height*.9999:
			if absf(cross.x)>absf(cross.z): axis=1 if cross.x<0 else 2
			else: axis=3 if cross.z<0 else 4
		var n: Vector3=NORMALS[axis]
		if cross.dot(n)<.9999*height: return false
		for j in 3:
			if absf(n.dot(points[i+j])-(0. if axis==0 else 1.5))>.00001: return false
		areas[axis]+=height*.5
	for i in 5:
		if absf(areas[i]-(9. if i==0 else .45))>.001: return false
	return true

static func press(source: ArrayMesh) -> ArrayMesh:
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in NORMALS.size():
		var n: Vector3=NORMALS[i]
		var center=Vector3.ZERO if i==0 else n*1.5+Vector3.DOWN*.075
		var half=Vector3.FORWARD*1.5 if i==0 else Vector3.UP*.075
		var across=half.normalized().cross(n)*1.5
		tool.set_normal(n)
		for point in [center-across-half,center-across+half,center+across+half,center+across-half]:
			tool.add_vertex(point)
		for k in [0,1,2,0,2,3]: tool.add_index(i*4+k)
	var form=tool.commit()
	form.custom_aabb=source.get_aabb()
	form.resource_name="GroundSlab"
	form.set_meta("source_tile",source)
	return form

static func fit(node: MultiMeshInstance3D,shapes: Dictionary) -> int:
	var mat=node.material_override as ShaderMaterial
	if not mat or mat.shader!=COAT or mat.next_pass or node.material_overlay: return 0
	var cells=node.multimesh
	if not cells or not cells.mesh is ArrayMesh or cells.visible_instance_count!=-1: return 0
	var source=cells.mesh
	if not shapes.has(source): shapes[source]=press(source) if matches(source) else null
	if not shapes[source]: return 0
	# Source instances and inactive visibility cells may be shared across maps.
	# Duplicate only the selected batch; don't edit the imported array in place.
	node.multimesh=preload("res://scripts/campaign/city_detail_batches.gd").variant(cells,shapes[source],cells.buffer)
	return cells.instance_count
