extends SceneTree
func _initialize(): call_deferred("run")
func points(count: int) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	var vertices=PackedVector3Array(); vertices.resize(count)
	for i in vertices.size(): vertices[i]=Vector3(i,0,0)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS,arrays)
	mesh.surface_set_material(0,StandardMaterial3D.new())
	return mesh

func triangle(reversed: bool=false) -> ArrayMesh:
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1] if reversed else [0,1,2])
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func geometry_checks(failures: Array):
	var writer=preload("res://dev/startup_page_writer.gd")
	var map=Node3D.new()
	var buildings=Node3D.new(); buildings.name="Buildings"; map.add_child(buildings)
	var flats=Node3D.new(); flats.name="NPCResidence"; buildings.add_child(flats)
	var shop=Node3D.new(); shop.name="B02"; buildings.add_child(shop)
	var panels=[]; var props=[]
	for i in 5:
		var panel=MeshInstance3D.new(); var box=BoxMesh.new()
		if i==2: box.flip_faces=true
		if i==3: box.material=StandardMaterial3D.new()
		if i==4: box.resource_local_to_scene=true
		panel.mesh=box; panel.material_override=StandardMaterial3D.new()
		panel.position.x=i; flats.add_child(panel); panels.append(panel)
		var prop=MeshInstance3D.new()
		prop.mesh=triangle(); prop.mesh.shadow_mesh=triangle(i==2)
		if i==3: prop.mesh.shadow_mesh.set_meta("owner_only",true)
		if i==4: prop.mesh.shadow_mesh.custom_aabb=AABB(Vector3.ZERO,Vector3.ONE)
		shop.add_child(prop); props.append(prop)
	var before=panels[1].material_override
	var report=writer.share_geometry(map)
	if report.box_rebindings!=1 or panels[1].mesh!=panels[0].mesh or panels[1].material_override!=before or panels[1].position.x!=1.:
		failures.append("Apartment boxes share only the underlying geometry")
	if report.shadow_rebindings!=1 or props[1].mesh.shadow_mesh!=props[0].mesh.shadow_mesh or props[1].mesh==props[0].mesh:
		failures.append("Only identical static shadow streams may be shared")
	for i in range(2,5):
		if panels[i].mesh==panels[0].mesh or props[i].mesh.shadow_mesh==props[0].mesh.shadow_mesh:
			failures.append("Distinct winding, bounds, metadata, material or local owner lost")
	var again=writer.share_geometry(map)
	if again.box_rebindings or again.shadow_rebindings: failures.append("Sharing is not idempotent")
	map.free()

func sharing_checks(failures: Array):
	var writer=preload("res://dev/startup_page_writer.gd").new()
	var shell=BoxShape3D.new()
	var repeated=SphereShape3D.new()
	var local=BoxShape3D.new()
	var prop=points(1024)
	var common=points(1024)
	var large=points(writer.LARGE_MESH_VERTICES)
	writer.collect(shell,-1)
	writer.collect([shell,local,repeated,prop,common,large],0)
	writer.collect([repeated,common],1)
	writer.split_large_meshes()
	for resource in [shell,repeated,common,common.surface_get_material(0),large,large.surface_get_material(0)]:
		if not writer.shared.has(resource): failures.append("Lost shared dependency: "+resource.get_class())
	for resource in [local,prop,prop.surface_get_material(0)]:
		if writer.shared.has(resource): failures.append("Page-local resource escaped to a separate file: "+resource.get_class())

func piece(mesh: Mesh,offset: float) -> PackedScene:
	var visual=MeshInstance3D.new()
	visual.mesh=mesh
	visual.position.x=offset
	var packed=PackedScene.new()
	packed.pack(visual)
	visual.free()
	return packed

func archive_checks(failures: Array):
	var cache=preload("res://scripts/campaign/room_view_cache.gd").new()
	var path="user://qa-room-views-%d-%d.cache"%[OS.get_process_id(),Time.get_ticks_usec()]
	cache.device=["engine","commit","forward_plus","vulkan","vendor","gpu","driver1"]
	var key=cache.signature("street1",[1,{"filter":1,"ao":2}])
	if not cache.commit(key,4,path): failures.append("Write isolated room archive"); return
	var next=cache.get_script().new()
	next.device=cache.device.duplicate()
	next.entries=cache.read_entries(path)
	if next.required_views(key): failures.append("No disk reuse without a driver cache")
	next.started_with_pso=true
	if next.required_views(next.signature("street1",[1,{"ao":2,"filter":1}]))!=4: failures.append("Reopened cache must match identical settings")
	if next.required_views(next.signature("street2",[1,{"filter":1,"ao":2}])) or next.required_views(next.signature("street1",[1,{"filter":0,"ao":2}])):
		failures.append("Rebaked assets and changed filters need a new sweep")
	next.device[-1]="driver2"
	if next.required_views(next.signature("street1",[1,{"filter":1,"ao":2}])): failures.append("Driver change accepted an old sweep")
	var sweep=preload("res://scripts/campaign/room_view_cache.gd").Sweep.new()
	sweep.begin(4,[0,0,0,0],0)
	var first_skip=0
	for i in range(1,9):
		if sweep.observe(i,[0,0,0,3],0): first_skip=i; break
	if first_skip!=4: failures.append("Specializations require two quiet probes and the prior busy pair")
	for change in [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,0]]:
		sweep=preload("res://scripts/campaign/room_view_cache.gd").Sweep.new()
		sweep.begin(2,[0,0,0,0],0)
		for i in range(1,9):
			if sweep.observe(i,change,1 if i==1 and change==[0,0,0,0] else 0):
				failures.append("Blocking compile or pressure must retain all remaining draws"); break
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{"); file.close()
	if not cache.read_entries(path).is_empty() or cache.has_pso(path): failures.append("Truncated local cache must be cold")
	DirAccess.remove_absolute(path)

func queue_checks(failures: Array):
	var index=preload("res://scripts/campaign/startup_scene_data.gd").new()
	index.pages=PackedStringArray(["a","b","c","d"])
	var props=["model"]
	if index.queue_geometry(props)!=["a","b","model"]:
		failures.append("Old indexes must preserve the two-page request order")
	var writer=preload("res://dev/startup_page_writer.gd").new()
	writer.collect(preload("res://scripts/campaign/neighborhood_package.gd"),-1)
	writer.collect(piece(triangle(),1.),0)
	writer.collect({"nested":[preload("res://scripts/campaign/neighborhood_package.gd")]},3)
	writer.collect(preload("res://scripts/campaign/neighborhood_package.gd"),4)
	index.geometry_prefix=writer.first_scripted_page
	if index.queue_geometry(props)!=["a","b","model","c"] or props!=["model"]:
		failures.append("Read-ahead crossed a scripted page or changed prop order")
	index.geometry_prefix=0
	if index.queue_geometry(props)!=props: failures.append("Scripted first page must wait for assembly")
	index.geometry_tail=PackedInt32Array([1,3])
	if index.queue_geometry(props)!=["model","b","d"] or not writer.scripted_pages.has_all([3,4]):
		failures.append("Read-ahead must cross gaps without loading a scripted page")

	index.page_centers=PackedVector3Array([Vector3.ZERO,Vector3(2,0,0),Vector3(5,0,0),Vector3(9,0,0)])
	index.page_slots.assign([PackedInt32Array([0]),PackedInt32Array([1]),PackedInt32Array([2]),PackedInt32Array([3])])
	index.geometry_prefix=2
	index.geometry_tail=PackedInt32Array([3])
	var focus=Vector3(9,0,0)
	if index.read_order(focus)!=[0,3,2,1] or index.read_order(null)!=[0,1,2,3]:
		failures.append("Regional priority must keep the shell anchor and a deterministic fallback")
	if index.queue_geometry(props,focus)!=["a","d","model","b"] or props!=["model"]:
		failures.append("Nearest scripted pages cannot enter geometry read-ahead")

	# The last slot in a regional page can be its earliest tree dependency.
	# Page c unlocks slot 1 but carries a script: only the assembly lane
	# may request it. The saved location still gets its original head start.
	index.page_slots.assign([PackedInt32Array([0,5]),PackedInt32Array([4]),PackedInt32Array([3,1]),PackedInt32Array([2])])
	if index.read_order(null)!=[0,2,3,1] or index.read_order(focus)!=[0,3,2,1]:
		failures.append("Cold entry must unblock tree slots without displacing the saved focus")
	if index.queue_geometry(props)!=["a","d","model","b"] or props!=["model"]:
		failures.append("Slot priority must not promote a scripted page into the geometry queue")
	index.page_slots.clear()
	if index.read_order(focus)!=[0,1,2,3]:
		failures.append("An index without slots must still stream in physical order")

func page_checks(failures: Array):
	var writer=preload("res://dev/startup_page_writer.gd")
	var mesh=triangle()
	var a=piece(mesh,1.)
	var b=piece(triangle(),2.)
	var c=piece(mesh,3.)
	var large=writer.SHARED_VERTICES_PER_PAGE/2+1
	if writer.page_layout([piece(points(large),1.),piece(points(large),2.)]).size()!=2:
		failures.append("Unique large primary meshes must share the same vertex budget")
	var combined=Node3D.new()
	var first_mesh=points(large)
	for geometry in [mesh,first_mesh]:
		var part=MeshInstance3D.new()
		part.mesh=geometry; combined.add_child(part); part.owner=combined
	var folded=PackedScene.new()
	folded.pack(combined); combined.free()
	if writer.page_layout([folded,piece(points(large),3.)]).size()!=2:
		failures.append("A folded subtree cannot hide a large secondary mesh from the upload budget")
	var costs={}
	var instances=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D; instances.use_colors=true
	instances.mesh=first_mesh; instances.instance_count=10
	writer.upload_cost([instances,instances,first_mesh],costs)
	if costs.size()!=2 or costs[instances]!=Vector2i(0,640) or costs[first_mesh]!=Vector2i(large,0):
		failures.append("Mesh and instance buffers should be charged once per physical page")
	var slots=writer.page_layout([a,b,c])
	if slots.size()!=1 or slots[0]!=PackedInt32Array([0,2,1]):
		failures.append("Only identical mesh references should be paged together")
	var index=preload("res://scripts/campaign/startup_scene_data.gd").new()
	index.pages=PackedStringArray(["first","second"])
	index.page_slots.assign([PackedInt32Array([0,2]),PackedInt32Array([1])])
	var first=preload("res://scripts/campaign/neighborhood_package.gd").new()
	first.pieces.assign([a,c]); first.parents.assign([NodePath("A"),NodePath("C")])
	var second=preload("res://scripts/campaign/neighborhood_package.gd").new()
	second.pieces.assign([b]); second.parents.assign([NodePath("B")])
	var reverse=index.page_reader()
	var pending=reverse.ordered(second,1)
	var flushed=reverse.ordered(first,0)
	if not pending or not pending.pieces.is_empty() or not flushed or flushed.pieces!=[a,b,c] or flushed.parents!=[NodePath("A"),NodePath("B"),NodePath("C")]:
		failures.append("A nearer page must wait for its original parent slots")
	if reverse.ordered(second,1)!=null: failures.append("A physical page cannot be replayed twice")
	var stream=index.page_reader()
	var start=stream.ordered(first,0)
	var retry=index.page_reader()
	retry.ordered(first,0)
	var tail=retry.ordered(second,1)
	if not start or start.pieces!=[a] or not tail or tail.pieces!=[b,c] or tail.parents!=[NodePath("B"),NodePath("C")]:
		failures.append("Page retry must restore the original scenes and parents")
	index.parent_slots=PackedInt32Array([0,1,1])
	var old=Node3D.new()
	var interrupted=index.page_reader(old)
	interrupted.attach(interrupted.ordered(first,0).pieces[0])
	old.free()
	var shell=Node3D.new()
	var replay=index.page_reader(shell)
	for part in [replay.ordered(first,0),replay.ordered(second,1)]:
		for packed in part.pieces:
			if not replay.attach(packed): failures.append("Unable to attach prepared piece")
	if shell.get_child_count()!=1 or shell.get_child(0).get_child_count()!=2 or shell.get_child(0).get_child(0).position.x!=2. or shell.get_child(0).get_child(1).position.x!=3.:
		failures.append("Parent replay must use the new shell and authored sibling order")
	shell.free()
	index.parent_slots=PackedInt32Array([1,1,1])
	var invalid=Node3D.new()
	var broken_plan=index.page_reader(invalid)
	broken_plan.ordered(first,0)
	if broken_plan.attach(a)!=null: failures.append("Forward parent reference accepted")
	invalid.free()
	index.parent_slots=PackedInt32Array()
	for broken in [PackedInt32Array([2]),PackedInt32Array([3]),PackedInt32Array()]:
		index.page_slots[1]=broken
		var bad=index.page_reader()
		bad.ordered(first,0)
		if bad.ordered(second,1)!=null: failures.append("Accepted duplicate, missing or truncated page slots")
	index.page_slots.clear()
	if index.page_reader().ordered(first,0)!=first: failures.append("Legacy sequential pages must stay readable")

func fitting_checks(patterns: Dictionary,failures: Array,renderer: String):
	if not patterns.has_all(["linen","flats","counters"]) or patterns.flats.size()!=6 or patterns.counters.size()!=8:
		failures.append("Missing residential meshes: "+renderer)
		return
	var dies=patterns.get("door_dies",{})
	if not dies.has_all(["frame","hardware","lever",0,1,2]):
		failures.append("Missing apartment door templates: "+renderer)
	var entries=[patterns.linen]
	for flat in patterns.flats.values():
		for key in ["living","blinds","linen","fronts","kitchen","bath"]: entries.append(flat.get(key,{}))
	for counter in patterns.counters.values(): entries.append(counter.get("faces",{}))
	for entry in entries:
		var mesh=entry.get("mesh")
		if not mesh is ArrayMesh or mesh.get_surface_count()==0:
			failures.append("Invalid fitting mesh: "+renderer)
			continue
		for i in mesh.get_surface_count():
			if mesh.surface_get_array_len(i)==0 or not mesh.surface_get_material(i) is StandardMaterial3D:
				failures.append("Missing fitting surface or finish: "+renderer)

func inventory_checks(failures: Array):
	var offline=preload("res://scripts/campaign/offline_preparation.gd")
	var path="res://scripts/campaign/apartment_tiling.gd"
	var scene="res://scenes/safe07_intake.tscn"
	var menu="res://scripts/startup.gd"
	var before={path:[1,"same"],scene:[1,0],menu:[1,"card"]}
	var current=before.duplicate(true)
	current[path][0]=2
	current[menu][1]="new_card"
	if not offline.inputs_match(before,current): failures.append("Timestamp-only touch or boot card invalidated world data")
	current[path]=[1,"other"]
	if offline.inputs_match(before,current): failures.append("A changed builder with the same timestamp must invalidate the bake")
	current[path]=before[path]
	current[scene][0]=2
	if offline.inputs_match(before,current): failures.append("An unstamped asset edit must invalidate the bake")
	current.erase(scene)
	if offline.inputs_match(before,current): failures.append("Missing dependency was accepted")

func run():
	var failures=[]; var count=0
	archive_checks(failures)
	inventory_checks(failures)
	geometry_checks(failures)
	sharing_checks(failures)
	page_checks(failures)
	queue_checks(failures)
	for renderer in ["forward_plus","gl_compatibility"]:
		var path="res://assets/prepared/startup_"+renderer+".res"
		var package=load(path)
		fitting_checks(package.fitting_patterns,failures,renderer)
		if package.pages.is_empty() or package.page_centers.size()!=package.pages.size() or package.page_slots.size()!=package.pages.size():
			failures.append("Missing regional page index: "+renderer)
			continue
		if package.geometry_prefix<0 or package.geometry_prefix>package.pages.size():
			failures.append("Invalid geometry prefix: "+renderer)
		var previous=package.geometry_prefix
		for number in package.geometry_tail:
			if number<=previous or number>=package.pages.size():
				failures.append("Unordered or invalid geometry tail: "+renderer)
			previous=number
		var ahead=package.queue_geometry([])
		for file in ahead:
			for dependency in ResourceLoader.get_dependencies(file):
				var target=str(dependency).split("::")[-1]
				if target.ends_with(".gd") and target!="res://scripts/campaign/neighborhood_package.gd":
					failures.append([file,"Script in read-ahead",target])
		var count_slots=0
		for slots in package.page_slots: count_slots+=slots.size()
		var ready={}; var next=0; var largest=0
		for number in package.read_order(null):
			var before=next
			for slot in package.page_slots[number]: ready[slot]=true
			while ready.erase(next): next+=1
			if next==before: failures.append("Cold page did not advance the authored prefix: "+package.pages[number])
			largest=maxi(largest,next-before)
		if next!=count_slots or not ready.is_empty(): failures.append("Incomplete slot replay: "+renderer)
		print("STARTUP_PAGE_ORDER ",renderer," pages=",package.pages.size()," slots=",next," largest_prefix=",largest)
		if package.parent_slots.is_empty() or package.parent_slots.size()!=count_slots:
			failures.append("Missing parent slots: "+renderer)
		for i in package.parent_slots.size():
			if package.parent_slots[i]<0 or package.parent_slots[i]>i:
				failures.append("Invalid parent slot: "+renderer+" "+str(i))
				break
		var directory=str(package.pages[0]).get_base_dir()
		var paths=[path]
		for file in DirAccess.get_files_at(directory):
			if file.ends_with(".res"): paths.append(directory+"/"+file)
		for file in paths:
			count+=1
			for dependency in ResourceLoader.get_dependencies(file):
				# Only the shell scripts have joined when the desk starts the
				# index and its shared resources. Pages still use their own plan.
				if file==path or file.get_file().begins_with("shared_"):
					var target=str(dependency).split("::")[-1]
					if target.ends_with(".gd") and target not in preload("res://scripts/campaign/startup_runtime.gd").SHELL_TYPES:
						failures.append([file,"Unexpected desk index script",target])
				if "/diagnostics/" in dependency or ("_pages_" in dependency and not directory+"/" in dependency): failures.append([file,dependency])
	print("STARTUP_PAGE_DEPENDENCIES ",JSON.stringify({"files":count,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
