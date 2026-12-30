extends RefCounted
## Physical sizes in metres. Shared optics for the sight glasses, drip
## trays and the independent reverse rain in the pump room.
enum { SPRAY=1, COLUMN, BUBBLE }

static func lens(kind: int) -> ShaderMaterial:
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
		if overhead: mat.set_shader_parameter("queue",preload("res://assets/last_service/atrium_inverted03.png"))
	return mat

# Unit diameter for the air inside the gauges and the pump spray.
static func drop() -> SphereMesh:
	var sphere=SphereMesh.new()
	sphere.radius=.5; sphere.height=1.
	sphere.radial_segments=12; sphere.rings=6
	return sphere
