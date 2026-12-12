class_name RetroVHSFX
extends CanvasLayer

## Reusable full-screen VHS / analog signal effect.
## Settings are visible in the Inspector and may also be changed at runtime.

enum Quality {
	LOW,
	MEDIUM,
	HIGH,
}

signal parameter_changed(parameter: StringName, value: float)
signal quality_changed(quality: Quality)

const EFFECT_ID := &"vhs_analog"
const DEFAULTS := {
	&"intensity": 0.78,
	&"noise_amount": 0.12,
	&"scanline_amount": 0.32,
	&"tracking_amount": 0.018,
	&"color_bleed": 0.004,
	&"vignette_amount": 0.42,
	&"flicker_amount": 0.035,
	&"signal_speed": 1.0,
}
const PARAMETER_LIMITS := {
	&"intensity": Vector2(0.0, 1.0),
	&"noise_amount": Vector2(0.0, 0.5),
	&"scanline_amount": Vector2(0.0, 1.0),
	&"tracking_amount": Vector2(0.0, 0.08),
	&"color_bleed": Vector2(0.0, 0.02),
	&"vignette_amount": Vector2(0.0, 1.0),
	&"flicker_amount": Vector2(0.0, 0.25),
	&"signal_speed": Vector2(0.0, 5.0),
}

@export_group("Startup")
@export var effect_enabled := true:
	set(value):
		effect_enabled = value
		if is_node_ready():
			_effect_rect.visible = value
@export var starting_preset: Resource
@export_enum("Low", "Medium", "High") var quality: int = Quality.MEDIUM:
	set(value):
		quality = clampi(value, Quality.LOW, Quality.HIGH)
		_set_shader_parameter(&"quality_level", quality)
		quality_changed.emit(quality)

@export_group("Signal")
@export_range(0.0, 1.0, 0.01) var intensity := 0.78:
	set(value): intensity = _set_float(&"intensity", value)
@export_range(0.0, 0.5, 0.005) var noise_amount := 0.12:
	set(value): noise_amount = _set_float(&"noise_amount", value)
@export_range(0.0, 1.0, 0.01) var scanline_amount := 0.32:
	set(value): scanline_amount = _set_float(&"scanline_amount", value)
@export_range(0.0, 0.08, 0.001) var tracking_amount := 0.018:
	set(value): tracking_amount = _set_float(&"tracking_amount", value)
@export_range(0.0, 0.02, 0.0005) var color_bleed := 0.004:
	set(value): color_bleed = _set_float(&"color_bleed", value)
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.42:
	set(value): vignette_amount = _set_float(&"vignette_amount", value)
@export_range(0.0, 0.25, 0.005) var flicker_amount := 0.035:
	set(value): flicker_amount = _set_float(&"flicker_amount", value)
@export_range(0.0, 5.0, 0.05) var signal_speed := 1.0:
	set(value): signal_speed = _set_float(&"signal_speed", value)

@onready var _effect_rect: ColorRect = $EffectRect


func _ready() -> void:
	# Each instance receives its own material parameters.
	_effect_rect.material = _effect_rect.material.duplicate()
	_effect_rect.visible = effect_enabled
	if starting_preset != null:
		apply_preset(starting_preset)
	else:
		_apply_all_parameters()


func get_effect_id() -> StringName:
	return EFFECT_ID


func set_effect_enabled(value: bool) -> void:
	effect_enabled = value


func is_effect_enabled() -> bool:
	return effect_enabled


func set_quality(value: int) -> void:
	quality = value


func get_quality() -> int:
	return quality


func set_parameter(parameter: StringName, value: float) -> void:
	match parameter:
		&"intensity": intensity = value
		&"noise_amount": noise_amount = value
		&"scanline_amount": scanline_amount = value
		&"tracking_amount": tracking_amount = value
		&"color_bleed": color_bleed = value
		&"vignette_amount": vignette_amount = value
		&"flicker_amount": flicker_amount = value
		&"signal_speed": signal_speed = value
		_: push_warning("Unknown VHS parameter: %s" % parameter)


func get_parameter(parameter: StringName) -> float:
	match parameter:
		&"intensity": return intensity
		&"noise_amount": return noise_amount
		&"scanline_amount": return scanline_amount
		&"tracking_amount": return tracking_amount
		&"color_bleed": return color_bleed
		&"vignette_amount": return vignette_amount
		&"flicker_amount": return flicker_amount
		&"signal_speed": return signal_speed
		_:
			push_warning("Unknown VHS parameter: %s" % parameter)
			return 0.0


func apply_preset(preset: Resource) -> bool:
	if preset == null or not preset.has_method("get_effect_id") or preset.call("get_effect_id") != EFFECT_ID:
		push_warning("The assigned resource is not a VHS preset.")
		return false
	quality = int(preset.get("quality"))
	var parameters: Dictionary = preset.call("to_parameters")
	for parameter: StringName in parameters:
		set_parameter(parameter, parameters[parameter])
	return true


func reset_to_defaults() -> void:
	quality = Quality.MEDIUM
	for parameter: StringName in DEFAULTS:
		set_parameter(parameter, DEFAULTS[parameter])


func _set_float(parameter: StringName, value: float) -> float:
	var limits: Vector2 = PARAMETER_LIMITS[parameter]
	value = clampf(value, limits.x, limits.y)
	_set_shader_parameter(parameter, value)
	parameter_changed.emit(parameter, value)
	return value


func _set_shader_parameter(parameter: StringName, value: Variant) -> void:
	if not is_node_ready():
		return
	var shader_material := _effect_rect.material as ShaderMaterial
	shader_material.set_shader_parameter(parameter, value)


func _apply_all_parameters() -> void:
	_set_shader_parameter(&"quality_level", quality)
	for parameter: StringName in DEFAULTS:
		_set_shader_parameter(parameter, get_parameter(parameter))
