extends Node3D
## The campaign cast, seen through wet glass or out in the rain. Do not
## register a staff avatar, hand out its weapon or alter a cached material.
const Library=preload("res://scripts/asset_library.gd")
const Cast=preload("res://scripts/cast.gd")
const Grain=preload("res://assets/fieldwork/carriage_condensation.png")
const Rain=preload("res://shaders/rain_guest.gdshader")
const Wax=preload("res://assets/fieldwork/rain_drowned.png")
const Castings=preload("res://assets/fieldwork/rain_drowned.res")
const EAVES=preload("res://assets/audio/registry_rain/eaves.ogg")
const PRIVATE=1<<16
const HEIGHT=1.93
var cloth: ShaderMaterial
var model: Node3D
var shower: AudioStreamPlayer3D

static func cast_piece(label: String) -> Mesh:
	return Castings.get_item_mesh(Castings.find_item_by_name(label))

static func optical(part: MeshInstance3D):
	part.set_meta("optical_only",true)
	part.layers=PRIVATE
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.extra_cull_margin=.5

# Friction has a moving point of contact. A world-space one-shot in the
# general effects pool would stay behind when a hand slips or a knot runs.
static func friction(parent: Node3D,at: Vector3,clip: AudioStream,reach: float,level: float,pitch: float) -> AudioStreamPlayer3D:
	var source=AudioStreamPlayer3D.new()
	source.stream=clip
	source.bus=&"SFX"
	source.unit_size=reach; source.max_distance=23.
	source.volume_db=level; source.pitch_scale=pitch
	source.position=at
	parent.add_child(source)
	source.play()
	return source

# The hiss stays with the water, not the listener. The pane keeps it
# after the hands slip; in the street the entire puddle travels.
func rainfall(parent: Node3D,at: Vector3,wet: float,reach: float,level: float):
	if not shower:
		shower=friction(parent,at,EAVES,reach,-80.,1.)
	shower.volume_db=level+linear_to_db(maxf(.0002,wet))

func fit(key: String,wrapped: bool) -> MeshInstance3D:
	set_meta("optical_only",true)
	model=Library.new().instantiate(key)
	model.hide()
	add_child(model)
	Cast.fit(model,key,HEIGHT)
	var body: MeshInstance3D
	for piece in model.find_children("*","MeshInstance3D",true,false):
		if piece.mesh:
			body=piece
			break
	if not body: return null
	optical(body)
	cloth=ShaderMaterial.new()
	cloth.shader=Rain
	cloth.set_shader_parameter("fibre",Grain)
	cloth.set_shader_parameter("linen",Wax)
	cloth.set_shader_parameter("wrappings",wrapped)
	cloth.set_shader_parameter("atlas",body.get_active_material(0).albedo_texture)
	body.material_override=cloth
	return body

# Test the real lens and the bright inner part of its cone. Inventory alone
# cannot throw light through a shut door or from a holstered torch.
static func lit(c,p,target: Vector3,receiver: float=.0) -> bool:
	if not p.effective_flashlight() or not is_instance_valid(p.lamp) or not p.lamp.visible: return false
	var lamp: SpotLight3D=p.lamp
	var ray=target-lamp.global_position
	var along=-lamp.global_basis.z
	var depth=along.dot(ray)
	if depth<=.0 or ray.length_squared()>=lamp.spot_range*lamp.spot_range: return false
	# A real hand-held lamp is below and to the right of the camera.
	# The bright core need only overlap the wet patch on the pane, not
	# pass through its exact centre. A street target still uses a point.
	var radius=depth*tan(deg_to_rad(lamp.spot_angle*.43))+receiver
	return (ray-along*depth).length_squared()<radius*radius and c.game.clear_line(lamp.global_position,target)
