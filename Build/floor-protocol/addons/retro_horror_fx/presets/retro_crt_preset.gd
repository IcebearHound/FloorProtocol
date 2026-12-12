class_name RetroCRTFXPreset
extends Resource

## Serializable curved CRT display, phosphor-mask, and scanline settings.

const EFFECT_ID := &"crt_display"

@export var display_name := "Custom CRT"
@export_multiline var description := "Custom CRT display preset."
@export_enum("Low", "Medium", "High") var quality := 1

@export_group("Display")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0
@export_range(0.0, 0.25, 0.001) var curvature := 0.09
@export_range(0.0, 1.0, 0.01) var scanline_amount := 0.55
@export_range(120.0, 1080.0, 1.0) var scanline_density := 480.0
@export_range(0.0, 1.0, 0.01) var mask_amount := 0.28
@export_range(0.0, 0.012, 0.0001) var chromatic_aberration := 0.0022
@export_range(0.0, 0.3, 0.001) var flicker_amount := 0.035
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.58


func to_parameters() -> Dictionary:
	return {
		&"intensity": intensity,
		&"curvature": curvature,
		&"scanline_amount": scanline_amount,
		&"scanline_density": scanline_density,
		&"mask_amount": mask_amount,
		&"chromatic_aberration": chromatic_aberration,
		&"flicker_amount": flicker_amount,
		&"vignette_amount": vignette_amount,
	}


func get_effect_id() -> StringName:
	return EFFECT_ID
