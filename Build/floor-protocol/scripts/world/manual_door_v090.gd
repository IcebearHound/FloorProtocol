extends Node3D
## Explicit action only: bodies cannot push or proximity-open residential doors.
var opened=false
var anim: Tween
func interact():
	opened=not opened
	if anim: anim.kill()
	anim=create_tween(); anim.tween_property(self,"rotation:y",float(get_meta("open_angle",1.5)) if opened else 0.0,.35)
