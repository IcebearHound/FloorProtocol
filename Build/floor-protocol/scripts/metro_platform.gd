extends Node3D

func _ready():
	preload("res://scripts/horror_typography.gd").apply_scene_signs(self,"metro")

@export var registry: Dictionary={}
@export_multiline var editor_notes="末班地铁站 / 实际运行场景。Train 下车厢、车门、碰撞和内饰保持整体；Station 可编辑站台。交互节点及角色站位在 registry 中绑定。"

func decode(value):
	if value is NodePath: return get_node(value)
	if value is Dictionary:
		var result={}
		for key in value: result[key]=decode(value[key])
		return result
	if value is Array:
		var result=[]
		for item in value: result.append(decode(item))
		return result
	return value
