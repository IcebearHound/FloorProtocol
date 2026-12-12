extends RefCounted
## Collision rebuilt only for the clipped side entrance, retaining the facade.
func collision_for(mesh: MeshInstance3D):
	mesh.create_trimesh_collision()

static func split(poly: Array,axis: int,bound: float,sign_: float) -> Array:
	var inside=[]; var outside=[]
	for i in poly.size():
		var a: Vector3=poly[i]; var b: Vector3=poly[(i+1)%poly.size()]
		var da=(a[axis]-bound)*sign_; var db=(b[axis]-bound)*sign_
		(inside if da>=0 else outside).append(a)
		if (da>=0)!=(db>=0):
			var at=a.lerp(b,da/(da-db)); inside.append(at); outside.append(at)
	return [inside,outside]

static func connect_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	if map.has_meta("security_side_navigation"): return
	map.set_meta("security_side_navigation",true)
	var booth=map.get_node("Buildings/SecurityBooth"); var region=map.get_node("Navigation")
	var nav: NavigationMesh=region.navigation_mesh.duplicate()
	var vertices=nav.vertices; var polygons=[]; var indices={}
	for i in vertices.size(): indices[vertices[i]]=i
	var offset=map.to_local(booth.global_position)
	# Remove the baked crossing through the now-fixed front glass without
	# changing the rest of the district's baked navigation or shared resource.
	var cut=Rect2(offset.x-3.7,offset.z+2.65,2.4,.95)
	for i in nav.get_polygon_count():
		var polygon=nav.get_polygon(i); var poly=[]; var bounds=AABB(vertices[polygon[0]],Vector3.ZERO)
		for index in polygon: poly.append(vertices[index]); bounds=bounds.expand(vertices[index])
		if bounds.position.y>1 or not Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z).intersects(cut):
			polygons.append(polygon); continue
		for plane in [[0,cut.position.x,1],[0,cut.end.x,-1],[2,cut.position.y,1],[2,cut.end.y,-1]]:
			if poly.size()<3: break
			var parts=split(poly,plane[0],plane[1],plane[2]); poly=parts[0]
			if parts[1].size()<3: continue
			var fragment=PackedInt32Array()
			for at in parts[1]:
				if not indices.has(at): indices[at]=vertices.size(); vertices.append(at)
				fragment.append(indices[at])
			polygons.append(fragment)
	nav.clear_polygons(); nav.vertices=vertices
	for polygon in polygons: nav.add_polygon(polygon)
	region.navigation_mesh=nav
	# Like the district's baked house entrances, routes include the doorway;
	# the physical door interaction handles opening before actors cross it.
	var link=NavigationLink3D.new(); link.name="SideEntryPassage"; booth.add_child(link)
	link.start_position=Vector3(-3.8,.2,.905); link.end_position=Vector3(-2.4,.2,1.35)
	link.bidirectional=true; link.set_navigation_map(region.neighborhood_map)
