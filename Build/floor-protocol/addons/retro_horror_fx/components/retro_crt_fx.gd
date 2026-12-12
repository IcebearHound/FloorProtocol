class_name RetroCRTFX
extends CanvasLayer

## Full-screen CRT glass, scanline, RGB-mask, flicker, and power transition.

enum Quality {
	LOW,
	MEDIUM,
	HIGH,
}

signal parameter_changed(parameter: StringName, value: float)
signal quality_changed(quality: Quality)
signal power_state_changed(powered_on: bool)

const EFFECT_ID := &"crt_display"
const DEFAULTS := {
	&"intensity": 1.0,
	&"curvature": 0.09,
	&"scanline_amount": 0.55,
	&"scanline_density": 480.0,
	&"mask_amount": 0.28,
	&"chromatic_aberration": 0.0022,
	&"flicker_amount": 0.035,
	&"vignette_amount": 0.58,
}
const PARAMETER_LIMITS := {
	&"intensity": Vector2(0.0, 1.0),
	&"curvature": Vector2(0.0, 0.25),
	&"scanline_amount": Vector2(0.0, 1.0),
	&"scanline_density": Vector2(120.0, 1080.0),
	&"mask_amount": Vector2(0.0, 1.0),
	&"chromatic_aberration": Vector2(0.0, 0.012),
	&"flicker_amount": Vector2(0.0, 0.3),
	&"vignette_amount": Vector2(0.0, 1.0),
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

@export_group("Display")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0:
	set(value): intensity = _set_float(&"intensity", value)
@export_range(0.0, 0.25, 0.001) var curvature := 0.09:
	set(value): curvature = _set_float(&"curvature", value)
@export_range(0.0, 1.0, 0.01) var scanline_amount := 0.55:
	set(value): scanline_amount = _set_float(&"scanline_amount", value)
@export_range(120.0, 1080.0, 1.0) var scanline_density := 480.0:
	set(value): scanline_density = _set_float(&"scanline_density", value)
@export_range(0.0, 1.0, 0.01) var mask_amount := 0.28:
	set(value): mask_amount = _set_float(&"mask_amount", value)
@export_range(0.0, 0.012, 0.0001) var chromatic_aberration := 0.0022:
	set(value): chromatic_aberration = _set_float(&"chromatic_aberration", value)
@export_range(0.0, 0.3, 0.001) var flicker_amount := 0.035:
	set(value): flicker_amount = _set_float(&"flicker_amount", value)
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.58:
	set(value): vignette_amount = _set_float(&"vignette_amount", value)

@export_group("Power Transition")
@export_range(0.0, 1.0, 0.001) var power_progress := 0.0:
	set(value):
		power_progress = clampf(value, 0.0, 1.0)
		_set_shader_parameter(&"power_progress", power_progress)

@onready var _effect_rect: ColorRect = $EffectRect
var _power_tween: Tween


func _ready() -> void:
	_effect_rect.material = _effect_rect.material.duplicate()
	_effect_rect.visible = effect_enabled
	if starting_preset != null:
		apply_preset(starting_preset)
	else:
		_apply_all_parameters()
	_set_shader_parameter(&"power_progress", power_progress)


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
		&"curvature": curvature = value
		&"scanline_amount": scanline_amount = value
		&"scanline_density": scanline_density = value
		&"mask_amount": mask_amount = value
		&"chromatic_aberration": chromatic_aberration = value
		&"flicker_amount": flicker_amount = value
		&"vignette_amount": vignette_amount = value
		&"power_progress": power_progress = value
		_: push_warning("Unknown CRT parameter: %s" % parameter)


func get_parameter(parameter: StringName) -> float:
	match parameter:
		&"intensity": return intensity
		&"curvature": return curvature
		&"scanline_amount": return scanline_amount
		&"scanline_density": return scanline_density
		&"mask_amount": return mask_amount
		&"chromatic_aberration": return chromatic_aberration
		&"flicker_amount": return flicker_amount
		&"vignette_amount": return vignette_amount
		&"power_progress": return power_progress
		_:
			push_warning("Unknown CRT parameter: %s" % parameter)
			return 0.0


func apply_preset(preset: Resource) -> bool:
	if preset == null or not preset.has_method("get_effect_id") or preset.call("get_effect_id") != EFFECT_ID:
		push_warning("The assigned resource is not a CRT preset.")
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
	power_on(0.0)


func power_off(duration := 0.55) -> void:
	_animate_power(1.0, duration, Tween.EASE_IN, Tween.TRANS_EXPO)
	power_state_changed.emit(false)


func power_on(duration := 0.42) -> void:
	_animate_power(0.0, duration, Tween.EASE_OUT, Tween.TRANS_BACK)
	power_state_changed.emit(true)


func is_powered_on() -> bool:
	return power_progress < 0.5


func _animate_power(target: float, duration: float, ease: Tween.EaseType, transition: Tween.TransitionType) -> void:
	if _power_tween != null and _power_tween.is_valid():
		_power_tween.kill()
	if duration <= 0.0:
		power_progress = target
		return
	_power_tween = create_tween()
	_power_tween.set_ease(ease).set_trans(transition)
	_power_tween.tween_property(self, "power_progress", target, duration)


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
