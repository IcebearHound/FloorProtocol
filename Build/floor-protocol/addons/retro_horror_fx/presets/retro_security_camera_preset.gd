class_name RetroSecurityCameraFXPreset
extends Resource

## Serializable CCTV image treatment and overlay labels.

const EFFECT_ID := &"security_camera"

@export var display_name := "Custom CCTV"
@export_multiline var description := "Custom security-camera preset."
@export_enum("Low", "Medium", "High") var quality := 1

@export_group("Feed")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0
@export_range(0.0, 1.0, 0.01) var monochrome_amount := 0.82
@export_enum("Neutral", "Green", "Cold Blue") var tint_mode := 0
@export_range(0.0, 0.5, 0.005) var noise_amount := 0.12
@export_range(0.0, 1.0, 0.01) var interference_amount := 0.22
@export_range(0.0, 0.22, 0.001) var lens_distortion := 0.055
@export_range(0.0, 0.2, 0.001) var zoom_amount := 0.025
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.48

@export_group("Overlay")
@export var camera_label := "CAM 03"
@export var location_label := "NORTH CORRIDOR"
@export var recording := true
@export var show_timestamp := true


func to_parameters() -> Dictionary:
	return {
		&"intensity": intensity,
		&"monochrome_amount": monochrome_amount,
		&"tint_mode": float(tint_mode),
		&"noise_amount": noise_amount,
		&"interference_amount": interference_amount,
		&"lens_distortion": lens_distortion,
		&"zoom_amount": zoom_amount,
		&"vignette_amount": vignette_amount,
	}


func get_effect_id() -> StringName:
	return EFFECT_ID
