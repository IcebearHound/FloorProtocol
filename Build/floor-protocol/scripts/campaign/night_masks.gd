extends RefCounted
## Local light and air. Surfaces carry their own contact shading; use
## shadowed cones only where a moving figure actually interrupts a lamp.
const COLD=Color("84e7f8")
const BRIGHT=Color("d9fff0")
const LEMON=Color("ffbd38")
const HONEY=Color("f79832")
const PARCHMENT=Color("edce95")
const LIGHT={"hooks":"53796e","veil":"a44d31","flood":"245962","ward":"4c7b73","kiln":"b14d2d","claim":"8e643b",
	"switch":"475465","print":"742b26","lock":"4d8885","snatch":"593a37","witness":"593a37","reverse":"734431","call":"734431","stop":"497874","gate":"83b8ac","safe":"83b8ac"}

# Shared by all stages and SAFE-07. Keep the scene's diffuse fill, fog
# and dark background; give metal an environment to reflect, not a probe
# that needs six more renders of the scene on every room change.
static var service_sky: Sky

static func indoor_finish(env: Environment,exposure: float):
	if not service_sky:
		var material=ShaderMaterial.new()
		material.shader=preload("res://shaders/service_reflection.gdshader")
		service_sky=Sky.new()
		service_sky.radiance_size=Sky.RADIANCE_SIZE_64
		service_sky.process_mode=Sky.PROCESS_MODE_QUALITY
		service_sky.sky_material=material
	env.sky=service_sky
	env.set_meta("service_lighting",true)
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white=8.
	env.tonemap_agx_contrast=1.22
	env.tonemap_exposure=exposure

static func grade(eye: Camera3D,kind: String):
	var env=eye.environment
	var hall=kind in ["safe","gate"]
	var tint=Color(LIGHT[kind])
	env.ambient_light_color=Color("b7c8c0") if hall else Color("879894")
	env.ambient_light_energy=.56 if hall else .36 if kind=="stop" else .239
	env.background_color=tint.darkened(.972)
	env.fog_enabled=true
	env.fog_light_color=tint
	env.fog_light_energy=.184 if hall else .086
	env.fog_density=.024 if hall else .052 if kind in ["ward","flood"] else .035
	env.fog_sky_affect=0.
	indoor_finish(env,1.46)
	env.set_meta("passenger_view",true)
	var main_view=eye.get_tree().root
	var camera=main_view.get_camera_3d()
	var main=camera.environment if camera and camera.environment else main_view.find_world_3d().environment
	var switches={"ao":1 if not main or main.ssao_enabled else 0,
		"glow":1 if not main or main.glow_enabled else 0}
	preload("res://scripts/render_quality.gd").environment(env,1,switches)

static func cone(parent: Node3D,at: Vector3,target: Vector3,color: Color,energy: float,reach: float,aperture: float) -> SpotLight3D:
	var key=SpotLight3D.new()
	key.position=at
	key.basis=Basis.looking_at(target-at,Vector3.FORWARD if absf((target-at).normalized().y)>.955 else Vector3.UP)
	key.light_color=color
	key.light_energy=energy
	key.light_specular=.78
	key.spot_angle=aperture
	key.spot_range=reach
	key.spot_attenuation=1.1
	key.spot_angle_attenuation=.85
	key.shadow_enabled=parent.get_viewport().positional_shadow_atlas_size>0
	key.shadow_bias=.041
	key.shadow_normal_bias=.57
	parent.add_child(key)
	return key

static func drift(parent: Node3D,at: Vector3,size: Vector3,count: int,color: Color,speed: float,radius: float,stretch:=1.) -> MultiMeshInstance3D:
	var dust=MultiMeshInstance3D.new()
	var mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=QuadMesh.new()
	mesh.instance_count=count
	var random=RandomNumberGenerator.new()
	random.seed=1879+count
	for i in count:
		var point=Vector3(size.x*(random.randf()-.5),0,size.z*(random.randf()-.5))
		mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,point))
		mesh.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/night_drift.gdshader")
	skin.set_shader_parameter("ink",color)
	skin.set_shader_parameter("rise",size.y)
	skin.set_shader_parameter("speed",speed)
	skin.set_shader_parameter("radius",radius)
	skin.set_shader_parameter("stretch",stretch)
	dust.multimesh=mesh
	dust.material_override=skin
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.position=at
	dust.custom_aabb=AABB(-size.abs()*.5,size.abs()).grow(maxf(.46,radius*stretch))
	parent.add_child(dust)
	return dust
