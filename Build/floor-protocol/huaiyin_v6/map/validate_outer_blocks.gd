extends "res://huaiyin_v6/map/validate_revision.gd"

func separation(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(0,maxf(a.position.x-b.end.x,b.position.x-a.end.x)),maxf(0,maxf(a.position.y-b.end.y,b.position.y-a.end.y))).length()

func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var before: Rect2 = scene.get_meta("outer_previous_bounds")
	var after: Rect2 = scene.get_meta("outer_compact_bounds")
	check(after.get_area()<before.get_area()*0.8,"Occupied building envelope shrinks at least twenty percent")
	var footprints: Dictionary = scene.get_meta("outer_asset_footprints")
	check(footprints.size()==28,"All 28 complete outer asset assemblies are packed")
	for id: String in footprints:
		var n := scene.get_node("Buildings/"+id) as Node3D
		var bounds := model_box(n)
		var actual := Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		check(actual.position.distance_to(footprints[id].position)<0.01 and actual.size.distance_to(footprints[id].size)<0.01,id+" saved complete bounds match packed bounds")
		check(n.scale.is_equal_approx(Vector3.ONE),id+" has not been scaled down")
	var pairs := [["T01","T02"],["T02","T03"],["T03","B03"],["B04","B05"],["T04","T05"],["T05","T06"],["B01","T18"],["T16","B02"],["T16","T17"],["B09","T15"],["T15","OriginalSurvivalCamp"],["B08","T14"],["B09","T14"],["B07","T08"],["T08","T09"],["T09","T10"],["B06","T13"],["T13","T12"]]
	var gaps: Dictionary = {}
	for pair: Array in pairs:
		var gap := separation(footprints[pair[0]],footprints[pair[1]])
		gaps[str(pair[0])+" / "+str(pair[1])] = gap
		check(gap>2.95 and gap<3.05,str(pair)+" keeps a three metre clear gap")
	var mail := scene.get_node("Buildings/B07")
	check(mail.find_children("*","MeshInstance3D",true,false).size()>10,"Mail station retains its added original delivery props")
	var space := scene.get_world_3d().direct_space_state
	var samples := 0
	for path: Node3D in scene.get_node("Ground/CompactOuterFrontages").get_children():
		var m := path.get_child(0) as MeshInstance3D
		var vertices := m.mesh.get_faces()
		for i: int in range(0,vertices.size(),3):
			var p := (vertices[i]+vertices[i+1]+vertices[i+2])/3
			if absf(p.y-0.15)>0.001: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.5,0),p-Vector3(0,0.05,0)))
			check(not hit.is_empty() and absf(hit.position.y-0.15)<0.02,str(path.name)+" continuous pedestrian paving")
			samples += 1
	var station := scene.get_node("Underground/B10")
	for name_: String in ["Estruc","Stairs_01"]:
		var m := station.find_child(name_,true,false) as MeshInstance3D
		var box: AABB = m.global_transform*m.mesh.get_aabb()
		var f := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
		for id: String in footprints:
			check(not f.intersects(footprints[id]),id+" clears the retained metro entrance and kiosk")
	write_report("res://huaiyin_v6/qa/outer_blocks_validation.json",{"issues":issues,"before_envelope_m2":before.get_area(),"after_envelope_m2":after.get_area(),"reduction_percent":(1-after.get_area()/before.get_area())*100,"moved_assets":footprints.size(),"neighbor_gaps_m":gaps,"frontage_samples":samples})
	print("OUTER_BLOCKS_VALIDATED ",issues)
	scene.free()
	quit(0 if issues.is_empty() else 1)
