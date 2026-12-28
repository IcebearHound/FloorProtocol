extends CanvasLayer
## A sealed optical stage. No teleports, collision changes, screen readback,
## or borrowing the player's FOV, hand camera, current camera or listener.
var window: SubViewportContainer
var room: SubViewport
var eye: Camera3D
var lens: ShaderMaterial
var set_root: Node3D

func open(label: String,level: int):
	name=label
	layer=level
	window=SubViewportContainer.new()
	window.name="Glass"
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.mouse_filter=Control.MOUSE_FILTER_IGNORE
	window.stretch=true
	add_child(window)
	room=SubViewport.new()
	room.own_world_3d=true
	room.handle_input_locally=false
	room.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	room.audio_listener_enable_3d=false
	window.add_child(room)
	set_root=Node3D.new()
	room.add_child(set_root)
	eye=Camera3D.new()
	eye.near=.012
	eye.far=50.
	eye.fov=54.
	eye.environment=Environment.new()
	eye.environment.background_mode=Environment.BG_COLOR
	eye.environment.background_color=Color("070a0d")
	eye.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color=Color("7b868a")
	eye.environment.ambient_light_energy=.39
	set_root.add_child(eye)
	eye.current=true
	lens=ShaderMaterial.new()
	lens.shader=preload("res://shaders/drowning_glass.gdshader")
	window.material=lens
	set_process(false)

func grade(age: float,squeeze: float,blood: float,opacity: float):
	lens.set_shader_parameter("age",age)
	lens.set_shader_parameter("squeeze",squeeze)
	lens.set_shader_parameter("blood",blood)
	lens.set_shader_parameter("opacity",opacity)

func lamp(at: Vector3,color: Color,power: float,radius: float) -> OmniLight3D:
	var bulb=OmniLight3D.new()
	bulb.light_color=color
	bulb.light_energy=power
	bulb.omni_range=radius
	bulb.omni_attenuation=1.18
	bulb.position=at
	set_root.add_child(bulb)
	return bulb
