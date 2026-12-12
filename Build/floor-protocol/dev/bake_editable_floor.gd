extends RefCounted

static func encode(value,root):
	if value is Node: return root.get_path_to(value)
	if value is Dictionary:
		var result={}
		for key in value: result[key]=encode(value[key],root)
		return result
	if value is Array:
		var result=[]
		for item in value: result.append(encode(item,root))
		return result
	return value

static func own(node,root):
	for child in node.get_children():
		# Flatten imported instances before assigning local owners; otherwise the
		# scene loader creates inherited children and then replaces them with the
		# serialized local copies, leaving orphan meshes and duplicate surfaces.
		if str(child.name).begins_with("@"): child.name="Baked"+str(child.name).replace("@","_")
		child.scene_file_path=""
		child.owner=root
		own(child,root)

static func bake(world):
	var map=load("res://scripts/editable_floor.gd").new(); map.name="Floor07"
	world.add_child(map)
	var npc=world.reception_npc
	var spawn=Marker3D.new(); spawn.name="ReceptionSpawn"; world.add_child(spawn); spawn.transform=npc.transform
	world.remove_child(npc); npc.queue_free()
	# Keep scripts as small runtime controllers; all geometry is saved as nodes.
	var controllers=Node3D.new(); controllers.name="Controllers"; map.add_child(controllers)
	var parts=[world.layout,world.architecture,world.dressing,world.wing]
	for i in range(parts.size()):
		parts[i].name=["Layout","Surfaces","Supplies","Relays"][i]
	var areas=Node3D.new(); areas.name="Areas"; map.add_child(areas)
	var groups={}
	for id in ["corridor"]+world.layout.zones.map(func(z): return z.id):
		var area=Node3D.new(); area.name=id; areas.add_child(area); groups[id]={}
		for kind in ["Walls","Props","Lights","Interactions","Signs"]:
			var section=Node3D.new(); section.name=kind; area.add_child(section); groups[id][kind]=section
	# Bind each supply's model, label and interaction to a single editable parent.
	for key in world.dressing.collected_nodes:
		var item=world.dressing.collected_nodes[key]
		var holder=Node3D.new(); holder.name="Supply_"+key; world.add_child(holder)
		holder.global_position=item.global_position
		item.reparent(holder,true); world.targets[key].area.reparent(holder,true)
		if world.dressing.supply_lights.has(key): world.dressing.supply_lights[key].reparent(holder,true)
	for key in world.doors:
		var door=world.doors[key]; door.root.name="Door_"+key
		world.targets[key].area.reparent(door.root,true)
	for container in [world]+parts:
		for child in container.get_children():
			if child==map or child in parts: continue
			if child is WorldEnvironment:
				child.environment.ssao_enabled=false
				child.environment.volumetric_fog_enabled=false
				child.environment.glow_enabled=false
				child.name="Atmosphere"; child.reparent(map,true); continue
			if not child is Node3D: continue
			var position=child.global_position
			var kind="Walls" if child.has_meta("wall_segment") or str(child.name).begins_with("Skirting") else "Lights" if child is Light3D else "Interactions" if child is Area3D or child is Marker3D else "Signs" if child is Label3D else "Props"
			var group=groups[world.layout.at(position).id][kind]
			if str(child.name).begins_with("@"):
				child.name=str(child.get_meta("asset_key",child.get_class())).replace("/","_")+"_%03d" % group.get_child_count()
			child.reparent(group,true)
	for part in parts: part.reparent(controllers,true)
	var data={}
	for key in ["mats","targets","doors","fixtures","labels","layout","architecture","dressing","wing"]: data[key]=world.get(key)
	data.surfaces=world.architecture.surfaces
	data.layout_data={}
	for key in ["zones","corridors","portals","routes","wall_segments","removed_overlap"]: data.layout_data[key]=world.layout.get(key)
	data.dressing_data={}
	for key in ["collected_nodes","supply_lights","equipment"]: data.dressing_data[key]=world.dressing.get(key)
	data.relays=world.wing.relays; data.reception_spawn=spawn; data.asset_counts=world.library.instances; data.order_labels=world.order_labels
	own(map,map)
	map.registry=encode(data,map)
	var packed=PackedScene.new(); var error=packed.pack(map)
	if error==OK: error=ResourceSaver.save(packed,"res://scenes/floor_07.tscn")
	print("EDITABLE_MAP_SAVED ",error," walls=",world.layout.wall_segments.size()," removed_overlap_m=",world.layout.removed_overlap)
	world.get_tree().quit(error)
