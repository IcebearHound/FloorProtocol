extends RefCounted
## Local input, never replicated movement. The existing player, ladder,
## bridge, vehicle and spider pilot remain the simulation owners.
static var active=false
static var stride=Vector2.ZERO
static var turn=0.
static var pedals=Vector2.ZERO # RT, LT; keep both to distinguish braking from coasting.

static func clear():
	stride=Vector2.ZERO
	turn=0.
	pedals=Vector2.ZERO

static func walk() -> Vector2:
	return stride if active else Input.get_vector("left","right","forward","back")

static func forward() -> float:
	return -stride.y if active else Input.get_axis("back","forward")

static func wheel() -> Vector2:
	return Vector2(stride.x,-stride.y) if active else Vector2(Input.get_axis("left","right"),Input.get_axis("back","forward"))

static func car_axis(state: Dictionary,speed: float,dt: float) -> Vector2:
	var steer: float
	var gas: float
	var brake: float
	if active:
		# The same RT operates a door on foot. A neutral edge after
		# mounting or using the phone must precede any new throttle.
		steer=stride.x*(.64+.36*absf(stride.x))
		if state.get("neutral",0.)<.04:
			state.neutral=state.get("neutral",0.)+dt if maxf(pedals.x,pedals.y)<.045 else 0.
			return Vector2(steer,0.)
		gas=pedals.x; brake=pedals.y
	else:
		steer=Input.get_axis("left","right")
		gas=Input.get_action_strength("forward")
		brake=Input.get_action_strength("back")
	# W+S / overlapping triggers must slow the car, not coast, start
	# a handbrake slide or engage reverse when they cancel at a stop.
	if gas>.055 and brake>.055:
		return Vector2(steer,-brake if speed>.09 else gas if speed<-.09 else 0.)
	return Vector2(steer,gas-brake)

static func pilot() -> Vector3:
	if active: return Vector3(stride.x,stride.y,-turn)
	return Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)),float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT)))
