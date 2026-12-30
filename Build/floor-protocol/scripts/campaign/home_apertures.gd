extends RefCounted
## Daylight is not a second outdoor Sun. The spot lenses live beyond the
## reveals, so the actual curtains, mullions and furniture cut the light.
## Keep shadow casters to House A, rather than drawing the street again.
const CONTACT=preload("res://shaders/indoor_occlusion.gdshader")
var contact: MeshInstance3D
var north: SpotLight3D
var east: SpotLight3D
var west: SpotLight3D
var patio: SpotLight3D
var landing: SpotLight3D

static func shaft(room: Node3D,screen: String,reach: float,angle: float) -> SpotLight3D:
	var light=SpotLight3D.new()
	light.name="Reveal_"+screen
	light.light_cull_mask=room.layer|4
	light.shadow_caster_mask=light.light_cull_mask
	# One directional highlight per reveal; the overlapping diffuse
	# window fills remain soft so they don't stamp duplicate highlights.
	light.light_specular=.54
	light.light_energy=0.
	light.light_bake_mode=Light3D.BAKE_DISABLED
	light.spot_range=reach; light.spot_angle=angle
	light.spot_attenuation=0.; light.spot_angle_attenuation=.64
	light.shadow_bias=.023; light.shadow_normal_bias=.71; light.shadow_blur=1.76
	light.shadow_enabled=true
	light.hide()
	room.add_child(light)
	return light

func install(room: Node3D):
	north=shaft(room,"north",11.3,28.)
	east=shaft(room,"east",11.8,30.)
	west=shaft(room,"west",9.4,22.)
	patio=shaft(room,"patio",6.1,43.)
	# Soft indirect from the hall, not another lamp or extra shadow.
	landing=room.bounce("StairReturn",4.45)
	landing.position=Vector3(1.87,2.87,.94)
	landing.look_at(room.to_global(Vector3(-.73,1.92,.13)))
	landing.spot_angle=47.; landing.spot_attenuation=.69
	contact=MeshInstance3D.new()
	contact.name="InteriorContacts"
	contact.mesh=BoxMesh.new()
	contact.position=Vector3(-.8,3.69,.3)
	contact.scale=Vector3(14.65,7.74,15.10)
	contact.layers=room.layer
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.ignore_occlusion_culling=true
	contact.set_meta("optical_only",true)
	var shade=ShaderMaterial.new(); shade.shader=CONTACT
	shade.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-3
	contact.material_override=shade
	room.add_child(contact)

static func aim(light: SpotLight3D,origin: Vector3,target: Vector3,tint: Color,energy: float):
	light.visible=energy>.001
	light.light_energy=energy if light.visible else 0.
	if not light.visible: return
	light.position=origin
	light.look_at(light.get_parent().to_global(target))
	light.light_color=tint

func sync_contacts(quality: int,native_ao: bool):
	# A custom preset can enable native AO while remaining on the low
	# tier. Never composite the box over that pass. GL has no native AO.
	var gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	contact.visible=gl or (quality==0 and not native_ao)
	if contact.visible:
		contact.material_override.set_shader_parameter("spokes",5 if quality==0 else 8)

func sync(room: Node3D,quality: int,hour: float,dark: float,clear: float,tint: Color,rain: float):
	var gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	var late=smoothstep(9.,16.5,hour)
	var overhead=sin(PI*clampf((hour-6.)/12.,0.,1.))
	# Match the sunlit surfaces, not the ambient exposure. The linear
	# renderer needs more direct light for the same relief on dark timber.
	var direct=clear*(1.-.83*rain)*(1. if gl else 1.85)
	var paint=tint.lerp(Color("feefdc"),.27*(1.-dark))
	var north_level=.085*dark+direct*(.60+.17*overhead)
	# Near noon the eaves shade both side windows. Let one direction
	# fade before the other catches, including in continuous free play.
	var east_level=direct*(.58+.55*late)*smoothstep(12.,12.69,hour)
	var west_level=.082*dark+direct*(1.07-.67*late)*(1.-smoothstep(11.31,12.,hour))
	var patio_level=0. if quality==0 else direct*(.52 if gl else .86)
	# The north bay plus one side of the house. Drop the third, shaded
	# patio lens on low. Never reassign by player position: two live
	# cameras may see opposite bays.
	aim(north,Vector3(1.48+late*3.4,4.47+overhead*.78,12.),Vector3(3.37,1.04,4.01),paint,
		0. if room.screens.get("north",false) else north_level)
	aim(east,Vector3(10.55,4.36+overhead*.62,-.57+late*2.33),Vector3(3.,1.,1.23),paint,
		0. if room.screens.get("east",false) else east_level)
	aim(west,Vector3(-11.,7.17+overhead*.61,-2.84+late*1.83),Vector3(-4.,4.04,.46),paint,
		0. if room.screens.get("west",false) else west_level)
	aim(patio,Vector3(2.52,2.86,-7.71),Vector3(3.27,1.34,-4.),paint.lerp(Color("d6eeff"),.23),
		patio_level*room.transmission("patio"))
	landing.light_color=Color("ffddbb").lerp(Color("e0ebff"),overhead*.66).lerp(Color("afcbf0"),dark)
	landing.light_energy=(.047*dark+clear*.32)*room.transmission("east")
