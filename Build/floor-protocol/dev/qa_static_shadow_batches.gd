extends SceneTree
const Batches=preload("res://scripts/campaign/static_shadow_batches.gd")
var checks=[]
var failures=[]
class Probe extends Node:
	var generation=1
	var FRAME_BUDGET_US=0
	var result=null
	func next_work_frame(_ticket: int): await get_tree().process_frame
	func prepare(map):
		result=await preload("res://scripts/campaign/static_shadow_batches.gd").apply_async(map,self,generation)
func _initialize(): call_deferred("run")
func check(ok,label):
	checks.append({"pass":ok,"detail":label})
	if not ok: failures.append(label); push_error(label)
func make_source(parent,label,at):
	var node=MeshInstance3D.new(); node.name=label
	var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(BoxMesh.new(),0,Transform3D.IDENTITY)
	node.mesh=tool.commit(); node.mesh.surface_set_material(0,StandardMaterial3D.new())
	node.position=at; parent.add_child(node)
	return node
func fixture():
	var map=Node3D.new(); root.add_child(map)
	var buildings=Node3D.new(); buildings.name="Buildings"; map.add_child(buildings)
	var sources=[]
	for i in 5: sources.append(make_source(buildings,"Wall"+str(i),Vector3(i+1,1,1)))
	return {"map":map,"root":buildings,"sources":sources}
func casters(host: Node) -> Array:
	return host.get_children(true).filter(func(n): return n.get_meta("static_shadow_batch",false))

func copied_props():
	var f=fixture()
	Batches.build(f.map)
	var batch=casters(f.root)[0]
	var watch=f.sources[0].get_child(0)
	var copy=f.sources[0].duplicate()
	root.add_child(copy)
	check(copy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"a prop copied from a batched street casts its own shadow")
	copy.position.z+=2.
	copy.hide()
	copy.free() # same-frame removal used to call request() on a null batch
	var room=f.root.duplicate()
	root.add_child(room)
	check(casters(room).is_empty() and room.get_child_count()==5,"a copied room does not inherit its source's shadow-only proxy")
	var set_copy=f.sources[1].duplicate(Node.DUPLICATE_SCRIPTS)
	root.add_child(set_copy)
	await process_frame
	await process_frame
	check(room.get_children().all(func(n):return n.cast_shadow==1 and not n.has_node("StaticShadowWatch")),"copied meshes shed only the unbound guard")
	check(set_copy.cast_shadow==1 and not set_copy.has_node("StaticShadowWatch"),"a copied bedroom set works without duplicating signals or groups")
	set_copy.free()
	room.free()
	await process_frame
	check(batch.visible and watch.enabled and not watch.batch.pending and f.sources.all(func(n):return n.cast_shadow==0),"copy removal leaves the original shadows intact")
	f.sources[0].hide()
	await process_frame
	check(not batch.visible and f.sources[1].cast_shadow==1,"the real source can still retire the original batch")
	f.map.free()

func mixed(plus_normals: bool):
	var f=fixture()
	var expected=PackedVector3Array()
	var normal_stream=PackedVector3Array()
	for i in f.sources.size():
		var n=f.sources[i]
		# Two triangles, shared vertices in every second mesh.
		var corners=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3(1,1,0)])
		var face=PackedInt32Array([0,1,2,1,3,2])
		var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
		n.rotation=Vector3(0.,i*PI*.125,0.)
		if i>=2: n.scale=Vector3(1.49,.77,.61)
		if i%2==1:
			arrays[Mesh.ARRAY_VERTEX]=corners
			arrays[Mesh.ARRAY_INDEX]=face
		else:
			var plain=PackedVector3Array()
			for j in face: plain.append(corners[j])
			arrays[Mesh.ARRAY_VERTEX]=plain
		if plus_normals:
			var smooth=Vector3(.5,.3,-1).normalized()
			var normals=PackedVector3Array(); normals.resize(arrays[Mesh.ARRAY_VERTEX].size()); normals.fill(smooth)
			arrays[Mesh.ARRAY_NORMAL]=normals
			# Compare unit directions, not scaled lengths. A stretched
			# smooth normal must stay perpendicular to its original tangent.
			var target=(n.basis.inverse().transposed()*smooth).normalized()
			for j in normals.size(): normal_stream.append(target)
		var shadow=ArrayMesh.new(); shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		n.mesh.shadow_mesh=shadow
		for j in face: expected.append(n.transform*corners[j])
	var report=Batches.build(f.map)
	var list=casters(f.root)
	check(list.size()==1 and report.triangles==10,"count every indexed and plain input triangle once")
	if list.size()==1:
		var b=list[0]
		# Mesh.get_faces() builds a physics triangle mesh, snapping to 0.1 mm.
		# Check the vertices actually referenced by the render submission.
		var submitted=b.mesh.surface_get_arrays(0)
		var vertices=b.transform*submitted[Mesh.ARRAY_VERTEX]
		var actual=PackedVector3Array()
		var indices=submitted[Mesh.ARRAY_INDEX]
		if indices==null:
			actual=vertices
		else:
			for j in indices: actual.append(vertices[j])
		print("SHADOW_STREAM normals=",plus_normals," submitted=",actual.size()," expected=",expected.size())
		var same=actual.size()==expected.size()
		for i in mini(actual.size(),expected.size()):
			if actual[i].distance_to(expected[i])>.00001: same=false; break
		check(same,"mixed submissions retain all transformed faces and their winding")
		var stream=submitted[Mesh.ARRAY_NORMAL]
		var match_normals=stream==null if not plus_normals else stream!=null and stream.size()==normal_stream.size()
		if match_normals and plus_normals:
			for i in normal_stream.size():
				if stream[i].dot(normal_stream[i])<.999: match_normals=false; break
		check(match_normals,"normal bias follows rotation and nonuniform stretch, or stays absent")
	f.map.free()
func residence():
	# Three opaque slabs on one storey, spanning separate outdoor cells.
	# No other room, floor, transparent material or animated door joins them.
	var map=Node3D.new(); root.add_child(map)
	var buildings=Node3D.new(); buildings.name="Buildings"; map.add_child(buildings)
	var block=Node3D.new(); block.name="NPCResidence"; buildings.add_child(block)
	var terrazzo=ShaderMaterial.new(); terrazzo.shader=preload("res://assets/materials/apartment_terrazzo.gdshader")
	var stone=ShaderMaterial.new(); stone.shader=preload("res://shaders/landing_stone.gdshader")
	var pane=ShaderMaterial.new(); pane.shader=preload("res://shaders/building_window.gdshader")
	var overlays=terrazzo.duplicate(); overlays.next_pass=StandardMaterial3D.new()
	var finishes=[terrazzo,stone,stone,terrazzo,pane,overlays]
	var slabs=[]
	for i in finishes.size():
		var node=MeshInstance3D.new(); node.mesh=BoxMesh.new(); node.visibility_range_end=75
		node.position=Vector3(1+(i%3)*6,5 if i==3 else 1,2)
		node.material_override=finishes[i]
		block.add_child(node); slabs.append(node)
	var report=Batches.build(map)
	check(report.sources==3 and report.batches==1,"slabs in one quadrant share a guarded shadow")
	check(slabs.slice(3).all(func(n):return n.cast_shadow==1),"another storey, transparent glass and a second pass stay separate")
	if report.batches==1:
		var batch=casters(block)[0]
		var expected=PackedVector3Array()
		for node in slabs.slice(0,3):
			expected.append_array(node.transform*node.mesh.get_faces())
			check(node.visible and node.material_override==finishes[node.get_index()] and node.cast_shadow==0,"retain the visible floor and its material")
		check(batch.transform*batch.mesh.get_faces()==expected and batch.get_active_material(0).cull_mode==BaseMaterial3D.CULL_BACK,"retain the opaque slab silhouette and winding")
		check(batch.visibility_range_end>=81.,"retain range out to the outermost slab")
		slabs[0].hide(); await process_frame
		check(not batch.visible and slabs.all(func(n):return n.cast_shadow==1),"a hidden slab restores the other shadows")
	map.free()
func prepared_inputs():
	var f=fixture()
	f.sources[1].mesh=f.sources[0].mesh
	var baked=Batches.record_inputs(f.map)
	check(baked.meshes==4 and baked.bytes>0 and baked.bytes<=Batches.STREAM_BUDGET,"bake each shared mesh once within the page budget")
	var packed=PackedScene.new()
	f.root.owner=f.map
	for source in f.sources: source.owner=f.map
	if packed.pack(f.map)!=OK:
		check(false,"store shadow inputs with their original nodes"); f.map.free(); return
	f.map.free()
	var map=packed.instantiate(); root.add_child(map)
	var buildings=map.get_node("Buildings")
	var sources=buildings.get_children()
	var report=Batches.build(map)
	check(report.batches==1 and report.prepared_meshes==4 and report.surface_reads==0,"packed shared inputs submit without GPU readback")
	var heat=preload("res://scripts/campaign/phone_thermal_scene.gd").new()
	heat.reset([map])
	while not heat.pending.is_empty(): heat.pump_registry()
	check(heat.entries.size()==5 and sources.all(func(n):return heat.entries.has(n.get_instance_id())),"thermal camera sees the five physical objects, not an extra solid batch")
	heat.clear(); map.free()
	map=packed.instantiate(); root.add_child(map)
	buildings=map.get_node("Buildings")
	sources=buildings.get_children()
	var changed=SurfaceTool.new(); changed.begin(Mesh.PRIMITIVE_TRIANGLES)
	changed.append_from(BoxMesh.new(),0,Transform3D(Basis.IDENTITY,Vector3(.25,0,0)))
	sources[4].mesh=changed.commit()
	sources[4].material_override=StandardMaterial3D.new()
	sources[2].position.y+=.25
	var expected=PackedVector3Array()
	for source in sources: expected.append_array(source.transform*source.mesh.get_faces())
	report=Batches.build(map)
	var batch=casters(buildings)[0]
	check(report.batches==1 and report.prepared_meshes==3 and report.surface_reads==1 and batch.transform*batch.mesh.get_faces()==expected,"replacement mesh reads live data, transforms remain live on a cache hit")
	map.free()

func prepared_plates():
	var f=fixture()
	var baked=Batches.record_inputs(f.map,true)
	check(baked.plates==1 and baked.plate_bytes>0 and baked.plate_bytes<=Batches.PLATE_BUDGET,"bounded local shadow mesh baked")
	var packed=PackedScene.new()
	f.root.owner=f.map
	for source in f.sources: source.owner=f.map
	if packed.pack(f.map)!=OK:
		check(false,"pack merged shadow mesh"); f.map.free(); return
	f.map.free()
	for change in ["none","move","replace","omit"]:
		var map=packed.instantiate(); root.add_child(map)
		var buildings=map.get_node("Buildings")
		var sources=buildings.get_children()
		var plate=sources[0].get_meta(Batches.PLATE).mesh
		match change:
			"move": sources[2].position.y+=.25
			"replace":
				sources[2].mesh=BoxMesh.new()
				sources[2].material_override=StandardMaterial3D.new()
			"omit": sources[2].hide()
		var expected=PackedVector3Array()
		for source in sources:
			if source.visible: expected.append_array(source.transform*source.mesh.get_faces())
		var report=Batches.build(map)
		var batch=casters(buildings)[0]
		check(report.batches==1 and batch.transform*batch.mesh.get_faces()==expected,"exact shadow faces: "+change)
		if change=="none":
			check(report.prepared_batches==1 and report.surface_reads==0 and batch.mesh==plate,"reuse packed plate without a readback")
		else:
			check(report.prepared_batches==0 and batch.mesh!=plate,"rebuild only the changed cell: "+change)
		map.free()

func shared_guards():
	var f=fixture()
	var shared=StandardMaterial3D.new()
	for source in f.sources: source.material_override=shared
	for i in 5:
		var extra=make_source(f.root,"OuterWall"+str(i),Vector3(i+7,1,1))
		extra.material_override=shared
		f.sources.append(extra)
	var report=Batches.build(f.map)
	var batches=casters(f.root)
	check(report.batches==2 and report.sources==10,"two independent cells use one material")
	check(batches.size()==2 and batches[0].get_active_material(0)==batches[1].get_active_material(0),"same cull mode shares one shadow material in this map")
	root.remove_child(f.map)
	root.add_child(f.map)
	await process_frame
	check(batches.all(func(n):return n.visible),"transferring a whole subtree keeps its valid batches")
	shared.emit_changed()
	check(batches.all(func(n):return not n.visible) and f.sources.all(func(n):return n.cast_shadow==1),"shared material edits invalidate both cells after re-entry")
	f.map.free()

func run():
	await residence()
	prepared_inputs()
	prepared_plates()
	await shared_guards()
	await copied_props()
	mixed(false); mixed(true)
	root.unfocusable=true; root.position=Vector2i(-12000,-12000)
	var f=fixture(); var before=[]
	for source in f.sources: before.append(source.transform*source.mesh.get_faces())
	var door=make_source(f.root,"DoorLeaf",Vector3(1,3,1))
	var glass=make_source(f.root,"Glass",Vector3(2,3,1)); glass.get_active_material(0).transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var top=make_source(f.root,"Top",Vector3(3,3,1)); top.top_level=true
	var report=Batches.build(f.map)
	check(report.sources==5 and report.batches==1,"batch only opaque static sources; exclude door, glass and top-level mesh")
	var batch=casters(f.root)[0]
	var expected=PackedVector3Array()
	for faces in before: expected.append_array(faces)
	var actual=batch.transform*batch.mesh.get_faces()
	check(expected==actual,"exact source triangles and local transforms retained")
	check(batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL].size()>0,"shadow normal bias retains original vertex normals")
	check(door.cast_shadow==1 and glass.cast_shadow==1 and top.cast_shadow==1,"excluded render paths unchanged")
	check(f.sources.all(func(source):return source.cast_shadow==0),"only original shadow submissions disabled")
	check(f.sources.all(func(source):return not source.get_child(0).is_processing() and not source.get_child(0).is_physics_processing()),"shadow guards have no idle callback")
	f.map.position.x=3000; await process_frame
	check(not batch.get_meta("disabled",false),"moving complete map preserves local batches")
	f.root.position.z+=2; await process_frame
	check(not batch.get_meta("disabled",false),"moving the shared parent preserves its exact relative shadow geometry")
	f.sources[0].position.x+=.2; await process_frame
	check(batch.get_meta("disabled",false) and f.sources.all(func(source):return source.cast_shadow==1),"moving a source restores every source shadow in its batch")
	check(f.sources.all(func(source):return not source.get_child(0).enabled and not source.get_child(0).is_transform_notification_enabled()),"invalidated batches release transform and resource guards")
	f.map.free()
	f=fixture()
	var cabinet=preload("res://scripts/cabinet_rig.gd").new(); cabinet.name="WardrobeHinge"; f.root.add_child(cabinet)
	cabinet.set_meta("hinge",true)
	for source in f.sources: source.reparent(cabinet)
	Batches.build(f.map)
	var merged=casters(cabinet)
	check(merged.size()==1,"fixed geometry beneath a known cabinet/hinge parent can share shadow submissions")
	batch=merged[0]; cabinet.position.x=2; cabinet.rotation.y=.5; await process_frame
	check(not batch.get_meta("disabled",false),"cabinet parent motion keeps shared shadows attached")
	f.sources[0].position.z+=.2; await process_frame
	check(batch.get_meta("disabled",false),"independent child motion beneath a hinge restores original shadows")
	f.map.free()
	f=fixture(); expected=PackedVector3Array()
	for source in f.sources:
		var primitive=BoxMesh.new(); primitive.material=StandardMaterial3D.new(); source.mesh=primitive
		expected.append_array(source.transform*primitive.get_faces())
	Batches.build(f.map)
	batch=casters(f.root)[0]
	check(batch.transform*batch.mesh.get_faces()==expected,"procedural primitive geometry retains exact shadow triangles")
	f.sources[0].mesh.size=Vector3(2,2,2); await process_frame
	check(batch.get_meta("disabled",false),"editing a procedural mesh wakes its resource guard")
	f.map.free()
	f=fixture(); expected=PackedVector3Array()
	for i in f.sources.size():
		var primitive=BoxMesh.new()
		primitive.size=Vector3(1.5 if i==1 else 1.,1.,.5)
		primitive.subdivide_height=1 if i==2 else 0
		primitive.flip_faces=i==3
		primitive.material=StandardMaterial3D.new()
		f.sources[i].mesh=primitive
		expected.append_array(f.sources[i].transform*primitive.get_faces())
	report=Batches.build(f.map)
	var varied=casters(f.root)
	check(report.sources==5 and varied.size()==1 and varied[0].transform*varied[0].mesh.get_faces()==expected,"the box cache distinguishes size, subdivisions and reversed faces")
	check(report.box_sizes==3 and report.surface_reads==3,"two winding templates and one subdivided input serve every box size")
	f.map.free()
	f=fixture()
	var expected_shadow=PackedVector3Array()
	for source in f.sources:
		var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
		var shadow=ArrayMesh.new(); shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		source.mesh.shadow_mesh=shadow
		expected_shadow.append_array(source.transform*shadow.get_faces())
	Batches.build(f.map)
	batch=casters(f.root)[0]
	check(batch.transform*batch.mesh.get_faces()==expected_shadow,"imported custom shadow geometry is retained exactly")
	check(batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]==null,"vertex-only imported shadows preserve their normal-bias path")
	f.map.free()
	f=fixture(); expected_shadow=PackedVector3Array()
	for source in f.sources:
		var vertices=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
		var arrays=[]; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX]=vertices
		var shadow=ArrayMesh.new(); shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		source.mesh.shadow_mesh=shadow
		expected_shadow.append_array(source.transform*vertices)
	Batches.record_inputs(f.map)
	report=Batches.build(f.map)
	check(report.prepared_meshes==5 and report.surface_reads==0,"compressed custom shadows are recovered during capture, not on entry")
	batch=casters(f.root)[0]
	check(batch.transform*batch.mesh.get_faces()==expected_shadow,"Godot 4.5 compressed vertex-only shadows recover exact GPU positions")
	check(batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]==null,"compressed shadow recovery preserves vertex-only shader input")
	f.map.free()
	for action in ["hide","remove","material","reparent"]:
		f=fixture(); Batches.build(f.map)
		batch=casters(f.root)[0]
		if action=="hide": f.sources[0].hide()
		if action=="remove": f.sources[0].free()
		if action=="material": f.sources[0].get_active_material(0).albedo_color=Color.RED; f.sources[0].get_active_material(0).emit_changed()
		if action=="reparent": f.sources[0].reparent(f.map)
		await process_frame; await process_frame
		check(batch.get_meta("disabled",false) and not batch.visible,"source "+action+" invalidates stale merged shadow")
		f.map.free()
	f=fixture(); Batches.build(f.map)
	batch=casters(f.root)[0]
	for source in f.sources: source.free()
	await process_frame; await process_frame
	check(not batch.visible and batch.get_meta("disabled",false),"coalesced validation survives removal of the final source")
	f.map.free()
	if DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]:
		check(Batches.supported(),"desktop shadow renderer uses the guarded batch path")
		f=fixture(); expected=PackedVector3Array()
		for source in f.sources: expected.append_array(source.transform*source.mesh.get_faces())
		var probe=Probe.new(); root.add_child(probe)
		var complete=await Batches.apply_async(f.map,probe,probe.generation)
		batch=casters(f.root)[0]
		check(complete and batch.transform*batch.mesh.get_faces()==expected,"sliced preparation retains the exact synchronous shadow geometry")
		check(f.map.get_meta("static_shadow_batches").sources==5,"sliced preparation publishes readiness after all groups finish")
		f.map.free()
		f=fixture(); probe.prepare(f.map)
		await process_frame; probe.generation+=1
		while probe.result==null: await process_frame
		check(probe.result==false and not f.map.has_meta("static_shadow_batches"),"cancelled sliced preparation cannot publish readiness for a stale ticket")
		f.map.free(); probe.free()
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	FileAccess.open(output.path_join("static-shadow-batches.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("SHADOW_BATCH_QA checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
