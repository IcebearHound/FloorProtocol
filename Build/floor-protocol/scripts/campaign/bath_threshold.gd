extends Node3D
## The lit gap belongs to the locked bathroom door, not the viewer.
## All peers see the same two interruptions, even during a watch change.
const GLASS=preload("res://assets/five-day/authored/glass-footsteps.wav")
const TAP=preload("res://assets/five-day/authored/laundry-knuckle.wav")
const TOUCH=3.55
var spring
var held=0.
var reflection: ShaderMaterial
var glass: AudioStreamPlayer3D
var handle: AudioStreamPlayer3D
var spill: OmniLight3D
var pool: ShaderMaterial
var last=-1.

func _init():
	hide()

func sound(at: Vector3,clip: AudioStream,level: float) -> AudioStreamPlayer3D:
	var source=AudioStreamPlayer3D.new()
	source.stream=clip; source.bus="SFX"; source.volume_db=level
	source.unit_size=3.; source.max_distance=12.; source.position=at
	add_child(source)
	return source

func build():
	glass=sound(Vector3(.47,.07,.12),GLASS,-6.)
	handle=sound(Vector3(.79,1.02,.08),TAP,-17.)
	handle.pitch_scale=.78
	spill=OmniLight3D.new()
	spill.position=Vector3(.48,.65,-.72)
	spill.omni_range=2.1; spill.light_cull_mask=1
	spill.light_color=Color("8caecc"); spill.shadow_enabled=false
	add_child(spill)
	# The spindle receives interior lighting only. Adding a render layer
	# would let exterior lights through the walls as well as the sill.
	reflection=ShaderMaterial.new()
	reflection.shader=preload("res://shaders/bath_spindle.gdshader")
	reflection.set_shader_parameter("tint",spill.light_color)
	var patch=MeshInstance3D.new()
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.mesh=PlaneMesh.new()
	patch.mesh.size=Vector2(1.8,1.55)
	# The imported boards sit 8.5 mm above the pivot, not at collision height.
	patch.position=Vector3(.47,.014,-.80)
	pool=ShaderMaterial.new()
	pool.shader=preload("res://shaders/bath_threshold.gdshader")
	patch.material_override=pool
	add_child(patch)

func pause(value: bool):
	if not glass: return
	glass.stream_paused=value; handle.stream_paused=value

# The first peak of the original knock is the lock taking the load, not
# the start of the reach. Hold through the change of watch, then let go.
# Sample only shared elapsed time, including after a mid-action restore.
func pressure(seconds: float) -> float:
	var t=seconds-TOUCH
	if t<0.:
		var take=clampf((t+.164)/.164,0.,1.)
		return .061*smoothstep(-.36,-.123,t)+.242*take*take
	var stop=.282+.021*exp(-t*22.)*cos(t*61.)+.019*smoothstep(.31,.74,t)
	var released=t-TAP.get_length()/handle.pitch_scale-.098
	var lift=1.-smoothstep(0.,.193,released)
	var rebound=.026*smoothstep(.193,.246,released)*(1.-smoothstep(.246,.343,released))
	return stop*lift+rebound

func release_spring():
	if is_instance_valid(spring):
		spring.press(held)
		if spring.material_overlay==reflection: spring.material_overlay=null
	spring=null

func spindle(door: Node3D,seconds: float):
	var grip=door.get_node_or_null("ReturnSpring")
	if not grip or absf(door.rotation.y)>.02 or not grip.is_visible_in_tree():
		release_spring()
		return
	if spring!=grip:
		release_spring()
		spring=grip; held=spring.held
		if not spring.material_overlay: spring.material_overlay=reflection
	var force=pressure(seconds)
	# ReturnSpring elides sub-0.2 mrad changes. Land exactly on rest.
	spring.press(force if force>held+.0003 else held)
	reflection.set_shader_parameter("source",spring.to_local(spill.global_position))
	reflection.set_shader_parameter("energy",spill.light_energy)

func _exit_tree():
	release_spring()

func sync(door: Node3D,seconds: float,waiting: bool):
	if not is_instance_valid(door):
		finish(); return
	if not glass: build()
	if seconds<last: finish()
	global_transform=door.global_transform
	show()
	# Resume from a saved clock without replaying a sound that already passed.
	if last<0. and seconds<GLASS.get_length(): glass.play(seconds)
	if last<TOUCH and seconds>=TOUCH and seconds<TOUCH+.4: handle.play((seconds-TOUCH)*handle.pitch_scale)
	pause(waiting)
	var near=smoothstep(.7,2.1,seconds)*(1.-smoothstep(5.3,5.9,seconds))
	glass.position=Vector3(1.32-.95*near,.07,1.4-1.28*near)
	spill.light_energy=(.55-.22*near+.22*smoothstep(6.,8.,seconds))
	spindle(door,seconds)
	pool.set_shader_parameter("watch_time",seconds)
	last=seconds

func finish():
	release_spring()
	hide()
	if glass:
		glass.stop(); handle.stop()
	last=-1.
