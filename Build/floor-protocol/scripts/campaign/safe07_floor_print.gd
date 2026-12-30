extends RefCounted
## Only a dropped archive travels independently. Room numbers, directions
## and supply markings are physical inserts on their own section meshes.
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const Layers=preload("res://scripts/render_layers.gd")
static func mute(anchor: Label3D):
	Layers.set_mask(anchor,0)
	var old=anchor.get_node_or_null("WayfindingIcon")
	if old: old.hide()

static func dropped(anchor: Label3D):
	mute(anchor)
	var beacon=Signs.place(anchor,Vector3.ZERO,Vector2(.97,.137),"出楼档案",Basis.IDENTITY,.55)
	beacon.material_override.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
