extends RefCounted

static var entries: Array=[]
static var profile_cache={}

static func catalog() -> Array:
	if entries.is_empty():
		entries=JSON.parse_string(FileAccess.get_file_as_string("res://assets/library/manifest.json")).get("characters",[])
	return entries

static func pool(kind: String) -> Array:
	if kind=="staff": return employees()
	return catalog().filter(func(item): return item.kind==kind)

static func employees() -> Array:
	return catalog().filter(func(item): return item.kind=="staff" and item.key.begins_with("cast/psx/") and not "_HM" in item.key and not item.key.ends_with("Character_Female_01")).slice(0,81)

# Full model keys, not positions in the staff sheet. The first four photos
# are just two uniforms with different faces. Use visibly different clothes
# even when the entire eight-person crew picks the same post.
const POSTS=["Male_37","17_Police","21_Female_Firefighter","20_Female_Police"]
const RELIEF=["Female_04","08","35_Female","Male_34","Female_15","30_Female","12","Male_36"]
const PREFIX="cast/psx/Character_"

static func uniform(role: int) -> String:
	return PREFIX+POSTS[clampi(role,0,POSTS.size()-1)]

static func seat_skin(role: int,requested: String,used: Array) -> String:
	if requested not in used and allowed(requested): return requested
	var preferred=uniform(role)
	if preferred not in used and allowed(preferred): return preferred
	for code in RELIEF:
		if PREFIX+code not in used and allowed(PREFIX+code): return PREFIX+code
	for entry in employees():
		if entry.key not in used: return entry.key
	return preferred

static func allowed(key: String,kind: String="staff") -> bool:
	for item in employees() if kind=="staff" else catalog():
		if item.key==key and item.kind==kind: return true
	return false

# Imported bind-pose mesh bounds can be sideways even when the skinned body is
# upright. Evaluate the skin once so normalization follows the rendered body.
static func posed_bounds(node: Node,root: Node3D) -> AABB:
	var result=AABB()
	if node is MeshInstance3D and node.mesh:
		var skeleton=node.get_node_or_null(node.skeleton) as Skeleton3D
		var inverse=root.global_transform.affine_inverse()
		var mesh_transform=inverse*node.global_transform
		for surface in range(node.mesh.get_surface_count()):
			var arrays=node.mesh.surface_get_arrays(surface)
			if arrays.is_empty(): continue
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			var bones=arrays[Mesh.ARRAY_BONES]
			var weights=arrays[Mesh.ARRAY_WEIGHTS]
			var transforms: Array=[]
			if skeleton and node.skin and bones!=null and weights!=null:
				for bind in range(node.skin.get_bind_count()):
					var index=node.skin.get_bind_bone(bind)
					if index<0: index=skeleton.find_bone(node.skin.get_bind_name(bind))
					transforms.append(inverse*skeleton.global_transform*skeleton.get_bone_global_pose(index)*node.skin.get_bind_pose(bind) if index>=0 else inverse*node.global_transform)
			var count=vertices.size()
			var stride=int(bones.size()/maxi(1,count)) if bones!=null else 0
			for i in range(count):
				var point=mesh_transform*vertices[i]
				if not transforms.is_empty() and stride>0:
					point=Vector3.ZERO
					for j in range(stride):
						var b=bones[i*stride+j]
						if b>=0 and b<transforms.size(): point+=(transforms[b]*vertices[i])*weights[i*stride+j]
				var tiny=AABB(point,Vector3(.0001,.0001,.0001))
				result=tiny if result.size==Vector3.ZERO else result.merge(tiny)
	for child in node.get_children():
		var child_box=posed_bounds(child,root)
		if child_box.size!=Vector3.ZERO: result=child_box if result.size==Vector3.ZERO else result.merge(child_box)
	return result

static func has_skeleton(node: Node) -> bool:
	if node is Skeleton3D: return true
	for child in node.get_children():
		if has_skeleton(child): return true
	return false

static func fit(model: Node3D,key: String,height: float=1.82):
	if key.begins_with("cast/juggernaut/") or (key.begins_with("cast/psx/Character_Monster") and not has_skeleton(model)): model.rotation.y=-PI/2
	if not profile_cache.has(key): profile_cache[key]=posed_bounds(model,model.get_parent())
	var b: AABB=profile_cache[key]
	var factor=minf(height/maxf(.01,b.size.y),(2.4 if height>1.9 else 1.6)/maxf(.01,maxf(b.size.x,b.size.z)))
	model.scale*=factor
	model.position=model.position*factor-Vector3(b.get_center().x,b.position.y,b.get_center().z)*factor

static func display_name(key: String) -> String:
	for item in catalog():
		if item.key==key: return item.label
	return "职业默认外观"
