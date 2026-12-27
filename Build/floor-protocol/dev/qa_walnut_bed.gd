extends "res://dev/qa_waking_room.gd"
## Real D1-01. Also recompute the heading used on re-entry. The inspection lens is disposable.
const Joinery=preload("res://scripts/campaign/walnut_bed.gd")

func route():
	house=c.map.get_node("Buildings/HouseA")
	var visual=c.map.get_node("Buildings/A02")
	var bed=visual.get_node("bed_01") as MeshInstance3D
	var cot=house.get_node("PrintedCotton") as MeshInstance3D
	var fitted=bed.mesh as ArrayMesh
	if not check(fitted.get_surface_count()==2 and fitted.surface_get_name(1)=="WestWalnut","west frame and mattress on the original receiving mesh"): return
	check(bed.get_meta("home_receiver_mesh",null)==fitted and bed.layers & c.home_lighting.LAYER and not (bed.layers & 1),"indoor receiver and thermal source retain the fitted mesh")
	check(fitted.surface_get_array_index_len(0)==114 and bed.get_active_material(0)!=null,"all 38 mattress faces and the original ticking retained")
	var wood=bed.get_active_material(1) as StandardMaterial3D
	check(wood and wood.albedo_texture==Joinery.OAK and wood.normal_enabled and not wood.uv1_triplanar and not wood.emission_enabled,"lit cabinet walnut with cut UVs, normal map and no glow")
	var frame=house.global_transform.affine_inverse()*bed.global_transform
	var bounds=frame*fitted.get_aabb()
	check(bounds.position.distance_to(Vector3(-7.472566,3.737729,-.09464))<.0002 and bounds.end.distance_to(Vector3(-4.885115,5.081649,1.930391))<.0002,"bed interaction extents unchanged to 0.2 mm")
	var facing=house.global_basis.inverse()*c.furniture.seat_facing(bed,bed.global_transform*fitted.get_aabb())
	var rest=c.furniture.furniture.get("furniture_a02_bed_01",{})
	var at=bounds.get_center(); at.y=bounds.position.y+.92
	check(not rest.is_empty() and rest.point.distance_to(house.to_global(at))<.001 and absf(atan2(facing.z,facing.x)-.000536)<.001,"rest point and original recline direction after re-entry")
	var cloth: PackedVector3Array=house.global_transform.affine_inverse()*cot.global_transform*cot.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var occupied=AABB(cloth[0],Vector3.ZERO)
	for v in cloth: occupied=occupied.expand(v)
	var opening=AABB(Vector3(-7.444,4.842,.069),Vector3(.21,.123,1.695))
	var data=fitted.surface_get_arrays(1)
	var ids: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array=frame*data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var clear=true; var window=true; var winding=true; var wall=1.
	for v in points: wall=minf(wall,v.x+7.47664-.035*(v.y-3.79584))
	for i in range(0,ids.size(),3):
		var a=ids[i]; var b=ids[i+1]; var d=ids[i+2]
		var box=AABB(points[a],Vector3.ZERO).expand(points[b]).expand(points[d])
		clear=clear and not box.intersects(occupied.grow(.004))
		window=window and not box.intersects(opening)
		var normal=(points[d]-points[a]).cross(points[b]-points[a])
		winding=winding and normal.dot(frame.basis*(normals[a]+normals[b]+normals[d]))>0.
	check(clear and window and wall>.005,"cotton clears by 4 mm, rail opening clear, cap clear of the sloping wall")
	check(winding and ids.size()>0 and ids.size()<=3500*3 and data[Mesh.ARRAY_TANGENT].size()==points.size()*4,"indexed timber, outward winding and complete tangents")
	print("WEST_BED triangles=",ids.size()/3.," wall_mm=",wall*1000.," cloth_x=",occupied.position.x," facing=",facing)
	Joinery.fit(visual)
	check(bed.mesh==fitted and visual.get_node("bed_02").mesh!=fitted and visual.get_node("bed_03").mesh!=fitted,"idempotent and scoped only to the western bed")
	if DisplayServer.get_name()=="headless": return
	eye=Camera3D.new(); c.map.add_child(eye)
	eye.cull_mask=p.camera.cull_mask & ~6; eye.current=true
	var ui=c.ui.visible; var hud=game.hud.visible
	c.ui.hide(); game.hud.hide()
	await expose("west-bed",Vector3(-4.54,5.41,1.61),Vector3(-7.14,4.86,.38),51.)
	await expose("west-tenon",Vector3(-6.43,5.15,.56),Vector3(-7.32,4.88,.19),40.)
	await expose("west-pair",Vector3(-6.11,5.15,.91),Vector3(-7.30,4.76,.91),44.)
	eye.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
	await step(3)
