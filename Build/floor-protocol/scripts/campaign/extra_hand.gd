extends MeshInstance3D
## Nonphysical apparition. Every size, handedness and pose shares the mesh.
const Shape=preload("res://assets/plus_one/wrist.res")
const Flesh=preload("res://shaders/extra_hand.gdshader")
var flesh=ShaderMaterial.new()

func _init():
	name="OtherHand"
	mesh=Shape
	flesh.shader=Flesh
	material_override=flesh
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	gi_mode=GI_MODE_DISABLED
	visibility_range_end=21.
	set_meta("optical_only",true)

func reach(t: float,curl: float,spread: float,point:=0.):
	flesh.set_shader_parameter("flex",Vector4(curl,spread,point,t))
