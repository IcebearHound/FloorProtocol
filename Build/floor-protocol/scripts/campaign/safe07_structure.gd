extends Node3D
## Ground level uses the same section drawing as the editor. Positions are
## in station metres, not the residential chapter's far-away world frame.
const SLABS=[Rect2(-30,-21,60,30),Rect2(-6,9,12,3)]
const BOUNDS=Rect2(-30,-21,60,33)
const SKY=3.38

static func on_slab(at: Vector3) -> bool:
	var spot=Vector2(at.x,at.z)
	for rect in SLABS:
		if rect.has_point(spot): return true
	return false

func marker(key: String) -> Transform3D:
	return $P.transform*get_node("P/Mounts/"+key).transform

func _enter_tree():
	# The landing owns its two sliding leaves and immutable collision stop.
	# Keep the unused landing placeholder for editing the sheet alone.
	var proxy=get_node_or_null("P/Doors/door_p_08")
	if proxy:
		proxy.get_parent().remove_child(proxy)
		proxy.free()
