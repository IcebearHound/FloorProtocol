extends SceneTree
## Convert the purchased Bikes v1.0 pack in memory. Only the fitted, compiled
## neighbourhood set is saved; the archive and its GLB never enter res://.
## --headless --path Build/floor-protocol --script res://dev/bake_watch_round.gd -- --bikes=<path>
const Detail=preload("res://dev/watch_round_fittings.gd")
const MeshKit=preload("res://scripts/campaign/route_objects.gd")
const OUTPUT="res://assets/rides/watch_round.scn"
const UTILITY="res://assets/rides/community_set.scn"
const ENTRY="GLB/Kodiak_Heritage.glb"
const PALETTE=["a42927","30383a","172024","211f20","d6d7c9","a7abad","777b78","9e998c","cad8cf","fff9cc","c62316","3c291f","e8ae38","1c1e1e","282928"]
var doc: Dictionary
var payload: PackedByteArray
var root_set=Node3D.new()

func _initialize():
	var status=assemble()
	root_set.free()
	if status!=OK: push_error("Watch round bake failed: "+error_string(status))
	quit(0 if status==OK else 1)

func assemble() -> Error:
	if "--utility" in OS.get_cmdline_user_args():
		root_set.name="WatchRound"
		preload("res://dev/utility_chassis.gd").build(root_set)
		return finish(UTILITY)
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bikes="): path=arg.trim_prefix("--bikes=")
	if path.is_empty(): return ERR_INVALID_PARAMETER
	var zip=ZIPReader.new()
	if zip.open(path)!=OK or not zip.file_exists(ENTRY): return ERR_FILE_NOT_FOUND
	var source=zip.read_file(ENTRY)
	zip.close()
	if source.size()<32 or source.decode_u32(0)!=0x46546c67 or source.decode_u32(4)!=2: return ERR_INVALID_DATA
	var end=20+source.decode_u32(12)
	doc=JSON.parse_string(source.slice(20,end).get_string_from_utf8())
	payload=source.slice(end+8)
	if doc.meshes.size()!=3 or doc.materials.size()!=PALETTE.size() or doc.meshes[0].name!="Kodiak_Heritage_Body": return ERR_INVALID_DATA
	root_set.name="WatchRound"
	var bike=Detail.part(root_set,"Motorcycle",Vector3.ZERO)
	var fork=Detail.part(bike,"Steering",Detail.PIVOT)
	var main=MeshKit.new()
	var steering=MeshKit.new()
	var lamp=MeshKit.new()
	var tail=MeshKit.new()
	for i in 3:
		var wheel=MeshKit.new()
		for surface in doc.meshes[i].primitives:
			var mat=int(surface.material)
			if mat==11 or mat==8 or mat==3: continue # refit saddle, bars, grips and optics
			var points=vectors(surface.attributes.POSITION)
			var normals=vectors(surface.attributes.NORMAL)
			var indices=index_data(surface.indices)
			if points.is_empty() or normals.size()!=points.size() or indices.is_empty(): return ERR_INVALID_DATA
			var color=Color(PALETTE[mat])
			var finish=MeshKit.METAL
			if mat in [2,13]: finish=MeshKit.PAINT
			elif mat in [0,9,10]: finish=MeshKit.GLAZE
			var vertex_map={}
			for j in range(0,indices.size(),3):
				var dest=wheel
				var pivot=Vector3.ZERO
				if i==0:
					var at=(points[indices[j]]+points[indices[j+1]]+points[indices[j+2]])/3.
					if at.y>1. or (mat==2 and ((at.z>-.12 and at.z<.09 and at.x<-.105 and at.y<.33) or (at.z<-.3 and at.z>-.37))): continue
					dest=main
					if mat==10: dest=tail
					elif mat==9: dest=lamp
					elif (mat in [2,4,5] and at.z<-.4) or (mat==0 and at.z<-.51): dest=steering
					if dest==steering or dest==lamp: pivot=Detail.PIVOT
				if not vertex_map.has(dest):
					dest.use(finish)
					vertex_map[dest]={}
				var remap=vertex_map[dest]
				# glTF is counterclockwise. Keep shared normals at hard edges
				# and only emit referenced vertices into the moving subassembly.
				for idx in [indices[j],indices[j+2],indices[j+1]]:
					if not remap.has(idx):
						remap[idx]=dest.count
						dest.point(points[idx]-pivot,normals[idx],color)
					dest.tool.add_index(remap[idx])
		if i!=0:
			var hub=wheel.mount(fork if i==1 else bike,"Front" if i==1 else "Rear",1,70.)
			var pos=doc.nodes[i].translation
			hub.position=Vector3(-pos[0],pos[1],-pos[2])-(Detail.PIVOT if i==1 else Vector3.ZERO)
	Detail.fit_cruiser(bike,fork,main,steering,lamp,tail)
	return finish(OUTPUT)

func finish(path: String) -> Error:
	Detail.balance_board(Detail.part(root_set,"Board",Vector3.ZERO))
	for child in root_set.find_children("*","Node",true,false): child.owner=root_set
	var scene=PackedScene.new()
	if scene.pack(root_set)!=OK: return ERR_CANT_CREATE
	var err=DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err!=OK: return err
	print("WATCH_ROUND ",root_set.find_children("*","MeshInstance3D",true,false).size()," assemblies")
	return ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)

func bytes(index: int) -> PackedByteArray:
	var a=doc.accessors[index]
	var view=doc.bufferViews[a.bufferView]
	var start=int(view.get("byteOffset",0))+int(a.get("byteOffset",0))
	return payload.slice(start,start+int(view.byteLength))

func vectors(index: int) -> PackedVector3Array:
	var a=doc.accessors[index]
	if a.type!="VEC3" or int(a.componentType)!=5126: return PackedVector3Array()
	var arr=bytes(index).to_float32_array()
	var out=PackedVector3Array()
	for i in range(0,arr.size(),3): out.append(Vector3(-arr[i],arr[i+1],-arr[i+2]))
	return out

func index_data(index: int) -> PackedInt32Array:
	var data=bytes(index)
	match int(doc.accessors[index].componentType):
		5125: return data.to_int32_array()
		5123:
			var result=PackedInt32Array()
			for i in range(0,data.size(),2): result.append(data.decode_u16(i))
			return result
	return PackedInt32Array()
