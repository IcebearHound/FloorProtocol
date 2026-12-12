extends RefCounted
## B01 floor-zero only; source GLB, solid geometry and exterior Windows material remain stock.
const WINDOW_PAYLOAD="res://assets/huaiyin-b01-window-seam-tbn.tres"
const PHARMACY=[2.90,4.80,6.65]
const LAB_SIDE=[-7.0,-9.0]
const NORTH=[3.0,5.0,7.0,9.0,11.0]
const WINDOW_KEYS=["local_minus","both","both","both","local_plus"]

static func install(b: Node3D,stock: ArrayMesh,continuous: ArrayMesh) -> bool:
	var repairs:=b.get_node_or_null("HospitalArchitecture") as Node3D
	if repairs==null or stock==null or continuous==null or continuous.shadow_mesh!=stock.shadow_mesh: return false
	var pharmacy: Array[MeshInstance3D]=[]
	for i in range(PHARMACY.size()):
		var room:=repairs.get_node_or_null("CarePartition%d"%(6+i)) as MeshInstance3D
		if (room==null or room.get_meta("hospital_source_part","")!="Tile_Wall"
				or not room.position.is_equal_approx(Vector3(PHARMACY[i],0,1.97))): return false
		pharmacy.append(room)
	var left:=exact_slots(b,"Tile_Wall",LAB_SIDE,false)
	var windows:=exact_slots(b,"Tile_Wall_Window",NORTH,true)
	if left.size()!=2 or windows.size()!=5: return false
	var material:=stock.surface_get_material(0) as StandardMaterial3D
	var east:=exact_slots(b,"Tile_Wall",[3.0],false,12.0)
	if east.size()!=1 or east[0].mesh!=continuous or material==null: return false
	var satin:=east[0].get_active_material(0) as StandardMaterial3D
	if satin==null or satin==material or not satin.roughness_texture is CompressedTexture2D: return false
	var indoor: Array[MeshInstance3D]=[]
	indoor.assign(pharmacy+left)
	for wall in indoor:
		if wall.mesh!=stock or wall.material_override!=null or wall.get_active_material(0)!=material: return false
	var window:=windows[0].mesh as ArrayMesh
	if window==null or window.get_surface_count()!=2 or window.surface_get_material(0)!=material: return false
	var preserved_glass: Array[Material]=[]
	for wall in windows:
		var pane:=wall.get_active_material(1)
		if (wall.mesh!=window or wall.material_override!=null or wall.get_active_material(0)!=material
				or pane==null or pane.resource_name not in ["Window","Two-sided hospital window glass"]): return false
		preserved_glass.append(wall.get_surface_override_material(1))
	var payload:=load(WINDOW_PAYLOAD) as Resource
	if payload==null or payload.get_meta("revision",0)!=1: return false
	var left_tip:=make_window_variant(window,payload,"local_minus")
	var middle:=make_window_variant(window,payload,"both")
	var right_tip:=make_window_variant(window,payload,"local_plus")
	if left_tip==null or middle==null or right_tip==null: return false
	var meshes: Array[ArrayMesh]=[left_tip,middle,middle,middle,right_tip]
	for wall in indoor:
		wall.mesh=continuous
		wall.set_surface_override_material(0,satin)
	for i in range(windows.size()):
		windows[i].mesh=meshes[i]
		if windows[i].get_surface_override_material(1)!=preserved_glass[i]:
			windows[i].set_surface_override_material(1,preserved_glass[i])
	b.set_meta("hospital_wall_remainder",{"revision":1,"seams":7,"satin":5,"tile":5,"window_variants":3,"windows":5})
	return true
static func exact_slots(b: Node3D,part: String,places: Array,window: bool,side_x: float=2.0) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D]=[]
	var plane:=Basis(Vector3(-1,0,0),Vector3(0,0,-1),Vector3(0,-1,0))
	var corridor:=Basis(Vector3(0,0,-1),Vector3(1,0,0),Vector3(0,-1,0))
	for place in places:
		var one: MeshInstance3D
		var center:=Vector3(place,0,-10) if window else Vector3(side_x,0,place)
		for child in b.get_children():
			var m:=child as MeshInstance3D
			if m==null or m.get_meta("source_node","")!=part or not m.position.is_equal_approx(center): continue
			if one!=null or not m.transform.basis.is_equal_approx(plane if window else corridor): return []
			one=m
		if one==null or one.get_node_or_null("AssetCollision")==null: return []
		found.append(one)
	return found

static func make_window_variant(source: ArrayMesh,payload: Resource,key: String) -> ArrayMesh:
	var data:=payload
	var count:=2
	if data==null or source==null or source.get_surface_count()!=count or source.shadow_mesh==null or source.get_blend_shape_count()!=0:
		return null
	var base: PackedByteArray=data.get_meta("stock_vertex_data",PackedByteArray())
	var after: PackedByteArray=data.get_meta(key,PackedByteArray())
	var stock: Array=source.get("_surfaces")
	var wall: Dictionary=stock[0]
	if (wall.get("vertex_data")!=base or base.size()!=after.size() or base==after or wall.get("format")!=34359742487
			or wall.get("vertex_count")!=552 or wall.get("index_count")!=1752): return null
	var surface: Dictionary=wall.duplicate(false)
	surface["vertex_data"]=after
	var pending:=stock.duplicate(false)
	pending[0]=surface
	var mesh:=ArrayMesh.new()
	mesh.resource_name="B01 isolated interior seam "+key
	mesh.set("_surfaces",pending)
	var rid:=mesh.get_rid()
	if not rid.is_valid() or RenderingServer.mesh_get_surface_count(rid)!=count: return null
	mesh.shadow_mesh=source.shadow_mesh
	mesh.custom_aabb=source.custom_aabb
	mesh.lightmap_size_hint=source.lightmap_size_hint
	var read: Array=mesh.get("_surfaces")
	var measured: Dictionary=read[0].duplicate(false)
	if measured.get("vertex_data")!=after: return null
	measured["vertex_data"]=base
	read[0]=measured
	if read.size()!=count or mesh.get_aabb()!=source.get_aabb() or mesh.shadow_mesh!=source.shadow_mesh:
		return null
	for i in range(count):
		var serialized: Dictionary=read[i]
		if not serialized.recursive_equal(stock[i],0): return null
	return mesh


