class_name RetroPSXFXPreset
extends Resource

## Serializable PSX pixelation and color-reduction settings.

const EFFECT_ID := &"psx_pixelate"

@export var display_name := "Custom PSX"
@export_multiline var description := "Custom PSX screen-treatment preset."
@export_enum("Low", "Medium", "High") var quality := 1

@export_group("Image")
@export_range(0.0, 1.0, 0.01) var intensity := 1.0
@export_range(1.0, 12.0, 1.0) var pixel_size := 4.0
@export_range(4.0, 64.0, 1.0) var color_levels := 16.0
@export_range(0.0, 1.0, 0.01) var dither_amount := 0.65
@export_range(0.0, 2.0, 0.01) var jitter_amount := 0.35
@export_range(0.5, 1.5, 0.01) var contrast := 1.12
@export_range(0.0, 1.5, 0.01) var saturation := 0.78
@export_range(0.0, 1.0, 0.01) var vignette_amount := 0.45


func to_parameters() -> Dictionary:
	return {
		&"intensity": intensity,
		&"pixel_size": pixel_size,
		&"color_levels": color_levels,
		&"dither_amount": dither_amount,
		&"jitter_amount": jitter_amount,
		&"contrast": contrast,
		&"saturation": saturation,
		&"vignette_amount": vignette_amount,
	}


func get_effect_id() -> StringName:
	return EFFECT_ID
