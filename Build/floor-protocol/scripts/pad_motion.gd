extends RefCounted
## Local input, never replicated movement. The existing player, ladder,
## bridge, vehicle and spider pilot remain the simulation owners.
static var active=false
static var stride=Vector2.ZERO
static var turn=0.
static var pedals=0.

static func clear():
	stride=Vector2.ZERO
	turn=0.
	pedals=0.

static func walk() -> Vector2:
	return stride if active else Input.get_vector("left","right","forward","back")

static func forward() -> float:
	return -stride.y if active else Input.get_axis("back","forward")

static func wheel() -> Vector2:
	return Vector2(stride.x,-stride.y) if active else Vector2(Input.get_axis("left","right"),Input.get_axis("back","forward"))

static func pilot() -> Vector3:
	if active: return Vector3(stride.x,stride.y,-turn)
	return Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)),float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT)))
