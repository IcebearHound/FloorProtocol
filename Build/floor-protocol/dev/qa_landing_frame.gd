extends SceneTree
## CPU-only: sample A02's original triangle data in metres before building
## tree queries. Rounding the 1:100 import before transform loses millimetres.
const Frame=preload("res://scripts/campaign/landing_frame.gd")
const LAYER=1<<19
const V6=Vector3(-11.205,0,-24.165)
const SHAFT=Vector3(-11.912047,.4774673,-27.938845)
const V8_SHIFT=Vector3(5-SHAFT.x,0,-24-SHAFT.z)
var failures=0

func _initialize():
	call_deferred("run")

func check(valid: bool,message: String):
	if not valid:
		push_error(message)
		failures+=1

func add_faces(points: PackedVector3Array,mesh: Mesh,pose: Transform3D):
	for i in mesh.get_surface_count():
		var data=mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array=pose*data[Mesh.ARRAY_VERTEX]
		if data[Mesh.ARRAY_INDEX]==null:
			points.append_array(vertices)
		else:
			for j in data[Mesh.ARRAY_INDEX]: points.append(vertices[j])

func tree(points: PackedVector3Array) -> TriangleMesh:
	var result=TriangleMesh.new()
	check(result.create_from_faces(points),"stair geometry")
	return result

func check_photo(photo: MeshInstance3D,mat: Material):
	check(photo.material_override==mat and photo.layers==LAYER,"retains caller's emulsion and mask")
	check(photo.get_child_count()==1 and photo.get_child(0) is MeshInstance3D and photo.get_child(0).get_child_count()==0,"only trim, no interactions")
	var mesh=photo.mesh
	check(mesh is QuadMesh and absf(mesh.size.aspect()-1.5)<.0001 and mesh.size.x>.88,"uncropped print at landing scale")
	var data=mesh.surface_get_arrays(0)
	for i in 4:
		var p: Vector3=data[Mesh.ARRAY_VERTEX][i]
		var uv=Vector2(.5+p.x/mesh.size.x,.5-p.y/mesh.size.y)
		check(uv.distance_to(data[Mesh.ARRAY_TEX_UV][i])<.0001 and data[Mesh.ARRAY_NORMAL][i].z>.999,"upright image, +Z outward")
	var trim=photo.get_child(0)
	check(trim.layers==LAYER and trim.mesh.get_surface_count()<=4,"one batch per finish")
	for i in trim.mesh.get_surface_count():
		var finish=trim.get_active_material(i)
		check(not finish.emission_enabled and finish.shading_mode==BaseMaterial3D.SHADING_MODE_PER_PIXEL,"lit finish")

func check_view(key: String,foot: Vector3,stairs: TriangleMesh,blockers: TriangleMesh,pose: Transform3D,paper: Mesh):
	var hit=stairs.intersect_segment(foot+Vector3.UP*.2,foot-Vector3.UP*.2)
	if hit.is_empty():
		check(false,"missing tread at "+key)
		return
	var eye: Vector3=hit.position+Vector3.UP*1.64
	var local_eye=pose.affine_inverse()*eye
	var facing=(pose.origin-eye).normalized()
	# Same downward pitch and default 79 degree vertical FOV as walk_downstairs.
	if key in ["upper","descent"]: facing=Vector3(-cos(.15),-sin(.15),0)
	var view=Basis.looking_at(facing,Vector3.UP).inverse()
	var focal=450./tan(deg_to_rad(79.)*.5)
	var bounds=Rect2()
	var first=true
	for p in paper.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var corner=pose*p
		check(blockers.intersect_segment(eye,corner).is_empty(),key+" clear to full image")
		var q=view*(corner-eye)
		var screen=Vector2(720,450)+Vector2(q.x,-q.y)*focal/(-q.z)
		bounds=Rect2(screen,Vector2.ZERO) if first else bounds.expand(screen)
		first=false
	check(Rect2(0,0,1440,900).encloses(bounds),key+" in view")
	if key=="descent": check(bounds.size.x>275.,"photo resolves on ordinary descent")
	print("LANDING_VIEW ",key," eye in print space ",local_eye," az=",rad_to_deg(atan2(local_eye.x,local_eye.z))," rect=",bounds)

func survey(version: String,visual: Node3D,home: Node3D,photo: MeshInstance3D):
	var pose=home.transform*photo.transform
	var trim=photo.get_child(0)
	var casing=pose*trim.transform
	var steps=PackedVector3Array()
	var walls=PackedVector3Array()
	var faces=PackedVector3Array()
	var sweep=AABB(Vector3(-2.48,2.1,0),Vector3(3.65,3.5,2.06))
	# Keep even the original full-height banister: shared_home only lowers it.
	for part in visual.get_children():
		if not part is MeshInstance3D or not sweep.intersects(part.transform*part.mesh.get_aabb()): continue
		var world=visual.transform*part.transform
		add_faces(faces,part.mesh,world)
		if part.name in ["Ladders","Ladders_01"]: add_faces(steps,part.mesh,world)
		if part.name=="Home_004": add_faces(walls,part.mesh,world)
	add_faces(faces,trim.mesh,casing)
	var wall=tree(walls)
	var wood=trim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var contact=0
	var min_gap=INF
	var max_gap=-INF
	var lowest=INF
	for v in wood:
		var at=casing*v
		lowest=minf(lowest,at.y)
		if v.z>-.021: continue
		var n=pose.basis.z
		var support=wall.intersect_segment(at+n*.01,at-n*.01)
		if support.is_empty(): continue
		var gap=n.dot(at-support.position)*1000.
		min_gap=minf(min_gap,gap)
		max_gap=maxf(max_gap,gap)
		contact+=1
	var rail=visual.get_node("Frame")
	var rise=lowest-(visual.transform*rail.transform*rail.mesh.get_aabb()).end.y
	check(contact==8 and min_gap>=0 and max_gap<.75,"both ends of all four rails sit on plaster")
	check(rise>.12 and rise<.28,"clear of wall trim at eye level")
	print("LANDING_SUPPORT ",version," rails=",contact," gap_mm=",Vector2(min_gap,max_gap)," rise=",rise)
	var stair_tree=tree(steps)
	var blockers=tree(faces)
	check_view("upper",visual.position+Vector3(.74,3.61,1.454),stair_tree,blockers,pose,photo.mesh)
	check_view("descent",visual.position+Vector3(-.67,2.57,1.454),stair_tree,blockers,pose,photo.mesh)
	check_view("turn",visual.position+Vector3(-1.49,2.15,.95),stair_tree,blockers,pose,photo.mesh)
	check_view("ascent",visual.position+Vector3(-.94,1.94,.172),stair_tree,blockers,pose,photo.mesh)

func run():
	var visual=load("res://huaiyin_v6/map/prefabs/house.tscn").instantiate()
	var home=Node3D.new()
	var room=Node3D.new()
	home.add_child(room)
	var emulsion=StandardMaterial3D.new()
	var photo=Frame.hang(room,LAYER,emulsion)
	check(photo.get_parent()==room,"direct child of HomeMemory")
	check_photo(photo,emulsion)
	# build_huaiyin_v6.house creates HouseA at visual.position, then compact_v8_layout
	# applies the same bathroom shaft translation to both siblings.
	visual.position=V6
	home.position=visual.position
	survey("V6",visual,home,photo)
	visual.position+=V8_SHIFT
	home.position+=V8_SHIFT
	survey("V8",visual,home,photo)
	home.free()
	visual.free()
	print("LANDING_FRAME failures=",failures)
	quit(1 if failures else 0)
