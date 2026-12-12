extends Node3D
## Rebuilds the dedicated clip against the selected rig's own bone axes.
@export var action="injured_guard"
func _ready():
	var avatar=preload("res://scripts/staff_avatar.gd").new(); add_child(avatar); avatar.build(false,2); avatar.locomotion=action
