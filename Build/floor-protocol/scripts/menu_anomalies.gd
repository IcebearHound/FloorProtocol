extends Node3D
## The stage owns the clock; each effect derives its timing from that clock.
const FOOTPRINT_STEP_DELAY=.58
const FOOTPRINT_LANDING=.18
const FOOTPRINT_HOLD=1.2
const FOOTPRINT_FADE=.65
var board_spot: SpotLight3D
var footprint_materials: Array[ShaderMaterial]=[]
var footprint_reveal=0.0
var footprint_meshes=[]

func build(registry: Node3D):
	name="MenuAnomalies"
	_footprints()
	_board_light(registry)

func _board_light(registry: Node3D):
	board_spot=SpotLight3D.new(); board_spot.name="BoardFlickerSpot"
	board_spot.position=Vector3(-3.9,3.35,2.5)
	board_spot.light_color=Color("9eac9e"); board_spot.light_energy=.11
	board_spot.spot_range=8.0; board_spot.spot_angle=22.0
	board_spot.spot_attenuation=.85; board_spot.spot_angle_attenuation=2.0
	# An unseen light source gives the board a dim grazing pool, without bar shadows.
	board_spot.shadow_enabled=false
	add_child(board_spot)
	board_spot.look_at(registry.get_node("NoticeBoard").global_position+Vector3(-.20,.13,.08))

func update_board_light(at: float):
	var phase=fposmod(at+.41*sin(floorf(at/53.0)*4.19),53.0)
	var energy=.11+.005*sin(at*.91)
	for pulse in [Vector3(14.10,.13,.34),Vector3(14.38,.17,.25),Vector3(35.06,.18,.30)]:
		var local=phase-pulse.x
		var envelope=smoothstep(0.0,.025,local)*(1.0-smoothstep(pulse.y-.035,pulse.y,local))
		energy=lerpf(energy,pulse.z,envelope)
	if phase>14.26 and phase<14.34: energy=.025
	board_spot.light_energy=energy

func _footprints():
	for i in 3:
		var material=ShaderMaterial.new(); material.shader=preload("res://shaders/menu_footprint.gdshader")
		material.set_shader_parameter("reveal",0.0); footprint_materials.append(material)
		var print_mesh=MeshInstance3D.new(); print_mesh.name="Footprint_%02d"%i
		var plane=PlaneMesh.new(); plane.size=Vector2(.29,.66); print_mesh.mesh=plane
		print_mesh.position=Vector3(2.18+(.07 if i%2 else -.07),.002,[-2.35,-1.64,-1.12][i])
		print_mesh.rotation.y=[-.18,PI+.16,.38][i]
		print_mesh.material_override=material; print_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		print_mesh.hide(); footprint_meshes.append(print_mesh); add_child(print_mesh)

func update_at(at: float,state: Dictionary):
	update_board_light(at)
	# Land from the far end towards the player, then let the short trail fade away.
	var foot_phase=float(state.foot_age)
	var fade_start=FOOTPRINT_STEP_DELAY*2+FOOTPRINT_LANDING+FOOTPRINT_HOLD
	var fade=1.0-smoothstep(fade_start,fade_start+FOOTPRINT_FADE,foot_phase)
	footprint_reveal=0.0
	for i in footprint_meshes.size():
		var landing=FOOTPRINT_STEP_DELAY*i
		var reveal=smoothstep(landing,landing+FOOTPRINT_LANDING,foot_phase)*fade
		footprint_materials[i].set_shader_parameter("reveal",reveal)
		footprint_meshes[i].visible=reveal>.001
		footprint_reveal=maxf(footprint_reveal,reveal)
