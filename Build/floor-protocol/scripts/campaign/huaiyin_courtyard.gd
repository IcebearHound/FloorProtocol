extends RefCounted
## Authored paving/planting replacement, shared by full and incremental loads.
const ADDITION="res://scenes/neighborhood/courtyard_garden.scn"
const NAVIGATION="res://assets/huaiyin-v6-navigation-lodges.res"
const BOUNDS=Rect2(-55.2,-47.6,90.4,99.0)
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Plan=preload("res://scripts/campaign/garden_plan.gd")
const Outer=preload("res://scripts/campaign/huaiyin_outer_walks.gd")
static func inside(map: Node3D,node: Node3D) -> bool:
	var p=Frame.relative(map,node).origin
	return BOUNDS.has_point(Vector2(p.x,p.z))
static func retire(node: Node3D):
	node.hide()
	if node is CollisionObject3D: node.collision_layer=0; node.collision_mask=0
	for body in node.find_children("*","CollisionObject3D",true,false): body.collision_layer=0; body.collision_mask=0
static func trim_legacy_grass(map: Node3D,group: Node3D):
	# A chunk rooted at z=-48 can still cover the pond at z=-43.
	# Filter blade positions, not the chunk origin, at the site boundary.
	var removed=0; var off_lawn=0
	for node in group.get_children():
		if not node is MultiMeshInstance3D: continue
		var source=node.multimesh; var pose=Frame.relative(map,node); var kept=[]
		for i in source.instance_count:
			var instance=source.get_instance_transform(i); var at=pose*instance.origin
			if BOUNDS.has_point(Vector2(at.x,at.z)):
				removed+=1; continue
			if not Outer.lawn_at(at):
				off_lawn+=1; continue
			instance.origin.y-=at.y+.006
			kept.append(instance)
		if kept.is_empty(): retire(node)
		else:
			var trimmed=MultiMesh.new(); trimmed.transform_format=MultiMesh.TRANSFORM_3D; trimmed.mesh=source.mesh; trimmed.instance_count=kept.size()
			for i in kept.size(): trimmed.set_instance_transform(i,kept[i])
			node.multimesh=trimmed
	map.set_meta("courtyard_legacy_grass_removed",removed)
	map.set_meta("outer_walk_grass_removed",off_lawn)
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("courtyard_revision"): return
	var bundle=load(ADDITION).instantiate()
	for node in bundle.get_children():
		if node.has_meta("replacement_path"):
			var path=str(node.get_meta("replacement_path")); var old=map.get_node_or_null(path)
			if old: old.free()
			Frame.regroup(node,map.get_node(path.get_base_dir())); node.name=path.get_file()
		else: Frame.regroup(node,map.get_node("Ground"))
	bundle.free()
	var paving=map.get_node("Ground/SiteLandscape/Ground_CompoundPaving").material_override
	var retired=[]
	# Replace oversized original park furniture with the six human-scale seats.
	for node in map.get_node("Buildings/A05").get_children():
		if node is Node3D: retire(node)
	# Source scene scattered a dismantled van/office outside the abandoned house.
	for node in map.get_node("Buildings/A04").find_children("*","MeshInstance3D",true,false):
		var box=Frame.relative(map,node)*node.mesh.get_aabb()
		if Rect2(-2.5,43,10,8).has_point(Vector2(box.get_center().x,box.get_center().z)) and box.size.length()<12: retire(node)
	# Old abandoned-house debris intruded into the new public paths.
	for path in ["Buildings/A04/Basura_020","Buildings/A04/Teclado"]:
		var debris=map.get_node_or_null(path)
		if debris: retire(debris)
	# Source vegetation and its independently authored trunk colliders.
	for path in ["Vegetation","Ground/OriginalLawnPatches","Ground/SiteLandscape","GodotGrass"]:
		var group=map.get_node_or_null(path)
		if not group: continue
		if path=="GodotGrass": trim_legacy_grass(map,group); continue
		for node in group.get_children():
			if not node is Node3D or not inside(map,node): continue
			if path=="Ground/SiteLandscape" and not (node is MeshInstance3D or node is StaticBody3D): continue
			retire(node); retired.append(str(map.get_path_to(node)))
	# Keep house soil geometry (including garage/pond recesses); change its finish.
	for id in ["A02","A03"]:
		var house=map.get_node("Buildings/"+id)
		house.get_node("grass_soil").material_override=paving
		# The authored pond bed/shore patch rises to the new flat pavement.
		# Lift the original bank rocks and water by the same amount.
		for key in ["Rocks","Water"]:
			var node=house.get_node(key)
			node.position+=house.global_basis.inverse()*map.global_basis*Vector3.UP*Plan.POND_LIFT
		for node in house.get_children():
			var key=str(node.name).to_lower()
			if key=="grass_soil": continue
			if key.begins_with("tree") or key.begins_with("grass") or key.begins_with("bush") or key.begins_with("hedge") or key.begins_with("natureplants") or key.begins_with("plants_flowers") or key.begins_with("flowers"):
				retire(node); retired.append(str(map.get_path_to(node)))
	# The park's source uses numbered meshes/textures for trees and turf.
	for node in map.find_children("*","MeshInstance3D",true,false):
		if not inside(map,node): continue
		var material=node.get_active_material(0)
		if not material is StandardMaterial3D or not material.albedo_texture: continue
		if not material.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/park/"): continue
		var texture=material.albedo_texture.resource_path.get_file()
		var tile=int(texture.trim_prefix("3D Park Pack_").trim_suffix(".png"))
		if texture.begins_with("3D Park Pack_") and (tile in [0,2,4,6,8,32,34] or tile>=72):
			retire(node); retired.append(str(map.get_path_to(node)))
	for node in map.get_node("Buildings/A04").find_children("*","MeshInstance3D",true,false):
		var key=str(node.get_meta("source_node",node.name)).to_lower()
		if key.begins_with("grass") or key.begins_with("bush") or key.begins_with("tree") or key.begins_with("plant") or key.begins_with("flower") or key.begins_with("natureplant"):
			retire(node); retired.append(str(map.get_path_to(node)))
	# The source map defines FEATURE-1..6 as cars, FEATURE-7..49 as trees.
	for group in map.get_node("Decoration").get_children():
		if not inside(map,group): continue
		if str(group.name).begins_with("FEATURE-") and int(str(group.name).trim_prefix("FEATURE-"))>=7:
			retire(group); retired.append(str(map.get_path_to(group))); continue
		for node in group.get_children():
			var key=str(node.name).to_lower()
			if key.begins_with("tree") or key.begins_with("bush") or key.begins_with("grass") or key.begins_with("plants"):
				retire(node); retired.append(str(map.get_path_to(node)))
	map.set_meta("courtyard_revision",2)
	# Resident routes must follow this bake as well as the dynamic region.
	if ResourceLoader.exists(NAVIGATION):
		for key in load(NAVIGATION).get_meta("resident_routes",{}):
			var route=map.get_node_or_null("ResidentRoutes/Resident"+str(key))
			if not route: continue
			for child in route.get_children(): child.free()
			for at in load(NAVIGATION).get_meta("resident_routes")[key]:
				var marker=Marker3D.new(); marker.position=at; route.add_child(marker)
	var garden=map.get_node("Ground/GardenLandscape")
	preload("res://scripts/campaign/courtyard_sedge.gd").apply(garden)
	preload("res://scripts/campaign/park_lodges.gd").install(map)
	map.set_meta("courtyard_refinement",{"bounds":BOUNDS,"retired_plants":retired,"green_area":garden.get_meta("planted_area_m2"),"plants":garden.get_meta("plant_counts"),"assets":["PSX_Forest_Asset_Pack","ground-planters","lantern_pack"]})
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")=="huaiyin-v6" and ResourceLoader.exists(NAVIGATION): map.get_node("Navigation").navigation_mesh=load(NAVIGATION)
