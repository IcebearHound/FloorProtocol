extends "res://dev/offline_preparation_loader.gd"
const Thermal=preload("res://scripts/campaign/thermal_preparation.gd")
var sensor_preparation: Callable

func prepare_sensors(scene_path: String,ticket: int) -> bool:
	if ticket!=generation or not is_instance_valid(prepared_map) or not sensor_preparation.is_valid(): return false
	return await sensor_preparation.call(prepared_map,scene_path,ticket) and ticket==generation

static func with_bake_target(output: Resource,bake: Callable):
	# Stock bake is synchronous. The caller owns output across startup's
	# validation and frames; only this call borrows the stock static slot.
	var prior=Thermal.data
	Thermal.data=output
	bake.call()
	Thermal.data=prior
