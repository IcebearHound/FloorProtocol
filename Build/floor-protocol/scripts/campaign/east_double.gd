extends Node3D
## Only the runners seen in the three exterior inserts. Their animation tracks
## are retargeted to the original fitted skeleton by dev/bake_east_doubles.gd.
@export var animation: AnimationPlayer
@export var skeleton: Skeleton3D
@export var detailed_face: MeshInstance3D
@export var run_metres: float
@export var glance: Array[int]=[]

func _ready():
	add_to_group(preload("res://scripts/campaign/moving_receivers.gd").RUNNERS)
	if glance.is_empty(): return
	var modifier=preload("res://scripts/campaign/retreat_look.gd").new()
	modifier.name="ShoulderCheck"
	modifier.bind({"Spine":glance[0],"Neck":glance[1],"Head":glance[2]})
	skeleton.add_child(modifier)
