extends RefCounted
## Keep the author's proportions; antenna height must not determine body size.
const Library=preload("res://scripts/asset_library.gd")
const KEY="devices/radio"
const SOURCE="AssetPack/Object/radio/radio.obj"
const WIDTH=.32
const BODY_FRACTION=.139313/.552261

static func place(parent: Node3D,at: Vector3,yaw: float=0.0,width: float=WIDTH) -> Node3D:
	var radio=Library.new().place(parent,KEY,at,width,0,yaw)
	radio.set_meta("indexed_source",SOURCE)
	return radio

static func body_bounds(radio: Node3D) -> AABB:
	var box=Library.new().bounds(radio)
	box.size.y*=BODY_FRACTION
	return box

static func refresh_baked(map: Node3D):
	# Older map packages embed the entire old kit. Replace only its visual
	# child so the job's labels, interaction areas and completion state survive.
	for node in map.find_children("*","Node3D",true,false):
		if not is_instance_valid(node): continue
		if node.get_meta("asset_key","")!="horror/radio": continue
		for child in node.get_children():
			if child is Node3D and (str(child.name).begins_with("HorrorKit") or child is MeshInstance3D): child.free()
		var model=Library.new().instantiate(KEY); node.add_child(model)
		var box=Library.new().bounds(model); var factor=WIDTH/box.size.x
		model.scale*=factor; model.position-=Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
		node.set_meta("asset_key",KEY); node.set_meta("indexed_source",SOURCE); node.set_meta("normalized_size",box.size*factor)
