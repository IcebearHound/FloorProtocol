extends Node3D
## Proximity-operated shop doors. Each replica follows the visible players;
## occupancy keeps both leaves clear until everybody has left the doorway.
var opened=0.0
var hold=0.0
@onready var sensor: Area3D=$Approach
func _physics_process(delta: float):
	var actor_near=false
	for actor in get_tree().get_nodes_in_group("residential_actors"):
		if not actor.visible: continue
		var at=to_local(actor.global_position)
		if absf(at.x)<2.5 and absf(at.z)<3.5 and absf(at.y)<1: actor_near=true; break
	if sensor.has_overlapping_bodies() or actor_near: hold=1.5
	else: hold=maxf(0,hold-delta)
	opened=move_toward(opened,1.0 if hold>0 else 0.0,delta*1.8)
	$Left.position.x=-opened*1.14
	$Right.position.x=opened*1.14
