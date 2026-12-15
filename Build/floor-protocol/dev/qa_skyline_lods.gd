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
	map.free()
	print("SKYLINE_LODS ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
