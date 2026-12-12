extends RefCounted
## Offline triangle clipping. Source assets remain untouched; UVs/normals are interpolated.
const CACHE_PATH="res://assets/neighborhood-cabinet-cuts.res"
const CACHE_VERSION=1
static var cache: Resource
static var cache_checked=false
static var record_cache=false
static var cache_hits=0
static var cache_misses=0
static var mesh_data={}
static var record_startup=false
static var startup_cuts={}
static var startup_geometry={}

static func forget_geometry(id: int):
	mesh_data.erase(id)

static func remember_geometry(mesh: Mesh,data: Dictionary):
	var id=mesh.get_instance_id()
	mesh_data[id]={"mesh":weakref(mesh),"arrays":data.arrays,"bytes":data.bytes}
	var invalidate=forget_geometry.bind(id)
	if not mesh.changed.is_connected(invalidate): mesh.changed.connect(invalidate)

static func geometry(mesh: Mesh) -> Dictionary:
	var id=mesh.get_instance_id()
	if mesh_data.has(id): return mesh_data[id]
	# Cached arrays must not keep discarded meshes alive across map changes.
	if mesh_data.size()>1024:
		for old in mesh_data.keys():
			if not is_instance_valid(mesh_data[old].mesh.get_ref()): mesh_data.erase(old)
	var data={"arrays":[],"bytes":[]}
	for s in mesh.get_surface_count():
		var arrays=mesh.surface_get_arrays(s)
		data.arrays.append(arrays); data.bytes.append(var_to_bytes(arrays))
	remember_geometry(mesh,data)
	return mesh_data[id]

static func cache_key(m: MeshInstance3D,box: AABB,keep_inside: bool,material_name: String,arrays: Array) -> String:
	# Include exact transforms: world-space clipping rounds differently even
	# when two objects differ only by translation. Never reuse an approximation.
	var names=[]
	if not material_name.is_empty():
		for s in m.mesh.get_surface_count(): names.append(m.get_active_material(s).resource_name)
	var context=HashingContext.new(); context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes([CACHE_VERSION,m.global_transform,box,keep_inside,material_name,names]))
	# Production callers pass the shared serialized buffers; the optional
	# array argument also supports independent cache invalidation verification.
	for surface in arrays: context.update(surface if surface is PackedByteArray else var_to_bytes(surface))
	return context.finish().hex_encode()

static func install(builder: Object,m: MeshInstance3D,baked: ArrayMesh,solid: bool,surfaces: PackedInt32Array=PackedInt32Array()):
	if baked.get_surface_count()==0:
		m.free(); return
	for child: Node in m.get_children():
		if child is StaticBody3D: child.free()
	m.mesh=baked
	var previous=m.get_meta("cut_surface_origins",PackedInt32Array())
	var origins=PackedInt32Array()
	for s in surfaces: origins.append(previous[s] if s<previous.size() else s)
	m.set_meta("cut_surface_origins",origins)
	for i: int in baked.get_surface_count(): m.set_surface_override_material(i,null)
	m.set_meta("functional_opening",true)
	if solid: builder.collision_for(m)
static func split_polygon(poly: Array, axis: int, bound: float, sign_: float) -> Array:
	var inside: Array = []
	var outside: Array = []
	for i: int in poly.size():
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i+1)%poly.size()]
		var da: float = (a.p[axis]-bound)*sign_
		var db: float = (b.p[axis]-bound)*sign_
		(inside if da>=0 else outside).append(a)
		if (da>=0)!=(db>=0):
			var t = da/(da-db)
			var v = {"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized(),"uv":a.uv.lerp(b.uv,t),"c":a.c.lerp(b.c,t)}
			inside.append(v)
			outside.append(v)
	return [inside,outside]

static func cut(builder: Object, m: MeshInstance3D, box: AABB, keep_inside: bool = false, solid: bool = true, material_name: String = "") -> void:
	if not (m.global_transform*m.mesh.get_aabb()).intersects(box): return
	if not cache_checked:
		cache_checked=true
		if ResourceLoader.exists(CACHE_PATH): cache=load(CACHE_PATH)
	var source_data=geometry(m.mesh); var arrays: Array=source_data.arrays
	if record_startup: startup_geometry[m.mesh]={"mesh":m.mesh,"arrays":arrays,"bytes":source_data.bytes}
	var key=cache_key(m,box,keep_inside,material_name,source_data.bytes)
	if not record_cache and cache and cache.entries.has(key):
		var entry=cache.entries[key]
		if entry.get("unchanged",false): cache_hits+=1; return
		var cached: ArrayMesh=entry.mesh.duplicate()
		for s in entry.surfaces.size(): cached.surface_set_material(s,m.get_active_material(entry.surfaces[s]))
		remember_geometry(cached,geometry(entry.mesh))
		cache_hits+=1; install(builder,m,cached,solid,entry.surfaces); return
	cache_misses+=1
	var baked = ArrayMesh.new()
	var source_surfaces=PackedInt32Array()
	var changed = keep_inside
	var inverse = m.global_transform.affine_inverse()
	for surface: int in m.mesh.get_surface_count():
		var a = arrays[surface]
		if not material_name.is_empty() and m.get_active_material(surface).resource_name!=material_name:
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			baked.surface_set_material(baked.get_surface_count()-1,m.get_active_material(surface))
			source_surfaces.append(surface)
			continue
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for i: int in vertices.size(): indices.append(i)
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(m.get_active_material(surface))
		var count = 0
		for i: int in range(0,indices.size(),3):
			var poly: Array = []
			for j: int in 3:
				var k = indices[i+j]
				poly.append({"p":m.global_transform*vertices[k],"n":normals[k] if not normals.is_empty() else Vector3.UP,"uv":uv[k] if not uv.is_empty() else Vector2.ZERO,"c":colors[k] if not colors.is_empty() else Color.WHITE})
			var fragments: Array = []
			for axis: int in 3:
				for side: int in 2:
					if poly.size()<3: break
					var parts = split_polygon(poly,axis,box.position[axis] if side==0 else box.end[axis],1.0 if side==0 else -1.0)
					poly = parts[0]
					if parts[1].size()>=3: fragments.append(parts[1])
			if poly.size()>=3:
				var area = Vector3.ZERO
				for k: int in range(1,poly.size()-1): area += (poly[k].p-poly[0].p).cross(poly[k+1].p-poly[0].p)
				if area.length()>0.00000001: changed = true
			if keep_inside: fragments = [poly] if poly.size()>=3 else []
			for fragment: Array in fragments:
				for j: int in range(1,fragment.size()-1):
					for v: Dictionary in [fragment[0],fragment[j],fragment[j+1]]:
						st.set_normal(v.n)
						st.set_uv(v.uv)
						st.set_color(v.c)
						st.add_vertex(inverse*v.p)
						count += 1
		if count>0:
			st.generate_tangents()
			st.commit(baked)
			source_surfaces.append(surface)
	if not changed:
		if record_startup: startup_cuts[key]={"unchanged":true}
		return
	if record_cache or record_startup:
		if not cache: cache=preload("res://scripts/campaign/geometry_cut_cache.gd").new()
		var stored: ArrayMesh=baked.duplicate()
		for s in stored.get_surface_count(): stored.surface_set_material(s,null)
		var entry={"mesh":stored,"surfaces":source_surfaces}
		if record_cache: cache.entries[key]=entry
		if record_startup: startup_cuts[key]=entry
	install(builder,m,baked,solid,source_surfaces)

static func cut_tree(builder: Object, parent: Node3D, box: AABB) -> void:
	for m: MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
		if (m.global_transform*m.mesh.get_aabb()).intersects(box):
			var p: Node = m
			while p!=parent:
				if p is Node3D: p.scene_file_path = ""
				p = p.get_parent()
			cut(builder,m,box)
