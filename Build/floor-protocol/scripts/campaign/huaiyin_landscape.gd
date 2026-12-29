extends RefCounted
## One-time assembly of the service corner and the shared residential garden.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const GROUND="res://scenes/neighborhood/landscape_ground.scn"
const NAVIGATION="res://assets/huaiyin-v6-navigation-landscape.res"
const RETIRED=["PowerStairApproach","TowerServiceWalk","TowerClearLegs","TowerLadderArrival","A07_WorkingApron","A08_WorkingApron"]
const GRASS_SPOTS=[Vector2(-52.5,5.5),Vector2(-52.5,9),Vector2(-52.5,12.5),Vector2(-40.5,18.5),Vector2(-40.5,22),Vector2(-40.5,25.5),Vector2(-7.8,5.5),Vector2(-7.8,9),Vector2(-7.8,12.5),Vector2(-7.8,16),Vector2(-8.3,23.5),Vector2(-12,24.5),Vector2(-8.3,31.2),Vector2(-8.3,34.7),Vector2(-8.3,38.2),Vector2(-8.3,41.7)]
static func move_root(map: Node3D,path: String,destination: Vector3,records: Array):
	var node=map.get_node(path); var old=node.position; var shift=destination-old
	node.position=destination; records.append({"path":path,"from":old,"to":destination})
	for group in ["CivicJobs","NeighborhoodJobs"]:
		for holder in map.get_node(group).get_children():
			var action=holder.get_node_or_null("Action")
			if action and str(action.get_meta("work_building",""))==path: holder.position+=shift; records.append({"path":str(map.get_path_to(holder)),"shift":shift})
static func box(parent: Node3D,name: String,at: Vector3,size: Vector3,material: Material):
	var mesh=MeshInstance3D.new(); mesh.name=name; var geometry=BoxMesh.new(); geometry.size=size; geometry.material=material; mesh.mesh=geometry; mesh.position=at; parent.add_child(mesh)
	var body=StaticBody3D.new(); body.name="Solid"; mesh.add_child(body)
	var shape=CollisionShape3D.new(); var solid=BoxShape3D.new(); solid.size=size; shape.shape=solid; body.add_child(shape)
	return mesh
static func slab(parent: Node3D,name: String,rect: Rect2,material: Material,top: float=0):
	return box(parent,name,Vector3(rect.get_center().x,(top-.16)*.5,rect.get_center().y),Vector3(rect.size.x,top+.16,rect.size.y),material)
static func power_materials(map: Node3D) -> int:
	var building=map.get_node("Buildings/A07"); var cache={}; var count=0
	var wall=building.get_node("SideWall_002").get_active_material(0).duplicate()
	wall.resource_name="Painted transformer wall"; wall.metallic=.05; wall.roughness=.85; wall.uv1_triplanar=true; wall.uv1_scale=Vector3.ONE*.4
	for mesh in building.get_children():
		if not mesh is MeshInstance3D: continue
		for i in mesh.mesh.get_surface_count():
			var source=mesh.get_active_material(i)
			if not source is StandardMaterial3D: continue
			if source.resource_name=="BlackHole":
				mesh.set_surface_override_material(i,wall); count+=1; continue
			if not cache.has(source):
				var material=source.duplicate(); material.metallic=.1 if source.resource_name=="TransformerBoothRoof" else .0; material.roughness=.85; cache[source]=material
			mesh.set_surface_override_material(i,cache[source]); count+=1
	return count
static func install_ground(map: Node3D) -> bool:
	if not ResourceLoader.exists(GROUND): return false
	var bundle=load(GROUND).instantiate()
	for node in bundle.get_children():
		var path=str(node.get_meta("replacement_path")); var previous=map.get_node_or_null(path)
		var parent=map.get_node(path.get_base_dir())
		if previous: previous.free()
		Frame.regroup(node,parent); node.name=path.get_file()
	bundle.free(); return true
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("landscape_revision"): return
	var records=[]; var started=Time.get_ticks_usec()
	move_root(map,"Buildings/A07",Vector3(-49,0,33.5),records)
	move_root(map,"Buildings/UtilityRoom",Vector3(-49,.805,33.5),records)
	move_root(map,"Buildings/A08",Vector3(-49,0,44),records)
	move_root(map,"Buildings/WaterPump",Vector3(-44,0,40),records)
	move_root(map,"Decoration/FEATURE-12",Vector3(-31,0,12),records)
	move_root(map,"Decoration/FEATURE-3",Vector3(-43.5,0,31),records)
	var materials=power_materials(map)
	var routes=map.get_node("Ground/SiteLandscape/AccessRoutes"); var retired=[]
	for child in routes.get_children():
		for name in RETIRED:
			if str(child.name)==name or str(child.name)==name+"_LevelCourt": retired.append(str(child.name)); child.free(); break
	var restored=install_ground(map)
	var addition=Node3D.new(); addition.name="CommunityLandscape"; map.get_node("Ground").add_child(addition)
	var paving=map.get_node("Ground/SiteLandscape/Ground_CompoundPaving").material_override
	preload("res://scripts/campaign/huaiyin_court_joins.gd").yard(addition,paving)
	var grass=[]
	for mesh in map.get_node("Ground/OriginalLawnPatches").get_children():
		if not mesh is MeshInstance3D or Frame.relative(map,mesh).origin.x>0: continue
		grass.append(mesh)
	for i in mini(grass.size(),GRASS_SPOTS.size()):
		var mesh=grass[i]; var pose=Frame.relative(map,mesh)
		pose.basis=Basis.from_scale(Vector3(.22,.55,.22))*pose.basis
		var bounds=pose*mesh.mesh.get_aabb(); var point=GRASS_SPOTS[i]
		pose.origin+=Vector3(point.x-bounds.get_center().x,-.155-bounds.position.y,point.y-bounds.get_center().z)
		mesh.transform=Frame.relative(map,mesh.get_parent()).affine_inverse()*pose
		mesh.set_meta("community_planting",true)
		for body in mesh.find_children("*","StaticBody3D",true,false): body.free()
	map.set_meta("landscape_revision",1)
	map.set_meta("landscape_refinement",{"moves":records,"retired_routes":retired,"ground_restored":restored,"grass_groups":grass.size(),"power_materials":materials,"assembly_ms":(Time.get_ticks_usec()-started)/1000.0})
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var node=map.get_node_or_null("Navigation")
	if node and ResourceLoader.exists(NAVIGATION): node.navigation_mesh=load(NAVIGATION)
