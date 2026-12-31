extends RefCounted
## The public story clock owns daylight. Optical cameras share the same sky;
## the phone's thermal scene has no atmospheric overlay.
const SKY=preload("res://shaders/district_sky.gdshader")
const AIR=preload("res://shaders/district_air.gdshader")
const Lamps=preload("res://scripts/campaign/dusk_lamps.gd")
var map_id=0
var material: ShaderMaterial
var day_sky: ShaderMaterial
var night_sky: ShaderMaterial
var air: ShaderMaterial
var lamps
var weather
var last_minute=-1
var last_night=false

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

# The staging camera and player must compile the same diffuse, reflection
# and fog paths. Leave the packed world (and the menu's world) untouched.
static func surface_environment(source: Environment) -> Environment:
	var environment=source.duplicate(false)
	environment.set_meta("district_lighting",true)
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	# Match the previous 5–12% diffuse range, but keep the colour and
	# gradation above unit white on the window, lamps and sunlit metal.
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure=1.70
	environment.tonemap_agx_contrast=1.26
	environment.tonemap_agx_white=8.
	environment.fog_enabled=false
	return environment

func update_v6(c):
	c.game.apply_neighborhood_graphics()
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id()
		var world=c.map.get_node("Atmosphere/WorldEnvironment")
		c.environment=surface_environment(world.environment)
		# Keep the prepared map's seamless noise; don't start new generators
		# or edit the Sky shared with another instance or the editor.
		var source=c.environment.sky.sky_material
		day_sky=ShaderMaterial.new(); day_sky.shader=SKY
		for key in ["cloud_tex_01","cloud_tex_02","wind_speed"]:
			day_sky.set_shader_parameter(key,source.get_shader_parameter(key))
		night_sky=day_sky.duplicate()
		night_sky.set_shader_parameter("night",1.)
		c.environment.sky=Sky.new()
		# Neither the moving clouds nor the disc belongs in the reflection.
		# After the initial fill, amortize filtering across clock changes.
		c.environment.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
		c.environment.sky.radiance_size=Sky.RADIANCE_SIZE_128
		var sun=c.map.get_node("Sun") as DirectionalLight3D
		sun.shadow_bias=.038
		sun.shadow_normal_bias=.83
		sun.shadow_blur=.91
		world.environment=c.environment
		# A direct or remote entry still installs the complete exterior.
		var street=c.map.get_meta("startup_street",{})
		if street.is_empty(): street=fit_street(c)
		else: c.map.remove_meta("startup_street")
		air=street.air; lamps=street.lamps; weather=street.weather
	# update_environment and district_view can reset energy on stage changes.
	last_minute=-1
	lamps.previous=-1.
	var dial=c.home_lighting.dial
	dial.observe(c.public)
	sync_clock(c,dial.minute_now(),dial.night_now(c.public))
	c.game.local_player.camera.environment=c.environment

# Only map-bound fittings: no public clock, chapter event, camera or player.
# Until activation the staged map owns the result, including on cancellation.
func fit_street(c) -> Dictionary:
	load("res://scripts/campaign/neighborhood_preparation.gd").apply_render(c.map)
	preload("res://scripts/campaign/city_detail_batches.gd").mount(c.map)
	preload("res://scripts/campaign/arc_showroom.gd").install(c.map)
	var street={"air":install_air(c.map),"lamps":Lamps.new(),"weather":preload("res://scripts/campaign/street_weather.gd").new()}
	street.lamps.install(c.map,c.home_lighting.LAYER)
	street.weather.mount(c)
	var booth=c.map.get_node_or_null("Buildings/SecurityBooth")
	if booth and booth.has_node("ServiceDoor/SideLeaf") and not booth.has_node("SecondVisitor"):
		preload("res://scripts/campaign/second_visitor.gd").new().mount(c,booth)
	var tower=c.map.get_node_or_null("Buildings/T08/flat_Lshape_vertical_stripes")
	if tower:
		preload("res://scripts/campaign/seventh_window.gd").new().mount(c,tower)
	return street

func install_air(map: Node3D) -> ShaderMaterial:
	var veil=MeshInstance3D.new()
	veil.name="StreetAir"
	var sheet=QuadMesh.new(); sheet.size=Vector2(2,2)
	var mist=ShaderMaterial.new(); mist.shader=AIR
	# After opaque depth, before glass, rain and the light halos.
	mist.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY
	veil.mesh=sheet; veil.material_override=mist
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.ignore_occlusion_culling=true
	veil.extra_cull_margin=1000.
	veil.set_meta("optical_only",true)
	map.get_node("Atmosphere").add_child(veil)
	preload("res://scripts/campaign/city_veil.gd").install(map,mist)
	return mist

func sync_clock(c,minute: int,night: bool):
	if map_id!=c.map.get_instance_id(): return
	var blackout=not c.home_lighting.powered(c.public)
	if last_minute==minute and last_night==night and lamps.blackout==blackout: return
	last_minute=minute; last_night=night
	var hour=minute/60.
	var sun=c.map.get_node("Sun") as DirectionalLight3D
	var material_now=night_sky if night else day_sky
	var zenith: Color
	var horizon: Color
	var clouds: Color
	var afterglow: float
	var density: float
	var street: float
	if night:
		# Moonrise, not the daytime Sun shining upwards through the road.
		var passage=fposmod(hour-18.,24.)/12.
		var dusk=1.-smoothstep(18.,20.5,hour) if hour>=18. else 0.
		var midnight=smoothstep(21.,24.5,hour if hour>=18. else hour+24.)
		sun.rotation_degrees=Vector3(-18.-33.*sin(passage*PI),lerpf(-61.,68.,passage),0)
		sun.light_energy=.075+.019*dusk
		sun.light_color=Color("aacffe")
		zenith=Color("0d1b31").lerp(Color("060e1d"),midnight).lerp(Color("202f56"),dusk)
		horizon=Color("365165").lerp(Color("203448"),midnight).lerp(Color("99828a"),dusk)
		clouds=Color("324456").lerp(Color("1b2b40"),midnight).lerp(Color("af8b8e"),dusk)
		afterglow=.49*dusk
		density=.0081
		street=1.
		c.environment.ambient_light_color=Color("b7d5ed")
		c.environment.ambient_light_energy=.006
		c.environment.ambient_light_sky_contribution=.36+.045*dusk
	else:
		var noon=maxf(0.,sin(PI*clampf((hour-6.)/12.,0.,1.)))
		var dawn=1.-smoothstep(6.,9.,hour)
		var late=smoothstep(14.,18.,hour)
		var low=maxf(dawn,late)
		sun.rotation_degrees=Vector3(-8.-47.*noon,lerpf(-59.,67.,(hour-6.)/12.),0)
		sun.light_energy=float(c.map.get_meta("day_sun_energy",.46))*(.53+.64*sqrt(noon))
		sun.light_color=Color("fff4e0").lerp(Color("ffaf71") if late>dawn else Color("ffcd91"),low)
		zenith=Color("376a94").lerp(Color("414e75") if late>dawn else Color("44658a"),low)
		horizon=Color("b0cdcf").lerp(Color("ed9b74") if late>dawn else Color("f6c59a"),low)
		clouds=Color("edf1eb").lerp(Color("f9b58c") if late>dawn else Color("ffe4bf"),low)
		afterglow=.62*low
		density=.0029+.0034*low
		street=maxf(1.-smoothstep(6.,7.25,hour),smoothstep(16.75,17.75,hour))
		c.environment.ambient_light_color=Color("c3d6eb").lerp(Color("adc0e2"),low)
		c.environment.ambient_light_energy=.055
		c.environment.ambient_light_sky_contribution=.25
	# The sun sets in the west; the moon rises on the other side. Fade
	# their shared shadow caster out at the handoff rather than sweeping
	# it backwards across every roof. Sky and fog meet at one horizon.
	var dial=c.home_lighting.dial
	var dark=dial.darkness(night)
	# Cut the fittings at the switch, but let the sky follow the visible
	# clock through dusk. A daytime outage must not turn noon into midnight.
	var loss=dark if blackout else 0.
	# Open the toe at night, without raising the black level or adapting
	# to a flashlight. The camera-local night vision keeps its own gain.
	var contrast=lerpf(1.26,1.18,dark)+.055*loss
	if not is_equal_approx(c.environment.tonemap_agx_contrast,contrast):
		c.environment.tonemap_agx_contrast=contrast
	var twilight=1.-absf(2.*dark-1.)
	var key_strength=1.-smoothstep(.12,1.,twilight)
	if twilight>0.:
		var sunset=hour>=12.
		zenith=zenith.lerp(Color("314166"),twilight)
		horizon=horizon.lerp(Color("ca8582") if sunset else Color("ac9fa8"),twilight)
		clouds=clouds.lerp(Color("d79789") if sunset else Color("b3a9b2"),twilight)
		afterglow=lerpf(afterglow,.53 if sunset else 0.,twilight)
		density=lerpf(density,.0072,twilight)
		sun.light_energy*=key_strength
		c.environment.ambient_light_color=c.environment.ambient_light_color.lerp(Color("b2cae7"),twilight)
		c.environment.ambient_light_energy=lerpf(c.environment.ambient_light_energy,.03,twilight)
		c.environment.ambient_light_sky_contribution=lerpf(c.environment.ambient_light_sky_contribution,.32,twilight)
	material_now.set_shader_parameter("night",dark)
	material_now.set_shader_parameter("key_strength",key_strength*(1.-.62*loss))
	material_now.set_shader_parameter("sky_fill",1.-.8*loss)
	var front=dial.weather(weather.FRONT) if dial.moving else weather.forecast()
	var feed=0. if blackout else street
	weather.set_front(air,lamps,front,feed,street)
	var shower=front.x
	material_now.set_shader_parameter("storm",shower)
	if shower>0.:
		density+=shower*lerpf(.0039,.006,dark)
		var sky_tone=Color("758798").lerp(Color("263c50"),dark)
		var rain_line=Color("b5c3c9").lerp(Color("506674"),dark)
		zenith=zenith.lerp(sky_tone,shower*.65)
		horizon=horizon.lerp(rain_line,shower*.6)
		clouds=clouds.lerp(rain_line,shower*.65)
		afterglow*=1.-shower*.62
		sun.light_energy*=1.-shower*(.08 if night else .46)
		# Overcast daylight scatters. After dark, wet windows and streets
		# reflect the lamps locally; rain must not light sealed bedrooms.
		c.environment.ambient_light_energy+=shower*.032*(1.-dark)
	if loss>0.:
		# Darken the scattering source after rain has lifted the horizon.
		# Keep a cool edge on the road, not a second sunset in every puddle.
		zenith=zenith.lerp(Color("060b18"),loss)
		horizon=horizon.lerp(Color("1a2941"),loss)
		clouds=clouds.lerp(Color("131f34"),loss)
		afterglow*=1.-loss
		sun.light_energy*=1.-.76*loss
		c.environment.ambient_light_energy*=1.-.65*loss
	var direction=sun.global_basis.z.normalized()
	material_now.set_shader_parameter("disc_color",sun.light_color)
	material_now.set_shader_parameter("key_direction",direction)
	material_now.set_shader_parameter("zenith",zenith)
	material_now.set_shader_parameter("cloud_light",clouds)
	air.set_shader_parameter("density",density)
	var glow_direction=Vector3(.88,0,.475) if night else direction.lerp(Vector3(.88,0,.475),twilight)
	for surface in [material_now,air]:
		surface.set_shader_parameter("glow_direction",glow_direction)
		surface.set_shader_parameter("horizon",horizon)
		surface.set_shader_parameter("afterglow",afterglow)
	for glass in weather.reflections:
		glass.set_shader_parameter("window_horizon",horizon)
	if c.environment.sky.sky_material!=material_now: c.environment.sky.sky_material=material_now
	lamps.set_level(feed,blackout)
	lamps.windows(hour,night,0. if blackout else 1.-twilight)
	preload("res://scripts/campaign/park_lodges.gd").set_time(c.map,minute)
	var city=c.map.get_node("Backdrop/DistantCity").material_override
	city.set_shader_parameter("daylight",1.-dark)
	city.set_shader_parameter("air_horizon",horizon)
	for haze in c.map.get_node("Backdrop").get_meta("distance_materials",[]):
		haze.set_shader_parameter("daylight",1.-dark)
		haze.set_shader_parameter("air_horizon",horizon)
	for wall in lamps.residences: wall.set_shader_parameter("air_horizon",horizon)

func noise(seed_value: int,frequency: float,size: int) -> NoiseTexture2D:
	var n=FastNoiseLite.new(); n.seed=seed_value; n.frequency=frequency
	var t=NoiseTexture2D.new(); t.width=size; t.height=size; t.seamless=true; t.noise=n
	return t
