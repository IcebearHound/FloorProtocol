extends MeshInstance3D
## Nonphysical apparition. Every size, handedness and pose shares the mesh.
const Cast=preload("res://scripts/campaign/visitor_cast.gd")
const Flesh=preload("res://shaders/extra_hand.gdshader")
var flesh=ShaderMaterial.new()

func _init():
	name="OtherHand"
	mesh=Cast.shape("Wrist")
	flesh.shader=Flesh
	material_override=flesh
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	gi_mode=GI_MODE_DISABLED
	visibility_range_end=21.
	extra_cull_margin=.27
	set_meta("optical_only",true)

func hang(trim: float):
	flesh.set_shader_parameter("downward",true)
	flesh.set_shader_parameter("cuff",trim)

func reach(t: float,curl: float,spread: float,point:=0.):
	flesh.set_shader_parameter("flex",Vector4(curl,spread,point,t))
