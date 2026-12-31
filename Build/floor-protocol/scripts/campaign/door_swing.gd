extends RefCounted
## A manual lever has a short take-up before the hinge moves. This clock
## belongs to the leaf on every peer; putting away a hand cannot stop it.
const Separation=preload("res://scripts/campaign/door_separation.gd")
const TAKE_UP=.21
const MOTION=&"manual_lever_swing"
var opening: bool
var start: float
var duration:=.56
var elapsed:=0.
var epoch: int
var cancelled:=false

func release_time() -> float:
	# Push until the lever starts to recede, but keep pulling an incoming
	# lever past the midpoint. Both leave time to clear the moving handle.
	return TAKE_UP+duration*(.32 if opening else .71)

static func engage(pivot: Node3D,opened: bool,session: int):
	if pivot.has_meta(MOTION):
		pivot.get_meta(MOTION).cancelled=true
		pivot.remove_meta(MOTION)
	if not (pivot.has_node("ReturnSpring") or pivot.has_node("Spindle") or pivot.has_node("Latch/Spindle")): return null
	var swing=new()
	swing.opening=opened
	swing.epoch=session
	swing.start=pivot.rotation.y
	pivot.set_meta(MOTION,swing)
	return swing

static func advance(c,pivot: Node3D,angle: float,delta: float):
	if pivot.has_meta(MOTION):
		var swing=pivot.get_meta(MOTION)
		if swing.epoch==c.session_clock_epoch and swing.opening==(angle!=0.):
			swing.elapsed+=maxf(0.,delta)
			var span=absf(angle-swing.start)
			swing.duration=clampf(span*.35,.24,.66)
			var t=(swing.elapsed-TAKE_UP)/swing.duration
			if t<=0.: return
			# Keep the same collision path and settle only at the true
			# endpoint, including a second E during the previous swing.
			var next=lerpf(swing.start,angle,smoothstep(0.,1.,t))
			Separation.apply_yaw(c,pivot,next,t>=1.)
			if t>=1.: pivot.remove_meta(MOTION)
			return
		swing.cancelled=true
		pivot.remove_meta(MOTION)
	Separation.advance(c,pivot,angle,delta)

## Swing away from the interacting actor, accounting for either hinge handedness.
static func opening_angle(pivot: Node3D,target: Node3D,actor: Vector3) -> float:
	var lever=pivot.to_local(target.global_position); lever.y=0
	if lever.length_squared()<.0025: lever=Vector3.RIGHT*.5
	var from=pivot.to_local(actor).rotated(Vector3.UP,pivot.rotation.y)
	var tangent=Vector3.UP.cross(lever)
	var direction=-1.0 if tangent.dot(from)>0 else 1.0
	return direction*maxf(.5,absf(float(pivot.get_meta("open_angle",PI*.52))))
