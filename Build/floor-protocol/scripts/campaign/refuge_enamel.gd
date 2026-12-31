extends RefCounted
## Finished plates, one physical face per device. Crops are UVs in the original
## artwork; only live indicators and the pivot are separate room geometry.
const LID=preload("res://assets/fieldwork/refuge/reserve_lid.png")
const AUDIO=preload("res://assets/fieldwork/refuge/radio_plates.png")
const POWER=preload("res://assets/fieldwork/refuge/power_selector.png")
const GATES=preload("res://assets/fieldwork/refuge/gate_pair.png")
const HATCH=preload("res://assets/fieldwork/refuge/hatch_ports.png")
# 01/02/03 are the permanent enamel IDs, not the live lock indicators.
const LOCKS=[Rect2(0,.122,.495,.295),Rect2(.502,.122,.498,.295),Rect2(0,.601,.495,.296)]
const EYE=Rect2(.532,.510,.429,.440)
const PORTS=[Rect2(0,.048,1,.465),Rect2(0,.54,1,.457)]
const WIRED=Rect2(0,.095,1,.423)
const BATTERY=Rect2(0,.545,1,.405)
const AISLE=Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)

static func fit(parent: Node3D,key: String,sheet: Texture2D,at: Vector3,plane: Basis,extent: Vector2,crop:=Rect2(0,0,1,1)):
	var face=QuadMesh.new()
	face.size=extent
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=sheet; mat.roughness=.58; mat.metallic_specular=.24
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=.45
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat=false
	mat.uv1_scale=Vector3(crop.size.x,crop.size.y,1)
	mat.uv1_offset=Vector3(crop.position.x,crop.position.y,0)
	mat.emission_enabled=true; mat.emission=Color.WHITE
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture=sheet; mat.emission_energy_multiplier=.34
	face.material=mat
	var plaque=MeshInstance3D.new()
	plaque.name=key; plaque.mesh=face
	plaque.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plaque); plaque.transform=Transform3D(plane,at)
