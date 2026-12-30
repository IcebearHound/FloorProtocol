extends RefCounted
## Physical sizes in metres. One optical pass for the two stairwells,
## the sight glasses and the reverse rain in the pump room.
enum { DROP, SPRAY, COLUMN, BUBBLE }

static func lens(kind:=DROP) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/check_rain.gdshader")
	mat.set_shader_parameter("kind",kind)
	mat.render_priority=2 if kind==BUBBLE else 1
	return mat

static func film(overhead: bool,tray:=false) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/check_inversion.gdshader")
	mat.set_shader_parameter("overhead",overhead)
	mat.set_shader_parameter("tray",tray)
	if not tray:
		mat.set_shader_parameter("beads",preload("res://assets/fieldwork/carriage_condensation.png"))
		if overhead: mat.set_shader_parameter("queue",preload("res://assets/last_service/check_reflection.png"))
	return mat

# Unit diameter, with the long axis following the current, not world Y.
static func drop() -> SphereMesh:
	var sphere=SphereMesh.new()
	sphere.radius=.5; sphere.height=1.
	sphere.radial_segments=12; sphere.rings=6
	return sphere

static func streak(at: Vector3,velocity: Vector3,diameter: float,exposure:=.005) -> Transform3D:
	var speed=velocity.length()
	var up=velocity/speed if speed>.001 else Vector3.UP
	var right=up.cross(Vector3.BACK if absf(up.z)<.94 else Vector3.RIGHT).normalized()
	var length=diameter+minf(speed*exposure,.075)
	# A moving highlight gets longer but never becomes a fat capsule.
	var width=diameter*sqrt(diameter/length)
	return Transform3D(Basis(right*width,up*length,right.cross(up)*width),at)
