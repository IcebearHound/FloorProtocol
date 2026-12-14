extends Node3D
## The lit gap belongs to the locked bathroom door, not the viewer.
## All peers see the same two interruptions, even during a watch change.
const GLASS=preload("res://assets/five-day/authored/glass-footsteps.wav")
const TAP=preload("res://assets/five-day/authored/laundry-knuckle.wav")
const TOUCH=3.55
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
	pool.set_shader_parameter("watch_time",seconds)
	last=seconds

func finish():
	hide()
	if glass:
		glass.stop(); handle.stop()
	last=-1.
