extends Node3D
## Shop entrance servo; it always finishes moving and does not test obstructions.
var amount=0.0
var hold=0.0
func _physics_process(delta: float):
	if $Approach.has_overlapping_bodies(): hold=1.6
	else: hold=maxf(0,hold-delta)
	amount=move_toward(amount,1 if hold>0 else 0,delta*1.5)
	$Leaf.rotation.y=amount*float(get_meta("open_angle",1.55))
