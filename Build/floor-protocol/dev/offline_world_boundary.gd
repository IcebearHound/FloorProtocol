extends RefCounted
## The real loader owns static layout/renderer assembly; the offline tool does
## not need to enter the campaign, create a player or bring up the facility.

static func prepare_static(game: Node) -> bool:
	var loader=game.campaign_loading
	loader.generation+=1; var ticket=loader.generation
	loader.busy=true; loader.show(); loader.pause_background()
	var residential: String=loader.SCENES[0]
	if not await loader.prepare_resources(residential,ticket): return false
	var map=loader.prepared_map
	return ticket==loader.generation and loader.prepared_path==residential and is_instance_valid(map) and map.is_inside_tree() and map.get_meta("prepared_runtime_layout",false) and map.get_meta("prepared_runtime_render",false) and not game.campaign.active and not game.facility_ready and game.local_player==null

static func orphans() -> Dictionary:
	var result={}
	for id in Node.get_orphan_node_ids():
		var node=instance_from_id(id)
		if not node is Node: continue
		var attached=[]; var walker=node
		while is_instance_valid(walker): attached.push_front(str(walker.name)); walker=walker.get_parent()
		var script=node.get_script()
		result[str(id)]={"class":node.get_class(),"path":"/".join(attached),"script":script.resource_path if script is Script else "","scene":node.scene_file_path,"queued":node.is_queued_for_deletion()}
	return result

static func witness(phase: String,observations: Dictionary):
	var current=orphans(); var previous=observations.get("boot",{})
	var new={}
	for id in current:
		if not previous.has(id): new[id]=current[id]
	observations[phase]=current
	var summary={}
	for node in new.values(): summary[node["class"]]=int(summary.get(node["class"],0))+1
	print("OFFLINE_WORLD_ORPHANS phase=",phase," total=",current.size()," added_since_boot=",new.size()," types=",JSON.stringify(summary))
	# Flush each witness so native teardown cannot erase the earliest identity
	# assigned to a later-leaked node. Only this isolated game user dir is used.
	var report=FileAccess.open("user://world-boundary-orphans.json",FileAccess.WRITE)
	if report: report.store_string(JSON.stringify(observations)); report.flush()
