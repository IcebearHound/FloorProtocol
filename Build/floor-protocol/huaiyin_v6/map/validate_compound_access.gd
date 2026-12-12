extends "res://huaiyin_v6/map/validate_walk.gd"
func run() -> void:
 var p := (load("res://huaiyin_v6/preview/preview.tscn") as PackedScene).instantiate() as Node3D
 root.add_child(p)
 p.set_physics_process(false)
 Engine.physics_ticks_per_second = 300
 Engine.time_scale = 5
 await physics_frame
 await physics_frame
 var routes := {
 "A01_forecourt":[Vector3(-43,0.15,0),Vector3(-43,0.15,-6.4)],
 "A02_frontdoor":[Vector3(-12.856,0.15,0),Vector3(-12.856,0.004,-8.76),Vector3(-12.856,0.008,-14.6),Vector3(-12.856,0.475,-18.35)],
 "A03_frontdoor":[Vector3(18.734,0.15,0),Vector3(18.734,0.004,-8.76),Vector3(18.734,0.008,-14.6),Vector3(18.734,0.475,-18.35)],
 "A02_driveway":[Vector3(-16.6,0.15,0),Vector3(-16.6,0.004,-8.76),Vector3(-16.6,0.004,-18.3)],
 "A03_driveway":[Vector3(14.99,0.15,0),Vector3(14.99,0.004,-8.76),Vector3(14.99,0.004,-18.3)],
 "A04_porch":[Vector3(0,0.15,42),Vector3(23.794,0.15,42),Vector3(23.794,0.510,35.84),Vector3(23.794,0.510,34.35)],
 "A05_seating":[Vector3(-49.35,0.15,0),Vector3(-49.35,0.02,17.1)],
 "A07_power":[Vector3(0,0.15,35.67),Vector3(-14.6,0.15,35.67),Vector3(-16.6,0.805,35.67)],
 "A08_ladder":[Vector3(0,0.15,43.7),Vector3(-20.5,0.15,43.7),Vector3(-20.5,0.15,45.8),Vector3(-24.375,0.15,45.45)],
 "A09_booth":[Vector3(0,0.15,48.20331),Vector3(-10.8,0.103,48.20331),Vector3(-11.85,0.1,48.20331)]}
 var samples: Array = []
 var space: PhysicsDirectSpaceState3D = p.world.get_world_3d().direct_space_state
 var band: PackedVector2Array = p.world.get_meta("abandoned_retained_ground_outline")
 var tolerance_band := Geometry2D.offset_polygon(band,0.01)[0]
 var patio: MeshInstance3D = p.world.get_node("Buildings/A04").find_child("Patio",true,false)
 check(patio.get_meta("retained_native_ground_band",false),"Native yard is trimmed to the building outline")
 for s: int in patio.mesh.get_surface_count():
  check(patio.get_active_material(s).resource_name=="Pasto2","Narrow abandoned border keeps its original material")
  for v: Vector3 in patio.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
   var at := patio.global_transform*v
   check(Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),tolerance_band),"Original yard never extends beyond the narrow retained border")
 for at: Vector2 in [Vector2(5,8),Vector2(28,8),Vector2(-5,10),Vector2(12,40),Vector2(29,43)]:
  var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,0.25,at.y),Vector3(at.x,-1,at.y)))
  check(not hit.is_empty() and absf(hit.position.y-0.15)<0.002,"Outer abandoned yard meets the public paving level")
 var material: Material = p.world.get_node("Ground/Walkways/PATH_6").get_child(0).material_override
 for m: MeshInstance3D in p.world.get_node("Ground/SiteLandscape/AccessRoutes").find_children("*","MeshInstance3D",true,false):
  check(m.material_override==material,"Every new walk uses the entrance tile texture and grid")
 var vegetation: Array[Node] = p.world.get_node("Buildings/A04").find_children("Grass*","MeshInstance3D",true,false)
 check(vegetation.size()>100,"All native abandoned-yard tufts are retained")
 for m: MeshInstance3D in vegetation:
  var at := (m.global_transform*m.mesh.get_aabb()).get_center()
  check(Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),band),"Source tufts sit in the retained border")
  for body: StaticBody3D in m.find_children("*","StaticBody3D",true,false): check(body.collision_layer==0,"Leaf cards cannot obstruct walking")
 for label: String in routes:
  var path: Array = routes[label]
  # Closely spaced rays catch discontinuities even where the controller can step.
  var previous := 0.0
  var first := true
  for i: int in path.size()-1:
   var a: Vector3 = path[i]
   var z: Vector3 = path[i+1]
   var count := ceili(a.distance_to(z)/0.1)
   for j: int in count+1:
    var at := a.lerp(z,float(j)/count)
    var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,1.2,at.z),Vector3(at.x,-1,at.z)))
    check(not hit.is_empty(),label+" has a collidable surface")
    if hit.is_empty(): continue
    var title := str(p.world.get_path_to(hit.collider))
    check(not "PavingCollision" in title,label+" has no bare base-floor gaps at "+str(at))
    if not first:
     var allowed := 0.33 if label in ["A02_frontdoor","A03_frontdoor","A07_power"] else 0.06
     check(absf(hit.position.y-previous)<allowed,label+" unexpected vertical edge at "+str(at)+" : "+str(hit.position.y-previous))
    previous = hit.position.y
    first = false
   samples.append({"route":label,"segment":i,"last_height":previous})
  await traverse(p,path,label+"_in")
  check(absf(p.walker.position.y-path[-1].y)<0.08,label+" reaches the actual destination floor height")
  path.reverse()
  await traverse(p,path,label+"_out")
  check(absf(p.walker.position.y-path[-1].y)<0.08,label+" returns at the public pavement height")
 write_report("res://huaiyin_v6/qa/compound_access_validation.json",{"issues":issues,"walks":results,"surface_samples":samples})
 print("COMPOUND_ACCESS_VALIDATED ",issues)
 p.free()
 quit(0 if issues.is_empty() else 1)
