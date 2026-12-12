extends Node3D
## The stage owns the clock; each effect derives its timing from that clock.
const FOOTPRINT_STEP_DELAY=.58
const FOOTPRINT_LANDING=.18
const FOOTPRINT_HOLD=1.2
const FOOTPRINT_FADE=.65
var window_reveal=0.0
var window_glass: ShaderMaterial
var window_pane: MeshInstance3D
var visitor_pass: SubViewport
var board_spot: SpotLight3D
var footprint_materials: Array[ShaderMaterial]=[]
var footprint_reveal=0.0
var footprint_meshes=[]
var window_flash_start=-10.0
var window_flash_serial=0
const WindowFlash=preload("res://scripts/menu_window_flash.gd")
var suppressed_auto_id=-1
var window_event=""

func build(registry: Node3D):
	name="MenuAnomalies"
	_side_window()
	_footprints()
	_board_light(registry)

func _side_window():
	var pane=MeshInstance3D.new(); pane.name="CondensedWindow"
	var quad=QuadMesh.new(); quad.size=preload("res://scripts/menu_window_frame.gd").APERTURE; pane.mesh=quad
	pane.position=Vector3(3.27,1.83,-2.25); pane.rotation.y=-PI/2
	window_glass=preload("res://assets/menu_registry/Materials/Window_Dark.tres").duplicate()
	pane.material_override=window_glass; pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(pane)
	pane.set_meta("indexed_source",preload("res://scripts/menu_window_frame.gd").SOURCE)
	pane.set_meta("generated_shadow","res://assets/menu_registry/DarkWindow/Impostor_Shadow.png")
	window_pane=pane
	var joinery=preload("res://scripts/menu_window_frame.gd").new()
	add_child(joinery); joinery.build(pane)
	visitor_pass=preload("res://scripts/menu_window_visitor.gd").new()
	add_child(visitor_pass); visitor_pass.build()
	window_glass.set_shader_parameter("visitor_texture",visitor_pass.get_texture())
	window_glass.set_shader_parameter("courtyard_texture",visitor_pass.background_pass.get_texture())
	pane.set_meta("visitor_geometry",visitor_pass.GEOMETRY_SOURCE)
	pane.remove_meta("generated_shadow")

func sync_view(camera: Camera3D):
	visitor_pass.sync_view(camera,self)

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

func window_contains(screen: Vector2,camera: Camera3D) -> bool:
	# Pick only the visible pane, with the existing physical props/walls occluding it.
	var start=camera.project_ray_origin(screen)
	var direction=camera.project_ray_normal(screen)
	var normal=window_pane.global_basis.z.normalized()
	var denominator=direction.dot(normal)
	if absf(denominator)<.00001: return false
	var distance=(window_pane.global_position-start).dot(normal)/denominator
	if distance<=0 or distance>30: return false
	var end=start+direction*distance
	var local=window_pane.to_local(end)
	var half=window_pane.mesh.size*.5
	if absf(local.x)>half.x or absf(local.y)>half.y: return false
	var ray=PhysicsRayQueryParameters3D.create(start,end-direction*.012,preload("res://scripts/menu_props.gd").LAYER)
	ray.hit_back_faces=true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func reset_window():
	window_flash_start=-10.0
	suppressed_auto_id=-1
	window_reveal=0.0
	window_event=""
	window_glass.set_shader_parameter("reveal",0.0)
	visitor_pass.set_reveal(0.0)

func flash_window(at: float) -> bool:
	if at-window_flash_start<WindowFlash.DURATION+.20: return false
	window_flash_start=at
	window_flash_serial+=1
	visitor_pass.select_event("click_%d"%window_flash_serial)
	return true

func click_reveal(at: float) -> float:
	return WindowFlash.sample(at-window_flash_start,visitor_pass.session_seed+window_flash_serial*3571)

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
	var clicked=click_reveal(at)
	var click_active=at>=window_flash_start and at<window_flash_start+WindowFlash.DURATION
	var auto_id=int(state.glimpse_id)
	# A clicked cycle owns even its dark pause. Interrupted automatic cycles cannot
	# resume with another pose just after the manual cycle has ended.
	if click_active and auto_id>=0: suppressed_auto_id=auto_id
	var auto_active=auto_id>=0 and auto_id!=suppressed_auto_id
	window_reveal=clicked if click_active else float(state.glimpse) if auto_active else 0.0
	window_event="click_%d"%window_flash_serial if click_active else "auto_%d"%auto_id if auto_active else ""
	visitor_pass.select_event(window_event)
	window_glass.set_shader_parameter("reveal",window_reveal)
	window_glass.set_shader_parameter("weather_time",at)
	visitor_pass.set_reveal(window_reveal)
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
