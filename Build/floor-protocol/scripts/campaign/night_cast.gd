extends "res://scripts/campaign/field_hardware.gd"
## The props seen from the yellow line reappear at full size inside.
const Masks=preload("res://scripts/campaign/night_masks.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")
var moulds={}

func piece(key: String,parent: Node3D,at:=Vector3.ZERO,factor:=1.) -> MeshInstance3D:
	if not moulds.has(key): moulds[key]=Masks.new().detail(key)
	var m=MeshInstance3D.new()
	m.name=key.capitalize()
	m.mesh=moulds[key]
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(m)
	m.position=at; m.scale=Vector3.ONE*factor
	return m

func water(parent: Node3D,at: Vector3,size: Vector2,pane: bool) -> MeshInstance3D:
	var tank=MeshInstance3D.new()
	tank.name="Waterline"
	parent.add_child(tank)
	var surface=PlaneMesh.new()
	surface.size=size
	surface.subdivide_width=48; surface.subdivide_depth=1 if pane else 72
	surface.orientation=PlaneMesh.FACE_Z if pane else PlaneMesh.FACE_Y
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/black_tide.gdshader")
	skin.set_shader_parameter("sediment",preload("res://assets/fieldwork/carriage_condensation.png"))
	skin.set_shader_parameter("wall",pane)
	tank.position=at; tank.mesh=surface; tank.material_override=skin
	tank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tank

func exit_sign(parent: Node3D,at: Vector3,words: String):
	plate(parent,at,Vector3(1.76,.415,.055),INK)
	var face=print_on(parent,at+Vector3(0,.023,.034),words,.182,Masks.COLD)
	face.shaded=false
	lit(plate(parent,at+Vector3(0,-.161,.031),Vector3(1.55,.018,.009),PAPER),Masks.COLD)

func warmth(parent: Node3D,at: Vector3,height:=1.) -> MeshInstance3D:
	var side=piece("lamp",parent,at,height)
	var label=print_on(side,Vector3(0,0,.26),"囍",.174,Color("5f100e"))
	label.shaded=false
	return side
