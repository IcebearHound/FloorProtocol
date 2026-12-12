extends SceneTree
## Offline bake: weld triangle seams, split disconnected authored rods, then
## fit an oriented box to each part. Never enclose an entire lattice leaf.
const Gate=preload("res://scripts/campaign/compound_gate_collision.gd")
func _initialize(): call_deferred("run")
func find(parent: Array,index: int) -> int:
	while parent[index]!=index:
		parent[index]=parent[parent[index]]; index=parent[index]
	return index
func box_piece(points: PackedVector3Array) -> Dictionary:
	var mean=Vector3.ZERO
	for point in points: mean+=point
	mean/=points.size()
	var cov=[[0.0,0.0,0.0],[0.0,0.0,0.0],[0.0,0.0,0.0]]
	for point in points:
		var delta=point-mean
		for i in 3:
			for j in 3: cov[i][j]+=delta[i]*delta[j]
	var axes=Basis.IDENTITY
	# Jacobi diagonalization of the symmetric covariance matrix gives the
	# principal axes even for short posts and mirrored diagonal rods.
	for iteration in 24:
		var a=0; var b=1
		for pair in [[0,2],[1,2]]:
			if absf(cov[pair[0]][pair[1]])>absf(cov[a][b]): a=pair[0]; b=pair[1]
		if absf(cov[a][b])<1e-12: break
		var theta=.5*atan2(2*cov[a][b],cov[b][b]-cov[a][a])
		var c=cos(theta); var s=sin(theta)
		var rotation=Basis.IDENTITY
		rotation[a][a]=c; rotation[b][b]=c; rotation[a][b]=-s; rotation[b][a]=s
		var matrix=Basis(Vector3(cov[0][0],cov[1][0],cov[2][0]),Vector3(cov[0][1],cov[1][1],cov[2][1]),Vector3(cov[0][2],cov[1][2],cov[2][2]))
		matrix=rotation.transposed()*matrix*rotation; axes=axes*rotation
		for i in 3:
			for j in 3: cov[i][j]=matrix[j][i]
	var bounds=AABB(axes.transposed()*(points[0]-mean),Vector3.ZERO)
	for point in points: bounds=bounds.expand(axes.transposed()*(point-mean))
	var shape=BoxShape3D.new(); shape.size=bounds.size.max(Vector3.ONE*.0001)
	return {"shape":shape,"transform":Transform3D(axes,mean+axes*bounds.get_center())}
func run():
	var package=load("res://scenes/neighborhood/huaiyin_v6_package.res")
	var shell=package.shell.instantiate()
	root.add_child(shell)
	var cache=load("res://scripts/campaign/geometry_cut_cache.gd").new()
	var rows=[]; var total_boxes=0; var total_triangles=0
	cache.entries["schema"]=Gate.SCHEMA
	for entrance in shell.get_node("CompoundGates").get_children():
		for node in entrance.find_children("*","CollisionShape3D",true,false):
			if not node.shape is ConcavePolygonShape3D: continue
			var faces=node.shape.get_faces()
			var id=Gate.key(node.shape)
			if cache.entries.has(id): continue
			var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			# Weld microscopic seams in the imported collision triangles before
			# simplifying; otherwise every disconnected bevel becomes a border.
			for vertex in faces: st.add_vertex(vertex.snapped(Vector3.ONE*.00001))
			st.index()
			var arrays=st.commit_to_arrays(); var vertices=arrays[Mesh.ARRAY_VERTEX]
			var indices=arrays[Mesh.ARRAY_INDEX]; var parents=[]
			for i in vertices.size(): parents.append(i)
			for i in range(0,indices.size(),3):
				for j in [1,2]: parents[find(parents,indices[i+j])]=find(parents,indices[i])
			var groups={}
			for i in vertices.size():
				var group=find(parents,i)
				if not groups.has(group): groups[group]=PackedVector3Array()
				groups[group].append(vertices[i])
			var shapes=[]
			for points in groups.values(): shapes.append(box_piece(points))
			if shapes.is_empty(): push_error("Empty gate collider bake"); shell.free(); quit(1); return
			cache.entries[id]=shapes
			total_boxes+=shapes.size(); total_triangles+=faces.size()/3
			rows.append({"node":str(shell.get_path_to(node)),"triangles":faces.size()/3,"boxes":shapes.size()})
	if rows.is_empty(): push_error("No authored gate colliders found"); shell.free(); quit(1); return
	var result=ResourceSaver.save(cache,Gate.PATH,ResourceSaver.FLAG_COMPRESS)
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		FileAccess.open(output.path_join("bake.json"),FileAccess.WRITE).store_string(JSON.stringify(rows,"\t"))
	print("GATE_COLLISION_BUILT entries=",rows.size()," triangles=",total_triangles," boxes=",total_boxes," result=",result)
	shell.free(); quit(0 if result==OK else 1)
