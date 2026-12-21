extends Node3D
## Reusable 18 cm diameter / 21 cm height beacon. Origin is the base underside.
## Presentation only; the existing host-owned battery and alarm flags decide ON.
const PERIOD = 0.85
const Guard=preload("res://scripts/campaign/guard_lamp.gd")
var powered = false
var flash_level = 0.0
var _elapsed = 0.0
var _lens_material: ShaderMaterial
@onready var light: OmniLight3D = $PulseLight

func _ready() -> void:
	var shield=Guard.new()
	shield.shield()
	var grille=shield.attach(self,"Cage")
	grille.layers=$Lens.layers
	# Each beacon owns its flash state, including in Compatibility rendering.
	_lens_material = $Lens.material_override.duplicate() as ShaderMaterial
	$Lens.material_override = _lens_material
	$Crown.material_override = _lens_material
	set_process(false)
	_apply_flash(0.0)

func present(installed: bool, active: bool, story_time: float) -> void:
	visible = installed
	powered = installed and active
	_elapsed = story_time
	set_process(powered)
	_apply_flash(pulse_at(_elapsed) if powered else 0.0)

func _process(delta: float) -> void:
	_elapsed += delta
	_apply_flash(pulse_at(_elapsed))

func fit_floor_stand(height: float) -> void:
	# Story sound anchors are freestanding, so support the small lamp instead
	# of leaving a wall bracket floating at the sound-source height.
	$WallMount/Backplate.hide()
	var stem = MeshInstance3D.new()
	stem.name = "StandStem"
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = 0.018; cylinder.bottom_radius = 0.024
	cylinder.height = maxf(0.02, height - 0.018); cylinder.radial_segments = 16
	stem.mesh = cylinder; stem.position.y = -height * 0.5 - 0.003
	stem.material_override = $WallMount/Shelf.material_override
	add_child(stem)
	var foot = MeshInstance3D.new()
	foot.name = "StandFoot"
	var disk = CylinderMesh.new()
	disk.top_radius = 0.105; disk.bottom_radius = 0.115
	disk.height = 0.012; disk.radial_segments = 32
	foot.mesh = disk; foot.position.y = -height + 0.006
	foot.material_override = stem.material_override
	add_child(foot)
	var collet=Guard.new()
	collet.mast(height)
	collet.attach(self,"Clamp")

static func pulse_at(seconds: float) -> float:
	# Short, softened flash with a clear dark interval, ~71 flashes per minute.
	var phase = fposmod(seconds, PERIOD)
	if phase < 0.055: return smoothstep(0.0, 0.055, phase)
	if phase < 0.265: return 1.0
	if phase < 0.365: return 1.0 - smoothstep(0.265, 0.365, phase)
	return 0.0

func _apply_flash(value: float) -> void:
	flash_level = value
	if _lens_material: _lens_material.set_shader_parameter("flash", value)
	if is_instance_valid(light):
		light.visible = powered and value > 0.001
		light.light_energy = 0.8 * value
