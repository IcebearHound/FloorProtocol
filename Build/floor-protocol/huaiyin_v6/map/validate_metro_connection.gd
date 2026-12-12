extends "res://huaiyin_v6/map/validate_revision.gd"
func run() -> void:
 var scene := (load("res://huaiyin_v6/map/huaiyin_map.tscn") as PackedScene).instantiate() as Node3D
 root.add_child(scene)
 await physics_frame
 await physics_frame
 var station: Node3D = scene.get_node("Underground/B10")
 var space := scene.get_world_3d().direct_space_state
 var dz: float = station.get_meta("assembled_segment_offsets")[3]
 var port: Vector3 = scene.get_meta("metro_tunnel_port")
 var local_port := station.to_local(port)+Vector3(12,0,0)
 check(local_port.z < -21.87343-5,"Sewer meets running tunnel beyond the platform end")
 check(scene.get_meta("metro_connection_kind")=="running_tunnel_side_portal","Explicit track tunnel connection")
 var exit: Vector3 = scene.get_meta("metro_exit")
 check(exit.distance_to(Vector3(35.2,exit.y,51.4))<45,"Station entrance is closer to the compound")
 var roof_samples := 0
 var floor_samples := 0
 var floor_max_error := 0.0
 var route: PackedVector3Array = scene.get_meta("metro_connector_path")
 for i: int in route.size()-1:
  var count := maxi(1,ceili(route[i].distance_to(route[i+1])*4))
  for j: int in count+1:
   var at := route[i].lerp(route[i+1],float(j)/count)
   var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(0,0.4,0),at-Vector3(0,0.3,0)))
   check(not hit.is_empty(),"Connector floor exists at "+str(at))
   if not hit.is_empty():
    floor_max_error = maxf(floor_max_error,absf(hit.position.y-at.y))
    check(absf(hit.position.y-at.y)<0.08,"Connector floor matches the sloped route")
    floor_samples += 1
   var head := at+Vector3(0,1.75,0)
   var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(head,head+Vector3(0,5,0)))
   check(not roof.is_empty(),"Connector has a closed ceiling at "+str(at))
   roof_samples += 1
 var surfaces: Array = []
 for z: float in [-20,-10,0,10,20,30,40]:
  for x: float in [7.5,12,15,18]: surfaces.append(Vector3(x,3,z))
 for z: float in [62.4,64,68,72,76,78]: surfaces.append(Vector3(15.5,7.2,z+dz))
 for source_point: Vector3 in surfaces:
  var at := station.global_transform*(source_point-Vector3(12,0,0))
  var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3(0,5,0)))
  check(not hit.is_empty(),"Station ceiling seals sky at "+str(source_point))
  roof_samples += 1
 for z: float in [28.5,30,32.7]:
  var a := station.global_transform*Vector3(15-12,3,z+station.get_meta("assembled_segment_offsets")[2])
  var q := station.global_transform*Vector3(20-12,3,z+station.get_meta("assembled_segment_offsets")[2])
  check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(a,q)).is_empty(),"Former empty bay has a side wall")
 var sight_samples := 0
 var observation_points := [port+Vector3(0,1.7,-1.4),station.global_transform*Vector3(8.2-12,1.8,-30),station.global_transform*Vector3(15-12,3,54+dz)]
 for eye: Vector3 in observation_points:
  for elevation: float in [25,50,75]:
   for azimuth: int in range(0,360,15):
    var tilt := deg_to_rad(elevation)
    var az := deg_to_rad(float(azimuth))
    var direction := Vector3(cos(az)*cos(tilt),sin(tilt),sin(az)*cos(tilt))
    var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+direction*100))
    check(not hit.is_empty() and scene.get_node("Underground").is_ancestor_of(hit.collider),"Enclosure has no view to sky/surface: "+str(eye)+" / "+str(azimuth)+" / "+str(elevation))
    sight_samples += 1
 var hall_floor: float = station.position.y+5.58691
 for title: String in ["ticket_machine","automatic_ticket_gate"]:
  var m: MeshInstance3D = station.find_child(title,true,false)
  check(absf((m.global_transform*m.mesh.get_aabb()).position.y-hall_floor)<0.04,title+" belongs to concourse level")
 write_report("res://huaiyin_v6/qa/metro_connection_validation.json",{"issues":issues,"floor_samples":floor_samples,"ceiling_samples":roof_samples,"enclosure_sight_samples":sight_samples,"maximum_floor_error_m":floor_max_error,"entry":str(exit),"tunnel_port":str(port)})
 print("METRO_CONNECTION_VALIDATED ",issues)
 scene.free()
 quit(0 if issues.is_empty() else 1)
