extends "res://huaiyin_v6/map/validate_map.gd"

func model_box(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
		var b: AABB = m.global_transform*m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	var gates := scene.get_node("CompoundGates")
	check(gates.get_child_count()==4,"Four compound gates")
	for g: Node3D in gates.get_children():
		check(g.find_children("*","MeshInstance3D",true,false).size()==78,str(g.name)+" preserves both complete retractable gates")
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = capsule
		q.transform.origin = g.global_transform*Vector3(0,1.1,-3)
		q.motion = g.global_basis*Vector3(0,0,6)
		check(space.cast_motion(q)[0]>0.99,str(g.name)+" clear central passage")
	check(scene.get_node("Buildings/A09").find_children("*","MeshInstance3D",true,false).size()==22,"Complete south guard booth")
	for mesh: MeshInstance3D in gates.find_children("*","MeshInstance3D",true,false):
		for i: int in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as StandardMaterial3D
			check(mat!=null and mat.get_meta("restored_gate_finish",false),"Every gate surface retains its restored finish")
			if mat and mat.resource_name not in ["Material #874854291","Material #874854292"]:
				check(mat.albedo_texture!=null,"Gate metal and stone textures remain bound in saved scene")
	var boxes: Dictionary = {}
	for n: Node3D in scene.get_node("Buildings").get_children():
		check(n.scale.is_equal_approx(Vector3.ONE),str(n.name)+" original model scale")
		boxes[n.name] = model_box(n)
	for a: String in boxes:
		for b: String in boxes:
			if a>=b: continue
			check(not (boxes[a] as AABB).intersects(boxes[b]),"Building overlap: "+a+" / "+b)
	var station := scene.get_node("Underground/B10") as Node3D
	check(is_equal_approx(station.rotation_degrees.y,90),"Metro rotated 90 degrees")
	check(station.find_children("*","MeshInstance3D",true,false).size()==79,"All 79 metro meshes retained")
	check(scene.get_node("Buildings/B09").find_children("*","MeshInstance3D",true,false).size()==912,"Trailer site and furnishings retained")
	check(scene.get_node("Underground/MineWorkshop/CompleteMineAssets").find_children("*","MeshInstance3D",true,false).size()==58,"All 58 Mine meshes retained")
	var exit: Vector3 = scene.get_meta("metro_exit")
	var hole: Rect2 = scene.get_meta("metro_entrance_hole")
	var open_samples := 0
	for dz: float in [2,4,6,8]:
		var p := exit+Vector3(0,2,dz)
		check(hole.has_point(Vector2(p.x,p.z)),"Stairs remain inside terrain opening")
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3(0,10,0)))
		check(not hit.is_empty(),"Stair ray hit exists")
		if not hit.is_empty():
			check(station.is_ancestor_of(hit.collider) and hit.position.y<0,"Opening hits original staircase below ground")
			open_samples += 1
	var recovered: Dictionary = {}
	for m: MeshInstance3D in scene.get_node("Buildings/A09").find_children("*","MeshInstance3D",true,false):
		for i: int in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if mat is ShaderMaterial:
				var tex: Texture2D = mat.get_shader_parameter("source_texture")
				recovered[mat.resource_name] = tex.resource_path
			if mat is StandardMaterial3D and mat.resource_name=="Mat3d66-790846-9-9748":
				check(is_equal_approx(mat.albedo_color.a,0.55),"Original glass opacity restored")
	check(recovered.get("Material #28","").ends_with("files-6.JPG"),"Original exterior texture binding")
	var booth_floor := scene.get_node("Buildings/A09").find_child("Game_Obj3d66-790846-19-582",true,false) as MeshInstance3D
	var entrance_material: Material = scene.get_node("Ground/Walkways").find_children("*","MeshInstance3D",true,false)[0].material_override
	check(booth_floor.get_active_material(0)==entrance_material,"Booth apron follows the requested uniform compound paving")
	var source_booth := (load("res://huaiyin_v6/map/prefabs/gatehouse_booth.scn") as PackedScene).instantiate()
	var source_floor := source_booth.find_child("Game_Obj3d66-790846-19-582",true,false) as MeshInstance3D
	var original_floor_texture: Texture2D = source_floor.get_active_material(0).get_shader_parameter("source_texture")
	check(original_floor_texture.resource_path.ends_with("files-7.jpg"),"Recovered original floor remains available in the source prefab")
	source_booth.free()
	var path: PackedVector3Array = scene.get_meta("metro_connector_path")
	var samples := 0
	for i: int in path.size()-1:
		var steps := ceili(path[i].distance_to(path[i+1])*4)
		for j: int in steps:
			var p := path[i].lerp(path[i+1],float(j)/steps)
			var next := path[i].lerp(path[i+1],float(j+1)/steps)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.5,0),p-Vector3(0,0.2,0)))
			check(not hit.is_empty() and absf(hit.position.y-p.y)<0.08,"Connector floor continuity at "+str(p))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = capsule
			q.transform.origin = p+Vector3(0,1,0)
			q.motion = next-p
			check(space.cast_motion(q)[0]>0.99,"Connector capsule clearance at "+str(p))
			samples += 1
	write_report("res://huaiyin_v6/qa/revision_validation.json",{"issues":issues,"gates":4,"booth_meshes":22,"trailer_meshes":912,"mine_meshes":58,"metro_meshes":79,"opening_samples":open_samples,"connector_samples":samples,"recovered_materials":recovered})
	print("REVISION_VALIDATED ",issues)
	scene.free()
	quit(0 if issues.is_empty() else 1)
