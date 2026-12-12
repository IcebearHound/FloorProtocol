class_name RetroFXController
extends Node

## Coordinates a stack of screen effects with a small, stable public API.
## Add effect components as direct children and address them by effect ID.

signal effect_registered(effect_id: StringName)
signal effect_enabled_changed(effect_id: StringName, enabled: bool)

@export_range(0, 1000, 1) var base_canvas_layer := 50

var _effects: Dictionary = {}


func _ready() -> void:
	refresh_effects()


func refresh_effects() -> void:
	_effects.clear()
	var layer_offset := 0
	for child: Node in get_children():
		if not child.has_method("get_effect_id"):
			continue
		var effect_id: StringName = child.call("get_effect_id")
		if _effects.has(effect_id):
			push_warning("Duplicate retro FX effect ID: %s" % effect_id)
			continue
		_effects[effect_id] = child
		if child is CanvasLayer:
			(child as CanvasLayer).layer = base_canvas_layer + layer_offset
		layer_offset += 1
		effect_registered.emit(effect_id)


func get_effect(effect_id: StringName) -> Node:
	if not _effects.has(effect_id):
		push_warning("Unknown retro FX effect: %s" % effect_id)
		return null
	return _effects[effect_id]


func get_effect_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for effect_id: StringName in _effects:
		result.append(effect_id)
	return result


func set_effect_enabled(effect_id: StringName, enabled: bool) -> void:
	var effect := get_effect(effect_id)
	if effect == null:
		return
	effect.call("set_effect_enabled", enabled)
	effect_enabled_changed.emit(effect_id, enabled)


func set_all_effects_enabled(enabled: bool) -> void:
	for effect_id: StringName in _effects:
		set_effect_enabled(effect_id, enabled)


func set_effect_parameter(effect_id: StringName, parameter: StringName, value: float) -> void:
	var effect := get_effect(effect_id)
	if effect != null:
		effect.call("set_parameter", parameter, value)


func set_effect_order(effect_ids: Array[StringName]) -> bool:
	var ordered_ids: Array[StringName] = []
	for effect_id: StringName in effect_ids:
		if not _effects.has(effect_id):
			push_warning("Cannot order unknown retro FX effect: %s" % effect_id)
			return false
		if effect_id in ordered_ids:
			push_warning("Cannot order duplicate retro FX effect: %s" % effect_id)
			return false
		ordered_ids.append(effect_id)
	for registered_id: StringName in _effects:
		if registered_id not in ordered_ids:
			ordered_ids.append(registered_id)
	for index in ordered_ids.size():
		var effect: Node = _effects[ordered_ids[index]]
		if effect is CanvasLayer:
			(effect as CanvasLayer).layer = base_canvas_layer + index
	return true
