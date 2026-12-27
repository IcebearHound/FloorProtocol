extends SceneTree
## Uses the same pinned Blender Python, anatomical source and surface stream
## as dev/cast/bind.gd. The game only loads the resulting Godot mesh library.
const Library=preload("res://scripts/asset_library.gd")
const Cast=preload("res://scripts/cast.gd")
const Binder=preload("res://dev/cast/bind.gd")
const DEST="res://assets/fieldwork/rain_drowned.res"
const KEYS=["cast/psx/Character_Monster_03","cast/wrapper/MonsterPSX"]
const PARTS=["Torso","Wax","Waterlogged","Fingers","Bindings"]
var folder=ProjectSettings.globalize_path("user://rain-guest-"+str(OS.get_process_id()))
var rest=Transform3D.IDENTITY

func _initialize(): bake.call_deferred()

func collect(key: String) -> Dictionary:
	var stand=Node3D.new()
	root.add_child(stand)
	var model=Library.new().instantiate(key)
	stand.add_child(model)
	Cast.fit(model,key,1.93)
	var node=model.find_children("*","MeshInstance3D",true,false)[0]
	var data=node.mesh.surface_get_arrays(0)
	var f=data[Mesh.ARRAY_INDEX]
	var src={"p":[],"uv":[],"tri":Array(f) if f!=null else range(data[Mesh.ARRAY_VERTEX].size())}
	var frame=node.global_transform
	if node.skin:
		var skeleton=node.get_node(node.skeleton) as Skeleton3D
		src["names"]=[]; src["joints"]=[]
		src["binds"]=Array(data[Mesh.ARRAY_BONES])
		src["w"]=Array(data[Mesh.ARRAY_WEIGHTS])
		for index in node.skin.get_bind_count():
			var id=node.skin.get_bind_bone(index)
			if id<0: id=skeleton.find_bone(node.skin.get_bind_name(index))
			var pose=skeleton.global_transform*skeleton.get_bone_global_rest(id)
			if index==0:
				frame=pose*node.skin.get_bind_pose(index)
				rest=frame.affine_inverse()
			var at=pose.origin*1000.
			src.names.append(skeleton.get_bone_name(id))
			src.joints.append([at.x,at.y,at.z])
	for v in data[Mesh.ARRAY_VERTEX]:
		var p=frame*v*1000.
		src.p.append([p.x,p.y,p.z])
	for uv in data[Mesh.ARRAY_TEX_UV]: src.uv.append([uv.x,uv.y])
	stand.free()
	return src

func prepare() -> bool:
	var python=OS.get_environment("FLOOR_CAST_PYTHON")
	if python.is_empty():
		python=ProjectSettings.globalize_path("res://../tools/blender-4.5.9-windows-x64/4.5/python/bin/python.exe")
	if not FileAccess.file_exists(python):
		push_error("Set FLOOR_CAST_PYTHON to the Python bundled with Blender 4.5.9.")
		return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var input=FileAccess.open(folder.path_join("rest.json"),FileAccess.WRITE)
	if not input: return false
	input.store_string(JSON.stringify([collect(KEYS[0]),collect(KEYS[1])]))
	input.close()
	var messages=[]
	var result=OS.execute(python,["-B",ProjectSettings.globalize_path("res://dev/cast/rain_guests.py"),folder],messages,true)
	for lines in messages: print(lines)
	if result!=0: push_error("Rain fitting failed: "+"\n".join(messages))
	return result==0

# Keep the loaded convex supports, not the whole mesh, on the hot path.
# Inclined toe-off and heel strike need different vertices; sample several
# tangents at the sole and save their original multi-bone weights intact.
func supports(mesh: ArrayMesh) -> bool:
	var data=mesh.surface_get_arrays(0)
	var source=rest.affine_inverse()
	var soles=[{},{}]
	for i in data[Mesh.ARRAY_VERTEX].size():
		var point=source*data[Mesh.ARRAY_VERTEX][i]
		if point.y>.206: continue
		var foot=soles[0 if point.x>0. else 1]
		for x in [-.96,.0,.96]:
			for z in [-3.,-1.1,-.39,.0,.38,1.1,3.]:
				var axis=Vector3(x,1.,z)
				var h=point.dot(axis)
				if not foot.has(axis) or h<foot[axis].y: foot[axis]=Vector2(i,h)
	for side in 2:
		var unique={}
		for contact in soles[side].values():
			var i=int(contact.x)
			if unique.has(i): continue
			var binds=PackedInt32Array()
			var weights=PackedFloat32Array()
			for j in 8:
				var amount=data[Mesh.ARRAY_WEIGHTS][i*8+j]
				if amount<=0.: continue
				binds.append(data[Mesh.ARRAY_BONES][i*8+j])
				weights.append(amount)
			unique[i]={"vertex":data[Mesh.ARRAY_VERTEX][i],"binds":binds,"weights":weights}
		if unique.size()<3: return false
		mesh.set_meta("sole_%d"%side,unique.values())
	return true

func assemble() -> bool:
	var fits=FileAccess.open(folder.path_join("fitted.bin"),FileAccess.READ)
	if not fits: return false
	var library=MeshLibrary.new()
	var bind=Binder.new()
	for i in PARTS.size():
		var mesh=ArrayMesh.new()
		bind.add_surface(mesh,fits,rest if PARTS[i]=="Bindings" else Transform3D.IDENTITY,PARTS[i],null)
		var verts=mesh.surface_get_array_len(0)
		print("RAIN ",PARTS[i]," vertices ",verts," triangles ",mesh.surface_get_array_index_len(0)/3)
		if verts<=0 or not mesh.get_aabb().is_finite(): return false
		if PARTS[i]=="Bindings" and not supports(mesh): return false
		library.create_item(i)
		library.set_item_name(i,PARTS[i])
		library.set_item_mesh(i,mesh)
	if fits.get_position()!=fits.get_length(): return false
	fits.close()
	return ResourceSaver.save(library,DEST,ResourceSaver.FLAG_COMPRESS)==OK

func bake():
	var ok=prepare() and assemble()
	for file in ["rest.json","fitted.bin"]:
		var path=folder.path_join(file)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(folder): DirAccess.remove_absolute(folder)
	print("RAIN library: ",ok)
	quit(0 if ok else 1)
