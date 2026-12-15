extends RefCounted
## Room-only lighting. Diffuse fills work on both renderers without GI captures
## or another shadow pass, and follow the practical source that motivates them.
const DESK_ENERGY=3.35
const FOG_DENSITY=.010
var desk_bounce: OmniLight3D
var corridor_fill: OmniLight3D

func build(scene: Node3D) -> Environment:
	var environment=Environment.new()
	environment.set_meta("menu_lighting",true)
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("080e12")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("a4b3c0")
	environment.ambient_light_energy=.073
	environment.ambient_light_sky_contribution=0.0
	environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled=true
	environment.fog_light_color=Color("28333c")
	environment.fog_light_energy=.45
	environment.fog_density=FOG_DENSITY
	environment.fog_sky_affect=0.0
	# Rake across the desk from the east escape passage.
	var rim=scene.get_node("PassageRim") as SpotLight3D
	rim.position=Vector3(2.68,2.73,-1.95)
	rim.light_color=Color("a1ced6"); rim.light_energy=1.57
	rim.spot_angle=48.0; rim.spot_attenuation=.85
	rim.look_at(scene.to_global(Vector3(-.38,.38,.35)))
	rim.shadow_bias=.025; rim.shadow_normal_bias=.8; rim.shadow_blur=1.5
	var lamp=scene.get_node("DeskLamp") as SpotLight3D
	lamp.light_color=Color("ffb269"); lamp.light_energy=DESK_ENERGY
	lamp.spot_attenuation=.9
	var ceiling=scene.get_node("Ceiling") as MeshInstance3D
	ceiling.mesh=preload("res://assets/menu_registry/TRAPPED/AgedCeiling.res")
	ceiling.material_override=null
	ceiling.set_meta("source_model","Library/AssetPack/Scene/TRAPPED_UE4_MilanDeLaet/Content/asylum/blockout/blockoutRoom.FBX")
	ceiling.set_meta("finish","continuous damp mould and flush branching fractures across wall junctions")
	# Keep the diffuse return below the wall tops. A near-ceiling point source
	# made the smooth slab look luminous and disconnected from the room.
	var wall_return=scene.get_node("WallBounce") as OmniLight3D
	wall_return.position=Vector3(-1.4,2.15,-.7)
	wall_return.light_color=Color("abb9bb"); wall_return.light_energy=.16
	wall_return.omni_range=3.2; wall_return.light_specular=0.0; wall_return.shadow_enabled=false
	_fill(scene,"ExitLanding",Vector3(2.146,1.922,-5.394),"85aeae",.86,2.85)
	_fill(scene,"EastStore",Vector3(2.095,2.23,.128),"aac4c9",.856,3.21)
	desk_bounce=_fill(scene,"DeskReturn",Vector3(-1.29,1.19,.31),"f6aa68",.61,1.97)
	corridor_fill=_fill(scene,"CorridorReturn",Vector3(-.58,1.84,-1.02),"77d5cc",1.35,3.9)
	corridor_fill.light_specular=.7
	_fill(scene,"SwitchboardReturn",Vector3(.73,1.52,.472),"acc8ce",.58,2.85)
	var crt=scene.get_node_or_null("TRAPPEDDressing/CRTSpill") as SpotLight3D
	if crt:
		crt.light_color=Color("89b9af"); crt.light_energy=1.35
	return environment

func update(lamp_energy: float,tube: float):
	# Reuse the lamp's damped power so switching off also removes its bounce.
	desk_bounce.light_energy=.61*clampf(lamp_energy/DESK_ENERGY,0.0,1.1)
	corridor_fill.light_energy=1.35*tube

func _fill(scene: Node3D,label: String,at: Vector3,tint: String,energy: float,radius: float) -> OmniLight3D:
	var light=OmniLight3D.new(); light.name=label; light.position=at
	light.light_color=Color(tint); light.light_energy=energy
	light.omni_range=radius; light.omni_attenuation=1.6
	light.light_specular=0.0; light.shadow_enabled=false
	scene.add_child(light)
	return light
