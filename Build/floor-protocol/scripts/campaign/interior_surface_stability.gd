extends RefCounted
## Interior assets keep authored topology at every viewing distance. Remove
## identical opaque triangles, including coincident surfaces using other materials.
static func stable_mesh(source: ArrayMesh,opaque_surfaces: Array=[]) -> Dictionary:
	var inputs=mesh_inputs(source,opaque_surfaces)
	return finish_mesh(source,plan_arrays(inputs.arrays,inputs.opaque,inputs.lods))

static func mesh_inputs(source: ArrayMesh,opaque_surfaces: Array) -> Dictionary:
	var arrays=[]; var opaque=[]; var lods=false
	var surfaces=source.get("_surfaces")
	for s in source.get_surface_count():
		lods=lods or not surfaces[s].get("lods",{}).is_empty()
		var mat=source.surface_get_material(s)
		opaque.append(bool(opaque_surfaces[s]) if not opaque_surfaces.is_empty() else mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED)
		arrays.append(source.surface_get_arrays(s))
	return {"arrays":arrays,"opaque":opaque,"lods":lods}

static func plan_arrays(surface_arrays: Array,opaque: Array,lods: bool) -> Dictionary:
	# Worker input/output are arrays and numbers only. GPU objects and the live
	# SceneTree are read or updated exclusively by the main-thread caller.
	var seen={}; var kept={}; var removed=0
	for s in range(surface_arrays.size()-1,-1,-1):
		if not opaque[s]: continue
		var arrays=surface_arrays[s]; var vertices=arrays[Mesh.ARRAY_VERTEX]; var ids=arrays[Mesh.ARRAY_INDEX]
		if ids==null or ids.is_empty(): ids=PackedInt32Array(range(vertices.size()))
		var result=PackedInt32Array()
		for i in range(0,ids.size(),3):
			var a: Vector3=vertices[ids[i]]; var b: Vector3=vertices[ids[i+1]]; var c: Vector3=vertices[ids[i+2]]
			# Keep degenerate source topology out of the duplicate comparison.
			if (b-a).cross(c-a).length_squared()<.000000000001:
				result.append_array(PackedInt32Array([ids[i],ids[i+1],ids[i+2]])); continue
			var points=[a.snapped(Vector3.ONE*.00001),b.snapped(Vector3.ONE*.00001),c.snapped(Vector3.ONE*.00001)]
			points.sort(); var key=str(points)
			if seen.has(key): removed+=1; continue
			seen[key]=true; result.append_array(PackedInt32Array([ids[i],ids[i+1],ids[i+2]]))
		kept[s]=result
	return {"kept":kept,"removed":removed,"lods":lods}

static func finish_mesh(source: ArrayMesh,plan: Dictionary) -> Dictionary:
	var removed=plan.removed; var lods=plan.lods; var kept=plan.kept
	if removed==0:
		return {"mesh":preload("res://scripts/campaign/foliage_stability.gd").without_lods(source) if lods else source,"removed":0,"lods":lods,"surface_map":range(source.get_surface_count())}
	var mesh=ArrayMesh.new(); var surface_map=[]
	for s in source.get_surface_count():
		var arrays=source.surface_get_arrays(s)
		if kept.has(s):
			# Preserve surface slots for current material overrides and offline
			# preparation patches. An empty slot draws one collapsed triangle.
			arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,0,0]) if kept[s].is_empty() else kept[s]
		surface_map.append(mesh.get_surface_count()); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,source.surface_get_material(s))
		mesh.surface_set_name(mesh.get_surface_count()-1,source.surface_get_name(s))
	return {"mesh":mesh,"removed":removed,"lods":lods,"surface_map":surface_map}

static func plan_job(inputs: Dictionary,result: Dictionary):
	result.plan=plan_arrays(inputs.arrays,inputs.opaque,inputs.lods)

static func plan_batch(inputs: Array,result: Dictionary):
	var plans=[]
	for row in inputs: plans.append(plan_arrays(row.arrays,row.opaque,row.lods))
	result.plans=plans

static func apply_async(map: Node3D,loading,ticket: int) -> Dictionary:
	if map.has_meta("interior_surface_stability"): return map.get_meta("interior_surface_stability")
	var cached={}; var inputs=[]; var sources=[]; var instances=[]
	var removed=0; var changed=0; var lod_count=0
	var clock=Time.get_ticks_usec()
	for path in ["Buildings/NPCResidence","ResidentialElevator","Buildings/B06","Cabinets"]:
		var group=map.get_node_or_null(path)
		if not group: continue
		for node in group.find_children("*","MeshInstance3D",true,false):
			if not node.mesh is ArrayMesh or node.skin or node.mesh.get_blend_shape_count()>0: continue
			if path=="Buildings/B06" and ("tree" in str(node.name).to_lower() or "grass" in str(node.name).to_lower()): continue
			var opaque=[]
			for s in node.mesh.get_surface_count():
				var mat=node.get_active_material(s)
				opaque.append(mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED)
			var key=[node.mesh,opaque]
			if not cached.has(key):
				cached[key]=inputs.size(); sources.append(node.mesh)
				inputs.append(mesh_inputs(node.mesh,opaque))
			instances.append([node,cached[key]])
			if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
				await loading.get_tree().process_frame
				if ticket!=loading.generation or not is_instance_valid(map): return {}
				clock=Time.get_ticks_usec()
	var result={}
	var task=WorkerThreadPool.add_task(plan_batch.bind(inputs,result),false,"Interior geometry preparation")
	while not WorkerThreadPool.is_task_completed(task): await loading.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if ticket!=loading.generation or not is_instance_valid(map): return {}
	var finished={}
	clock=Time.get_ticks_usec()
	for instance in instances:
		var node=instance[0]; var index=instance[1]
		if not is_instance_valid(node): continue
		if not finished.has(index): finished[index]=finish_mesh(sources[index],result.plans[index])
		var row=finished[index]
		if row.mesh!=node.mesh:
			var overrides=[]
			for s in node.mesh.get_surface_count(): overrides.append(node.get_surface_override_material(s))
			node.mesh=row.mesh
			for s in node.mesh.get_surface_count(): node.set_surface_override_material(s,null)
			for s in overrides.size():
				if row.surface_map[s]>=0: node.set_surface_override_material(row.surface_map[s],overrides[s])
			removed+=row.removed; changed+=1; lod_count+=int(row.lods)
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map): return {}
			clock=Time.get_ticks_usec()
	var report={"instances":changed,"duplicate_triangles_removed":removed,"stable_lod_instances":lod_count}
	map.set_meta("interior_surface_stability",report); return report
static func apply(map: Node3D) -> Dictionary:
	if map.has_meta("interior_surface_stability"): return map.get_meta("interior_surface_stability")
	var cached={}; var removed=0; var changed=0; var lod_count=0
	for path in ["Buildings/NPCResidence","ResidentialElevator","Buildings/B06","Cabinets"]:
		var group=map.get_node_or_null(path)
		if not group: continue
		for node in group.find_children("*","MeshInstance3D",true,false):
			if not node.mesh is ArrayMesh or node.skin or node.mesh.get_blend_shape_count()>0: continue
			# The pizza tree retains its alpha-cut foliage and existing tree LOD.
			if path=="Buildings/B06" and ("tree" in str(node.name).to_lower() or "grass" in str(node.name).to_lower()): continue
			var opaque=[]
			for s in node.mesh.get_surface_count():
				var mat=node.get_active_material(s)
				opaque.append(mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED)
			var key=[node.mesh,opaque]
			if not cached.has(key): cached[key]=stable_mesh(node.mesh,opaque)
			var row=cached[key]
			if row.mesh==node.mesh: continue
			# Preserve every authored surface override, including cabinet finishes.
			var overrides=[]
			for s in node.mesh.get_surface_count():
				overrides.append(node.get_surface_override_material(s))
			node.mesh=row.mesh
			for s in node.mesh.get_surface_count():
				node.set_surface_override_material(s,null)
			for s in overrides.size():
				if row.surface_map[s]>=0: node.set_surface_override_material(row.surface_map[s],overrides[s])
			removed+=row.removed; changed+=1; lod_count+=int(row.lods)
	var report={"instances":changed,"duplicate_triangles_removed":removed,"stable_lod_instances":lod_count}
	map.set_meta("interior_surface_stability",report); return report
