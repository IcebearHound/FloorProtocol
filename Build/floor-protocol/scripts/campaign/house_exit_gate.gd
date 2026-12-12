extends RefCounted
## The fixed doorway stays solid while a previously open leaf closes on a new day.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")

static func locked(data: Dictionary,key: String) -> bool:
	return Rules.other_exit_locked(data,Layout.base_key(key))

static func update(c,key: String,pivot: Node3D,is_locked: bool):
	if Layout.base_key(key) not in Rules.OTHER_EXITS: return
	var stored=pivot.get_meta("daily_exit_gate",NodePath(""))
	var body: StaticBody3D
	var resolved_local_path=false
	if typeof(stored)==TYPE_NODE_PATH and not stored.is_empty():
		body=pivot.get_node_or_null(stored) as StaticBody3D
		resolved_local_path=is_instance_valid(body) and body.get_parent()==pivot.get_parent()
		if not resolved_local_path: body=null
	elif typeof(stored)==TYPE_OBJECT and is_instance_valid(stored) and stored is StaticBody3D and stored.get_parent()==pivot.get_parent(): body=stored
	# Old baked/duplicated metadata can still point at a different map's node.
	# Resolve the sibling in this instance before creating another barrier.
	if not is_instance_valid(body): body=pivot.get_parent().get_node_or_null("DailyExitGate_"+key.replace(":","_")) as StaticBody3D
	if not is_instance_valid(body):
		var target=c.targets.get(key) as Area3D
		if not is_instance_valid(target): return
		var source: CollisionShape3D=null
		for child in target.get_children():
			if child is CollisionShape3D: source=child; break
		if source==null or source.shape==null: return
		body=StaticBody3D.new(); body.name="DailyExitGate_"+key.replace(":","_")
		body.collision_layer=0; body.collision_mask=2; body.set_meta("campaign_target",key)
		pivot.get_parent().add_child(body); body.global_transform=target.global_transform
		var shape=CollisionShape3D.new(); shape.shape=source.shape.duplicate(); shape.transform=source.transform
		body.add_child(shape)
	if not resolved_local_path: pivot.set_meta("daily_exit_gate",pivot.get_path_to(body))
	var layer=1 if is_locked else 0
	if body.collision_layer!=layer: body.collision_layer=layer
