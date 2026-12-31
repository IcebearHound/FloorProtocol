extends SceneTree
const Budget=preload("res://scripts/campaign/huaiyin_render_budget.gd")
var checks=0
var failures=0
func check(ok: bool, label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize(): call_deferred("run")

func valid_tiers(mesh: ArrayMesh, surface: int) -> bool:
	var levels: Array=mesh.get("_surfaces")[surface].get("lods",[])
	if levels.size()!=6: return false
	var count=mesh.surface_get_array_len(surface)
	var previous=mesh.surface_get_array_index_len(surface)*2
	var error=0.
	for i in range(0,levels.size(),2):
		var data: PackedByteArray=levels[i+1]
		if not levels[i]>error or data.is_empty() or data.size()%6!=0 or data.size()>=previous:return false
		for offset in range(0,data.size(),2):
			if data.decode_u16(offset)>=count:return false
		error=levels[i];previous=data.size()
	return true

func run():
	var map=load("res://scenes/neighborhood/huaiyin_v6.scn").instantiate()
	map.set_meta("layout_revision","huaiyin-v6")
	var original={}
	var before=Budget.city_sources(map)
	for source in before:
		for node in before[source]:
			original[node]=[node.multimesh,node.multimesh.buffer,source,node.material_override,node.transform]
	Budget.fit_skyline(map)
	var changed={}
	var acount=0
	var keep=true
	var untouched=true
	for node in original:
		var row=original[node]
		keep=keep and row[0].mesh==row[2] and row[1]==node.multimesh.buffer and row[3]==node.material_override and row[4]==node.transform
		if row[0]==node.multimesh: continue
		var current=node.multimesh.mesh
		changed[row[2]]=current
		acount+=1
		untouched=untouched and current.has_meta("skyline_surface") and not row[2].has_meta("skyline_surface")
	check(changed.size()==3 and acount==155,"only the three distant block families and their 155 source/cell tables are upgraded")
	check(keep and untouched,"shared original, all transforms, instance data and live overrides stay untouched")
	for source in changed:
		var current=changed[source]
		var surface=current.get_meta("skyline_surface")
		var exact=current.get_aabb()==source.get_aabb() and current.custom_aabb==source.custom_aabb and current.shadow_mesh==source.shadow_mesh
		var base=source.get("_surfaces")
		var after=current.get("_surfaces")
		for i in base.size():
			if i==surface:
				base[i].erase("lods")
				after[i].erase("lods")
			exact=exact and base[i]==after[i] and current.surface_get_material(i)==source.surface_get_material(i)
		check(exact,"all original packed geometry and material bindings retained, including unmodified surfaces")
		check(valid_tiers(current,surface),"three ascending projected errors and increasingly small valid index buffers")
		check(Budget.skyline_mesh(current)==current,"second pass reuses this family without new geometry")
		var alternate=source.get("_surfaces").duplicate(true)
		var indexes: PackedByteArray=alternate[surface].index_data
		var temp=indexes.slice(0,6); indexes= indexes.slice(6)+temp
		alternate[surface].index_data=indexes
		var changed_source=ArrayMesh.new(); changed_source.set("_surfaces",alternate)
		check(Budget.skyline_mesh(changed_source)==changed_source,"reordered sources of the same size and material keep their own geometry")
	Budget.prepare_city(map)
	var rows=map.get_meta("native_city_rows",[])
	for level in [0,1,2,0,1]:
		Budget.set_quality(map,level)
		var all_valid=rows.size()==acount and not rows.is_empty()
		var inspected={}
		for row in rows:
			var mm=row[0].multimesh
			var layer=row[1].mesh.get_meta("skyline_surface")
			if not inspected.has(mm.mesh):
				all_valid=all_valid and valid_tiers(mm.mesh,layer)
				inspected[mm.mesh]=true
			all_valid=all_valid and mm==(row[2] if level==0 else row[1]) and mm.buffer==original[row[0]][1]
		check(all_valid,"quality "+str(level)+" selects the right preloaded base and retains all lens-dependent tiers")
	await check_batches(map)
	map.free()
	print("SKYLINE_LODS ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

func all_instances(full: MultiMesh,cells: Array) -> bool:
	var seen=PackedByteArray(); seen.resize(full.instance_count)
	var data=full.buffer
	var stride=int(data.size()/full.instance_count)
	if stride<12: return false
	for node in cells:
		var indices=node.get_meta("source_instance_indices",PackedInt32Array())
		var chunk=node.multimesh.buffer
		if indices.size()!=node.multimesh.instance_count or chunk.size()!=indices.size()*stride: return false
		for i in indices.size():
			var source=int(indices[i])
			if source<0 or source>=seen.size() or seen[source]: return false
			if data.slice(source*stride,(source+1)*stride)!=chunk.slice(i*stride,(i+1)*stride): return false
			seen[source]=1
	return not seen.has(0)

func same_surfaces(mesh: ArrayMesh,body: ArrayMesh,extras: ArrayMesh) -> bool:
	var indexed=mesh.get("_surfaces")
	var kept=body.get("_surfaces")
	var detail=extras.get("_surfaces")
	if detail.is_empty() or kept.is_empty() or kept.size()+detail.size()!=indexed.size(): return false
	for extra in detail:
		if not extra.get("lods",[]).is_empty(): return false
		var at=indexed.find(extra)
		if at<0: return false
		indexed.remove_at(at)
	return indexed==kept

class Loader:
	extends Node
	var generation=1
	var FRAME_BUDGET_US=1
	func next_work_frame(_ticket: int): await get_tree().process_frame

func check_batches(map: Node3D):
	const Batches=preload("res://scripts/campaign/city_detail_batches.gd")
	Budget.select_spatial_batches(map)
	var groups={}
	var before={}
	for n in map.get_node("Backdrop/ContinuousNeighborhood").get_children():
		if not n is MultiMeshInstance3D: continue
		before[n]=[n.visible,n.multimesh,n.multimesh.mesh,n.multimesh.buffer,n.transform,n.material_override,n.material_overlay,n.layers,n.cast_shadow]
		if not n.has_meta("spatial_chunk_source"): continue
		var source=map.get_node(n.get_meta("spatial_chunk_source"))
		if not groups.has(source): groups[source]=[]
		groups[source].append(n)
	var initial={}
	for row in map.get_meta("native_city_rows"): initial[row[0]]=[row[1].mesh,row[2].mesh]
	# A hidden or locally edited cell must not reappear in the complete batch.
	var facade=initial.keys().filter(func(n): return n.has_meta("spatially_partitioned")).front()
	var leaf=groups[facade][0]; leaf.hide()
	check(not Batches.coherent(facade,groups[facade]),"hidden cell prevents assembling the family")
	leaf.show()
	var local_rows={}
	for row in map.get_meta("native_city_rows"): local_rows[row[0]]=row
	leaf.multimesh=leaf.multimesh.duplicate()
	check(Batches.split_family(facade,groups[facade],local_rows).is_empty(),"a local instance replacement prevents assembling the family")
	leaf.multimesh=before[leaf][1]
	var loader=Loader.new(); root.add_child(loader)
	var previous=map.get_meta("native_city_rows").duplicate(true)
	loader.set_deferred("generation",2)
	var completed=await Batches.mount(map,loader,1)
	check(not completed and previous==map.get_meta("native_city_rows") and before.keys().all(func(n):return n.multimesh==before[n][1] and n.visible==before[n][0]),"interrupted activation changes neither switches nor visible nodes")
	loader.FRAME_BUDGET_US=2500
	check(await Batches.mount(map,loader,2),"a new activation after cancellation finishes")
	loader.free()
	var facades=0; var paving=0; var unchanged=true; var attached=true
	var housing: Dictionary=map.get_meta("walkup_facades",{})
	var tower_cells={}; var houses=0; var old_faces=0; var new_faces=0
	var original_surfaces=0; var live_surfaces=0
	for n in before:
		var row=before[n]
		if row[0]: original_surfaces+=row[2].get_surface_count()
		if n.visible: live_surfaces+=n.multimesh.mesh.get_surface_count()
		unchanged=unchanged and row[1].mesh==row[2] and row[1].buffer==row[3] and row[3]==n.multimesh.buffer
		unchanged=unchanged and row[1].physics_interpolation_quality==n.multimesh.physics_interpolation_quality
		attached=attached and row.slice(4)==[n.transform,n.material_override,n.material_overlay,n.layers,n.cast_shadow]
	for source in groups:
		var cells=groups[source]
		if Batches.Walkups.STOCK.has(source.get_meta("asset_source","")):
			var original=before[source][2]
			var upgraded=cells[0].multimesh.mesh
			var ready=not source.visible and source.multimesh==before[source][1] and upgraded!=original
			var wall=upgraded.surface_get_material(0)
			var old_pass=original.surface_get_material(0).next_pass
			ready=ready and wall==housing.get(old_pass.get_shader_parameter("alpha_texture").resource_path) and not wall.next_pass and wall.shader==Batches.Walkups.WALL
			ready=ready and upgraded.get_surface_count()==1 and upgraded.get("_surfaces")[0].get("lods",[]).size()==4
			check(ready and all_instances(before[source][1],cells),str(source.name)+" single opaque walk-up with both roof levels")
			for cell in cells:
				unchanged=unchanged and cell.visible and cell.multimesh.mesh==upgraded
				tower_cells[cell]=cell.multimesh
				houses+=cell.multimesh.instance_count
				old_faces+=cell.multimesh.instance_count*original.surface_get_array_index_len(0)/3
				new_faces+=cell.multimesh.instance_count*upgraded.surface_get_array_index_len(0)/3
			continue
		if not source.visible:
			unchanged=unchanged and cells.all(func(n):return n.visible and n.multimesh==before[n][1])
			continue
		check(all_instances(before[source][1],cells),str(source.name)+" original and cells cover every instance exactly once")
		if initial.has(source):
			facades+=1
			check(cells.all(func(n):return n.visible),"complex facades stay in visible spatial cells")
		else:
			paving+=1
			check(source.multimesh==before[source][1] and cells.all(func(n):return not n.visible),"flat surface uses only its authored complete batch")
	check(unchanged and attached,"shared meshes, buffers, transforms, overlays, layers and shadow settings are untouched")
	check(facades==3 and paving==7 and live_surfaces<original_surfaces,"all reviewed families reduce material submissions")
	print("WALKUPS ",houses," sites: ",old_faces," -> ",new_faces," faces before distance tiers, excluding saved second pass")
	check(housing.size()==5 and houses==932 and new_faces*2<old_faces,"all five families use less than half the original opaque geometry")
	var ready=map.get_meta("native_city_rows").duplicate(true)
	Batches.mount(map)
	for level in [0,1,2,0,1]:
		Budget.set_quality(map,level)
		var exact=true
		for cell in tower_cells: exact=exact and cell.multimesh==tower_cells[cell]
		for source in initial:
			if not groups.has(source): continue
			var cells=groups[source]; var facade_mesh=cells[0].multimesh.mesh
			exact=exact and same_surfaces(initial[source][1 if level==0 else 0],facade_mesh,source.multimesh.mesh)
			exact=exact and cells.all(func(n):return n.multimesh.mesh==facade_mesh and n.visible)
		for row in ready:
			exact=exact and row[0].multimesh==row[2 if level==0 else 1]
		check(exact,"quality "+str(level)+" reuses the exact packed geometry, tiers, materials and transforms")
	print("SKYLINE_BATCHES ",original_surfaces," -> ",live_surfaces," visible surface groups")
