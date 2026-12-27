extends RefCounted
## One per local player. Feed signed, unfiltered XY axes (right/down positive)
## and seconds, including centred samples. The caller owns device and focus.
const WALK_DEAD=.18
const LOOK_DEAD=.16
const FULL=.95
const RIM=.72
const BASE_RATE=deg_to_rad(165.)
const EXTRA_RATE=deg_to_rad(105.)
const RISE=.24
var _held=0.
var _heading=Vector2.ZERO

func reset() -> void:
	_held=0.
	_heading=Vector2.ZERO

# Reserve the last 5% for sticks that cannot reach the electrical limit.
# Rescaling the radius, never the two axes, keeps curved paths continuous.
static func _radial(raw: Vector2,dead: float) -> Vector2:
	var radius=raw.length()
	if radius<=dead or is_equal_approx(radius,dead): return Vector2.ZERO
	return raw*(minf(1.,(radius-dead)/(FULL-dead))/radius)

func walk(raw: Vector2) -> Vector2:
	return _radial(raw,WALK_DEAD)

# Normalized cursor velocity, not displacement. No turn boost in menus.
func cursor(raw: Vector2) -> Vector2:
	var stick=_radial(raw,LOOK_DEAD)
	return stick*lerpf(.22,1.,stick.length())

# Integral of smoothstep(0, RISE, t), including the constant-speed tail.
# Pay only the part of the ramp inside this frame, even if it spans the peak.
static func _boost_time(t: float) -> float:
	var u=minf(t/RISE,1.)
	return RISE*u*u*u*(1.-.5*u)+maxf(0.,t-RISE)

# Radians for this frame. A quarter throw gives ~4 degrees/s for a latch;
# holding the rim turns 180 degrees in .713 s. Only the speed has memory.
func look(raw: Vector2,dt: float,gain: float=1.) -> Vector2:
	var stick=_radial(raw,LOOK_DEAD)
	if stick==Vector2.ZERO or dt<=0. or gain<=0.:
		reset()
		return Vector2.ZERO
	var amount=stick.length()
	var angle=BASE_RATE*dt*lerpf(.1,1.,amount)
	if amount>RIM:
		if _heading.dot(stick)<=0.: _held=0.
		var end=_held+dt
		angle+=EXTRA_RATE*smoothstep(RIM,1.,amount)*(_boost_time(end)-_boost_time(_held))
		_held=minf(RISE,end)
		_heading=stick
	else:
		reset()
	return stick*(angle*gain)
