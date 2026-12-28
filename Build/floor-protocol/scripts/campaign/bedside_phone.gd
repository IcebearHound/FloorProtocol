extends Node3D
## A pocket-sized, offline pastime. A tap only affects this handset:
## no inventory changes, rewards, network RPCs or delay to group sleep.
const Device=preload("res://scripts/campaign/phone_device.gd")
const CAPACITY=7
var ink: ShaderMaterial
var counter: Label3D
var courses=PackedVector2Array()
var rows=1
var score=0
var now=0.
var phase=0.
var contact=-1.
var moving=Vector2(.5,.52)
var missed=false

func _ready():
	name="BedsidePhone"
	var shell=Node3D.new(); add_child(shell); shell.scale=Vector3.ONE*.0195
	Device.build_handset(shell)
	ink=ShaderMaterial.new()
	ink.shader=preload("res://scripts/campaign/bedside_glass.gdshader")
	# In the residential district (x ≈ 3000 m) rounding two independent
	# world transforms can put this 0.33 mm pixel layer *under* the glass.
	# Share the casing's transform and put the offset in local vertices.
	var display=shell.get_node("HandsetOLED") as MeshInstance3D
	display.mesh=display.mesh.duplicate()
	display.mesh.center_offset=display.position
	display.position=Vector3.ZERO
	display.material_override=ink
	counter=Label3D.new(); counter.name="Storey"
	counter.font=preload("res://scripts/registry_skin.gd").INDEX
	counter.position=Vector3(0,2.48,.272)
	counter.font_size=112; counter.outline_size=0; counter.pixel_size=.009
	counter.modulate=Color("fdf1d0"); counter.double_sided=false
	shell.add_child(counter)
	# Only a handspan of spill: fingers and cheek, not the whole bedroom.
	var glow=OmniLight3D.new()
	glow.name="ScreenSpill"
	glow.position=Vector3(0,-.008,.031)
	glow.light_color=Color("b1e4ff")
	glow.light_energy=.034; glow.light_specular=.19
	glow.omni_range=.46; glow.omni_attenuation=1.28
	glow.light_bake_mode=Light3D.BAKE_DISABLED
	glow.distance_fade_enabled=true
	glow.distance_fade_begin=3.; glow.distance_fade_length=1.2
	add_child(glow)
	courses.resize(CAPACITY)
	reset()

func reset():
	score=0; rows=1; missed=false; contact=-1.; phase=0.
	courses[0]=Vector2(.5,.52)
	moving=courses[0]
	paint()

func paint():
	counter.text="%02d F"%score
	ink.set_shader_parameter("rows",rows)
	ink.set_shader_parameter("courses",courses)
	ink.set_shader_parameter("missed",missed)

func tap():
	if now-contact<.22: return
	if missed: reset(); return
	var roof=courses[rows-1]
	var width=roof.y-absf(moving.x-roof.x)
	contact=now
	if width<.045:
		missed=true
	else:
		var next=roof if roof.y-width<.026 else Vector2((roof.x+moving.x)*.5,width)
		if rows==CAPACITY:
			for i in CAPACITY-1: courses[i]=courses[i+1]
		else: rows+=1
		courses[rows-1]=next
		score+=1
	paint()

func charge(level: float):
	ink.set_shader_parameter("charge",clampf(level*.01,0.,1.))

# Network snapshots are not a clock for a timing game. Advance the floor
# continuously on this display and sample the last visible span on input.
func _process(delta: float):
	now+=delta
	var roof=courses[rows-1]
	if not missed:
		phase+=delta*(1.8+minf(.07*score,1.6))
		var swing=sin(phase)
		moving=Vector2(.5+(.475-roof.y*.5)*swing,roof.y)
	var flash=1.-smoothstep(0.,.29,now-contact)
	ink.set_shader_parameter("moving",moving)
	ink.set_shader_parameter("drop",smoothstep(0.,.55,now-contact)*.51 if missed else 0.)
	ink.set_shader_parameter("flash",flash)

func press_depth() -> float:
	return sin(smoothstep(0.,.25,now-contact)*PI)
