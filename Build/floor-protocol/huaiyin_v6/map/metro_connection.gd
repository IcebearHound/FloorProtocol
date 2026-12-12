extends RefCounted
## Explicit, enclosed interfaces between sewer, running tunnel and station levels.
const Clip = preload("res://huaiyin_v6/map/mesh_openings.gd")
var b: SceneTree
var brick: Material
var concrete: Material
var tiles: Material
var level: float
var portal_x: float
var portal_z: float
var enclosure: Node3D
func _init(builder: SceneTree) -> void: b = builder

func source_material(title: String) -> Material:
 var m: MeshInstance3D = b.sources.metro.find_child("St",true,false)
 for i: int in m.mesh.get_surface_count():
  if m.get_active_material(i).resource_name==title: return m.get_active_material(i)
 return m.get_active_material(0)

func mesh(parent: Node3D, name_: String, st: SurfaceTool, mat: Material) -> MeshInstance3D:
 var m := MeshInstance3D.new()
 m.name = name_
 m.mesh = st.commit()
 m.material_override = mat
 parent.add_child(m)
 b.collision_for(m)
 return m

func quad(st: SurfaceTool, a: Vector3,c: Vector3,d: Vector3,e: Vector3) -> void:
 var normal := (d-a).cross(c-a).normalized()
 for v: Vector3 in [a,c,d,a,d,e]:
  st.set_normal(normal)
  st.set_uv(Vector2(v.x if absf(normal.x)<0.8 else v.z,v.z if absf(normal.y)>0.8 else v.y)/2.0)
  st.add_vertex(v)

func box(parent: Node3D, title: String, r: AABB, mat: Material) -> MeshInstance3D:
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var p := r.position
 var z := r.end
 quad(st,Vector3(p.x,z.y,p.z),Vector3(z.x,z.y,p.z),z,Vector3(p.x,z.y,z.z))
 quad(st,p,Vector3(p.x,p.y,z.z),Vector3(z.x,p.y,z.z),Vector3(z.x,p.y,p.z))
 quad(st,p,Vector3(z.x,p.y,p.z),Vector3(z.x,z.y,p.z),Vector3(p.x,z.y,p.z))
 quad(st,Vector3(p.x,p.y,z.z),Vector3(p.x,z.y,z.z),z,Vector3(z.x,p.y,z.z))
 quad(st,p,Vector3(p.x,z.y,p.z),Vector3(p.x,z.y,z.z),Vector3(p.x,p.y,z.z))
 quad(st,Vector3(z.x,p.y,p.z),Vector3(z.x,p.y,z.z),z,Vector3(z.x,z.y,p.z))
 return mesh(parent,title,st,mat)

func ramp(parent: Node3D,title: String,x0: float,x1: float,z0: float,z1: float,y0: float,y1: float,mat: Material) -> void:
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var a := Vector3(x0,y0,z0)
 var c := Vector3(x1,y0,z0)
 var d := Vector3(x1,y1,z1)
 var e := Vector3(x0,y1,z1)
 quad(st,a,c,d,e)
 quad(st,a,e,e-Vector3(0,0.25,0),a-Vector3(0,0.25,0))
 quad(st,c,c-Vector3(0,0.25,0),d-Vector3(0,0.25,0),d)
 mesh(parent,title,st,mat)

func local_box(title: String,lo: Vector3,size: Vector3,mat: Material) -> void:
 box(enclosure,title,AABB(lo-Vector3(12,0,0),size),mat)

func height(z: float) -> float:
 return lerpf(b.BELOW,level,clampf((z-67.5)/(portal_z-67.5),0,1))

func corridor() -> void:
 var group: Node3D = b.node(b.underground,"SewerMetroConnection")
 # Orthogonal union with two turns. Every non-portal edge has a wall and roof.
 var outline := PackedVector2Array([Vector2(-3.3,60),Vector2(3.3,60),Vector2(3.3,67.5),Vector2(portal_x+1.5,67.5),Vector2(portal_x+1.5,portal_z),Vector2(portal_x-1.5,portal_z),Vector2(portal_x-1.5,64.5),Vector2(-3.3,64.5)])
 var rectangles := [Rect2(-3.3,60,6.6,7.5),Rect2(portal_x-1.5,64.5,-3.3-portal_x+1.5,3),Rect2(portal_x-1.5,67.5,3,portal_z-67.5)]
 for i: int in rectangles.size():
  var r: Rect2 = rectangles[i]
  ramp(group,"Floor_%d"%i,r.position.x,r.end.x,r.position.y,r.end.y,height(r.position.y),height(r.end.y),concrete)
  # Solid roof with an inward underside; surface buildings cannot show through.
  var st := SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var a := Vector3(r.position.x,height(r.position.y)+4.2,r.position.y)
  var c := Vector3(r.end.x,a.y,r.position.y)
  var d := Vector3(r.end.x,height(r.end.y)+4.2,r.end.y)
  var e := Vector3(r.position.x,d.y,r.end.y)
  quad(st,e,d,c,a)
  mesh(group,"Ceiling_%d"%i,st,brick)
 for i: int in outline.size():
  # North mouth meets the original sewer; south mouth meets the tunnel side wall.
  if i in [0,4]: continue
  var a := outline[i]
  var z := outline[(i+1)%outline.size()]
  var st := SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var p := Vector3(a.x,height(a.y),a.y)
  var q := Vector3(z.x,height(z.y),z.y)
  quad(st,q,p,p+Vector3(0,4.2,0),q+Vector3(0,4.2,0))
  mesh(group,"Wall_%d"%i,st,brick)
 # Trim only the native trunk tail at the measured junction plane.
 Clip.cut_tree(b,b.underground.get_node("ue3"),AABB(Vector3(-4,b.BELOW-1,60),Vector3(8,9,60)))
 # Cut the running-tunnel side wall, never the passenger platform or ceiling.
 var row: Node3D = b.underground.get_node("DistantTrackTunnels/West")
 Clip.cut_tree(b,row,AABB(Vector3(portal_x-1.5,level-0.02,portal_z-0.3),Vector3(3,4.22,1.1)))
 var port: Vector3 = b.metro_port
 var route := PackedVector3Array([Vector3(0,b.BELOW,58),Vector3(0,b.BELOW,66),Vector3(portal_x,b.BELOW,66),Vector3(portal_x,b.BELOW,67.5),Vector3(portal_x,level,portal_z),port])
 b.world.set_meta("metro_connector_path",route)
 b.world.set_meta("metro_connection_kind","running_tunnel_side_portal")
 b.world.set_meta("metro_connection_outline",outline)
 for at: Vector3 in [Vector3(0,b.BELOW+3,65),Vector3(portal_x,b.BELOW+2.5,68),port+Vector3(0,2.8,0)]:
  var lamp := OmniLight3D.new()
  lamp.position = at
  lamp.light_color = Color("c7c2a1")
  lamp.light_energy = 0.4
  lamp.omni_range = 8
  group.add_child(lamp)

func build() -> void:
 concrete = source_material("ConcreteBare")
 tiles = source_material("tile_tile")
 brick = b.sources.sewer.find_child("Serwers_009",true,false).get_active_material(0)
 enclosure = b.node(b.underground,"MetroEnclosure")
 enclosure.transform = b.metro_root.transform
 var dz: float = b.subway_offsets[3]
 # Original source beam bays are not closed ceiling panels.
 local_box("PlatformCeiling",Vector3(5.66,6.105,-21.87343),Vector3(13.24,0.15,58.63112+dz+21.87343),concrete)
 var repair_z: float = 28.0+b.subway_offsets[2]
 local_box("UnusedBayFloor",Vector3(12.8,1.19689,repair_z),Vector3(6.0955,0.2,33.43128+b.subway_offsets[2]-repair_z),tiles)
 local_box("UnusedBaySideWall",Vector3(18.895,1.39689,repair_z),Vector3(0.15,4.71,33.43128+b.subway_offsets[2]-repair_z),tiles)
 local_box("StairArrivalFloor",Vector3(12.8,1.19689,53.2+dz),Vector3(5.095,0.2,55.035-53.2),tiles)
 local_box("WestPlatformEnd",Vector3(12.8,1.39689,-21.92),Vector3(6.10,4.71,0.15),tiles)
 local_box("WestAccessLintel",Vector3(10.55,4.0,-21.92),Vector3(2.25,2.105,0.15),concrete)
 # Retain both authored stair flights and concourse furniture as a coherent group.
 local_box("EastTunnelPortalHeader",Vector3(5.66,5.20,58.63112+dz-0.1),Vector3(5.4,1.45,0.3),concrete)
 local_box("ConcourseRoof",Vector3(9.537,10.063,61.927+dz),Vector3(8.353,0.15,16.715),concrete)
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 quad(st,Vector3(9.537-12,10.063,62.165+dz),Vector3(17.89-12,10.063,62.165+dz),Vector3(17.89-12,6.105,58.631+dz),Vector3(9.537-12,6.105,58.631+dz))
 mesh(enclosure,"StairTransitionCeiling",st,concrete)
 for x: float in [9.537,17.89]:
  local_box("StairSideWall",Vector3(x-0.08,1.39,55.03+dz),Vector3(0.08,8.67,7.135),tiles)
 # A narrow maintenance ledge follows the running tunnel, outside the rails.
 local_box("TunnelServiceLedge",Vector3(9.35,-0.08,-31.5),Vector3(1.2,0.2,4.5),concrete)
 ramp(enclosure,"ServiceToPlatformGrade",9.35-12,10.55-12,-27,-21.87343,0.12,1.39689,concrete)
 local_box("MaintenanceLanding",Vector3(9.35,1.19689,-21.87343),Vector3(3.45,0.2,1.10),tiles)
 level = b.METRO_BASE+0.12
 portal_x = b.metro_port.x
 portal_z = (b.metro_root.global_transform*Vector3(10.92-12,0.12,-30)).z
 corridor()
 var landing: Node3D = b.node(b.ground,"MetroEntranceLanding")
 ramp(landing,"SidewalkToEntrance",b.metro_hole.position.x,b.metro_hole.end.x,62.26,b.metro_hole.position.y,0.15,-0.16,b.landscape.materials.CivicStone)
 # Seal the short collar from the cut wall to the maintenance ledge.
 var wall_inner: float = (b.metro_root.global_transform*Vector3(10.55-12,0.12,-30)).z
 box(b.underground,"MetroPortalSill",AABB(Vector3(portal_x-1.5,level-0.2,portal_z),Vector3(3,0.2,wall_inner-portal_z+0.02)),concrete)
 for side: float in [-1.0,1.0]:
  box(b.underground,"MetroPortalJamb",AABB(Vector3(portal_x+side*1.5-(0.15 if side<0 else 0.0),level-0.05,portal_z-0.25),Vector3(0.15,4.4,wall_inner-portal_z+0.5)),brick)
 box(b.underground,"MetroPortalHeader",AABB(Vector3(portal_x-1.65,level+4.2,portal_z-0.25),Vector3(3.3,0.15,wall_inner-portal_z+0.5)),brick)
 b.world.set_meta("metro_maintenance_route",PackedVector3Array([
  b.metro_port,
  b.metro_root.global_transform*Vector3(10.05-12,0.12,-27),
  b.metro_root.global_transform*Vector3(10.05-12,1.39689,-21.87343),
  b.metro_root.global_transform*Vector3(12.2-12,1.39689,-20.9),
  b.metro_root.global_transform*Vector3(15-12,1.39689,-20.5)]))
 b.audit["metro_reconnection"] = {"translation":[-10,0,-12],"connection":"running_tunnel_side","rail_floor":level,"concourse_floor":b.METRO_BASE+5.58691}
