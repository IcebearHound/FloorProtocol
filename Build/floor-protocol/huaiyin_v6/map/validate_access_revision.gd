extends "res://huaiyin_v6/map/validate_revision.gd"
func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	for shaft: Node3D in scene.get_node("AccessShafts").get_children():
		for body: StaticBody3D in shaft.get_node("CoverHinge").find_children("*","StaticBody3D",true,false): body.collision_layer = 0
	await physics_frame
	var shaft_samples := 0
	for entry: Node3D in scene.get_node("Entrances").get_children():
		if entry.get_meta("access_type","")!="ladder": continue
		var at: Vector3 = entry.get_meta("shaft_center")
		var floor_y: float = scene.get_meta("underground_depth_m")
		var axis: Vector3 = entry.get_meta("climb_bottom")
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(axis.x,at.y+0.03,axis.z),Vector3(axis.x,floor_y+2.6,axis.z)))
		check(hit.is_empty(),str(entry.name)+" has an open floor and sewer vault")
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = capsule
		q.transform.origin = Vector3(axis.x,floor_y+1.0,axis.z)
		q.motion = Vector3(0,at.y-floor_y+0.1,0)
		check(space.cast_motion(q)[0]>0.99,str(entry.name)+" full height capsule clears the ladder shaft")
		shaft_samples += 1
		var shaft := scene.get_node("AccessShafts/"+str(entry.name)) as Node3D
		var ladder := shaft.get_node("AlignedLadder") as Node3D
		var box := model_box(ladder)
		check(box.position.y<floor_y+0.04 and box.end.y>at.y-0.07,str(entry.name)+" ladder spans floor to hatch underside")
		check(box.position.x>=at.x-0.551 and box.end.x<=at.x+0.551 and box.position.z>=at.z-0.551 and box.end.z<=at.z+0.551,str(entry.name)+" entire ladder stays within shaft walls")
		check(ladder.global_basis.x.is_equal_approx(entry.get_meta("ladder_facing")),str(entry.name)+" ladder faces its underground passage")
		var cover := scene.get_node(entry.get_meta("cover_path")) as Node3D
		var animation := cover.get_node("CoverAnimation") as AnimationPlayer
		check(animation.has_animation("open") and animation.has_animation("close"),str(entry.name)+" serialized opening and closing animations")
		animation.play("open")
		animation.seek(0.35,true)
		check(is_equal_approx(cover.rotation.z,float(cover.get_meta("open_angle"))*0.5),str(entry.name)+" actual hinge animates halfway")
		animation.stop()
		cover.rotation.z = 0
		if str(entry.name).ends_with("Bathroom"):
			check(cover.has_node("OriginalFloorboardSurface") and not cover.has_node("OriginalManhole"),str(entry.name)+" wooden floor replaces metal cover")
			var panel := cover.get_node("OriginalFloorboardSurface") as MeshInstance3D
			var pbox: AABB = panel.global_transform*panel.mesh.get_aabb()
			check(absf(pbox.end.y-at.y)<0.002 and pbox.size.x>1.09 and pbox.size.z>1.09,str(entry.name)+" original floor patch sits flush and fills opening")
			cover.rotation.z = cover.get_meta("open_angle")
			var open_box := model_box(cover)
			check(open_box.end.x<=at.x+0.552 and open_box.position.x>=at.x+0.39,str(entry.name)+" open panel stays clear of bathroom wall and climbing capsule")
			var thickness := cover.get_node("WoodenPanelThickness") as MeshInstance3D
			var panel_shape := BoxShape3D.new()
			panel_shape.size = (thickness.mesh as BoxMesh).size*0.99
			var panel_query := PhysicsShapeQueryParameters3D.new()
			panel_query.shape = panel_shape
			for fraction: float in [0.25,0.5,0.75,1.0]:
				cover.rotation.z = float(cover.get_meta("open_angle"))*fraction
				panel_query.transform = thickness.global_transform
				var contacts := space.intersect_shape(panel_query)
				for contact: Dictionary in contacts:
					check(false,str(entry.name)+" moving wooden panel intersects "+str(contact.collider.get_path()))
			cover.rotation.z = 0
	check(shaft_samples==5,"Three exterior and two bathroom ladder shafts")
	var z: float = scene.get_meta("bathroom_branch_z")
	var branch_samples := 0
	for id: String in ["A02","A03"]:
		var at: Vector3 = scene.get_node("Entrances/"+id+"_Bathroom").get_meta("shaft_center")
		var below: float = scene.get_meta("underground_depth_m")
		var steps := ceili(absf(at.x)*4)
		for i: int in steps:
			var p := Vector3(lerpf(0,at.x,float(i)/steps),below,z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.7,0),p-Vector3(0,0.3,0)))
			check(not hit.is_empty(),id+" branch floor at "+str(p))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = capsule
			q.transform.origin = p+Vector3(0,1,0)
			q.motion = Vector3(signf(at.x)*0.26,0,0)
			check(space.cast_motion(q)[0]>0.99,id+" branch passage at "+str(p))
			branch_samples += 1
		var h := scene.get_node("Buildings/"+id) as Node3D
		for title: String in ["Bathroom_cabinet","Washbasin_03","Flower_Table","bathtub","Toilet_01"]:
			var m := h.find_child(title,true,false) as MeshInstance3D
			check(m!=null,id+" retains "+title)
			for surface: int in m.mesh.get_surface_count():
				var material := m.get_active_material(surface) as StandardMaterial3D
				check(material!=null and material.albedo_texture!=null,id+" texture on "+title+" surface "+str(surface))
		var door := h.get_node("BathroomDoor") as Node3D
		check(door.find_children("*","MeshInstance3D",true,false).size()==1,id+" original House door installed")
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = capsule
		q.transform.origin = door.global_position+Vector3(0.46,1.0,-0.5)
		q.motion = Vector3(0,0,1)
		check(space.cast_motion(q)[0]>0.99,id+" open bathroom door is passable")
	var rect: Rect2 = scene.get_meta("compound_bounds")
	check(rect.get_area()<float(scene.get_meta("compound_previous_area_m2"))*0.91,"Compound footprint reduced at least nine percent")
	check(rect.get_area()<float(scene.get_meta("compound_last_revision_area_m2"))*0.94,"Compound shrinks again from previous revision")
	for building: Node3D in scene.get_node("Buildings").get_children():
		var box := model_box(building)
		if box.size==Vector3.ZERO: continue
		var footprint := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
		if str(building.name).begins_with("A"):
			check(rect.encloses(footprint),str(building.name)+" complete asset stays inside compound")
		for road: Rect2 in scene.get_meta("road_bounds"):
			check(not road.grow(-0.05).intersects(footprint),str(building.name)+" clears relocated carriageways")
	for item: Node3D in scene.get_node("Decoration").get_children():
		for road: Rect2 in scene.get_meta("road_bounds"):
			check(not road.has_point(Vector2(item.position.x,item.position.z)),str(item.name)+" clears the road")
	var env: Environment = scene.get_node("Atmosphere/WorldEnvironment").environment
	check(env.ambient_light_energy<0.25 and not env.fog_enabled,"Reduced ambient light without weather fog")
	check(float(scene.get_meta("day_sun_energy"))<0.6,"Direct sunlight reduced from previous bright rendering")
	var paving_samples := 0
	for wall: Node3D in scene.get_node("Ground/Compound").get_children():
		for fence: Node3D in wall.get_children():
			var p := fence.global_position
			var center := rect.get_center()
			if absf(p.x-rect.position.x)<0.1: p.x -= 0.15
			elif absf(p.x-rect.end.x)<0.1: p.x += 0.15
			elif p.z<center.y: p.z -= 0.15
			else: p.z += 0.15
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.6,0),p-Vector3(0,0.1,0)))
			check(not hit.is_empty() and absf(hit.position.y-0.15)<0.02,"Fence meets sidewalk at "+str(p))
			# Sample just beyond the 2.43 m sidewalk: the next surface must be a road.
			var direction := (p-fence.global_position).normalized()
			var road_point := fence.global_position+direction*2.65
			var road_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(road_point+Vector3(0,0.8,0),road_point-Vector3(0,0.5,0)))
			check(not road_hit.is_empty() and (scene.get_node("Ground/Roads").is_ancestor_of(road_hit.collider) or scene.get_node("Ground/Crosswalks").is_ancestor_of(road_hit.collider)),"Fence sidewalk joins arterial road at "+str(road_point))
			paving_samples += 1
	for path: Node3D in scene.get_node("Ground/Sidewalks").get_children():
		if path.get_child_count()==0: continue # Inner paths are replaced by the adjoining perimeter.
		var m := path.get_child(0) as MeshInstance3D
		check(m.get_meta("continuous_miter_joints",false),str(path.name)+" continuous corner mesh")
		check(m.material_override.resource_name=="DowntownOriginalConcreteTiles",str(path.name)+" previous gas station sidewalk tiles")
		if int(str(path.name).trim_prefix("SIDEWALK_"))<25: continue
		# All top triangles must have physical support at their centroids, including corner joins.
		var faces := m.mesh.get_faces()
		for i: int in range(0,faces.size(),3):
			var p := (faces[i]+faces[i+1]+faces[i+2])/3
			if absf(p.y-0.15)>0.001: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.4,0),p-Vector3(0,0.1,0)))
			check(not hit.is_empty(),str(path.name)+" corner collision at "+str(p))
			paving_samples += 1
	var station := scene.get_node("Underground/B10") as Node3D
	for title: String in ["ticket_machine","trash_can","Chair","Vending_machine","automatic_ticket_gate"]:
		var m := station.find_child(title,true,false) as MeshInstance3D
		var box: AABB = m.global_transform*m.mesh.get_aabb()
		var p := Vector3(box.get_center().x,box.position.y,box.get_center().z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3(0,0.02,0),p-Vector3(0,0.16,0)))
		check(not hit.is_empty(),title+" stands on station floor")
	for i: int in range(1,9):
		var poster := station.find_child("Poster_%02d"%i,true,false) as MeshInstance3D
		check(poster.get_meta("station_furniture",false),"Poster %d placed independently of train"%i)
		var box: AABB = poster.global_transform*poster.mesh.get_aabb()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(box.get_center()+Vector3(0,0,0.06),box.get_center()-Vector3(0,0,0.45)))
		check(not hit.is_empty(),"Poster %d has wall support"%i)
	var booth := station.find_child("Estruc",true,false) as MeshInstance3D
	check(absf((booth.global_transform*booth.mesh.get_aabb()).position.y+0.15)<0.01,"Entrance kiosk floor meets plaza")
	for side: String in ["West","East"]:
		var n := scene.get_node("Underground/DistantTrackTunnels/"+side)
		check(n.get_meta("length_m")>190 and n.get_meta("fade_to_black_m")==80.0,side+" track extends beyond its black fade")
		check(n.has_node("BlackTermination"),side+" has no visible sky beyond tunnel")
	write_report("res://huaiyin_v6/qa/access_revision_validation.json",{"issues":issues,"ladder_shafts":shaft_samples,"branch_samples":branch_samples,"paving_samples":paving_samples,"compound_area_m2":rect.get_area()})
	print("ACCESS_REVISION_VALIDATED ",issues)
	scene.free()
	quit(0 if issues.is_empty() else 1)
