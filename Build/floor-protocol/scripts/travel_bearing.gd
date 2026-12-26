extends RefCounted
## Top-down walking coordinates: -Z is W, +X is D. Only yaw belongs to
## a walking instruction. Camera pitch and target elevation are for aiming.
const FORWARD_CONE=.21

static func planar(offset: Vector3,yaw: float) -> Vector2:
	return Vector2(offset.x,offset.z).rotated(yaw).normalized()

static func turn(direction: Vector2) -> float:
	return Vector2.UP.angle_to(direction)

static func instruction(angle: float) -> String:
	if absf(angle)<=FORWARD_CONE: return "直行"
	if absf(angle)>=2.55: return "回头"
	if absf(angle)<.73: return "向右偏" if angle>0. else "向左偏"
	return "右转" if angle>0. else "左转"
