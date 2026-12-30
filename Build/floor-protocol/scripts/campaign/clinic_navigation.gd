extends RefCounted
## Replace only the connected interior of B01 in the final district mesh.
## Do this after the larger street/lodging loads and booth door clipping.
const SURVEY=preload("res://assets/clinic_2013/survey.tres")

static func connect_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("clinic_navigation"): return
	var b=map.get_node_or_null("Buildings/B01")
	if not b or not b.has_node("Clinic2013"): return
	var region=map.get_node("Navigation")
	var nav: NavigationMesh=region.navigation_mesh.duplicate()
	var to_region: Transform3D=region.global_transform.affine_inverse()*b.global_transform
	var local=to_region.affine_inverse()
	var vertices=nav.vertices
	var outside: Array[PackedInt32Array]=[]
	var removed={}
	for i in nav.get_polygon_count():
		var poly=nav.get_polygon(i)
		var centre=Vector3.ZERO
		for j in poly: centre+=vertices[j]
		centre=local*(centre/poly.size())
		if absf(centre.x)<11.9 and absf(centre.z)<10. and centre.y>-.2 and centre.y<8.9:
			for j in poly: removed[j]=true
		else: outside.append(poly)
	var shared={}
	for poly in outside:
		for j in poly:
			if removed.has(j): shared[j]=local*vertices[j]
	# The new pair at the mouth uses the actual street indices, not a
	# second coincident edge and not a teleport link across the threshold.
	var points: PackedVector3Array=SURVEY.get_meta("vertices")
	var indices=PackedInt32Array()
	for i in 2:
		for index in shared:
			if shared[index].distance_to(points[i])<.12: indices.append(index)
	if shared.size()!=2 or indices.size()!=2 or indices[0]==indices[1]:
		push_error("B01: the two surveyed hospital ramp vertices have changed.")
		return
	for i in range(2,points.size()):
		indices.append(vertices.size())
		vertices.append(to_region*points[i])
	nav.clear_polygons()
	nav.vertices=vertices
	for poly in outside: nav.add_polygon(poly)
	var triangles: PackedInt32Array=SURVEY.get_meta("triangles")
	for i in range(0,triangles.size(),3):
		nav.add_polygon(PackedInt32Array([indices[triangles[i]],indices[triangles[i+1]],indices[triangles[i+2]]]))
	region.navigation_mesh=nav
	map.set_meta("clinic_navigation",triangles.size()/3)
