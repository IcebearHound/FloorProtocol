extends SceneTree

var issues: Array[String] = []
var details: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		issues.append(label)

func write_report(path: String, data: Dictionary) -> void:
	var staging := path+"."+str(Time.get_ticks_usec())+".pending"
	var report := FileAccess.open(staging,FileAccess.WRITE)
	if not report:
		push_error("Cannot write validation report: "+str(FileAccess.get_open_error()))
		quit(1)
		return
	report.store_string(JSON.stringify(data,"\t"))
	report.close()
	var error := ERR_FILE_CANT_WRITE
	for attempt: int in 8:
		error = DirAccess.rename_absolute(staging,path)
		if error==OK: break
		OS.delay_msec(150)
	if error!=OK: issues.append("Cannot replace report "+path)

func run() -> void:
	var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var ids: Dictionary = {}
	for n: Node in scene.find_children("*","Node3D",true,false):
		if n.has_meta("building_id"):
			check(not ids.has(n.get_meta("building_id")),"Duplicate POI ID")
			ids[n.get_meta("building_id")] = true
	check(ids.size()==38,"Exactly 38 mapped POIs")
	check(scene.get_node("Ground/Roads").get_child_count()==8,"Four roads and four junctions")
	check(scene.get_node("Ground/Crosswalks").get_child_count()==20,"Twenty crosswalks")
	check(scene.get_node("Ground/Sidewalks").get_child_count()==40,"Forty sidewalk paths")
	check(scene.get_node("Ground/Walkways").get_child_count()==19,"Seventeen walkways and two park paths")
	var tree_count := 0
	var car_count := 0
	for child: Node in scene.get_node("Decoration").get_children():
		if str(child.name).begins_with("FEATURE"):
			if child.has_meta("source_meshes_preserved"):
				tree_count += 1
			else:
				car_count += 1
	check(tree_count==43 and car_count==6,"All 43 trees and 6 vehicles preserved from layout")
	var hospital_objects: Dictionary = {}
	for mesh: MeshInstance3D in scene.get_node("Buildings/B01").find_children("*","MeshInstance3D",true,false):
		hospital_objects[str(mesh.get_meta("source_node",""))] = true
	check(hospital_objects.size()==32,"All 32 supplied hospital meshes are assembled")
	var space := scene.get_world_3d().direct_space_state
	var samples: Array = []
	for position: Vector3 in [Vector3(0,3,74),Vector3(0,3,0),Vector3(-100,3,0),Vector3(100,3,0)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(position,position-Vector3(0,10,0)))
		check(not hit.is_empty(),"Ground collision at "+str(position))
	var underground := scene.get_node("Underground")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	var continuous_samples := 0
	for i: int in 4:
		var edge := underground.get_node("ue"+str(i)) as Node3D
		check(edge.get_child_count()>0 or edge.get_meta("uses_shared_junction",false),"Tunnel edge ue"+str(i)+" has geometry")
		var children := edge.get_children()
		for k: int in range(0,children.size(),maxi(2,children.size()/6)):
			var module := children[k] as Node3D
			var at := module.global_position
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(0,4,0),at-Vector3(0,3,0)))
			check(not hit.is_empty(),"Tunnel floor sample "+str(at))
			samples.append({"edge":i,"point":str(at),"hit":not hit.is_empty(),"height":hit.get("position",Vector3.ZERO).y})
		var from_id := str(edge.get_meta("from")).trim_prefix("u:")
		var to_id := str(edge.get_meta("to")).trim_prefix("u:")
		var a := (scene.get_node("Entrances/"+from_id) as Node3D).position-Vector3(0,1.8,0)
		var b := (scene.get_node("Entrances/"+to_id) as Node3D).position-Vector3(0,1.8,0)
		var path: Array[Vector3] = [a,b]
		if i==3:
			# The metro connection now turns and descends to a running-tunnel portal.
			path = [a]
			path.append_array(Array(scene.get_meta("metro_connector_path")))
		for segment: int in path.size()-1:
			a = path[segment]
			b = path[segment+1]
			var steps := ceili(a.distance_to(b))
			for j: int in steps+1:
				continuous_samples += 1
				var at := a.lerp(b,float(j)/steps)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(0,1,0),at-Vector3(0,0.5,0)))
				check(not hit.is_empty(),"Continuous tunnel floor ue"+str(i)+" at "+str(at))
				if j>0:
					var before := a.lerp(b,float(j-1)/steps)+Vector3(0,1.2,0)
					var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(before,at+Vector3(0,1.2,0)))
					check(wall.is_empty(),"Tunnel center blocked ue"+str(i)+" at "+str(at))
					var sweep := PhysicsShapeQueryParameters3D.new()
					sweep.shape = capsule
					sweep.transform = Transform3D(Basis.IDENTITY,before-Vector3(0,0.2,0))
					sweep.motion = at+Vector3(0,1.0,0)-sweep.transform.origin
					var safe := space.cast_motion(sweep)
					check(safe[0]>0.99,"Walkable capsule blocked ue"+str(i)+" at "+str(at))
	var entrances := 0
	for entry: Node3D in scene.get_node("Entrances").get_children():
		if not entry.has_meta("surface_position"):
			continue
		entrances += 1
		for level: String in ["surface_position","tunnel_position"]:
			var at: Vector3 = entry.get_meta(level)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(0,0.6,0),at-Vector3(0,0.6,0)))
			check(not hit.is_empty(),"Entrance landing "+str(entry.name)+" "+level)
	check(entrances==6,"Six connected entrances including both bathrooms")
	check(FileAccess.get_file_as_string("res://huaiyin_v6/map/huaiyin_map.tscn").contains("buffer = PackedFloat32Array("),"Paving instance transforms serialized")
	check(scene.find_children("*","StaticBody3D",true,false).size()>1000,"Imported asset collisions exist")
	details = {"issues":issues,"poi_count":ids.size(),"tree_count":tree_count,"car_count":car_count,"hospital_source_objects":hospital_objects.size(),"tunnel_collision_samples":samples,"continuous_tunnel_samples":continuous_samples,"preview_entrances":entrances,"body_count":scene.find_children("*","StaticBody3D",true,false).size()}
	write_report("res://huaiyin_v6/qa/validation.json",details)
	print(JSON.stringify({"issues":issues,"poi_count":ids.size(),"bodies":details.body_count}))
	scene.free()
	quit(0 if issues.is_empty() else 1)
