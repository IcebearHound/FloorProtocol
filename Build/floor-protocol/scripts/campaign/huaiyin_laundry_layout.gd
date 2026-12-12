extends RefCounted
## Rotate the complete shop around its building footprint, retaining the street landscaping.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("laundry_layout_revision"): return
	var visual=map.get_node("Buildings/B04")
	var shell=visual.get_node("Laundry_building")
	var center=(Frame.relative(map,shell)*shell.get_aabb()).get_center(); center.y=0
	var rotation=Basis(Vector3.UP,PI); var turn=Transform3D(rotation,center-rotation*center)
	var landscape={}
	for child in visual.get_children():
		var key=str(child.name).to_lower()
		if child is Node3D and (key.begins_with("tree") or key.begins_with("plants_") or key.begins_with("lamppost")):
			landscape[child]=Frame.relative(map,child)
	for path in ["Buildings/B04","Buildings/Laundry"]:
		var node=map.get_node(path); node.transform=turn*node.transform
	for child in landscape: child.transform=Frame.relative(map,visual).affine_inverse()*landscape[child]
	map.set_meta("laundry_layout_revision",1)
	map.set_meta("laundry_layout_transform",turn)
	map.set_meta("laundry_front","south_compound")
