extends RefCounted
## Swing away from the interacting actor, accounting for either hinge handedness.
static func opening_angle(pivot: Node3D,target: Node3D,actor: Vector3) -> float:
	var lever=pivot.to_local(target.global_position); lever.y=0
	if lever.length_squared()<.0025: lever=Vector3.RIGHT*.5
	var from=pivot.to_local(actor).rotated(Vector3.UP,pivot.rotation.y)
	var tangent=Vector3.UP.cross(lever)
	var direction=-1.0 if tangent.dot(from)>0 else 1.0
	return direction*maxf(.5,absf(float(pivot.get_meta("open_angle",PI*.52))))
