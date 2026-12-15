extends SceneTree
const Batches=preload("res://scripts/campaign/static_shadow_batches.gd")
var checks=[]
var failures=[]
class Probe extends Node:
	var generation=1
	var FRAME_BUDGET_US=0
	var result=null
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
func run():
	root.unfocusable=true; root.position=Vector2i(-12000,-12000)
	var f=fixture(); var before=[]
	for source in f.sources: before.append(source.transform*source.mesh.get_faces())
	var door=make_source(f.root,"DoorLeaf",Vector3(1,3,1))
	var glass=make_source(f.root,"Glass",Vector3(2,3,1)); glass.get_active_material(0).transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var top=make_source(f.root,"Top",Vector3(3,3,1)); top.top_level=true
	var report=Batches.build(f.map)
	check(report.sources==5 and report.batches==1,"batch only opaque static sources; exclude door, glass and top-level mesh")
	var batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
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
	var merged=cabinet.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))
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
	batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
	check(batch.transform*batch.mesh.get_faces()==expected,"procedural primitive geometry retains exact shadow triangles")
	f.sources[0].mesh.size=Vector3(2,2,2); await process_frame
	check(batch.get_meta("disabled",false),"editing a procedural mesh wakes its resource guard")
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
	batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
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
	Batches.build(f.map)
	batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
	check(batch.transform*batch.mesh.get_faces()==expected_shadow,"Godot 4.5 compressed vertex-only shadows recover exact GPU positions")
	check(batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]==null,"compressed shadow recovery preserves vertex-only shader input")
	f.map.free()
	for action in ["hide","remove","material","reparent"]:
		f=fixture(); Batches.build(f.map)
		batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
		if action=="hide": f.sources[0].hide()
		if action=="remove": f.sources[0].free()
		if action=="material": f.sources[0].get_active_material(0).albedo_color=Color.RED; f.sources[0].get_active_material(0).emit_changed()
		if action=="reparent": f.sources[0].reparent(f.map)
		await process_frame; await process_frame
		check(batch.get_meta("disabled",false) and not batch.visible,"source "+action+" invalidates stale merged shadow")
		f.map.free()
	if DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]:
		check(Batches.supported(),"desktop shadow renderer uses the guarded batch path")
		f=fixture(); expected=PackedVector3Array()
		for source in f.sources: expected.append_array(source.transform*source.mesh.get_faces())
		var probe=Probe.new(); root.add_child(probe)
		var complete=await Batches.apply_async(f.map,probe,probe.generation)
		batch=f.root.get_children().filter(func(node):return node.get_meta("static_shadow_batch",false))[0]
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
