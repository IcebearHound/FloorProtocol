extends RefCounted
## The fixed doorway stays solid while a previously open leaf closes on a new day.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")

static func locked(data: Dictionary,key: String) -> bool:
	return Rules.other_exit_locked(data,Layout.base_key(key))

# The side exits share the morning interlock. Describe the unfinished
# visit rather than advertising an opening command or a story flag.
static func seal(data: Dictionary,key: String) -> Dictionary:
	var door={"garden_door_left":"庭院门","garden_door_right":"庭院门","garage_front":"车库前门","garage_rear":"车库后门"}[Layout.base_key(key)]
	var f=data.five_day
	var why=pending_visit(f)
	return {"door":door,"glyph":why[0],"reason":why[1],"hint":door+"已锁 · "+why[1]}

static func pending_visit(f: Dictionary) -> Array:
	var done=f.done
	match f.event:
		"D1-01":
			if not done.has("repair_sms"): return [&"phone","先用手机报修"]
			if not done.has("admit"): return [&"inspect","先到正门核对维修单"]
			if not done.has("network"): return [&"repair","先修好网络"]
			return [&"exit","送客后关好正门"]
		"D2-01":
			if done.has("open") and not done.has("escape"): return [&"warning","先甩开闯进来的人"]
			if not done.has("receive"): return [&"inspect","到正门核对快递"]
			if not done.has("entry_camera") or not done.has("side_camera"): return [&"repair","先装好屋外的监控"]
			return [&"repair","先修补侧窗"]
		"D3-01":
			if done.has("place"): return [&"home","回屋关好正门"]
			if done.has("donate"): return [&"give","把帆布放进绿箱"]
			return [&"inspect","正门有人来取件"]
		"D4-01":
			if done.has("open") and not done.has("escape"): return [&"warning","先甩开闯进来的人"]
			if done.has("reject") or done.has("escape"): return [&"home","合上观察缝，等人离开"]
	return [&"inspect","先确认正门来客的身份"]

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
