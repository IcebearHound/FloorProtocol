class_name RetroSecurityCameraFX
extends CanvasLayer

## Full-screen CCTV processing with a configurable surveillance HUD.

enum Quality {
	LOW,
	MEDIUM,
	HIGH,
}

enum TintMode {
	NEUTRAL,
	GREEN,
	COLD_BLUE,
}

signal parameter_changed(parameter: StringName, value: float)
signal quality_changed(quality: Quality)
signal signal_burst_finished

const EFFECT_ID := &"security_camera"
const DEFAULTS := {
	&"intensity": 1.0,
	&"monochrome_amount": 0.82,
	&"tint_mode": 0.0,
	&"noise_amount": 0.12,
	&"interference_amount": 0.22,
	&"lens_distortion": 0.055,
	&"zoom_amount": 0.025,
	&"vignette_amount": 0.48,
}
const PARAMETER_LIMITS := {
	&"intensity": Vector2(0.0, 1.0),
	&"monochrome_amount": Vector2(0.0, 1.0),
	&"noise_amount": Vector2(0.0, 0.5),
	&"interference_amount": Vector2(0.0, 1.0),
	&"lens_distortion": Vector2(0.0, 0.22),
	&"zoom_amount": Vector2(0.0, 0.2),
	&"vignette_amount": Vector2(0.0, 1.0),
}

@export_group("Startup")
@export var effect_enabled := true:
	set(value):
		effect_enabled = value
		if is_node_ready():
			_effect_rect.visible = value
			_hud.visible = value and hud_visible
@export var starting_preset: Resource
@export_enum("Low", "Medium", "High") var quality: int = Quality.MEDIUM:
	set(value):
		quality = clampi(value, Quality.LOW, Quality.HIGH)
		_set_shader_parameter(&"quality_level", quality)
		quality_changed.emit(quality)

@export_group("Feed")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0:
	set(value): intensity = _set_float(&"intensity", value)
@export_range(0.0, 1.0, 0.01) var monochrome_amount := 0.82:
	set(value): monochrome_amount = _set_float(&"monochrome_amount", value)
@export_enum("Neutral", "Green", "Cold Blue") var tint_mode: int = TintMode.NEUTRAL:
	set(value):
		tint_mode = clampi(value, TintMode.NEUTRAL, TintMode.COLD_BLUE)
		_set_shader_parameter(&"tint_mode", tint_mode)
		parameter_changed.emit(&"tint_mode", float(tint_mode))
@export_range(0.0, 0.5, 0.005) var noise_amount := 0.12:
	set(value): noise_amount = _set_float(&"noise_amount", value)
@export_range(0.0, 1.0, 0.01) var interference_amount := 0.22:
	set(value): interference_amount = _set_float(&"interference_amount", value)
@export_range(0.0, 0.22, 0.001) var lens_distortion := 0.055:
	set(value): lens_distortion = _set_float(&"lens_distortion", value)
@export_range(0.0, 0.2, 0.001) var zoom_amount := 0.025:
	set(value): zoom_amount = _set_float(&"zoom_amount", value)
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.48:
	set(value): vignette_amount = _set_float(&"vignette_amount", value)

@export_group("Overlay")
@export var hud_visible := true:
	set(value):
		hud_visible = value
		if is_node_ready():
			_hud.visible = effect_enabled and value
@export var camera_label := "CAM 03":
	set(value):
		camera_label = value
		if is_node_ready():
			_camera_label.text = value
@export var location_label := "NORTH CORRIDOR":
	set(value):
		location_label = value
		if is_node_ready():
			_location_label.text = value
@export var recording := true:
	set(value):
		recording = value
		if is_node_ready():
			_recording_label.visible = value
@export var show_timestamp := true:
	set(value):
		show_timestamp = value
		if is_node_ready():
			_timestamp_label.visible = value
@export var timestamp_start_seconds := 0

@export_group("Signal Loss")
@export_range(0.0, 1.0, 0.001) var signal_loss := 0.0:
	set(value):
		signal_loss = clampf(value, 0.0, 1.0)
		_set_shader_parameter(&"signal_loss", signal_loss)

@onready var _effect_rect: ColorRect = $EffectRect
@onready var _hud: Control = $HUD
@onready var _recording_label: Label = $HUD/Frame/TopRow/Recording
@onready var _camera_label: Label = $HUD/Frame/TopRow/Camera
@onready var _location_label: Label = $HUD/Frame/BottomRow/Location
@onready var _timestamp_label: Label = $HUD/Frame/BottomRow/Timestamp

var _elapsed_seconds := 0.0
var _signal_tween: Tween


func _ready() -> void:
	_effect_rect.material = _effect_rect.material.duplicate()
	_effect_rect.visible = effect_enabled
	_hud.visible = effect_enabled and hud_visible
	if starting_preset != null:
		apply_preset(starting_preset)
	else:
		_apply_all_parameters()
	_set_shader_parameter(&"signal_loss", signal_loss)
	_sync_hud()


func _process(delta: float) -> void:
	_elapsed_seconds += delta
	if not show_timestamp:
		return
	var total_seconds := timestamp_start_seconds + int(_elapsed_seconds)
	var hours := total_seconds / 3600
	var minutes := (total_seconds / 60) % 60
	var seconds := total_seconds % 60
	_timestamp_label.text = "%02d:%02d:%02d" % [hours, minutes, seconds]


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
		&"monochrome_amount": monochrome_amount = value
		&"tint_mode": tint_mode = int(value)
		&"noise_amount": noise_amount = value
		&"interference_amount": interference_amount = value
		&"lens_distortion": lens_distortion = value
		&"zoom_amount": zoom_amount = value
		&"vignette_amount": vignette_amount = value
		&"signal_loss": signal_loss = value
		_: push_warning("Unknown security-camera parameter: %s" % parameter)


func get_parameter(parameter: StringName) -> float:
	match parameter:
		&"intensity": return intensity
		&"monochrome_amount": return monochrome_amount
		&"tint_mode": return float(tint_mode)
		&"noise_amount": return noise_amount
		&"interference_amount": return interference_amount
		&"lens_distortion": return lens_distortion
		&"zoom_amount": return zoom_amount
		&"vignette_amount": return vignette_amount
		&"signal_loss": return signal_loss
		_:
			push_warning("Unknown security-camera parameter: %s" % parameter)
			return 0.0


func apply_preset(preset: Resource) -> bool:
	if preset == null or not preset.has_method("get_effect_id") or preset.call("get_effect_id") != EFFECT_ID:
		push_warning("The assigned resource is not a security-camera preset.")
		return false
	quality = int(preset.get("quality"))
	var parameters: Dictionary = preset.call("to_parameters")
	for parameter: StringName in parameters:
		set_parameter(parameter, float(parameters[parameter]))
	camera_label = str(preset.get("camera_label"))
	location_label = str(preset.get("location_label"))
	recording = bool(preset.get("recording"))
	show_timestamp = bool(preset.get("show_timestamp"))
	return true


func reset_to_defaults() -> void:
	quality = Quality.MEDIUM
	for parameter: StringName in DEFAULTS:
		set_parameter(parameter, DEFAULTS[parameter])
	camera_label = "CAM 03"
	location_label = "NORTH CORRIDOR"
	recording = true
	show_timestamp = true
	signal_loss = 0.0


func set_camera_labels(camera: String, location: String) -> void:
	camera_label = camera
	location_label = location


func trigger_signal_loss(duration := 0.8) -> void:
	if _signal_tween != null and _signal_tween.is_valid():
		_signal_tween.kill()
	if duration <= 0.0:
		signal_loss = 0.0
		signal_burst_finished.emit()
		return
	_signal_tween = create_tween()
	_signal_tween.tween_property(self, "signal_loss", 1.0, duration * 0.36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_signal_tween.tween_interval(duration * 0.12)
	_signal_tween.tween_property(self, "signal_loss", 0.0, duration * 0.52).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_signal_tween.finished.connect(_emit_signal_burst_finished)


func _emit_signal_burst_finished() -> void:
	signal_burst_finished.emit()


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


func _sync_hud() -> void:
	_camera_label.text = camera_label
	_location_label.text = location_label
	_recording_label.visible = recording
	_timestamp_label.visible = show_timestamp
