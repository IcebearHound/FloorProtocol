extends RefCounted
## Godot Skies shared by optical cameras. Vegetation must be authored in beds.
var map_id=0
var material: ShaderMaterial
var day_sky: Material
var night_sky: ProceduralSkyMaterial

func update(c):
	if c.map_kind!="home" or not is_instance_valid(c.map):
		if c.environment: c.environment.background_mode=Environment.BG_COLOR
		return
	if c.map.get_meta("layout_revision","")=="huaiyin-v6":
		update_v6(c); return
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id()
		material=ShaderMaterial.new(); material.shader=load("res://addons/godot_skies/shader/main.gdshader")
		material.set_shader_parameter("cloud_tex_01",noise(17,.008,512))
		material.set_shader_parameter("cloud_tex_02",noise(53,.012,512))
		material.set_shader_parameter("night_noise_01",noise(19,.32,512))
		material.set_shader_parameter("night_noise_02",noise(79,.12,256))
		material.set_shader_parameter("sky_day",Color("587c96"))
		material.set_shader_parameter("horizon_day",Color("bdc5ba"))
		material.set_shader_parameter("cloud_color",Color("77828a"))
		material.set_shader_parameter("wind_speed",Vector2(.018,.008))
		material.set_shader_parameter("sun_color",Color("fff0ce"))
		material.set_shader_parameter("sun_strength",2.0)
		material.set_shader_parameter("moon_strength",.65)
		material.set_shader_parameter("use_directional_light",true)
		var sky=Sky.new(); sky.sky_material=material; sky.radiance_size=Sky.RADIANCE_SIZE_128; sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
		c.environment.sky=sky
	c.environment.background_mode=Environment.BG_SKY
	var daylight=c.district_view.daylight
	var dawn=false
	if is_instance_valid(daylight):
		var home=c.public.stage=="home"
		daylight.rotation_degrees.x=-10 if dawn else -32+minf(22,float(c.public.day-1)*3) if home else 14
		daylight.light_color=Color("f0d2b2") if dawn else Color("efddc1") if home else Color("839ab5")
		daylight.light_energy=.48 if dawn else maxf(.16,.7-float(c.public.day)*.07) if home else .05
		material.set_shader_parameter("cloud_density",.48 if dawn else .58 if home else .79)
	c.environment.fog_density=.003 if dawn else .0035 if c.public.stage=="home" else .008

func update_v6(c):
	c.game.apply_neighborhood_graphics()
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id()
		c.environment=c.map.get_node("Atmosphere/WorldEnvironment").environment.duplicate(true)
		load("res://scripts/campaign/neighborhood_preparation.gd").apply_render(c.map)
		day_sky=c.environment.sky.sky_material
		night_sky=ProceduralSkyMaterial.new()
		night_sky.sky_top_color=Color("070e20")
		# Match the distant-city night haze without a photographed treeline.
		night_sky.sky_horizon_color=Color("1c2433")
		night_sky.ground_horizon_color=night_sky.sky_horizon_color
		night_sky.ground_bottom_color=Color("070b14")
		night_sky.sky_curve=.3; night_sky.ground_curve=.3
		night_sky.sun_angle_max=1.0
	var night=c.Household.evening(c.public)
	var sun=c.map.get_node("Sun")
	sun.light_energy=.05 if night else float(c.map.get_meta("day_sun_energy",.46))
	sun.rotation_degrees.x=32 if night else float(c.map.get_meta("day_sun_elevation",-32))
	c.environment.ambient_light_energy=.006 if night else .055
	c.environment.ambient_light_sky_contribution=0.0
	c.environment.sky.sky_material=night_sky if night else day_sky
	c.environment.fog_enabled=false
	c.map.get_node("Atmosphere/WorldEnvironment").environment=c.environment
	c.game.local_player.camera.environment=c.environment
	var city=c.map.get_node("Backdrop/DistantCity").material_override
	city.set_shader_parameter("daylight",0.0 if night else 1.0)
	for haze in c.map.get_node("Backdrop").get_meta("distance_materials",[]): haze.set_shader_parameter("daylight",0.0 if night else 1.0)

func noise(seed_value: int,frequency: float,size: int) -> NoiseTexture2D:
	var n=FastNoiseLite.new(); n.seed=seed_value; n.frequency=frequency
	var t=NoiseTexture2D.new(); t.width=size; t.height=size; t.seamless=true; t.noise=n
	return t

