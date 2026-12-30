extends Node3D
## The numbered lamp belongs to the post, never to a player's inventory.
## The two appearances use the same enamel, wire hinge and snuff sound.
const Model=preload("res://assets/fieldwork/night_post_101.glb")
const Fit=preload("res://scripts/campaign/field_hardware.gd")
const FOLD=1.34
const SIZE=1.38
var bail: MeshInstance3D
var flame: MeshInstance3D
var pool: OmniLight3D
var draft_index: int
var raised=0.

func _ready():
	name="NightPost101"
	scale=Vector3.ONE*SIZE
	var model=Model.instantiate()
	add_child(model)
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.visibility_range_end=17.
		part.set_meta("optical_only",true)
	bail=model.get_node("Bail")
	bail.set_blend_shape_value(bail.find_blend_shape_by_name("Winter"),1.)
	flame=model.get_node("Flame")
	draft_index=flame.find_blend_shape_by_name("Draft")
	var fire=paint(flame)
	fire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.emission_enabled=false
	fire.albedo_color=Color(1.55,1.46,.58)
	var glass=paint(model.get_node("Chimney"))
	glass.albedo_color.a=.17
	glass.rim_enabled=true
	glass.rim=.45
	var kit=Fit.new()
	pool=kit.light(self,Vector3(.003,.102,.001),Color("ff963e"),.37,1.36)
	pool.omni_attenuation=1.05
	kit.free()
	pose(0.,0.)

func paint(part: MeshInstance3D) -> StandardMaterial3D:
	# Preserve the linear vertex gradients on both glass and wick. Imported
	# materials are shared with the other location, even during a scene cut.
	var surface=part.get_active_material(0).duplicate() as StandardMaterial3D
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=false
	part.set_surface_override_material(0,surface)
	return surface

func pose(lift: float,heat: float,draft:=0.):
	raised=lift
	bail.rotation.x=FOLD*(lift-1.)
	flame.visible=heat>.02
	pool.visible=flame.visible
	pool.light_energy=.37*heat
	if flame.visible:
		flame.set_blend_shape_value(draft_index,clampf(draft,0.,1.))
		flame.scale.y=clampf(heat,.12,1.48)

func snuff(sound):
	sound.spatial("case_clasp",pool.global_position,-16.)

func counter_sign():
	# In front of the brass edge, between the sliding box and the docket.
	var kit=Fit.new()
	var sign=kit.mount(self,Vector3(0,-.044,.086))
	sign.rotation.x=-.48
	kit.plate(sign,Vector3.ZERO,Vector3(.205,.103,.004),Color("8f572d"))
	kit.plate(sign,Vector3(0,0,.002),Vector3(.198,.096,.002),Color("144643"))
	kit.print_on(sign,Vector3(0,.024,.004),"夜邮暂存  /  101",.021,Color("ffce82"))
	kit.print_on(sign,Vector3(0,-.014,.004),"取件熄灯  灯留本站",.022)
	kit.free()
