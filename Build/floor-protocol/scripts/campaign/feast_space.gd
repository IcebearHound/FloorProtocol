extends Node3D
## Joinery shared by the private supper, the landing and its far side.
const Craft=preload("res://scripts/campaign/feast_fittings.gd")
const Pottery=preload("res://scripts/campaign/opposite_setting.gd")
const PRINT=preload("res://assets/fonts/汇文明朝体.otf")
var layer=1
var pending: Array[Callable]=[]

func pivot(label: String,parent: Node3D) -> Node3D:
	var n=Node3D.new()
	n.name=label
	parent.add_child(n)
	return n

func inscription(parent: Node3D,at: Vector3,words: String,height: float,tint: Color) -> Label3D:
	var n=Label3D.new()
	n.text="\n".join(words.split(""))
	n.font=PRINT
	n.font_size=128
	n.line_spacing=0
	n.pixel_size=height/128.
	n.modulate=tint
	n.outline_size=0
	n.shaded=true
	n.double_sided=false
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers=layer
	n.position=at
	n.visibility_range_end=14.
	parent.add_child(n)
	return n

func glow(parent: Node3D,at: Vector3,tint: Color,strength: float,reach: float) -> OmniLight3D:
	var bulb=OmniLight3D.new()
	bulb.position=at
	bulb.light_energy=strength
	bulb.light_color=tint
	bulb.omni_range=reach
	bulb.light_specular=.41
	bulb.light_cull_mask=layer
	bulb.light_bake_mode=Light3D.BAKE_DISABLED
	bulb.distance_fade_enabled=true
	bulb.distance_fade_begin=9.
	bulb.distance_fade_length=3.
	parent.add_child(bulb)
	return bulb

func clink(bank: Dictionary,key: String,hz: float):
	bank[key]=Pottery.clink(hz)
