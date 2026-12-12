extends CPUParticles3D
## Room-space motes: parallax follows the camera and the desk lamp lights them.
func _ready():
	name="RoomDust"
	amount=72; lifetime=18; preprocess=18
	position=Vector3(0,1.65,.2)
	emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents=Vector3(2.8,1.4,2.2)
	direction=Vector3(.6,.2,-.3); spread=55
	initial_velocity_min=.035; initial_velocity_max=.095; gravity=Vector3(0,.006,0)
	scale_amount_min=.5; scale_amount_max=1.2
	local_coords=false; cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad=QuadMesh.new(); quad.size=Vector2(.018,.018)
	var material=ShaderMaterial.new(); var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
void vertex(){ MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]); MODELVIEW_MATRIX=MODELVIEW_MATRIX*mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0),vec4(0,length(MODEL_MATRIX[1].xyz),0,0),vec4(0,0,length(MODEL_MATRIX[2].xyz),0),vec4(0,0,0,1)); }
void fragment(){ ALBEDO=vec3(.82,.72,.52); ROUGHNESS=1.0; ALPHA=(1.0-smoothstep(.05,.5,length(UV-.5)))*.22; }
"""
	material.shader=shader; quad.material=material; mesh=quad
	visibility_aabb=AABB(Vector3(-4,-2,-4),Vector3(8,5,8))
