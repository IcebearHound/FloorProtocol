extends SceneTree
## The licensed sample stays local. Build a cargo-only airframe, batched by
## material with separate rotor pivots. Never put the source ZIP in res://.
func _initialize():
	var zip=ZIPReader.new()
	if OS.get_cmdline_user_args().is_empty() or zip.open(OS.get_cmdline_user_args()[0])!=OK:
		push_error("Pass TacticalDrones3D_v1.0_FREE_Sample.zip after --"); quit(1); return
	var bytes=zip.read_file("GLB/FPV_Strike_Drone.glb")
	zip.close()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if bytes.is_empty() or doc.append_from_buffer(bytes,"",state)!=OK:
		push_error("Missing FPV_Strike_Drone.glb"); quit(1); return
	var scene=doc.generate_scene(state)
	var root=Node3D.new(); root.name="Airlift"
	var batches={}
	var parts=0
	for node in scene.find_children("*","MeshInstance3D",true,false):
		var key=str(node.name)
		if key.to_lower().begins_with("payload"): continue
		parts+=1
		var group=key.get_slice("_",1) if key.begins_with("FPVProp_") else "Body"
		if not batches.has(group): batches[group]={}
		for i in node.mesh.get_surface_count():
			var mat=node.mesh.surface_get_material(i)
			if not batches[group].has(mat): batches[group][mat]=SurfaceTool.new()
			batches[group][mat].append_from(node.mesh,i,Transform3D.IDENTITY)
	if batches.size()!=5 or parts!=139:
		push_error("Unexpected FPV sample: "+str([parts,batches.keys()])); quit(1); return
	for group in batches:
		var pivot=Vector3(0,.076,0) if group=="Body" else Vector3(.115 if group.ends_with("R") else -.115,.09,.105 if group.begins_with("B") else -.105)
		var mesh=ArrayMesh.new()
		for mat in batches[group]:
			var arrays=batches[group][mat].commit_to_arrays()
			arrays[Mesh.ARRAY_BONES]=null; arrays[Mesh.ARRAY_WEIGHTS]=null
			var verts=arrays[Mesh.ARRAY_VERTEX]
			for i in verts.size(): verts[i]-=pivot
			arrays[Mesh.ARRAY_VERTEX]=verts
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,mat)
		var part=MeshInstance3D.new(); part.name=group; part.mesh=mesh
		part.position=pivot-Vector3.UP*.076
		root.add_child(part); part.owner=root
		print("AIRFRAME ",group," ",mesh.get_aabb()," surfaces=",mesh.get_surface_count())
	var packed=PackedScene.new()
	var ok=packed.pack(root)==OK and ResourceSaver.save(packed,"res://assets/rides/airlift.scn",ResourceSaver.FLAG_COMPRESS)==OK
	scene.free(); root.free()
	quit(0 if ok else 1)
