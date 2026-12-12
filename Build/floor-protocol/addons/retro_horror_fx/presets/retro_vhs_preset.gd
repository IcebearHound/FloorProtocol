class_name RetroVHSFXPreset
extends Resource

## Serializable VHS settings. Create custom .tres presets from the Inspector.

const EFFECT_ID := &"vhs_analog"

@export var display_name := "Custom VHS"
@export_multiline var description := "Custom VHS / analog signal preset."
@export_enum("Low", "Medium", "High") var quality := 1

@export_group("Signal")
@export_range(0.0, 1.0, 0.01) var intensity := 0.78
@export_range(0.0, 0.5, 0.005) var noise_amount := 0.12
@export_range(0.0, 1.0, 0.01) var scanline_amount := 0.32
@export_range(0.0, 0.08, 0.001) var tracking_amount := 0.018
@export_range(0.0, 0.02, 0.0005) var color_bleed := 0.004
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.42
@export_range(0.0, 0.25, 0.005) var flicker_amount := 0.035
@export_range(0.0, 5.0, 0.05) var signal_speed := 1.0


func to_parameters() -> Dictionary:
	return {
		&"intensity": intensity,
		&"noise_amount": noise_amount,
		&"scanline_amount": scanline_amount,
		&"tracking_amount": tracking_amount,
		&"color_bleed": color_bleed,
		&"vignette_amount": vignette_amount,
		&"flicker_amount": flicker_amount,
		&"signal_speed": signal_speed,
	}


func get_effect_id() -> StringName:
	return EFFECT_ID
