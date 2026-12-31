extends RefCounted
## Only homes, the hospital and the diner provide drinking dispensers.
const KEEP=["HouseA","HouseB","Hospital","Diner"]
const KEEP_VISUALS=["A02","A03","B01","B03"]
const NAVIGATION="res://assets/huaiyin-v6-navigation-water.res"
static func keeps_target(key: String) -> bool:
	for building in KEEP:
		if key.begins_with("water_"+building+"_"): return true
	return false
static func dispenser_part(node: Node) -> bool:
	var name=str(node.name).to_lower()
	if node.get_meta("facility","")=="drinking_water": return true
	if str(node.get_meta("water_source","")).begins_with("water_"): return true
	if str(node.get_meta("campaign_target","")).begins_with("water_"): return true
	if name.begins_with("waterdispenser") or name=="water_dispenser" or name.begins_with("watercoolercollision") or name=="drinkingwater": return true
	# Some authored collision boxes received automatic node names. Remove
	# their hidden mesh too, using the water interaction tag on the body.
	if node is MeshInstance3D:
		for child in node.get_children():
			if child is PhysicsBody3D and str(child.get_meta("campaign_target","")).begins_with("water_"): return true
	return false
static func prune(parent: Node,map: Node,removed: Array):
	for node in parent.get_children():
		if dispenser_part(node):
			removed.append(str(map.get_path_to(node)))
			parent.remove_child(node); node.free()
		else: prune(node,map,removed)
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var navigation=map.get_node_or_null("Navigation")
	if navigation and ResourceLoader.exists(NAVIGATION): navigation.navigation_mesh=load(NAVIGATION)
static func apply(map: Node3D,retained_navigation: NavigationMesh=null):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	if map.has_meta("water_facility_cleanup"): return
	# The full street arrives with its final mesh. Keep the dispenser
	# cleanup, without first re-installing the water-only bake.
	if not retained_navigation or map.get_node("Navigation").navigation_mesh!=retained_navigation:
		prepare_navigation(map)
	var removed=[]
	for building in map.get_node("Buildings").get_children():
		if str(building.name) in KEEP or str(building.name) in KEEP_VISUALS: continue
		prune(building,map,removed)
	map.set_meta("water_facility_cleanup",removed)
