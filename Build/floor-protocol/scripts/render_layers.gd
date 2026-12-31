extends RefCounted
const HOME_INTERIOR=1<<19

## Godot 4.5 Forward+ keeps shadow-light pairs even without geometry light
## pairing enabled. Unpair using the OLD mask before assigning the new one.
static func set_mask(node: VisualInstance3D,value: int):
	if node.layers==value: return
	var visible=node.visible
	if visible: node.hide()
	node.layers=value
	if visible: node.show()
