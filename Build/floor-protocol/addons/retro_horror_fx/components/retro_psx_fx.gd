class_name RetroPSXFX
extends CanvasLayer

## Full-screen PSX pixelation, palette reduction, dithering, and frame jitter.

enum Quality {
	LOW,
	MEDIUM,
	HIGH,
}

signal parameter_changed(parameter: StringName, value: float)
signal quality_changed(quality: Quality)

const EFFECT_ID := &"psx_pixelate"
const DEFAULTS := {
	&"intensity": 1.0,
	&"pixel_size": 4.0,
	&"color_levels": 16.0,
	&"dither_amount": 0.65,
	&"jitter_amount": 0.35,
	&"contrast": 1.12,
	&"saturation": 0.78,
	&"vignette_amount": 0.45,
}
const PARAMETER_LIMITS := {
	&"intensity": Vector2(0.0, 1.0),
	&"pixel_size": Vector2(1.0, 12.0),
	&"color_levels": Vector2(4.0, 64.0),
	&"dither_amount": Vector2(0.0, 1.0),
	&"jitter_amount": Vector2(0.0, 2.0),
	&"contrast": Vector2(0.5, 1.5),
	&"saturation": Vector2(0.0, 1.5),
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

@export_group("Image")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0:
	set(value): intensity = _set_float(&"intensity", value)
@export_range(1.0, 12.0, 1.0) var pixel_size := 4.0:
	set(value): pixel_size = _set_float(&"pixel_size", value)
@export_range(4.0, 64.0, 1.0) var color_levels := 16.0:
	set(value): color_levels = _set_float(&"color_levels", value)
@export_range(0.0, 1.0, 0.01) var dither_amount := 0.65:
	set(value): dither_amount = _set_float(&"dither_amount", value)
@export_range(0.0, 2.0, 0.01) var jitter_amount := 0.35:
	set(value): jitter_amount = _set_float(&"jitter_amount", value)
@export_range(0.5, 1.5, 0.01) var contrast := 1.12:
	set(value): contrast = _set_float(&"contrast", value)
@export_range(0.0, 1.5, 0.01) var saturation := 0.78:
	set(value): saturation = _set_float(&"saturation", value)
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.45:
	set(value): vignette_amount = _set_float(&"vignette_amount", value)

@onready var _effect_rect: ColorRect = $EffectRect


func _ready() -> void:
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
		&"pixel_size": pixel_size = value
		&"color_levels": color_levels = value
		&"dither_amount": dither_amount = value
		&"jitter_amount": jitter_amount = value
		&"contrast": contrast = value
		&"saturation": saturation = value
		&"vignette_amount": vignette_amount = value
		_: push_warning("Unknown PSX parameter: %s" % parameter)


func get_parameter(parameter: StringName) -> float:
	match parameter:
		&"intensity": return intensity
		&"pixel_size": return pixel_size
		&"color_levels": return color_levels
		&"dither_amount": return dither_amount
		&"jitter_amount": return jitter_amount
		&"contrast": return contrast
		&"saturation": return saturation
		&"vignette_amount": return vignette_amount
		_:
			push_warning("Unknown PSX parameter: %s" % parameter)
			return 0.0


func apply_preset(preset: Resource) -> bool:
	if preset == null or not preset.has_method("get_effect_id") or preset.call("get_effect_id") != EFFECT_ID:
		push_warning("The assigned resource is not a PSX preset.")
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
