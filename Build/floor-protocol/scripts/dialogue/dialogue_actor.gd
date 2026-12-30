extends RefCounted
## Resolve presentation actors without rotating gameplay anchors or network state.
static func find_avatar(root: Node) -> Node3D:
	if not is_instance_valid(root): return null
	if root.has_method("begin_dialogue"): return root
	for child in root.get_children():
		var found=find_avatar(child)
		if found: return found
	return null

static func for_station(c,key: String,allow_nearby: bool=true) -> Node3D:
	var base=c.Layout.base_key(key)
	if base in ["phone","alarm"]: return null
	if c.map_kind=="intake" and base in ["register","medical","meal"]:
		var index=["register","medical","meal"].find(base)
		for actor in c.map.get_children():
			if actor.get_meta("resident_index",-1)==index: return find_avatar(actor)
	var target=c.targets.get(key)
	if key=="parcel_desk": target=c.household_view.courier
	elif key=="records": target=c.household_view.security_guard
	elif key=="pet_keeper": target=c.companions.keeper
	elif c.civic_view.SPEAKERS.has(key) and c.Layout.active(c): target=c.map.get_node_or_null(c.civic_view.SPEAKERS[key])
	if not is_instance_valid(target): return null
	var avatar=find_avatar(target)
	if avatar: return avatar
	if key.begins_with("neighbor_"):
		avatar=find_avatar(target.get_parent())
		if avatar: return avatar
	# A convenient framing target isn't proof that this mouth spoke.
	if not allow_nearby: return null
	var at=target.global_position
	if base in ["visitor","vent"] and c.Layout.active(c):
		at=c.Layout.home_point(c,"Visitor" if base=="visitor" else "Watcher",c.Layout.house_for_key(key))
	var distance=3.5
	for candidate in c.get_tree().get_nodes_in_group("dialogue_actors"):
		if not c.map.is_ancestor_of(candidate) or not candidate.is_visible_in_tree(): continue
		var d=candidate.global_position.distance_to(at)
		if d<distance: avatar=candidate; distance=d
	return avatar

static func eye(actor: Node3D) -> Vector3:
	if is_instance_valid(actor.skeleton):
		for bone in actor.skeleton.get_bone_count():
			if actor.Motion.tag(actor.skeleton.get_bone_name(bone))=="head":
				return actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(bone).origin)+Vector3.UP*.08
	return actor.global_position+Vector3.UP*1.55
