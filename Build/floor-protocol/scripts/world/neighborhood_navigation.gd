extends NavigationRegion3D
## An isolated map keeps the hidden facility's navigation out of the suburb.
var neighborhood_map=RID()
func _ready():
	neighborhood_map=NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(neighborhood_map,navigation_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(neighborhood_map,navigation_mesh.cell_height)
	NavigationServer3D.map_set_active(neighborhood_map,true)
	set_navigation_map(neighborhood_map)
	# Packed scenes cannot retain NavigationServer RIDs or metadata Node
	# references. Rebind existing passages before live door state updates.
	var domain=get_parent()
	if domain is Node3D:
		for link in domain.find_children("*","NavigationLink3D",true,false):
			link.set_navigation_map(neighborhood_map)
			var pivot_name=""
			if str(link.name).begins_with("Passage_"): pivot_name="Door_"+str(link.name).trim_prefix("Passage_")
			elif str(link.name)=="UpperBathroomPassage": pivot_name="Door_interior_Door_005"
			elif str(link.name).begins_with("EntryPassage"): pivot_name="EntryHinge"+str(link.name).trim_prefix("EntryPassage")
			elif str(link.name).begins_with("StoragePassage"): pivot_name="StorageDoor"+str(link.name).trim_prefix("StoragePassage")
			var pivot=link.get_parent().get_node_or_null(NodePath(pivot_name)) if not pivot_name.is_empty() else null
			if pivot is Node3D and pivot.has_meta("door_key"): pivot.set_meta("passage_link",pivot.get_path_to(link))
func _exit_tree():
	if neighborhood_map.is_valid():
		set_navigation_map(RID())
		NavigationServer3D.free_rid(neighborhood_map); neighborhood_map=RID()
