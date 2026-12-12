extends RefCounted
## Surveyed entrance levels, in metres. Original building transforms stay intact.
var b: SceneTree
var patches: Array[Dictionary] = []
var plant_ring: PackedVector2Array
var retained: PackedVector2Array
var target: Node3D
const CLIP = preload("res://huaiyin_v6/map/mesh_openings.gd")
func _init(builder: SceneTree) -> void: b = builder

func polygon(r: Rect2) -> PackedVector2Array:
 return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])

func patch(title: String, r: Rect2, h: float=0.15, end_h: float=0.15, axis: int=1) -> void:
 patches.append({"name":title,"rect":r,"height":h,"end_height":end_h,"axis":axis})
 b.landscape.zones.push_front({"name":title,"rect":r,"surface":"CompoundPaving"})

func configure() -> void:
 # This outline follows the source Casa roof/porch silhouette, including its
 # concave western wing. It was measured from all projected source triangles.
 var outline := PackedVector2Array([Vector2(14.636,12.925),Vector2(30.718,12.925),Vector2(30.996,20.191),Vector2(30.996,35.981),Vector2(16.633,35.981),Vector2(16.613,30.077),Vector2(4.551,30.077),Vector2(4.551,33.846),Vector2(-5.313,33.846),Vector2(-5.313,20.24),Vector2(14.636,20.24)])
 retained = Geometry2D.offset_polygon(outline,0.85,Geometry2D.JOIN_MITER)[0]
 plant_ring = Geometry2D.offset_polygon(outline,0.4,Geometry2D.JOIN_MITER)[0]
 patch("ApartmentSouthForecourt",Rect2(-54.395,-6.885,21.725,4.455))
 for dx: float in [0.0,31.59]:
  var id := "A02" if dx==0.0 else "A03"
  patch(id+"_DrivewayJoin",Rect2(-18.85257+dx,-8.76187,7.30,6.33187),0.004,0.15)
  patch(id+"_DoorWalk",Rect2(-14.35060+dx,-15.35,2.79803,6.58813),0.008,0.008)
  patch(id+"_DrivewayLevel",Rect2(-18.85257+dx,-19.01,4.50197,10.24813),0.008,0.008)
 patch("ParkWalk",Rect2(-50.65,2.43,2.6,14.55),0.15,0.02)
 patch("ParkArrival",Rect2(-53.0,16.98,7.0,1.15),0.02,0.02)
 patch("PowerStairApproach",Rect2(-15.15,34.37,12.72,2.6))
 patch("TowerServiceWalk",Rect2(-21.4,42.8,18.97,1.8))
 patch("TowerClearLegs",Rect2(-21.4,44.6,1.8,2.1))
 patch("TowerLadderArrival",Rect2(-25.3,45.1,3.9,1.6))
 patch("BoothDoorApproach",Rect2(-11.28707,46.90331,8.85707,2.6),0.1,0.15,0)
 # A dedicated graded approach reaches the original porch without a buried
 # low ramp, an accidental kerb at its foot, or a 28 cm step at its head.
 patch("AbandonedPorchRamp",Rect2(22.544,35.84,2.5,6.16),0.510018,0.15)
 b.world.set_meta("abandoned_retained_ground_outline",retained)
 b.world.set_meta("abandoned_retained_ground_width",0.85)
 b.world.set_meta("compound_entrance_patches",patches)

func subtract(polys: Array[PackedVector2Array], cutter: PackedVector2Array) -> Array[PackedVector2Array]:
 var out: Array[PackedVector2Array] = []
 for poly: PackedVector2Array in polys:
  for piece: PackedVector2Array in Geometry2D.clip_polygons(poly,cutter):
   # Our patches are tessellated into 1 m cells so a cutter cannot leave a hole.
   if not Geometry2D.is_polygon_clockwise(piece): out.append(piece)
 return out

func keep_native_ground() -> void:
 var building: Node3D = b.poi.get_node("A04")
 building.scene_file_path = ""
 var marker := building.get_node_or_null("Viewpoint")
 if marker: marker.free()
 var m := building.find_child("Patio",true,false) as MeshInstance3D
 var inverse := m.global_transform.affine_inverse()
 var baked := ArrayMesh.new()
 for s: int in m.mesh.get_surface_count():
  var arrays := m.mesh.surface_get_arrays(s)
  var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
  var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
  var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
  var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
  var st := SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  st.set_material(m.get_active_material(s))
  for i: int in range(0,indices.size(),3):
   var p: Vector3 = m.global_transform*vertices[indices[i]]
   var q: Vector3 = m.global_transform*vertices[indices[i+1]]
   var r: Vector3 = m.global_transform*vertices[indices[i+2]]
   var tri := PackedVector2Array([Vector2(p.x,p.z),Vector2(q.x,q.z),Vector2(r.x,r.z)])
   var denom := (tri[1]-tri[0]).cross(tri[2]-tri[0])
   if absf(denom)<0.000001: continue
   if Geometry2D.is_polygon_clockwise(tri): tri.reverse()
   for part: PackedVector2Array in Geometry2D.intersect_polygons(tri,retained):
    var ids := Geometry2D.triangulate_polygon(part)
    for k: int in ids:
     var at := part[k]
     var origin := Vector2(p.x,p.z)
     var v := (at-origin).cross(Vector2(r.x,r.z)-origin)/denom
     var w := (Vector2(q.x,q.z)-origin).cross(at-origin)/denom
     var u := 1.0-v-w
     st.set_uv(uvs[indices[i]]*u+uvs[indices[i+1]]*v+uvs[indices[i+2]]*w)
     st.set_normal((normals[indices[i]]*u+normals[indices[i+1]]*v+normals[indices[i+2]]*w).normalized())
     st.add_vertex(inverse*(p*u+q*v+r*w))
  st.commit(baked)
 for c: Node in m.get_children():
  if c is StaticBody3D: c.free()
 m.mesh = baked
 m.set_meta("retained_native_ground_band",true)
 b.collision_for(m)
 redistribute_details(building)
 # Tufts belong to the source scene. Retain them, placing those outside the
 # narrow band into that band rather than leaving dry weeds through paving.
 # Props, van, walls, furniture and their material bindings are untouched.

func redistribute_details(building: Node3D) -> void:
 var grasses: Array[MeshInstance3D] = []
 for m: MeshInstance3D in building.find_children("Grass*","MeshInstance3D",true,false):
  grasses.append(m)
 var slots: Array[Vector2] = []
 for i: int in plant_ring.size():
  var a := plant_ring[i]
  var z := plant_ring[(i+1)%plant_ring.size()]
  var count := maxi(1,ceili(a.distance_to(z)/0.45))
  for j: int in count:
   var at := a.lerp(z,(j+0.5)/count)
   if Rect2(21.7,35,4.2,8).has_point(at): continue
   slots.append(at)
 for i: int in grasses.size():
  var m := grasses[i]
  var box: AABB = m.global_transform*m.mesh.get_aabb()
  var at := slots[int(float(i)*slots.size()/grasses.size())]
  m.set_meta("prior_ground_detail_transform",m.transform)
  m.global_position += Vector3(at.x-box.get_center().x,0.16-box.position.y,at.y-box.get_center().z)
  m.set_meta("retained_border_plant",true)
  # Transparent leaf cards are vegetation, not walls across a walk.
  for body: StaticBody3D in m.find_children("*","StaticBody3D",true,false): body.collision_layer = 0
 for id: String in ["A02","A03"]:
  var house: Node3D = b.poi.get_node(id)
  for m: MeshInstance3D in house.find_children("*","MeshInstance3D",true,false):
   if not str(m.name).begins_with("trash_can") and not str(m.name).begins_with("Garbage_bags"): continue
   var box: AABB = m.global_transform*m.mesh.get_aabb()
   if box.get_center().z < -10.0: continue
   m.set_meta("prior_ground_detail_transform",m.transform)
   m.position += Vector3(-3.8,0.1,0)
   m.set_meta("clears_extended_driveway",true)

func elevation(spec: Dictionary, at: Vector2) -> float:
 var r: Rect2 = spec.rect
 var t := (at[spec.axis]-r.position[spec.axis])/r.size[spec.axis]
 return lerpf(spec.height,spec.end_height,clampf(t,0,1))

func slab(spec: Dictionary, cutters: Array[PackedVector2Array]) -> void:
 var r: Rect2 = spec.rect
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_normal(Vector3.UP)
 var vertices := 0
 for x: int in range(floori(r.position.x),ceili(r.end.x)):
  for z: int in range(floori(r.position.y),ceili(r.end.y)):
   var cell := r.intersection(Rect2(x,z,1,1))
   if not cell.has_area(): continue
   var polys: Array[PackedVector2Array] = [polygon(cell)]
   for cut: PackedVector2Array in cutters: polys = subtract(polys,cut)
   for poly: PackedVector2Array in polys:
    var indices := Geometry2D.triangulate_polygon(poly)
    for i: int in range(0,indices.size(),3):
     # Godot front faces use clockwise winding in 3D.
     for k: int in [indices[i],indices[i+1],indices[i+2]]:
      var p := poly[k]
      st.set_uv(p)
      st.add_vertex(Vector3(p.x,elevation(spec,p),p.y))
      vertices += 1
 if vertices==0: return
 if not is_equal_approx(spec.height,spec.end_height):
  # Close the exposed sides of each graded slab; a slope must read as a
  # supported paved surface instead of a paper-thin floating plane.
  var boundary := polygon(r)
  for i: int in boundary.size():
   var a := boundary[i]
   var z := boundary[(i+1)%boundary.size()]
   b.revision.quad(st,Vector3(a.x,elevation(spec,a),a.y),Vector3(a.x,-0.16,a.y),Vector3(z.x,-0.16,z.y),Vector3(z.x,elevation(spec,z),z.y))
 st.generate_normals()
 var m := MeshInstance3D.new()
 m.name = spec.name
 m.mesh = st.commit()
 m.material_override = b.landscape.sidewalk_material
 m.set_meta("surveyed_hardscape",true)
 target.add_child(m)
 b.collision_for(m)

func build() -> void:
 target = b.node(b.ground.get_node("SiteLandscape"),"AccessRoutes")
 keep_native_ground()
 var common: Array[PackedVector2Array] = []
 for h: Rect2 in b.revision.holes: common.append(polygon(h))
 # Leave complete authored aprons at their measured native heights.
 common.append(polygon(Rect2(-18.68822,44.75131,7.40115,5.89492)))
 for group: String in ["Walkways","Sidewalks","CompactOuterFrontages"]:
  var root: Node = b.ground.get_node_or_null(group)
  if not root: continue
  for m: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
   var box: AABB = m.global_transform*m.mesh.get_aabb()
   common.append(polygon(Rect2(box.position.x,box.position.z,box.size.x,box.size.z)))
 var used: Array[PackedVector2Array] = common.duplicate()
 for spec: Dictionary in patches:
  slab(spec,used)
  used.append(polygon(spec.rect))
 used.append(retained)
 for zone: Dictionary in b.landscape.zones:
  if zone.surface!="CompoundPaving": continue
  slab({"name":zone.name+"_LevelCourt","rect":zone.rect,"height":0.15,"end_height":0.15,"axis":1},used)
  used.append(polygon(zone.rect))
 b.audit["compound_access"] = {"public_level":0.15,"native_band_metres":0.85,"patches":patches.size()}
