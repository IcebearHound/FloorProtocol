extends SceneTree
## Run with the project's pinned editor, --script res://dev/bake_park_lodges.gd.
## Collect both outputs from FLOOR_PROTOCOL_QA_DIR and install together under
## scenes/neighborhood/ and assets/ respectively. No original map is repacked.
const Boarding=preload("res://dev/lodge_boarding.gd")
const Nursery=preload("res://dev/lodge_nursery.gd")
const BASE="res://assets/huaiyin-v6-navigation-garden.res"
const AREA=Rect2(-54.,15.,13.,13.)
const CLEARANCE=.35
const GRID=.05

func _initialize(): run.call_deferred()

func run():
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or not DirAccess.dir_exists_absolute(output): quit(2); return
	var lodges=Node3D.new()
	lodges.name="ParkLodges"
	Boarding.new().build(lodges)
	Nursery.new().build(lodges)
	var cuts=[]
	var surfaces=0; var triangles=0
	for node in lodges.find_children("*","",true,false):
		node.owner=lodges
		if node is MeshInstance3D:
			surfaces+=node.mesh.get_surface_count()
			for i in node.mesh.get_surface_count(): triangles+=node.mesh.surface_get_array_index_len(i)/3
		if not node is CollisionShape3D: continue
		var shape=node.shape as BoxShape3D
		var box=node.get_parent().get_parent().transform*node.transform*AABB(-shape.size*.5,shape.size)
		# A sloped roof keeps the rain out but is not a walking obstacle.
		if box.position.y>2.: continue
		var rect=Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(CLEARANCE)
		# Round outwards, so millimetre differences in trim thickness don't
		# generate multiple edges in the same navigation raster cell.
		var start=(rect.position/GRID).floor()*GRID
		rect=Rect2(start,(rect.end/GRID).ceil()*GRID-start)
		if not AREA.encloses(rect):
			push_error("Check clearance at "+str(lodges.get_path_to(node))); lodges.free(); quit(1); return
		merge_cut(cuts,rect)
	var nav=carve(load(BASE),cuts)
	var scene=PackedScene.new()
	var ok=nav!=null and scene.pack(lodges)==OK
	lodges.free()
	if ok:
		ok=ResourceSaver.save(scene,output.path_join("park_lodges.scn"),ResourceSaver.FLAG_COMPRESS)==OK
		ok=ok and ResourceSaver.save(nav,output.path_join("huaiyin-v6-navigation-lodges.res"),ResourceSaver.FLAG_COMPRESS)==OK
	print("PARK_BAKE ok=",ok," cuts=",cuts.size()," surfaces=",surfaces," triangles=",triangles)
	quit(0 if ok else 1)

func merge_cut(cuts: Array,rect: Rect2):
	var poly=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	for i in range(cuts.size()-1,-1,-1):
		var joined=Geometry2D.merge_polygons(cuts[i],poly)
		if joined.size()==1:
			poly=joined[0]
			cuts.remove_at(i)
	cuts.append(poly)

func unchanged(original: PackedVector2Array,fragments: Array) -> bool:
	if fragments.size()!=1 or fragments[0].size()!=original.size(): return false
	# The clipper may cycle the same vertices and quantises their coordinates.
	for p in original:
		var matched=false
		for q in fragments[0]:
			if p.distance_to(q)<.0001: matched=true; break
		if not matched: return false
	return true

func vertex_id(at: Vector3,face: PackedInt32Array,vertices: PackedVector3Array,added: Dictionary,weld: float) -> int:
	# A footprint can just graze a diagonal of the original triangulation.
	# Weld both halves of that cut to one vertex, not a sub-cell sliver.
	for id in face:
		if vertices[id].distance_to(at)<weld: return id
	for point in added:
		if point.distance_to(at)<weld: return added[point]
	added[at]=vertices.size()
	vertices.append(at)
	return added[at]

func carve(source: NavigationMesh,cuts: Array) -> NavigationMesh:
	# Clip only the flat plaza. Keep all other faces, every resident route,
	# and the original agent, cell and storey settings verbatim.
	var mesh=source.duplicate() as NavigationMesh
	var vertices=source.vertices
	var added={}
	var weld=mesh.cell_size*ProjectSettings.get_setting("navigation/3d/merge_rasterizer_cell_scale")*sqrt(2.)
	mesh.clear_polygons()
	for i in source.get_polygon_count():
		var face=source.get_polygon(i)
		var v=vertices[face[0]]
		var bounds=AABB(v,Vector3.ZERO)
		for j in face: bounds=bounds.expand(vertices[j])
		if not AREA.intersects(Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)) or absf(v.y-.2)>.01:
			mesh.add_polygon(face)
			continue
		var original=PackedVector2Array()
		for j in face: original.append(Vector2(vertices[j].x,vertices[j].z))
		var fragments=[original]
		for cut in cuts:
			var parts=[]
			for poly in fragments: parts.append_array(Geometry2D.clip_polygons(poly,cut))
			fragments=parts
		if unchanged(original,fragments):
			mesh.add_polygon(face)
			continue
		if bounds.size.y>.001:
			push_error("Unexpected change to a sloped face"); return null
		for poly in fragments:
			# Each connected footprint crosses an existing triangle edge.
			# Never fill a hole silently if a future layout moves a wall.
			if Geometry2D.is_polygon_clockwise(poly):
				push_error("Footprint enclosed inside face "+str(i)); return null
			var triangles=Geometry2D.triangulate_polygon(poly)
			if triangles.is_empty(): return null
			for t in range(0,triangles.size(),3):
				var ids=PackedInt32Array()
				for k in range(t,t+3):
					var p=poly[triangles[k]]
					var id=vertex_id(Vector3(p.x,v.y,p.y),face,vertices,added,weld)
					if id not in ids: ids.append(id)
				if ids.size()==3: mesh.add_polygon(ids)
	mesh.vertices=vertices
	print("PARK_NAV faces ",source.get_polygon_count()," -> ",mesh.get_polygon_count())
	return mesh
