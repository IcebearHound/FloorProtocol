extends RefCounted
## Each stair owns a single contiguous course. Copies share geometry
## and time, including the copies seen outside the extended section.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Water=preload("res://scripts/campaign/safe07_water.gd")
const Course=preload("res://scripts/campaign/safe07_watercourse.gd")
const RUNOFF=preload("res://shaders/safe07_runoff.gdshader")
# Speeds are metres per second along the folded bed, not horizontal X.
const FRONT_SPEED=4.2
const SPEED=2.46
const CHANNEL_DEPTH=.285
const BORE_RISE=.415
const DRAIN_TIME=1.29
var leg: int
var pan: MeshInstance3D
var surveyed: Node3D
var skin: ShaderMaterial
var section: ArrayMesh
var length_m: float
var inlet_m: float

static func eddies() -> NoiseTexture2D:
	var field=FastNoiseLite.new()
	field.seed=7071
	field.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.frequency=.027
	field.fractal_octaves=4
	var texture=NoiseTexture2D.new()
	texture.width=256; texture.height=256
	texture.seamless=true
	texture.generate_mipmaps=true
	texture.noise=field
	return texture

func fit(riser: Node3D,id: int,field: NoiseTexture2D):
	leg=id
	skin=ShaderMaterial.new()
	skin.shader=RUNOFF
	skin.set_shader_parameter("eddies",field)
	skin.set_shader_parameter("volume",.0)
	skin.set_shader_parameter("drop_m",L.RISE if leg==W.MAIN else L.HALF)
	surveyed=Node3D.new()
	surveyed.name="SurveyedWater"
	surveyed.hide()
	riser.get_parent().add_child(surveyed)
	var sheet=PlaneMesh.new()
	sheet.size=Vector2(.494,.243)
	pan=MeshInstance3D.new()
	pan.mesh=sheet
	pan.material_override=Water.film(false,true)
	pan.position=Vector3(-.115,.018,.353)
	pan.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pan.visibility_range_end=10.
	riser.add_child(pan)

func prepare():
	if section: return
	var course=Course.new()
	course.build(leg)
	length_m=course.length_m
	inlet_m=course.foot_m+.32
	if leg==W.WEST: inlet_m+=length_m
	skin.set_shader_parameter("course_m",length_m)
	section=course.mesh(false)
	var last=add_sheet(surveyed,course.mesh(true,leg==W.MAIN),1)
	if leg==W.WEST:
		add_sheet(surveyed,course.mesh(false,true),1)
		last.position=Vector3(L.SHAFT_SPAN,-L.HALF,0.)

func add_sheet(parent: Node3D,surface: ArrayMesh,layer: int) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name="Runoff"
	part.mesh=surface
	part.layers=layer
	part.material_override=skin
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin=1.
	part.visibility_range_end=27.
	parent.add_child(part)
	return part

func extend(parent: Node3D):
	prepare()
	add_sheet(parent,section,W.view(leg))

func display(now: float,w: Dictionary):
	var age=now-w.get("restored",INF)
	var active=w.get("leg",-1)==leg and age<DRAIN_TIME
	if not active:
		if surveyed.visible:
			surveyed.hide()
			skin.set_shader_parameter("volume",.0)
			pan.material_override.set_shader_parameter("clock",1.)
		return
	prepare()
	surveyed.show()
	var stop=w.get("stilled",w.get("restored",INF))
	var elapsed=maxf(.0,minf(now,stop)-w.at)
	var discharge=maxf(.0,age)
	# The first bore breaks out at the bottom of the second flight.
	# Closing the inlet takes the head off the wave, not the whole pool.
	var advance=SPEED*elapsed-discharge*(.82+1.82*discharge)
	var head=inlet_m-FRONT_SPEED*elapsed
	var halted=smoothstep(.0,.41,now-stop)
	var volume=smoothstep(.0,.32,elapsed)*(1.-smoothstep(.18,DRAIN_TIME,discharge))
	skin.set_shader_parameter("front_m",head)
	skin.set_shader_parameter("advance_m",advance)
	skin.set_shader_parameter("volume",volume)
	skin.set_shader_parameter("channel_m",CHANNEL_DEPTH-.062*halted)
	skin.set_shader_parameter("bore_m",BORE_RISE*(1.-halted))
	skin.set_shader_parameter("turbulence",1.-halted*(1.-.57*smoothstep(.0,.19,discharge)))
	pan.material_override.set_shader_parameter("clock",fposmod(elapsed,.83) if age<.0 else age)
