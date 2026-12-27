extends "res://dev/qa_courtyard_cedar.gd"
## The camera, trunks and neighbouring evergreens stay put across the swap.
## A centre offset means a tree would no longer occupy its real blocker.
func closest_root(at: Vector3,cylinders: Array) -> float:
	var best=INF
	for node in cylinders:
		var offset=at-node.global_position
		best=minf(best,Vector2(offset.x,offset.z).length())
	return best

func examine():
	if output.is_empty(): quit(2); return
	var rendered=DisplayServer.get_name()!="headless"
	var scene=load(Plan.ADDITION).instantiate()
	root.add_child(scene)
	var garden=scene.get_node("GardenLandscape")
	var original={}
	var cylinders=garden.find_children("*","CollisionShape3D",true,false).filter(func(n):return n.shape is CylinderShape3D)
	for tile in garden.get_node("PlantBatches").get_children():
		if str(tile.name).get_slice("_",0) in Garden.GROVE: original[tile]=tile.multimesh
	var trees={}
	for key in Garden.GROVE:
		var baked: ArrayMesh=load(Garden.GROVE[key])
		trees[key]=baked
		var data=baked.surface_get_arrays(0)
		var valid=baked.get_aabb().grow(.00001)
		var ok=true
		for j in data[Mesh.ARRAY_VERTEX].size():
			if not valid.has_point(data[Mesh.ARRAY_VERTEX][j]) or not data[Mesh.ARRAY_NORMAL][j].is_finite(): ok=false; break
		check(ok and baked.get_meta("fans")>200,"opaque foliage stays inside the survey: "+key)
		check(baked.get("_surfaces")[0].lods.size()==6 and not Stability.is_foliage(baked),"three native LODs: "+key)
		check((key=="Canopy1")==bool(baked.get_meta("blossoms")),"flowering variety: "+key)
	var views={}
	var count=0
	Garden.apply(garden)
	for tile in original:
		var key=str(tile.name).get_slice("_",0)
		var batch=tile.multimesh; var old=original[tile]; var mesh=trees[key]
		check(batch!=old and batch.mesh==mesh and old.mesh.get_aabb().is_equal_approx(mesh.custom_aabb) and old.buffer==batch.buffer and tile.material_override.get_shader_parameter("cultivar")==mesh.get_meta("cultivar"),"original survey, distinct material "+str(tile.name))
		count+=batch.instance_count
		if not rendered: continue
		for j in batch.instance_count:
			var pose=tile.global_transform*batch.get_instance_transform(j)
			var at=pose*mesh.get_meta("foot")
			var separation=closest_root(at,cylinders)
			var axis=2 if key=="Canopy0" else 1
			var up=pose.basis[axis].normalized()
			var high=pose.basis[axis].length()*mesh.custom_aabb.size[axis]
			print("ROOT ",tile.name," ",at," y=",high," up=",up," separation=",separation)
			check(separation<.06 and up.dot(Vector3.UP)>.99,"tree above its own physical cylinder "+str(tile.name))
			if not views.has(key) or tile.name=="Canopy1_-1_-1": views[key]=[at,high]
	Garden.apply(garden)
	check(count==25 and count==garden.get_meta("sedge").canopies and cylinders.size()==34,"25 crowns and 9 cedars; no new blockers")
	if rendered:
		var air=Environment.new()
		air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		air.ambient_light_color=Color("aabbd6"); air.ambient_light_energy=.51
		air.background_mode=Environment.BG_COLOR; air.background_color=Color("a5bdda")
		cam.environment=air; cam.fov=57.
		root.add_child(cam); cam.current=true
		var sun=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-44,34,0); sun.light_color=Color("fff3e2"); sun.light_energy=1.78
		sun.shadow_enabled=true; sun.directional_shadow_max_distance=40.; root.add_child(sun)
		for key in views:
			var at=views[key][0]; var high=views[key][1]
			await photo(key,at+Vector3(-.48*high,1.42,1.10*high),at+Vector3.UP*high*.534)
			if key=="Canopy1": await photo("blooms",at+Vector3(-1.68,1.55,1.22),at+Vector3(-.55,high*.718,0.))
	else: cam.free()
	print("GROVE_TEST ",checks," failures=",faults)
	quit(0 if faults==0 else 1)
