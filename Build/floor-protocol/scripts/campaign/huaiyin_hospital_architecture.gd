extends RefCounted
## Architectural repairs in B01's local metre frame, after the north rotation.
## G1 originally put four Madduck sample modules in mid-room to list every
## source piece (huaiyin-map-v6/map/build_map.gd::hospital). They describe no
## room. The treatment wing / observation wing get useful continuous returns.
const WallFinish=preload("res://scripts/campaign/huaiyin_hospital_wall_finish.gd")
const WallRemainder=preload("res://scripts/campaign/huaiyin_hospital_wall_remainder.gd")
const ORPHANS=["Tile_Wall_half","Tile_Wall_Doorway_2","Tile_Corner","Tile_corner"]
const REVISION=2
const SURVEY=preload("res://assets/clinic_2013/survey.tres")
const EAST_WALL_TBN="res://assets/huaiyin-b01-east-wall-tbn.tres"
const EAST_WALL_Z=[3.0,5.0,7.0,9.0]

static func apply(map: Node3D) -> Dictionary:
	var b: Node3D=map.get_node_or_null("Buildings/B01")
	if b==null or not map.has_meta("hospital_refinement") or not b.has_node("HospitalUpper"): return {}
	if b.has_meta("hospital_architecture"): return b.get_meta("hospital_architecture")
	var wall: MeshInstance3D
	var remove: Array[MeshInstance3D]=[]
	var ends=0
	var local=b.global_transform.affine_inverse()
	for child in b.get_children():
		if not child is MeshInstance3D or child.mesh==null: continue
		var source=str(child.get_meta("source_node",""))
		if source in ORPHANS: remove.append(child); continue
		if source!="Tile_Wall": continue
		var bounds=local*child.global_transform*child.mesh.get_aabb()
		var center=bounds.get_center()
		if absf(absf(center.x)-2)<.03 and absf(center.z-3)<.03 and absf(bounds.position.y)<.02 and absf(bounds.size.z-2)<.03:
			remove.append(child); ends+=1
		elif wall==null: wall=child
	# Fail closed on a different hospital version or an already mutated input.
	if remove.size()!=6 or ends!=2 or wall==null: return {}
	var source_mesh: Mesh=wall.mesh
	# The GLB was exported Z-up in mesh data. Its instances are Y-up
	# through their basis. Turn the installed wall, not its naked mesh axes.
	var installed_basis=(local*wall.global_transform).basis
	var wall_basis=Basis(Vector3.UP,-PI/2)*installed_basis
	var oriented=Transform3D(wall_basis,Vector3.ZERO)*source_mesh.get_aabb()
	if not oriented.size.is_equal_approx(Vector3(2,2.5,.1769163)): return {}
	var surface_materials: Array[Material]=[]
	for i in source_mesh.get_surface_count(): surface_materials.append(wall.get_active_material(i))
	var upper=b.get_node("HospitalUpper")
	var repairs=Node3D.new(); repairs.name="HospitalArchitecture"; b.add_child(repairs)
	var door_material=StandardMaterial3D.new()
	door_material.resource_name="Hospital door lining"; door_material.albedo_color=Color("98aaa2"); door_material.roughness=.78
	var header_material=StandardMaterial3D.new()
	header_material.resource_name="Hospital door header"; header_material.albedo_color=Color("c7d2ca"); header_material.roughness=.77
	var report={"revision":REVISION,"removed":[],"new_floor_zero":[],"upper_openings":[],"left_door_hardware":[],"furniture":[]}
	for n in remove:
		var bound=local*n.global_transform*n.mesh.get_aabb()
		report.removed.append({"path":str(map.get_path_to(n)),"min":str(bound.position),"max":str(bound.end),"source":n.get_meta("source_node")})
		n.free()
	for side in [-1.0,1.0]:
		# The old test opening at x=6 was occupied by the pharmacy desk and
		# seated pharmacist (especially obvious from the care side). The clear
		# bay at x=8.7 keeps staff and the whole clean desk in front of the wall.
		# In front of registration the whole opening moves outboard. The
		# eastern jamb stays on the stretcher route, clear of the stock desk.
		var axis=9.45 if side<0 else 8.70
		var split=(axis+1.15+12.)*.5
		for span in [Vector2(1.95,3.85),Vector2(3.85,5.75),Vector2(5.75,axis-1.15),Vector2(axis+1.15,split),Vector2(split,12.)]:
			var at=Vector3(side*(span.x+span.y)*.5,0,1.97)
			var panel=wall_tile(repairs,source_mesh,surface_materials,wall_basis,at,span.y-span.x)
			report.new_floor_zero.append({"path":str(map.get_path_to(panel)),"range_x":[minf(side*span.x,side*span.y),maxf(side*span.x,side*span.y)],"center_z":at.z})
		opening(repairs,Vector3(side*axis,0,1.97),false,2.30,door_material,header_material,true)
	# Keep the three-seat public bench on the lobby side of the repaired wall.
	# Its existing mesh and collider move as one. The pharmacy chair's back
	# touched the new wall by 4 cm; it only needs 9 cm farther into the lobby.
	move_furniture(b,map,"Bench",Vector3(-4.9,0,2.55),report.furniture)
	move_furniture(b,map,"Chair",Vector3(6,0,2.59),report.furniture)
	# One east leaf is authored; its black surrounding frame is in the wall,
	# not a second leaf. West has one leaf too, but its four original hardware
	# details were left on the static visual root when the leaf got a pivot.
	var west_pivot=map.get_node_or_null("Buildings/Hospital/Door_service_Hospital_Door_1")
	if west_pivot!=null and absf(west_pivot.rotation.y)<.01:
		for part in ["Handle_back_001","Handle_front_001","Lock_back_001","Lock_front_001"]:
			var hardware=b.get_node_or_null(part)
			if hardware is MeshInstance3D:
				hardware.reparent(west_pivot,true)
				report.left_door_hardware.append(str(map.get_path_to(hardware)))
	for level in [2,3]:
		var floor_node=upper.get_node("Floor"+str(level))
		var gates: Dictionary=SURVEY.get_meta("diagnostics_gates" if level==2 else "inpatient_gates")
		# Rehang the actual headers with their physical children. A change
		# of axis is required on 2F: the front pair now faces the gallery.
		for head in floor_node.get_children():
			if not head is MeshInstance3D or not head.mesh is BoxMesh: continue
			if not head.mesh.size.is_equal_approx(Vector3(.18,.36,2.)): continue
			var gate: Vector3=gates[quadrant(head.position)][0]
			var across=absf(gate.z)==1.
			head.position=Vector3(gate.x,2.32,gate.y)
			head.rotation.y=0. if across else PI*.5
			opening(floor_node,Vector3(gate.x,0,gate.y),across,2.,door_material,header_material,false)
			report.upper_openings.append({"floor":level,"center":[gate.x,gate.y],"clear_width":1.74,"clear_height":2.14})
	b.set_meta("hospital_architecture",report)
	# Finish the four east perimeter tiles after the partitions have kept the original mesh.
	var east:=finish_east_wall_shading(b,source_mesh as ArrayMesh)
	if east==null:
		push_error("B01 east walls: expected the authored four Tile_Wall instances and their original TBN input.")
	elif not WallFinish.install(b,source_mesh as ArrayMesh,east):
		push_error("B01 wall finish: nine original surfaces and the imported satin roughness are required.")
	elif not WallRemainder.install(b,source_mesh as ArrayMesh,east):
		push_error("B01 wall remainder: the verified interior walls and original two-surface window source are required.")
	return report

static func quadrant(at: Vector3) -> String:
	return str((2 if at.z>0 else 0)+(1 if at.x>0 else 0))

static func move_furniture(b: Node3D,map: Node3D,key: String,at: Vector3,report: Array):
	var furniture=b.get_node_or_null(key) as MeshInstance3D
	if furniture==null or furniture.mesh==null or furniture.get_meta("source_node","")!=key: return
	var old_bounds=furniture.transform*furniture.mesh.get_aabb()
	var centre=old_bounds.get_center()
	furniture.position+=at-Vector3(centre.x,old_bounds.position.y,centre.z)
	var new_bounds=furniture.transform*furniture.mesh.get_aabb()
	report.append({"path":str(map.get_path_to(furniture)),"before":str(old_bounds),"after":str(new_bounds)})

static func wall_tile(parent: Node3D,source: Mesh,materials: Array[Material],basis: Basis,at: Vector3,length: float) -> MeshInstance3D:
	var panel=MeshInstance3D.new(); panel.name="CarePartition"; panel.mesh=source
	parent.add_child(panel,true)
	var horizontal=Transform3D(basis,Vector3.ZERO)*source.get_aabb()
	var scale_basis=Basis.from_scale(Vector3(length/horizontal.size.x,1,1))*basis
	var scaled=Transform3D(scale_basis,Vector3.ZERO)*source.get_aabb()
	panel.transform=Transform3D(scale_basis,at-Vector3(scaled.get_center().x,scaled.position.y,scaled.get_center().z))
	for i in materials.size(): panel.set_surface_override_material(i,materials[i])
	panel.set_meta("hospital_source_part","Tile_Wall")
	# Convex supported wall thickness from the original trimmed bounds; no
	# duplicate concave seams or navigation obstacles at the passage itself.
	shape(parent,panel.name+"Collision",at+Vector3.UP*scaled.size.y/2,Vector3(length,scaled.size.y,scaled.size.z))
	return panel

static func opening(parent: Node3D,at: Vector3,sideways: bool,width: float,lining: Material,header: Material,build_header: bool):
	var frame=Node3D.new(); frame.name="CarePassage" if build_header else "RoomDoorLining"; parent.add_child(frame,true)
	frame.position=at; frame.rotation.y=PI/2 if sideways else 0
	var height=2.14
	for side in [-1.0,1.0]:
		var x=side*(width/2-.065)
		block(frame,"Jamb",Vector3(x,height/2,0),Vector3(.13,height,.216),lining)
	if build_header: block(frame,"DoorHeader",Vector3(0,2.32,0),Vector3(width,.36,.177),header)
	# Visually continuous trim: a shallow face under the existing visible
	# lintel, outside the head-clearance collision volume.
	block(frame,"HeadLining",Vector3(0,height+.024,0),Vector3(width,.048,.216),lining,false)

static func block(parent: Node3D,label: String,at: Vector3,size: Vector3,material: Material,solid: bool=true):
	var n=MeshInstance3D.new(); n.name=label; n.mesh=BoxMesh.new(); n.mesh.size=size
	n.material_override=material; n.position=at; parent.add_child(n,true)
	if solid: shape(n,"Collision",Vector3.ZERO,size)

static func shape(parent: Node3D,label: String,at: Vector3,size: Vector3):
	var body=StaticBody3D.new(); body.name=label; body.collision_layer=1; body.collision_mask=0
	body.position=at; parent.add_child(body,true)
	var collider=CollisionShape3D.new(); collider.name="Shape"; collider.shape=BoxShape3D.new(); collider.shape.size=size
	body.add_child(collider)

## A one-time layout authoring step. Existing prepared worlds are not mutated after loading.
static func finish_east_wall_shading(b: Node3D, source: ArrayMesh) -> ArrayMesh:
	if source==null or source.resource_name!="hospital_Plane" or source.get_surface_count()!=1:
		return null
	var walls: Array[MeshInstance3D]=[]
	var east_basis:=Basis(Vector3(0,0,-1),Vector3(1,0,0),Vector3(0,-1,0))
	for z in EAST_WALL_Z:
		var wall: MeshInstance3D
		for node in b.get_children():
			var m:=node as MeshInstance3D
			if m==null or m.get_meta("source_node","")!="Tile_Wall" or not m.position.is_equal_approx(Vector3(12,0,z)):
				continue
			if wall!=null or m.mesh!=source or not m.transform.basis.is_equal_approx(east_basis):
				return null
			wall=m
		if wall==null:
			return null
		walls.append(wall)
	var materials:=source.surface_get_material(0) as StandardMaterial3D
	var shadow:=source.shadow_mesh
	if (materials==null or materials.resource_name!="Walls_1" or materials.albedo_texture==null
			or materials.albedo_texture.resource_path!="res://huaiyin_v6/assets/hospital/hospital_Walls_1_BaseColor.png"
			or shadow==null or shadow.get_surface_count()!=1 or source.get_blend_shape_count()!=0):
		return null
	var payload:=load(EAST_WALL_TBN) as Resource
	if payload==null or int(payload.get_meta("revision",0))!=1:
		return null
	var surfaces: Array=source.get("_surfaces")
	var original: Dictionary=surfaces[0]
	var stock_tbn: PackedByteArray=payload.get_meta("stock_vertex_data",PackedByteArray())
	var corrected_tbn: PackedByteArray=payload.get_meta("corrected_vertex_data",PackedByteArray())
	if (stock_tbn.size()!=3360 or corrected_tbn.size()!=stock_tbn.size() or corrected_tbn==stock_tbn or original.get("vertex_data")!=stock_tbn
			or original.get("format")!=34896613399 or original.get("vertex_count")!=280 or original.get("index_count")!=708):
		return null
	var surface:=original.duplicate(false)
	surface["vertex_data"]=corrected_tbn
	var finished:=ArrayMesh.new()
	finished.resource_name="B01 east wall · continuous shading"
	finished.set("_surfaces",[surface])
	var rid:=finished.get_rid()
	if not rid.is_valid() or RenderingServer.mesh_get_surface_count(rid)!=1:
		return null
	# Bind to a real RID: setting shadow_mesh on an empty ArrayMesh leaves the renderer unbound.
	finished.shadow_mesh=shadow
	finished.custom_aabb=source.custom_aabb
	finished.lightmap_size_hint=source.lightmap_size_hint
	for wall in walls:
		wall.mesh=finished
	b.set_meta("hospital_east_wall_shading",1)
	return finished



